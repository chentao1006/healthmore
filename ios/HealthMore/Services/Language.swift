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
let translationTables: [String: [String: String]] = {
  guard let url = Bundle.main.url(forResource: "translations", withExtension: "json"),
    let data = try? Data(contentsOf: url),
    let all = try? JSONDecoder().decode([String: [String: String]].self, from: data)
  else { return [:] }
  return all
}()
let translations = translationTables[languageTag] ?? [:]
func localizedEnglish(_ key:String, locale:String = languageTag) -> String {
  translationTables[locale]?[key] ?? key
}
func localizedSix(_ values:[String], locale:String = languageTag) -> String {
  if let i = ["zh-Hans","zh-Hant","en","ja","ko","de"].firstIndex(of:locale), values.indices.contains(i) { return values[i] }
  return localizedEnglish(values[2],locale:locale)
}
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


// Canonical units remain unchanged in storage, factor lookup and export.
// Only labels of known built-in metrics are localized.
func metricDisplayUnit(_ unit: String, metric: Metric? = nil, localeTag: String = languageTag) -> String {
  if metric?.categoryKey == "Custom" { return unit }
  // The assay basis is part of the clinical unit; preserve it in every locale.
  for suffix in ["(FEU)", "(DDU)"] where unit.hasSuffix(suffix) {
    return metricDisplayUnit(String(unit.dropLast(suffix.count)),metric:metric,localeTag:localeTag) + " " + suffix
  }
  if unit=="kg" && metric?.id=="weight" && (localeTag=="zh-Hans" || localeTag=="zh-Hant"){return "公斤"}
  let chinese: [String: [String]] = [
    "cm":["厘米","公分"], "m":["米","公尺"], "km":["公里","公里"], "kg":["千克","公斤"],
    "lb":["磅","磅"], "in":["英寸","英吋"], "ft":["英尺","英呎"], "bpm":["次/分","次/分"], "/min":["次/分","次/分"],
    "mmHg":["毫米汞柱","毫米汞柱"], "mmol/L":["毫摩尔/升","毫莫耳/公升"], "mg/dL":["毫克/分升","毫克/分升"],
    "μmol/L":["微摩尔/升","微莫耳/公升"], "g/L":["克/升","公克/公升"], "g/dL":["克/分升","公克/分升"],
    "mg/L":["毫克/升","毫克/公升"], "μg/L":["微克/升","微克/公升"], "μg/dL":["微克/分升","微克/分升"], "μg/mL":["微克/毫升","微克/毫升"], "°C":["摄氏度","攝氏度"],
    "s":["秒","秒"], "min":["分钟","分鐘"], "h":["小时","小時"], "steps":["步","步"], "kcal":["千卡","千卡"], "mL":["毫升","毫升"], "L":["升","公升"],
    "L/min":["升/分","公升/分"], "m/s":["米/秒","公尺/秒"], "ms":["毫秒","毫秒"], "count":["次","次"], "floors":["层","層"],
    "pushes":["次","次"], "strokes":["次","次"], "drinks":["杯","杯"], "W":["瓦","瓦"], "rpm":["转/分","轉/分"],
    "steps/min":["步/分","步/分"], "score":["分","分"], "index":["指数","指數"], "IU":["国际单位","國際單位"],
    "kcal/day":["千卡/天","千卡/天"], "mg":["毫克","毫克"], "μg":["微克","微克"], "g":["克","公克"],
    "kcal/kg/h":["千卡/千克/小时","千卡/公斤/小時"], "mL/kg/min":["毫升/千克/分","毫升/公斤/分"],
    "10⁹/L":["10⁹/升","10⁹/公升"], "10¹²/L":["10¹²/升","10¹²/公升"], "IU/L":["国际单位/升","國際單位/公升"], "IU/mL":["国际单位/毫升","國際單位/毫升"],
    "U/L":["单位/升","單位/公升"], "mIU/L":["毫国际单位/升","毫國際單位/公升"], "μIU/mL":["微国际单位/毫升","微國際單位/毫升"],
    "ng/mL":["纳克/毫升","奈克/毫升"], "pg/mL":["皮克/毫升","皮克/毫升"], "nmol/L":["纳摩尔/升","奈莫耳/公升"],
    "pmol/L":["皮摩尔/升","皮莫耳/公升"], "fL":["飞升","飛升"], "pg":["皮克","皮克"], "mg/g":["毫克/克","毫克/公克"],
    "mm/h":["毫米/小时","毫米/小時"], "kg/m²":["千克/平方米","公斤/平方公尺"],
    "mL/min/1.73m²":["毫升/分/1.73平方米","毫升/分/1.73平方公尺"]
  ]
  if localeTag == "zh-Hans" || localeTag == "zh-Hant" {
    return chinese[unit]?[localeTag == "zh-Hans" ? 0 : 1] ?? unit
  }
  let extended:[String:[String:String]] = [
    "fr":["bpm":"bpm","/min":"/min","steps":"pas","count":"nombre","floors":"étages","pushes":"poussées","strokes":"mouvements","drinks":"verres","score":"points","index":"indice","rpm":"tr/min","steps/min":"pas/min"],
    "es":["bpm":"lpm","/min":"/min","steps":"pasos","count":"veces","floors":"pisos","pushes":"impulsos","strokes":"brazadas","drinks":"vasos","score":"puntos","index":"índice","rpm":"rpm","steps/min":"pasos/min"],
    "it":["bpm":"bpm","/min":"/min","steps":"passi","count":"volte","floors":"piani","pushes":"spinte","strokes":"bracciate","drinks":"bicchieri","score":"punti","index":"indice","rpm":"giri/min","steps/min":"passi/min"],
  ]
  if let table=extended[localeTag] { return table[unit] ?? unit }
  let native: [String: [String]] = [
    "bpm":["回/分","회/분","/min"], "/min":["回/分","회/분","/min"],
    "s":["秒","초","s"], "min":["分","분","min"], "h":["時間","시간","h"],
    "steps":["歩","걸음","Schritte"], "count":["回","회","Anzahl"],
    "floors":["階","층","Etagen"], "pushes":["回","회","Schübe"],
    "strokes":["回","회","Züge"], "drinks":["杯","잔","Gläser"],
    "score":["点","점","Punkte"], "index":["指数","지수","Index"],
    "rpm":["回転/分","회전/분","U/min"], "steps/min":["歩/分","걸음/분","Schritte/min"]
  ]
  if let i = ["ja","ko","de"].firstIndex(of: localeTag) { return native[unit]?[i] ?? unit }
  return unit
}

