import Foundation

let languageTag: String = {
  let tag = Locale.preferredLanguages.first ?? "en"
  let normalized = tag.replacingOccurrences(of: "_", with: "-")
  if normalized.hasPrefix("zh") {
    return normalized.contains("Hant") || normalized.contains("TW") || normalized.contains("HK") || normalized.contains("MO") ? "zh-Hant" : "zh-Hans"
  }
  return normalized.components(separatedBy: "-").first ?? "en"
}()
let language: Int = languageTag == "zh-Hans" ? 0 : languageTag == "zh-Hant" ? 1 : 2
let translations: [String: String] = {
  guard let url = Bundle.main.url(forResource: "translations", withExtension: "json"),
    let data = try? Data(contentsOf: url),
    let all = try? JSONDecoder().decode([String: [String: String]].self, from: data)
  else { return [:] }
  return all[languageTag] ?? [:]
}()
func tr(_ zh: String, _ tw: String, _ en: String) -> String {
  if language < 2 { return [zh, tw][language] }
  return translations[en] ?? en
}
func trNames(_ names: [String]) -> String {
  tr(names[0], names[1], names[2])
}
func importedSummary(_ records: Int, _ metrics: Int) -> String {
  tr("已导入 {n} 条记录，{m} 个自定义指标。", "已匯入 {n} 筆記錄，{m} 個自訂指標。", "Imported {n} records and {m} custom metrics.")
    .replacingOccurrences(of: "{n}", with: String(records))
    .replacingOccurrences(of: "{m}", with: String(metrics))
}
