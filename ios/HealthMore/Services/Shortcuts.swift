import AppIntents
import SwiftData
import SwiftUI
import WidgetKit

@MainActor enum DesktopStore {
  static var container:ModelContainer?
  static var preferences=UserDefaults.standard
  static func publish(_ items:[DesktopItem]) {
    guard let url=DesktopItem.file else {return}
    do {
      if items.isEmpty {
        guard FileManager.default.fileExists(atPath:url.path) else {return}
        try FileManager.default.removeItem(at:url)
      } else {
        if DesktopItem.load()==items {return}
        try JSONEncoder().encode(items).write(to:url,options:[.atomic,.completeFileProtection])
        var file=url, values=URLResourceValues()
        values.isExcludedFromBackup=true
        try file.setResourceValues(values)
      }
    } catch {try? FileManager.default.removeItem(at:url)}
    WidgetCenter.shared.reloadTimelines(ofKind:"HealthMoreDesktop")
  }
  static func items(_ metrics:[Metric],rows:[Reading],prefs:UserDefaults)->[DesktopItem] {
    guard prefs.bool(forKey:"desktopEnabled"),!prefs.bool(forKey:AppSecurity.preference) else {return []}
    let grouped = Dictionary(grouping: rows) { canonicalMetricID($0.key) }
    return metrics.map { m in
      let matching=(grouped[m.id] ?? []).prefix(14)
      let points=matching.reversed().map{DesktopItem.Point(time:$0.date,value:$0.value,secondary:$0.secondary)}
      let unit=prefs.string(forKey:"unit."+m.id) ?? m.unit
      let display=m.factors[unit] == nil ? m.unit:unit
      let label=points.last.map { point in point.secondary != nil ? m.readingText(point.value, point.secondary,unit:display) : (point.value/(m.factors[display] ?? 1)).formatted(.number.precision(.fractionLength(0...6))) }
      return DesktopItem(id:m.id,name:m.title,reading:label ?? tr("暂无记录","暫無記錄","No records"),
                         unit:label == nil ? nil : metricDisplayUnit(display,metric:m),aliases:m.aliases,points:Array(points))
    }
  }
  static func context() throws -> ModelContext {
    guard !preferences.bool(forKey:AppSecurity.preference),let container else {throw ShortcutIssue.locked}
    return container.mainContext
  }
  static func metrics()throws->[Metric] {
    let db=try context()
    let system=preferences.bool(forKey:"showSystemHealth")
    let manual=Set(try db.fetch(FetchDescriptor<Reading>()).map{canonicalMetricID($0.key)})
    return try db.fetch(FetchDescriptor<Custom>()).map(\.metric)+Metric.all.filter{
      $0.id==canonicalMetricID($0.id) && ($0.availableLocally || (system && manual.contains($0.id)))
    }
  }
  static func resolve(_ id:String)throws->Metric {
    guard let m=try metrics().first(where:{$0.id==id}) else {throw ShortcutIssue.invalid}
    return m
  }
  static func rows(_ id:String,from:Date = .distantPast,to:Date = .distantFuture)throws->[Reading] {
    guard from<=to else {throw ShortcutIssue.invalid}
    let query=FetchDescriptor<Reading>(predicate:#Predicate { $0.date >= from && $0.date <= to },sortBy:[SortDescriptor(\.date,order:.reverse)])
    return try context().fetch(query).filter{canonicalMetricID($0.key)==id}
  }
  static func refresh()throws {
    guard preferences.bool(forKey:"desktopEnabled") else {return}
    let all=try metrics()
    let rows=try context().fetch(FetchDescriptor<Reading>(sortBy:[SortDescriptor(\.date,order:.reverse)]))
    publish(items(all,rows:rows,prefs:preferences))
  }
}
enum ShortcutIssue:Error,CustomLocalizedStringResourceConvertible {
  case invalid,locked,empty
  var localizedStringResource:LocalizedStringResource {
    switch self {
    case .invalid:return "Check metric, unit, value and dates"
    case .locked:return "Open HealthMore. Shortcuts cannot access locked data."
    case .empty:return "No local measurements"
    }
  }
}
struct MetricEntity:AppEntity {
  static let typeDisplayRepresentation:TypeDisplayRepresentation="Metric"
  static let defaultQuery=MetricLookup()
  let id:String
  let name:String
  var displayRepresentation:DisplayRepresentation {DisplayRepresentation(title:"\(name)")}
  init(_ m:Metric){id=m.id;name=m.title}
}
struct MetricLookup:EntityStringQuery {
  @MainActor func entities(for identifiers:[String]) async throws->[MetricEntity] {
    let all=try DesktopStore.metrics()
    return identifiers.compactMap { id in all.first{$0.id==id}.map(MetricEntity.init) }
  }
  @MainActor func suggestedEntities() async throws->[MetricEntity] {
    try DesktopStore.metrics().map(MetricEntity.init)
  }
  @MainActor func entities(matching string:String)async throws->[MetricEntity] {
    try DesktopStore.metrics().filter{ ($0.name+[$0.title,$0.id]+metricSearchAliases($0)).contains{$0.localizedCaseInsensitiveContains(string)} }.map(MetricEntity.init)
  }
}
extension DesktopStore {
  static func saveReading(id: String, value: Double, secondary: Double?, unit: String?, date: Date, usePreferredUnit: Bool) throws {
    let metric = try resolve(id)
    let preferred = preferences.string(forKey: "unit." + id)
    let fallback = usePreferredUnit ? preferred.flatMap { metric.factors[$0] == nil ? nil : $0 } : nil
    let code = unit ?? fallback ?? metric.unit
    let db = try context()
    guard metric.accepts(value, code), !db.hasChanges else { throw ShortcutIssue.invalid }
    guard (metric.fields != nil) == (secondary != nil), secondary?.isFinite != false else { throw ShortcutIssue.invalid }
    let row = Reading(metric, value, code, date, "")
    row.secondary = secondary
    db.insert(row)
    do { try db.save() } catch {
      db.rollback()
      throw ShortcutIssue.invalid
    }
    try? refresh()
  }
}

struct QuickEntryIntent: AppIntent {
  static let title: LocalizedStringResource = "Quick record"
  static let openAppWhenRun = false
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication
  @Parameter(title: "Metric") var metric: MetricEntity
  @Parameter(title: "Value") var value: Double
  @Parameter(title: "Second value") var secondary: Double?
  @Parameter(title: "Unit code (optional)") var unit: String?