/// Search names are additive, never additional measurements. HealthKit public
/// type definitions identify walking/running distance and resting energy; Apple
/// Health/Vitals uses Blood Oxygen and Cardio Fitness. Keep localized and common
/// API terminology without changing the catalog ID, units or query semantics.
private let nativeMetricSearchTerms: [String:[String]] = [
  "VO2max":["VO₂max","VO2 max","VO₂ max","最大摄氧量","最大攝氧量","有氧適能","最大酸素摂取量","최대산소섭취량"],
  "distance":["步行与跑步距离","步行和跑步距离","步行與跑步距離","步行及跑步距離","Walking + Running Distance","Walking and Running Distance","Walking/running distance","ウォーキング＋ランニングの距離","ウォーキングとランニングの距離","걷기 및 달리기 거리","Geh- und Laufdistanz"],
  "basalEnergy":["静息能量","靜息能量","静息能量消耗","靜息能量消耗","Resting Energy","Resting Energy Burned","安静時消費エネルギー","안정 시 에너지","Ruheenergie"],
  "SpO2":["血氧","Blood Oxygen","Blood oxygen saturation","SpO₂","血中酸素","혈중 산소","Blutsauerstoff"]
]

func metricSearchAliases(_ metric: Metric) -> [String] {
  var result = (metric.aliases ?? []) + (metric.fields ?? [])
  result += Metric.nativeDisplayTitles[metric.id].map { Array($0.values) } ?? []
  result += nativeMetricSearchTerms[metric.id] ?? []
  if metric.id == "GLU" {
    result += ["随机血糖", "隨機血糖", "Random glucose", "Blood sugar", "随時血糖", "무작위 혈당", "Gelegenheitsblutzucker", "空腹血糖", "餐后血糖", "餐後血糖", "FPG", "PPG", "Fasting glucose", "Postprandial glucose"]
  }
  return result
}


func normalizedMetricName(_ name: String) -> String {
  let folded = name.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
  return String(folded.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
}
/// Built-in metrics are definitions, not user-created data. Prevent duplicate custom names
/// across all supported languages, while leaving historical user-created records untouched.
func reservedMetricNames() -> Set<String> {
  let tables: [String: [String: String]] = {
    guard let url = Bundle.main.url(forResource: "translations", withExtension: "json"),
          let data = try? Data(contentsOf: url),
          let value = try? JSONDecoder().decode([String: [String: String]].self, from: data) else { return [:] }
    return value
  }()
  var result = Set<String>()
  for metric in Metric.all {
    let aliases = metric.name + [metric.id] + metricSearchAliases(metric)
      + tables.values.compactMap { $0[metric.name[2]] }
    for candidate in aliases {
      let normalized = normalizedMetricName(candidate)
      if !normalized.isEmpty { result.insert(normalized) }
    }
  }
  return result
}
