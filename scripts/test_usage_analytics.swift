import Foundation

@main struct UsageCheck {
    @MainActor static func main() async {
        let suite = "HealthSetUsageTest-" + UUID().uuidString
        let prefs = UserDefaults(suiteName: suite)!
        defer { prefs.removePersistentDomain(forName: suite) }
        let date = Date()
        var attempts: [UsageAnalytics.Payload] = []
        var failOnce = true
        let reporter = UsageAnalytics(defaults: prefs) { p in
            attempts.append(p)
            if failOnce { failOnce = false; return .retry }
            return .accepted
        }
        reporter.prepare(active: true, enabled: true, at: date)
        precondition(reporter.pendingForTests.count == 2)
        precondition(reporter.pendingForTests.map(\.payload.eventName) == [.startup,.heartbeat])
        reporter.prepare(active: true, enabled: true, at: date)
        precondition(reporter.pendingForTests.count == 2)
        let initial = reporter.pendingForTests.first!.payload
        let json = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(initial)) as! [String:Any]
        precondition(Set(json.keys) == ["timestamp","sessionId","eventName","systemProps","props"])
        precondition((json["props"] as! [String:Any]).isEmpty)
        let sys = json["systemProps"] as! [String:Any]
        precondition(Set(sys.keys) == ["isDebug","appVersion","appBuildNumber","osName","sdkVersion"])
        #if DEBUG
        precondition(sys["isDebug"] as! Bool)
        #else
        precondition(!(sys["isDebug"] as! Bool))
        #endif
        precondition(UUID(uuidString:initial.sessionId) != nil)
        precondition(!UsageAnalytics.eventTimestamp(Date(timeIntervalSince1970: 0)).hasSuffix(".000Z"))
        await reporter.flush()
        precondition(reporter.pendingForTests.count == 2)
        await reporter.flush()
        precondition(reporter.pendingForTests.isEmpty)
        precondition(attempts.count == 3)
        precondition(attempts[0].timestamp == attempts[1].timestamp && attempts[0].sessionId == attempts[1].sessionId)
        reporter.prepare(active: true, enabled: true, at: date)
        precondition(reporter.pendingForTests.isEmpty)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: date)!
        reporter.prepare(active: true, enabled: true, at: tomorrow)
        precondition(reporter.pendingForTests.count == 1 && reporter.pendingForTests[0].payload.eventName == .heartbeat)
        let reloaded = UsageAnalytics(defaults: prefs) { _ in .accepted }
        precondition(reloaded.pendingForTests.count == 1)
        reloaded.prepare(active: true, enabled: true, at: tomorrow)
        precondition(reloaded.pendingForTests.count == 2 && reloaded.pendingForTests.filter { $0.payload.eventName == .heartbeat }.count == 1)
        reloaded.stopAndDiscard()
        precondition(reloaded.pendingForTests.isEmpty)
        let optedOut = UsageAnalytics(defaults: prefs) { _ in fatalError("network attempted") }
        optedOut.prepare(active: true, enabled: false, at: date)
        precondition(optedOut.pendingForTests.isEmpty)
        print("UsageAnalytics tests passed: whitelist, debug, stable retry, startup, local-day dedupe, offline persistence, opt-out; no network")
    }
}