  @MainActor func perform() async throws -> some IntentResult {
    try DesktopStore.saveReading(id: metric.id, value: value, secondary: secondary, unit: unit, date: .now, usePreferredUnit: true)
    return .result()
  }
}
struct LogMetricIntent:AppIntent {
  static let openAppWhenRun = false
  static let title:LocalizedStringResource="Save measurement"
  static let authenticationPolicy:IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication
  @Parameter(title:"Metric") var metric:MetricEntity
  @Parameter(title:"Value") var value:Double
  @Parameter(title: "Second value") var secondary: Double?
  @Parameter(title:"Unit code (optional)") var unit:String?
  @Parameter(title:"Measurement time") var date:Date?
  @MainActor func perform()async throws -> some IntentResult {
    try DesktopStore.saveReading(id: metric.id, value: value, secondary: secondary, unit: unit, date: date ?? .now, usePreferredUnit: false)
    return .result()
  }
}
struct LatestMetricIntent: AppIntent {
  static let title:LocalizedStringResource="Latest local measurement"
  static let authenticationPolicy:IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication
  @Parameter(title:"Metric") var metric:MetricEntity
  @MainActor func perform()async throws -> some IntentResult & ReturnsValue<String> {
    let m=try DesktopStore.resolve(metric.id)
    guard let r=try DesktopStore.rows(m.id).first else {throw ShortcutIssue.empty}
    return .result(value:(r.secondary == nil ? r.raw.formatted() : m.readingText(r.raw,r.secondary,unit:r.unit))+" "+metricDisplayUnit(r.unit,metric:m))
  }
}
struct RangeMetricIntent:AppIntent {
  static let title:LocalizedStringResource="Local measurements between dates"
  static let authenticationPolicy:IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication
  @Parameter(title:"Metric") var metric:MetricEntity
  @Parameter(title:"Start date") var start:Date
  @Parameter(title:"End date") var end:Date
  @MainActor func perform()async throws -> some IntentResult & ReturnsValue<[String]> {
    let m=try DesktopStore.resolve(metric.id)
    let rows=try DesktopStore.rows(m.id,from:start,to:end)
    return .result(value:rows.map{$0.date.formatted()+" · "+($0.secondary == nil ? $0.raw.formatted() : m.readingText($0.raw,$0.secondary,unit:$0.unit))+" "+metricDisplayUnit($0.unit,metric:m)})
  }
}
struct HealthActions:AppShortcutsProvider {
  static var appShortcuts:[AppShortcut] {
    AppShortcut(intent:QuickEntryIntent(),phrases:["Quick record in \(.applicationName)"],shortTitle:"Quick record",systemImageName:"plus.circle")
    AppShortcut(intent:LatestMetricIntent(),phrases:["Latest measurement in \(.applicationName)"],shortTitle:"Latest local measurement",systemImageName:"clock")
  }
}

#if DEBUG && targetEnvironment(simulator)
extension DesktopStore {
  static func check() async throws {
    HealthBridge().verifyCorrelation()
    let pair = try resolve("BP")
    let action = QuickEntryIntent()
    action.metric = MetricEntity(pair)
    action.value = 128
    do { _ = try await action.perform(); preconditionFailure() } catch ShortcutIssue.invalid {}
    action.secondary = 85
    _ = try await action.perform()
    let sample = try Archive.snapshot(context(),preferences)
    precondition(sample.records.count == 1 && sample.records[0].secondary == 85)
    for format in [FileKind.csv, .json, .healthmore] {
      let contents = try sample.encode(format,password:"test-fixture")
      let restored = try Archive.decode(contents,password:"test-fixture")
      let plan = try restored.preview(Archive(custom:[],records:[]))
      precondition(plan.records == sample.records)
    }
    let m=try resolve("UA")
    let e=MetricEntity(m)
    let log=LogMetricIntent()
    log.metric=e
    log.value=320
    log.unit=m.unit
    log.date=Date(timeIntervalSince1970:1000)
    _=try await log.perform()
    let latest=LatestMetricIntent()
    latest.metric=e
    let result=try await latest.perform()
    precondition(result.value?.contains("320")==true)
    let range=RangeMetricIntent()
    range.metric=e
    range.start=Date(timeIntervalSince1970:900)
    range.end=Date(timeIntervalSince1970:1100)
    let records=try await range.perform()
    precondition(records.value?.count==1)
    preferences.set(true,forKey:"desktopEnabled")
    let readings=try rows("UA")
    let catalog = items([m, try resolve("ALT")], rows: readings, prefs: preferences)
    precondition(DesktopItem.selected("UA", in: catalog)?.points.count == 1)
    precondition(DesktopItem.selected("UA", in: catalog)?.unit == metricDisplayUnit(m.unit,metric:m))
    precondition(DesktopItem.selected("ALT", in: catalog)?.unit == nil)
    precondition(DesktopItem.selected("ALT", in: catalog)?.points.isEmpty == true)
    precondition(DesktopItem.selected("removed", in: catalog) == nil)
    precondition(DesktopItem.selected(nil, in: catalog) == nil)
    preferences.set(true,forKey:AppSecurity.preference)
    precondition(items([m],rows:readings,prefs:preferences).isEmpty)
    do { _=try await log.perform(); preconditionFailure() } catch ShortcutIssue.locked {}
    preferences.set(false,forKey:AppSecurity.preference)
    preferences.set(false,forKey:"desktopEnabled")
    let quick=QuickEntryIntent()
    quick.metric=e
    quick.value = 321
    quick.unit = "invalid-test-unit"
    do { _ = try await quick.perform(); preconditionFailure() } catch ShortcutIssue.invalid {}
    quick.unit = nil
    preferences.set(true, forKey: AppSecurity.preference)
    do { _ = try await quick.perform(); preconditionFailure() } catch ShortcutIssue.locked {}
    preferences.set(false, forKey: AppSecurity.preference)
    let preferred = m.factors.keys.first { $0 != m.unit } ?? m.unit
    preferences.set(preferred, forKey: "unit.UA")
    let start = Date()
    _ = try await quick.perform()
    let saved = try rows("UA")
    precondition(saved.count == 2 && saved[0].raw == 321 && saved[0].unit == preferred)
    precondition(saved[0].date >= start && saved[1].raw == 320)
    precondition(!QuickEntryIntent.openAppWhenRun && DesktopRouter.shared.request == nil)
    preferences.set("UA", forKey: "quickRecordIDs")
  }
}
#endif
