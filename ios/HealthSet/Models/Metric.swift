import Charts
import SwiftData
import SwiftUI

struct Metric: Codable, Identifiable {
  let id: String
  let name, group: [String]
  let unit: String
  let factors: [String: Double]
  var title: String { name[0] == name[1] && name[1] == name[2] ? name[0] : trNames(name) }
  var groupTitle: String { trNames(group) }
  static let all =
    (try? JSONDecoder().decode(
      [Metric].self,
      from: Data(contentsOf: Bundle.main.url(forResource: "v1", withExtension: "json")!))) ?? []
}

@Model final class Reading {
  @Attribute(.unique) var id: UUID
  var key: String
  var raw: Double
  var value: Double
  var unit: String
  var base: String
  var note: String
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
