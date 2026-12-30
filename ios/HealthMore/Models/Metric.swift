import Charts
import SwiftData
import SwiftUI

struct Metric: Codable, Identifiable {
  let id: String
  let name, group: [String]
  let unit: String
  let factors: [String: Double]
  // Shared reviewed lab supplement classification, independent of this device's native APIs.
  var fields: [String]? = nil
  var separator: String? = nil
  var aliases: [String]? = nil
  var manual: Bool? = nil
  var fieldLabels: [String] { (fields ?? []).compactMap { key in Self.all.first { $0.id == key }?.title } }
  func readingText(_ first: Double, _ second: Double?, unit: String) -> String {
    [first, second].compactMap { $0 }.map { metricDisplayValue($0,metric:self,unit:unit) }.joined(separator: separator ?? " ")
  }
  var supplemental: Bool? = nil
  var groupKey: String? = nil
  var about: [String: String]? = nil
  var icon: String? = nil
  var categoryKey: String { groupKey ?? group[2] }
  func accepts(_ number: Double, _ unit: String) -> Bool {
    guard let factor=factors[unit],factor.isFinite,factor>0 else {return false}
    return number.isFinite && (number*factor).isFinite
  }
  // Apple Health presents VO₂ max under its localized cardio-fitness display title.
  // Preserve the shared analyte key and unit, and retain technical aliases for search.
  static let nativeDisplayTitles:[String:[String:String]]=[
    "VO2max":["zh-Hans":"有氧适能","zh-Hant":"心適能","en":"Cardio Fitness","ja":"心肺機能","ko":"유산소 피트니스","de":"Cardiofitness","fr":"Capacité cardio-respiratoire","es":"Capacidad aeróbica","it":"Tono cardiovascolare"]
  ]
  var title: String {
    Self.nativeDisplayTitles[id]?[languageTag] ?? (name[0] == name[1] && name[1] == name[2] ? name[0] : trNames(name))
  }
  var groupTitle: String { trNames(group) }
  var isCustom: Bool { categoryKey == "Custom" }
  var sourceKind:MetricSourceKind { isCustom ? .custom : isSupplemental ? .supplement : .system }
  var isSupplemental: Bool { supplemental == true }
  static let componentIDs = Set(all.flatMap { $0.fields ?? [] })
  static let all =
    (try? JSONDecoder().decode(
      [Metric].self,
      from: Data(contentsOf: Bundle.main.url(forResource: "v1", withExtension: "json")!))) ?? []
}

@Model final class Reading {
  @Attribute(.unique) var id: UUID
  var key: String
  var secondary: Double? = nil
  var raw: Double
  var value: Double
  var unit: String
  var base: String
  var note: String
  // Nullable additive schema change: older records retain their original stable IDs and raw payload.
  var mealContext: String? = nil
  var date: Date
  init(_ m: Metric, _ n: Double, _ u: String, _ d: Date, _ text: String) {
    id = UUID()
    key = m.id
    raw = n
    unit = u
    value = n * m.factors[u]!
    base = m.unit
    date = d
    note = text
  }
}
@Model final class Custom {
  @Attribute(.unique) var key: String
  var title: String
  var unit: String
  // Optional additive migration; existing definitions retain their IDs and default symbol.
  var icon: String? = nil
  init(_ t: String, _ u: String, icon:String?=nil) {
    key = UUID().uuidString
    title = t
    unit = u
    self.icon = CustomIconKey.normalized(icon)
  }
  var metric: Metric {
    Metric(
      id: key, name: Array(repeating: title, count: 3), group: ["自定义", "自訂", "Custom"], unit: unit,
      factors: [unit: 1],icon:CustomIconKey.normalized(icon))
  }
}

// These badges mark the metric definition, never the origin of an individual reading.
enum MetricSourceKind:CaseIterable,Hashable {
  case system, supplement, custom
  var symbol:String {
    switch self {case .system:"heart.fill";case .supplement:"plus";case .custom:"pencil"}
  }
  var color:Color {
    switch self {case .system:Color(uiColor:.systemRed);case .supplement:Color(uiColor:.systemOrange);case .custom:Color(uiColor:.systemPurple)}
  }
  var title:String {
    switch self {
    case .system:tr("系统健康","系統健康","System health")
    case .supplement:tr("补充指标","補充指標","Additional")
    case .custom:tr("自定义指标","自訂指標","Custom metrics")
    }
  }
  var sectionTitle:String {
    guard self == .system else {return title}
    return ["zh-Hans":"系统指标","zh-Hant":"系統指標","ja":"システム指標","ko":"시스템 지표","de":"Systemmesswerte"][languageTag] ?? localizedEnglish("System metrics")
  }
  var identifier:String {
    switch self {case .system:"system";case .supplement:"supplement";case .custom:"custom"}
  }
}

struct MetricSourceBadge:View {
  let source:MetricSourceKind
  @ScaledMetric(relativeTo:.caption2) private var pointSize:CGFloat=8
  var body:some View {
    Image(systemName:source.symbol)
      .font(.system(size:pointSize,weight:.semibold)).foregroundStyle(source.color)
      .accessibilityLabel(source.title)
      .accessibilityIdentifier("metric-source-"+source.identifier)
      .fixedSize()
  }
}

struct MetricTitle:View {
  let metric:Metric
  var body:some View {
    // A tiny superscript at the end of the name, not a full-size row icon.
    HStack(alignment:.top,spacing:2) {
      Text(metric.title)
      if metric.sourceKind != .system {MetricSourceBadge(source:metric.sourceKind).padding(.top,1)}
    }
  }
}
