import Foundation

/// Minimal, first-party usage statistics. Never accepts app/medical data as input.
@MainActor final class UsageAnalytics {
  static let shared = UsageAnalytics()
  static let preferenceKey = "usageAnalyticsEnabled"
  static let endpoint = URL(string: "https://appstats.ct106.cc/api/v0/event")!
  private static let key = "A-SH-7da28db6c080cefd414df02d43f52207" // Public ingestion-only key.
  #if DEBUG
  private static let debug = true
  private static let queueKey = "usageAnalytics.queue.debug.v1"
  #else
  private static let debug = false
  private static let queueKey = "usageAnalytics.queue.release.v1"
  #endif

  enum EventName: String, Codable { case startup = "app_started", heartbeat = "daily_heartbeat" }
  enum Delivery { case accepted, retry, rejected }
  struct SystemProps: Codable {
    let isDebug: Bool
    let appVersion, appBuildNumber, osName, sdkVersion: String
  }
  struct Payload: Codable {
    let timestamp, sessionId: String
    let eventName: EventName
    let systemProps: SystemProps
    let props: [String: String]
  }
  struct Pending: Codable {
    let date: Date
    let localDay: String?
    let payload: Payload
  }
  struct Queue: Codable {
    var pending: [Pending] = []
    var completedDays: [String] = []
  }

  private let sessionId = UUID().uuidString
  private var startupConsidered = false
  private var runToken = UUID()
  private let session: URLSession
  private let overrideTransport: ((Payload) async -> Delivery)?
  private var state: Queue

  init(defaults: UserDefaults = .standard, transport: ((Payload) async -> Delivery)? = nil) {
    self.defaults = defaults
    overrideTransport = transport
    let config = URLSessionConfiguration.ephemeral
    config.httpCookieStorage = nil
    config.urlCache = nil
    config.requestCachePolicy = .reloadIgnoringLocalCacheData
    config.timeoutIntervalForRequest = 15
    config.timeoutIntervalForResource = 20
    session = URLSession(configuration: config)
    if let raw = defaults.data(forKey: Self.queueKey),
       let saved = try? JSONDecoder().decode(Queue.self, from: raw) { state = saved }
    else { state = Queue() }
  }

  private let defaults: UserDefaults
  static var suppressed: Bool {
    let args = ProcessInfo.processInfo.arguments
    if args.contains("-uiTest") || args.contains("-fixtures") || args.contains("-labFixtures") { return true }
    #if targetEnvironment(simulator)
    return true
    #else
    return false
    #endif
  }

  nonisolated static func localDay(_ date: Date, timeZone: TimeZone = .autoupdatingCurrent) -> String {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = timeZone
    let d = cal.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", d.year!, d.month!, d.day!)
  }
  nonisolated static func nextCheck(_ date: Date, timeZone: TimeZone = .autoupdatingCurrent) -> TimeInterval {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = timeZone
    let end = cal.dateInterval(of: .day, for: date)?.end ?? date.addingTimeInterval(60)
    return max(0.1, min(60, end.timeIntervalSince(date)))
  }
  nonisolated static func eventTimestamp(_ date: Date) -> String {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let stamp = formatter.string(from: date)
    // AppStats idempotency uses millisecond timestamps. Never send an all-zero fraction.
    return stamp.replacingOccurrences(of: ".000Z", with: ".001Z")
  }

  private func save() {
    if let encoded = try? JSONEncoder().encode(state) { defaults.set(encoded, forKey: Self.queueKey) }
  }
  private func make(_ name: EventName, date: Date, day: String? = nil) -> Pending {
    let info = Bundle.main.infoDictionary
    return Pending(date: date, localDay: day,
      payload: Payload(timestamp: Self.eventTimestamp(date), sessionId: sessionId, eventName: name,
        systemProps: SystemProps(isDebug: Self.debug,
          appVersion: info?["CFBundleShortVersionString"] as? String ?? "",
          appBuildNumber: info?["CFBundleVersion"] as? String ?? "",
          osName: "iOS", sdkVersion: "healthset-native@1"), props: [:]))
  }

  /// A stored pending event keeps its original session and timestamp through retries.
  func prepare(active: Bool, enabled: Bool, at now: Date = Date()) {
    if !enabled {
      startupConsidered = true
      state.pending.removeAll()
      save()
      return
    }
    guard active else { return }
    state.pending.removeAll { now.timeIntervalSince($0.date) > 7 * 86400 }
    if !startupConsidered {
      startupConsidered = true
      state.pending.append(make(.startup, date: now))
    }
    let day = Self.localDay(now)
    if !state.completedDays.contains(day) && !state.pending.contains(where: { $0.localDay == day }) {
      state.pending.append(make(.heartbeat, date: now, day: day))
    }
    if state.pending.count > 64 { state.pending.removeFirst(state.pending.count - 64) }
    save()
  }

  func stopAndDiscard() {
    runToken = UUID()
    prepare(active: false, enabled: false)
  }

  private func post(_ payload: Payload) async -> Delivery {
    if let transport = overrideTransport { return await transport(payload) }
    guard let body = try? JSONEncoder().encode(payload) else { return .rejected }
    var req = URLRequest(url: Self.endpoint)
    req.httpMethod = "POST"
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    req.setValue(Self.key, forHTTPHeaderField: "App-Key")
    req.setValue("HealthSet-native/1 iOS", forHTTPHeaderField: "User-Agent")
    req.httpBody = body
    do {
      let (_, response) = try await session.data(for: req)
      guard let http = response as? HTTPURLResponse else { return .retry }
      if (200..<300).contains(http.statusCode) { return .accepted }
      if http.statusCode == 429 || http.statusCode >= 500 { return .retry }
      return .rejected
    } catch { return .retry }
  }

  /// Flushes one pending event at a time, retaining the original event on transient error.
  func flush(token: UUID? = nil) async {
    while !Task.isCancelled, let event = state.pending.first {
      if let token, token != runToken { return }
      let result = await post(event.payload)
      if Task.isCancelled || (token != nil && token != runToken) { return }
      switch result {
      case .retry: return
      case .accepted, .rejected:
        // Permanent bad requests are discarded without flooding the server. No success is claimed.
        guard state.pending.first?.payload.timestamp == event.payload.timestamp,
          state.pending.first?.payload.eventName == event.payload.eventName,
          state.pending.first?.payload.sessionId == event.payload.sessionId else { return }
        state.pending.removeFirst()
        if let day = event.localDay, !state.completedDays.contains(day) {
          state.completedDays.append(day)
          state.completedDays = Array(state.completedDays.suffix(366))
        }
        save()
      }
    }
  }

  /// iOS cannot execute when suspended. Check at local midnight while active, and on next foreground otherwise.
  func run(active: Bool, enabled: Bool) async {
    guard !Self.suppressed else { return }
    let token = UUID()
    runToken = token
    prepare(active: active, enabled: enabled)
    guard active && enabled else { return }
    while !Task.isCancelled && token == runToken {
      let now = Date()
      prepare(active: true, enabled: true, at: now)
      await flush(token: token)
      do { try await Task.sleep(for: .seconds(Self.nextCheck(Date()))) }
      catch { return }
    }
  }

  // Non-health model test assertions, using injected transport and isolated preferences.
  var pendingForTests: [Pending] { state.pending }
}
