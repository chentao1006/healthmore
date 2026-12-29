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
  var categoryKey: String { groupKey ?? group[2] }
  func accepts(_ number: Double, _ unit: String) -> Bool {
    guard let factor=factors[unit],factor.isFinite,factor>0 else {return false}
    return number.isFinite && (number*factor).isFinite
  }
  var title: String { name[0] == name[1] && name[1] == name[2] ? name[0] : trNames(name) }
  var groupTitle: String { trNames(group) }
  var isCustom: Bool { categoryKey == "Custom" }
  var availableLocally: Bool { isCustom || isSupplemental || manual == true }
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
  init(_ t: String, _ u: String) {
    key = UUID().uuidString
    title = t
    unit = u
  }
  var metric: Metric {
    Metric(
      id: key, name: Array(repeating: title, count: 3), group: ["自定义", "自訂", "Custom"], unit: unit,
      factors: [unit: 1])
  }
}
