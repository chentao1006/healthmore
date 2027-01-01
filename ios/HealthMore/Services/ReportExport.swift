import Foundation
import UIKit
import UniformTypeIdentifiers
import ImageIO
#if DEBUG && targetEnvironment(simulator)
import PDFKit
#endif

enum ReportFormat: String, CaseIterable, Codable, Identifiable, Sendable {
  case pdf, md, csv, xlsx, json, png
  var id: String { rawValue }
  var title: String { self == .md ? "Markdown" : rawValue.uppercased() }
  var symbol: String {
    switch self { case .pdf: "doc.richtext"; case .md: "text.alignleft"; case .csv,.xlsx: "tablecells"; case .json: "curlybraces"; case .png: "photo" }
  }
  var type: UTType {
    switch self { case .pdf: .pdf; case .md: .plainText; case .csv: .commaSeparatedText; case .xlsx: UTType(filenameExtension:"xlsx") ?? .data; case .json: .json; case .png: .png }
  }
}
enum ReportRange: String, Codable, CaseIterable, Identifiable, Sendable {
  case today, week, month, threeMonths, sixMonths, year, thisMonth, thisYear, all, custom
  var id: String {rawValue}
  var title: String {
    switch self {
    case .today: languageTag == "ja" ? "今日":languageTag == "ko" ? "오늘":languageTag == "de" ? "Heute":tr("今天","今天","Today")
    case .week: languageTag == "ja" ? "過去7日":languageTag == "ko" ? "최근 7일":languageTag == "de" ? "Letzte 7 Tage":tr("最近7天","最近7天","Last 7 days")
    case .month: languageTag == "ja" ? "過去30日":languageTag == "ko" ? "최근 30일":languageTag == "de" ? "Letzte 30 Tage":tr("最近30天","最近30天","Last 30 days")
    case .threeMonths: languageTag == "ja" ? "過去3か月":languageTag == "ko" ? "최근 3개월":languageTag == "de" ? "Letzte 3 Monate":tr("最近3个月","最近3個月","Last 3 months")
    case .sixMonths: languageTag == "ja" ? "過去6か月":languageTag == "ko" ? "최근 6개월":languageTag == "de" ? "Letzte 6 Monate":tr("最近6个月","最近6個月","Last 6 months")
    case .year: languageTag == "ja" ? "過去12か月":languageTag == "ko" ? "최근 12개월":languageTag == "de" ? "Letzte 12 Monate":tr("最近12个月","最近12個月","Last 12 months")
    case .thisMonth: languageTag == "ja" ? "今月":languageTag == "ko" ? "이번 달":languageTag == "de" ? "Dieser Monat":tr("本月","本月","This month")
    case .thisYear: languageTag == "ja" ? "今年":languageTag == "ko" ? "올해":languageTag == "de" ? "Dieses Jahr":tr("今年","今年","This year")
    case .all: languageTag == "ja" ? "全期間":languageTag == "ko" ? "전체 기간":languageTag == "de" ? "Gesamter Zeitraum":tr("全部时间","全部時間","All time")
    case .custom: languageTag == "ja" ? "カスタム":languageTag == "ko" ? "사용자 지정":languageTag == "de" ? "Benutzerdefiniert":tr("自定义","自訂","Custom")
    }
  }
  func bounds(now: Date = Date(), from: Date, to: Date, calendar c: Calendar = .current) -> (Date?, Date) {
    let today = c.startOfDay(for: now)
    let end = c.date(byAdding:.day,value:1,to:today)!
    switch self {
    case .today: return (today,end)
    case .week: return (c.date(byAdding:.day,value:-6,to:today),end)
    case .month: return (c.date(byAdding:.day,value:-29,to:today),end)
    case .threeMonths: return(c.date(byAdding:.month,value:-3,to:end),end)
    case .sixMonths: return(c.date(byAdding:.month,value:-6,to:end),end)
    case .year: return(c.date(byAdding:.year,value:-1,to:end),end)
    case .thisMonth: return(c.dateInterval(of:.month,for:today)?.start,end)
    case .thisYear: return(c.dateInterval(of:.year,for:today)?.start,end)
    case .all: return(nil,end)
    case .custom: return(c.startOfDay(for:from),c.date(byAdding:.day,value:1,to:c.startOfDay(for:to))!)
    }
  }
}
struct ReportRule: Codable, Hashable, Sendable {
  var format: ReportFormat = .pdf
  var range: ReportRange = .sixMonths
  var scope = "all"
  var ids: Set<String> = []
  var from = Date()
  var to = Date()
  var includeSystem = false
  var includeLocal = true
  var notes = false
  var language = ""
  var units = "original"
  var template = "medical"
  var aiPrompt = false
  var wide = false
  var prompt = ""
  var statistics = true
  var trend = true
  var dark = false
  var square = false
  var compact = false
  var retain = true
  var paper = "A4"
  var wideInterval = "exact"
}
private let reportTranslations: [String:[String:String]] = {
  guard let url = Bundle.main.url(forResource:"translations",withExtension:"json"),
        let data = try? Data(contentsOf:url),
        let all = try? JSONDecoder().decode([String:[String:String]].self,from:data) else {return [:]}
  return all
}()
func reportName(_ names:[String], locale:String) -> String {
  if names.count >= 3 {
    if locale == "zh-Hans" {return names[0]}
    if locale == "zh-Hant" {return names[1]}
    if names[0] == names[2] {return names[0]}
    return reportTranslations[locale]?[names[2]] ?? names[2]
  }
  return names.first ?? ""
}
struct ReportMeasurement: Encodable, Identifiable, Sendable {
  let id, metric_id: String
  let original_metric_id: String?
  let measured_at: Date
  let timezone: String? = nil
  let value: Double
  let unit: String
  let normalized_value: Double
  let normalized_unit: String
  let secondary_value, secondary_normalized_value: Double?
  let condition: [String:String]?
  let source: [String:String]
  let aggregation: String
  let note: String?
  enum CodingKeys: String, CodingKey {case id, metric_id, original_metric_id, measured_at, timezone, value, unit, normalized_value, normalized_unit, secondary_value, secondary_normalized_value, condition, source, aggregation, note}
  func encode(to encoder: Encoder) throws {
    var c=encoder.container(keyedBy:CodingKeys.self)
    try c.encode(id,forKey:.id);try c.encode(metric_id,forKey:.metric_id);try c.encodeIfPresent(original_metric_id,forKey:.original_metric_id)
    try c.encode(measured_at,forKey:.measured_at);try c.encodeNil(forKey:.timezone)
    try c.encode(value,forKey:.value);try c.encode(unit,forKey:.unit);try c.encode(normalized_value,forKey:.normalized_value);try c.encode(normalized_unit,forKey:.normalized_unit)
    try c.encodeIfPresent(secondary_value,forKey:.secondary_value);try c.encodeIfPresent(secondary_normalized_value,forKey:.secondary_normalized_value)
    try c.encodeIfPresent(condition,forKey:.condition);try c.encode(source,forKey:.source);try c.encode(aggregation,forKey:.aggregation);try c.encodeIfPresent(note,forKey:.note)
  }
}
struct ReportDefinition: Encodable, Sendable {
  let id,name,category,canonical_unit,value_type: String
  let fields: [String]?
  let policy,category_name:String
  enum CodingKeys:String,CodingKey{case id,name,category,canonical_unit,value_type,fields}
}
private let reportAggregationPolicies:[String:String] = {
  struct Item:Decodable{let id:String;let aggregation:String?}
  guard let url=Bundle.main.url(forResource:"v1",withExtension:"json"),let data=try? Data(contentsOf:url),let items=try? JSONDecoder().decode([Item].self,from:data) else{return [:]}
  return Dictionary(uniqueKeysWithValues:items.compactMap{item in item.aggregation.map{(item.id,$0)}})
}()
struct ReportSnapshot: Encodable, Sendable {
  let format = "healthmore.export"
  let schema_version = 1
  let exported_at: Date
  let locale, timezone: String
  let metrics: [ReportDefinition]
  let measurements: [ReportMeasurement]
  let range_start: Date?
  let range_end: Date
  let unavailable_system_metrics: Int
  let system_data_included, notes_included: Bool
  enum CodingKeys: String,CodingKey { case format,schema_version,exported_at,locale,timezone,metrics,measurements,range_start,range_end,unavailable_system_metrics,system_data_included,notes_included }
}
func reportAppName(locale:String)->String {
  // CFBundleDisplayName in each actual InfoPlist.strings: Chinese uses 衡记.
  locale=="zh-Hant" ? "衡記" : (locale=="zh-Hans" ? "衡记" : "HealthMore")
}
struct ReportDefinitions:Sendable {
  let locale:String
  let models:[ReportDefinition]
}
extension ReportSnapshot {
  @MainActor static func definitions(metrics:[Metric],rule:ReportRule)->ReportDefinitions {
    let locale = rule.language.isEmpty ? (["zh-Hans","zh-Hant","en","ja","ko","de","fr","es","it"].contains(languageTag) ? languageTag:"en") : rule.language
    return .init(locale:locale,models:metrics.map {
      ReportDefinition(id:$0.id,name:Metric.nativeDisplayTitles[$0.id]?[locale] ?? reportName($0.name,locale:locale),category:$0.categoryKey,canonical_unit:$0.unit,value_type:"decimal",fields:$0.fields,policy:reportAggregationPolicies[$0.id] ?? "latest",category_name:reportName($0.group,locale:locale))
    })
  }
  @MainActor static func localMeasurements(metrics:[Metric],rows:[Reading],rule:ReportRule,start:Date?,end:Date)->[ReportMeasurement]{
    let catalog=Dictionary(uniqueKeysWithValues:metrics.map{($0.id,$0)})
    return (rule.includeLocal ? rows : []).compactMap { row in
      let key=canonicalMetricID(row.key)
      guard let m=catalog[key], row.date >= (start ?? .distantPast),row.date < end,row.raw.isFinite,row.value.isFinite,row.secondary?.isFinite != false else{return nil}
      return .init(id:row.id.uuidString.lowercased(),metric_id:key,original_metric_id:key == row.key ? nil : row.key,
        measured_at:row.date,value:row.raw,unit:row.unit,normalized_value:row.value,normalized_unit:row.base,
        secondary_value:row.secondary,secondary_normalized_value:row.secondary.map{$0 * (m.factors[row.unit] ?? 1)},
        condition:effectiveMealContext(for:row.key,explicit:row.mealContext).map {["meal_context":$0.rawValue]},source:["type":"local"],
        aggregation:"raw",note:rule.notes ? row.note:nil)
    }
  }
  @MainActor static func localMeasurementsAsync(metrics:[Metric],rows:[Reading],rule:ReportRule,start:Date?,end:Date) async throws -> [ReportMeasurement]{
    guard rule.includeLocal else{return []}
    var result:[ReportMeasurement]=[]
    // SwiftData model reads remain actor-confined. Chunk work so Cancel and
    // progress can be handled on a large local store.
    for i in stride(from:0,to:rows.count,by:1024){
      try Task.checkCancellation();await Task.yield()
      result += localMeasurements(metrics:metrics,rows:Array(rows[i..<min(i+1024,rows.count)]),rule:rule,start:start,end:end)
    }
    return result
  }
  static func assemble(definitions:ReportDefinitions,local:[ReportMeasurement],health:[HealthDatum],rule:ReportRule,start:Date?,end:Date,unavailable:Int,timezone:String)->Self {
    let catalog=Dictionary(uniqueKeysWithValues:definitions.models.map{($0.id,$0)})
    let remote: [ReportMeasurement] = rule.includeSystem ? health.compactMap { row in
      guard let m=catalog[row.key],row.date >= (start ?? .distantPast),row.date < end,row.value.isFinite,row.secondary?.isFinite != false else{return nil}
      return .init(id:row.id,metric_id:row.key,original_metric_id:nil,measured_at:row.date,value:row.value,unit:row.unit,normalized_value:row.value,normalized_unit:m.canonical_unit,
        secondary_value:row.secondary,secondary_normalized_value:row.secondary,condition:row.mealContext.map {["meal_context":$0.rawValue]},source:["type":"apple_health"],
        aggregation:row.daily ? "daily_total":"raw",note:nil)
    } : []
    let records=(local+remote).sorted {$0.measured_at == $1.measured_at ? $0.id < $1.id : $0.measured_at < $1.measured_at}
    let used=Set(records.map(\.metric_id))
    return .init(exported_at:Date(),locale:definitions.locale,timezone:timezone,metrics:definitions.models.filter{used.contains($0.id)},measurements:records,range_start:start,range_end:end,unavailable_system_metrics:unavailable,system_data_included:rule.includeSystem,notes_included:rule.notes)
  }
  @MainActor static func capture(metrics:[Metric],rows:[Reading],health:[HealthDatum],rule:ReportRule,start:Date?,end:Date,unavailable:Int=0)->Self {
    assemble(definitions:definitions(metrics:metrics,rule:rule),local:localMeasurements(metrics:metrics,rows:rows,rule:rule,start:start,end:end),health:health,rule:rule,start:start,end:end,unavailable:unavailable,timezone:TimeZone.current.identifier)
  }
}
enum ReportExportError: Error,Equatable {
  case empty
  case healthReadFailed
  case workbookRows(actual:Int,limit:Int)
  case workbookColumns(actual:Int,limit:Int)
  case workbookCell(actual:Int,limit:Int)
  case workbookZipLimit
  case storageFull
  case storageWrite
  case failed
  static let excelRows=1_048_576,excelColumns=16_384,excelCell=32_767
  static func diskError(_ error:Error)->Self {
    let ns=error as NSError
    if ns.domain==NSCocoaErrorDomain && ns.code==NSFileWriteOutOfSpaceError || ns.domain==NSPOSIXErrorDomain && ns.code==28 {return .storageFull}
    return .storageWrite
  }
}
struct ReportRenderer {
  let snapshot: ReportSnapshot
  let rule: ReportRule
  let preferred: [String:String]
  let factors: [String:[String:Double]]
  let iso:ISO8601DateFormatter = {let f=ISO8601DateFormatter();f.formatOptions=[.withInternetDateTime,.withFractionalSeconds];return f}()
  private let dateFormatter:DateFormatter
  private let numberFormatter:NumberFormatter
  let definitions:[String:ReportDefinition]
  let grouped:[String:[ReportMeasurement]]
  init(snapshot:ReportSnapshot,rule:ReportRule,preferred:[String:String],factors:[String:[String:Double]]) {
    self.snapshot=snapshot;self.rule=rule;self.preferred=preferred;self.factors=factors
    self.definitions=Dictionary(uniqueKeysWithValues:snapshot.metrics.map{($0.id,$0)})
    self.grouped=Dictionary(grouping:snapshot.measurements,by:{$0.metric_id})
    let date=DateFormatter();date.locale=Locale(identifier:snapshot.locale);date.dateStyle = .medium;date.timeStyle = .short;date.timeZone=TimeZone(identifier:snapshot.timezone);dateFormatter=date
    let number=NumberFormatter();number.locale=Locale(identifier:snapshot.locale);number.numberStyle = .decimal;number.maximumFractionDigits=3;number.minimumFractionDigits=0;number.usesGroupingSeparator=false;numberFormatter=number
  }
  func label(_ zh:String,_ tw:String,_ en:String,_ ja:String,_ ko:String,_ de:String)->String {
    switch snapshot.locale {case "zh-Hans":zh;case "zh-Hant":tw;case "ja":ja;case "ko":ko;case "de":de;default:localizedEnglish(en,locale:snapshot.locale)}
  }
  var title:String {
    switch rule.template {
    case "yearly": label("年度健康报告","年度健康報告","Annual health report","年間健康レポート","연간 건강 보고서","Jahresgesundheitsbericht")
    case "comparison": label("指标对比","指標比較","Metric comparison","指標比較","지표 비교","Messwertvergleich")
    default: label("健康记录报告","健康記錄報告","Health records report","健康記録レポート","건강 기록 보고서","Gesundheitsbericht")
    }
  }
  var disclaimer:String { label("仅供参考，不构成医疗建议。","僅供參考，不構成醫療建議。","For reference only, not medical advice.","参考情報であり、医学的助言ではありません。","참고용이며 의료 조언이 아닙니다.","Nur zur Information, keine medizinische Beratung.") }
  func humanDate(_ date:Date)->String {
    dateFormatter.string(from:date)
  }
  func number(_ n:Double)->String {
    numberFormatter.string(from:NSNumber(value:n)) ?? String(n)
  }
  var countLabel:String {label("记录数","記錄數","Records","記録数","기록 수","Messwerte")}
  var latestLabel:String {label("最新","最新","Latest","最新","최근","Zuletzt")}
  var rangeText:String {
    let f=DateFormatter();f.locale=Locale(identifier:snapshot.locale);f.dateStyle = .medium;f.timeStyle = .none;f.timeZone=TimeZone(identifier:snapshot.timezone)
    return (snapshot.range_start.map(f.string(from:)) ?? label("全部时间","全部時間","All time","全期間","전체 기간","Gesamter Zeitraum"))+" — "+f.string(from:snapshot.range_end.addingTimeInterval(-1))
  }
  func sourceLabel(_ r:ReportMeasurement)->String {
    r.source["type"]=="apple_health"
      ? label("Apple 健康","Apple 健康","Apple Health","Appleヘルスケア","Apple 건강","Apple Health") + (r.aggregation=="daily_total" ? " · "+label("日总量","日總量","Daily total","日別合計","일별 합계","Tagessumme"):"")
      : label("本地记录","本機記錄","Local records","ローカル記録","로컬 기록","Lokale Datensätze")
  }
  func conditionLabel(_ r:ReportMeasurement)->String {
    switch r.condition?["meal_context"] {
    case "fasting":label("空腹","空腹","Fasting","空腹時","공복","Nüchtern")
    case "before_meal":label("餐前","餐前","Before meal","食前","식전","Vor dem Essen")
    case "after_meal":label("餐后","餐後","After meal","食後","식후","Nach dem Essen")
    default:""
    }
  }
  var overviewOnlyLabel:String {
    label("仅总览和趋势","僅總覽與趨勢","Overview & trends only","概要と推移のみ","개요 및 추세만","Nur Übersicht & Verlauf")
  }
  func workbookTitle(_ key:String)->String {
    switch key {
    case "Overview":label("总览","總覽","Overview","概要","개요","Übersicht")
    case "Measurements":label("测量记录","測量記錄","Measurements","測定記録","측정 기록","Messwerte")
    case "Metrics":label("指标","指標","Metrics","指標","지표","Messgrößen")
    case "Metadata":label("报告信息","報告資訊","Metadata","レポート情報","보고서 정보","Berichtsdaten")
    default:label("对比","比較","Comparison","比較","비교","Vergleich")
    }
  }
  func sheetLabel(_ key:String)->String {
    guard snapshot.locale != "en" else{return key} // existing stable English worksheet columns
    let table:[String:[String]]=[
      "record_id":["记录编号","記錄編號","記録ID","기록 ID","Datensatz-ID"],
      "metric_id":["指标编号","指標編號","指標ID","지표 ID","Messwert-ID"],
      "metric_name":["指标名称","指標名稱","指標名","지표 이름","Messwertname"],
      "name":["名称","名稱","名前","이름","Name"],"category":["分类","分類","分類","분류","Kategorie"],
      "measured_at":["测量时间","測量時間","測定時刻","측정 시간","Messzeit"],"timezone":["时区","時區","タイムゾーン","시간대","Zeitzone"],
      "value_type":["数值类型","數值類型","値の種類","값 유형","Werttyp"],"value":["原始数值","原始數值","元の値","원래 값","Originalwert"],"unit":["单位","單位","単位","단위","Einheit"],
      "normalized_value":["标准数值","標準數值","標準値","표준 값","Standardwert"],"normalized_unit":["标准单位","標準單位","標準単位","표준 단위","Standardeinheit"],
      "secondary_value":["第二数值","第二數值","第2の値","두 번째 값","Zweiter Wert"],"secondary_normalized_value":["第二标准数值","第二標準數值","第2の標準値","두 번째 표준 값","Zweiter Standardwert"],
      "condition":["情境","情境","条件","조건","Kontext"],"source":["来源","來源","出典","출처","Quelle"],"aggregation":["汇总方式","彙總方式","集計方法","집계 방식","Aggregation"],
      "note":["备注","備註","メモ","메모","Notiz"],"notes":["备注","備註","メモ","메모","Notizen"],
      "canonical_unit":["标准单位","標準單位","標準単位","표준 단위","Standardeinheit"],"components":["组成指标","組成指標","構成指標","구성 지표","Komponenten"],
      "count":["记录数","記錄數","記録数","기록 수","Anzahl"],"latest_date":["最新日期","最新日期","最新日付","최근 날짜","Letztes Datum"],
      "latest_value":["最新值","最新值","最新値","최근 값","Letzter Wert"],"latest_secondary":["最新第二值","最新第二值","最新第2値","최근 두 번째 값","Letzter zweiter Wert"],
      "min":["最小值","最小值","最小値","최솟값","Minimum"],"max":["最大值","最大值","最大値","최댓값","Maximum"],"mean":["平均值","平均值","平均値","평균값","Mittelwert"],
      "format":["格式","格式","形式","형식","Format"],"schema_version":["格式版本","格式版本","形式バージョン","형식 버전","Schemaversion"],
      "locale":["语言","語言","言語","언어","Sprache"],"exported_at":["导出时间","匯出時間","書き出し時刻","내보낸 시간","Exportzeit"],"range_start":["起始日期","起始日期","開始日","시작일","Startdatum"],"range_end_exclusive":["结束日期（不含）","結束日期（不含）","終了日（含まない）","종료일(미포함)","Enddatum (exklusiv)"],
      "unavailable_system_metrics":["未完成系统查询","未完成系統查詢","未完了のシステム照会","미완료 시스템 조회","Unvollständige Systemabfragen"],"notes_included":["包含备注","包含備註","メモを含む","메모 포함","Notizen enthalten"],"system_data_included":["包含系统数据","包含系統資料","システムデータを含む","시스템 데이터 포함","Systemdaten enthalten"],"wide_interval":["时间对齐","時間對齊","時間の整列","시간 정렬","Zeitausrichtung"],"period_start":["期间开始","期間開始","期間開始","기간 시작","Periodenbeginn"],"interval":["期间","期間","期間","기간","Zeitraum"]
    ]
    if ["fr","es","it"].contains(snapshot.locale) {
      let labels:[String:String]=["record_id":"Record ID","metric_id":"Metric ID","metric_name":"Metric name","name":"Name","category":"Category","measured_at":"Measured at (UTC)","timezone":"Time zone","value_type":"Value type","value":"Value","unit":"Unit","normalized_value":"Normalized value","normalized_unit":"Normalized unit","secondary_value":"Secondary value","secondary_normalized_value":"Normalized secondary value","condition":"Condition","source":"Source","aggregation":"Aggregation","note":"Note","notes":"Notes","canonical_unit":"Normalized unit","components":"Components","count":"Records","latest_date":"Latest date","latest_value":"Latest value","latest_secondary":"Latest secondary value","min":"Minimum","max":"Maximum","mean":"Average","format":"Format","schema_version":"Schema version","locale":"Language","exported_at":"Exported at","range_start":"Start date","range_end_exclusive":"End date (exclusive)","unavailable_system_metrics":"Unavailable system metrics","notes_included":"Notes included","system_data_included":"System data included","wide_interval":"Time alignment","period_start":"Period start","interval":"Period"]
      if let name=labels[key] { return localizedEnglish(name,locale:snapshot.locale) }
    }
    guard let i=["zh-Hans","zh-Hant","ja","ko","de"].firstIndex(of:snapshot.locale) else{return key}
    if let text=table[key]?[i]{return text}
    if key.hasSuffix("_secondary"){return String(key.dropLast("_secondary".count))+" · "+sheetLabel("secondary_value")}
    if key.hasSuffix("_count"){return String(key.dropLast("_count".count))+" · "+sheetLabel("count")}
    if key.hasSuffix("_method"){return String(key.dropLast("_method".count))+" · "+sheetLabel("aggregation")}
    return key
  }
  func aggregationLabel(_ token:String)->String{
    switch token {
    case "sum":label("合计","合計","Sum","合計","합계","Summe")
    case "mean":label("平均","平均","Mean","平均","평균","Mittelwert")
    case "latest":label("最后一次","最後一次","Latest","最新","최근","Zuletzt")
    case "daily_total":label("日总量","日總量","Daily total","日別合計","일별 합계","Tagessumme")
    default:label("原始记录","原始記錄","Raw records","元の記録","원본 기록","Originalmesswerte")
    }
  }
  func workbookRow(_ r:ReportMeasurement)->[Cell] {
    guard snapshot.locale != "en" else{return cells(r)}
    let d=definitions[r.metric_id]
    return [.text(r.id),.text(r.metric_id),.text(d?.name ?? r.metric_id),.text(d?.category_name ?? ""),.text(humanDate(r.measured_at)),.text(""),.text(label("数值","數值","Decimal","数値","숫자","Dezimalzahl")),.numeric(r.value),.text(unitLabel(r.unit,metricID:r.metric_id)),.numeric(r.normalized_value),.text(unitLabel(r.normalized_unit,metricID:r.metric_id)),r.secondary_value.map(Cell.numeric) ?? .text(""),r.secondary_normalized_value.map(Cell.numeric) ?? .text(""),.text(conditionLabel(r)),.text(sourceLabel(r)),.text(aggregationLabel(r.aggregation))]+(snapshot.notes_included ? [.text(r.note ?? "")]:[])
  }
  var metricSheet:[[Cell]] {
    [["metric_id","name","category","canonical_unit","value_type","components"].map{.text(sheetLabel($0))}] + snapshot.metrics.map { [.text($0.id),.text($0.name),.text(snapshot.locale=="en" ? $0.category:$0.category_name),.text(unitLabel($0.canonical_unit,metricID:$0.id)),.text(snapshot.locale=="en" ? $0.value_type:label("数值","數值","Decimal","数値","숫자","Dezimalzahl")),.text($0.fields?.joined(separator:",") ?? "")] }
  }
  var summarySheet:[[Cell]] {
    var output:[[Cell]] = [["metric_id","metric_name","source","aggregation","condition","unit","count","latest_date","latest_value","min","max","mean","latest_secondary"].map{.text(sheetLabel($0))}]
    for metric in snapshot.metrics {
      let records=analyticalRows(grouped[metric.id] ?? [])
      let groups=Dictionary(grouping:records){($0.source["type"] ?? "")+"|"+$0.aggregation+"|"+($0.condition?["meal_context"] ?? "")}
      for key in groups.keys.sorted(){
        guard let group=groups[key],let latest=group.last else{continue}
        let values=group.map(\.normalized_value)
        let low=values.min()!,high=values.max()!
        output.append([.text(metric.id),.text(metric.name), .text(snapshot.locale=="en" ? (latest.source["type"] ?? ""):sourceLabel(latest)),.text(snapshot.locale=="en" ? latest.aggregation:aggregationLabel(latest.aggregation)),.text(snapshot.locale=="en" ? latest.condition?["meal_context"] ?? "":conditionLabel(latest)),.text(unitLabel(metric.canonical_unit,metricID:metric.id)),.numeric(Double(group.count)),.text(snapshot.locale=="en" ? iso.string(from:latest.measured_at):humanDate(latest.measured_at)),.numeric(latest.normalized_value),.numeric(low),.numeric(high),.numeric(values.reduce(0,+)/Double(values.count)),latest.secondary_normalized_value.map(Cell.numeric) ?? .text("")])
      }
    }
    return output
  }
  func shown(_ r:ReportMeasurement)->(Double,String,Double?) {
    if rule.units == "canonical" {return(r.normalized_value,r.normalized_unit,r.secondary_normalized_value)}
    if rule.units == "display",let u=preferred[r.metric_id], let f=factors[r.metric_id]?[u],f>0 {
      return(r.normalized_value/f,u,r.secondary_normalized_value.map{$0/f})
    }
    return(r.value,r.unit,r.secondary_value)
  }
  func unitLabel(_ unit:String,metricID:String)->String {
    // Never translate custom unit text. Standard lab/HealthKit units use the selected report locale.
    definitions[metricID]?.category=="Custom" ? unit : metricDisplayUnit(unit,localeTag:snapshot.locale)
  }
  func valueText(_ r:ReportMeasurement)->String {let (v,u,s)=shown(r);return ([number(v)]+(s.map{[number($0)]} ?? [])).joined(separator:" / ")+" "+unitLabel(u,metricID:r.metric_id)}
  var header:[String] {["record_id","metric_id","metric_name","category","measured_at","timezone","value_type","value","unit","normalized_value","normalized_unit","secondary_value","secondary_normalized_value","condition","source","aggregation"]+(snapshot.notes_included ? ["note"]:[])}
  enum Cell {case text(String), numeric(Double)}
  func cells(_ r:ReportMeasurement)->[Cell] {
    let d=definitions[r.metric_id]
    return [.text(r.id),.text(r.metric_id),.text(d?.name ?? r.metric_id),.text(d?.category ?? ""),.text(iso.string(from:r.measured_at)),.text(""),.text("decimal"),.numeric(r.value),.text(r.unit),.numeric(r.normalized_value),.text(r.normalized_unit),r.secondary_value.map(Cell.numeric) ?? .text(""),r.secondary_normalized_value.map(Cell.numeric) ?? .text(""),.text(r.condition?["meal_context"] ?? ""),.text(r.source["type"] ?? ""),.text(r.aggregation)] + (snapshot.notes_included ? [.text(r.note ?? "")]:[])
  }
  static func csvField(_ cell:Cell)->String {
    switch cell {
    case .numeric(let n): return String(n)
    case .text(let raw):
      let trimmed=raw.drop(while:{$0.isWhitespace})
      let unsafe=trimmed.first.map{"=+-@".contains($0)} == true || raw.first == "\t" || raw.first == "\r"
      let s=(unsafe ? "'":"")+raw
      return "\""+s.replacingOccurrences(of:"\"",with:"\"\"")+"\""
    }
  }
  func exactWideHeader(localized:Bool=false)->[Cell] {
    let titles=["record_id","measured_at","source","aggregation","condition"].map{localized ? sheetLabel($0):$0}
    let metricCols=snapshot.metrics.flatMap{d -> [Cell] in
      let unit=localized ? unitLabel(d.canonical_unit,metricID:d.id):d.canonical_unit
      return [.text((localized ? d.name:d.id)+" ("+unit+")"),.text((localized ? d.name+" · "+sheetLabel("secondary_value"):d.id+"_secondary"))]
    }
    return titles.map(Cell.text)+metricCols+(snapshot.notes_included ? [.text(localized ? sheetLabel("note"):"note")]:[])
  }
  func exactWideRow(_ r:ReportMeasurement,localized:Bool=false)->[Cell] {
    let metadata:[Cell]=[.text(r.id),.text(localized ? humanDate(r.measured_at):iso.string(from:r.measured_at)),.text(localized ? sourceLabel(r):(r.source["type"] ?? "")),.text(localized ? aggregationLabel(r.aggregation):r.aggregation),.text(localized ? conditionLabel(r):(r.condition?["meal_context"] ?? ""))]
    let values=snapshot.metrics.flatMap{d -> [Cell] in
      guard d.id==r.metric_id else{return [.text(""),.text("")]}
      return [.numeric(r.normalized_value),r.secondary_normalized_value.map(Cell.numeric) ?? .text("")]
    }
    return metadata+values+(snapshot.notes_included ? [.text(r.note ?? "")]:[])
  }
  func table()->[[Cell]] {
    guard rule.wide else{return [header.map(Cell.text)]+snapshot.measurements.map(cells)}
    if rule.wideInterval != "exact"{return aggregatedTable(snapshot.metrics)}
    return [exactWideHeader()]+snapshot.measurements.map{exactWideRow($0)}
  }
  func aggregatedTable(_ columns:[ReportDefinition])->[[Cell]] {
    var cal=Calendar(identifier:.gregorian);cal.timeZone=TimeZone(identifier:snapshot.timezone) ?? .current
    let period:Calendar.Component = rule.wideInterval=="month" ? .month : rule.wideInterval=="week" ? .weekOfYear : .day
    struct Key:Hashable {
      let day:Date
      let source,aggregation,condition:String
    }
    let eligible=Dictionary(grouping:snapshot.measurements,by: { $0.metric_id }).values.flatMap { analyticalRows($0) }
    let groups=Dictionary(grouping:eligible) {r in
      Key(day:cal.dateInterval(of:period,for:r.measured_at)?.start ?? cal.startOfDay(for:r.measured_at),
          source:r.source["type"] ?? "",aggregation:r.aggregation,condition:r.condition?["meal_context"] ?? "")
    }
    var headings:[Cell] = ["period_start","interval","source","aggregation","condition"].map(Cell.text)
    for column in columns {
      let id=column.id
      headings += [Cell.text(id+" ("+column.canonical_unit+")"),Cell.text(id+"_secondary"),Cell.text(id+"_count"),Cell.text(id+"_method")]
    }
    if snapshot.notes_included {headings.append(.text("notes"))}
    var result:[[Cell]]=[headings]
    // For local labs and paired measurements preserve the most recent complete
    // observation; Apple daily totals are sums, discrete system measurements mean.
    for key in groups.keys.sorted(by:{($0.day,$0.source,$0.aggregation,$0.condition)<($1.day,$1.source,$1.aggregation,$1.condition)}) {
      let group=groups[key] ?? []
      let prefix:[Cell]=[.text(iso.string(from:key.day)),.text(rule.wideInterval),.text(key.source),.text(key.aggregation),.text(key.condition)]
      let data=columns.flatMap{d -> [Cell] in
        let rows=group.filter{$0.metric_id==d.id}.sorted{$0.measured_at == $1.measured_at ? $0.id<$1.id : $0.measured_at<$1.measured_at}
        guard let last=rows.last else{return [.text(""),.text(""),.text(""),.text("")]}
        let method=["sum","mean","latest"].contains(d.policy) ? d.policy:"latest"
        let vals=rows.map(\.normalized_value)
        let second=rows.compactMap(\.secondary_normalized_value)
        let first=method=="latest" ? last.normalized_value : vals.reduce(0,+)/(method=="mean" ? Double(vals.count):1)
        let secondary:Double?=method=="latest" ? last.secondary_normalized_value : second.isEmpty ? nil : second.reduce(0,+)/(method=="mean" ? Double(second.count):1)
        return [.numeric(first),secondary.map(Cell.numeric) ?? .text(""),.numeric(Double(rows.count)),.text(method)]
      }
      var line=prefix+data
      if snapshot.notes_included {line.append(.text(group.compactMap{r in r.note.map{r.id+": "+$0}}.joined(separator:"\n")))}
      result.append(line)
    }
    return result
  }
  var metadata:[[Cell]] {
    [["format","healthmore.export"],["schema_version","1"],["locale",snapshot.locale],["timezone",snapshot.timezone],["exported_at",iso.string(from:snapshot.exported_at)],["range_start",snapshot.range_start.map(iso.string(from:)) ?? "all"],["range_end_exclusive",iso.string(from:snapshot.range_end)],["unavailable_system_metrics",String(snapshot.unavailable_system_metrics)],["notes_included",String(snapshot.notes_included)],["system_data_included",String(snapshot.system_data_included)],["wide_interval",rule.wideInterval]].map{$0.map(Cell.text)}
  }
  private func writeMarkdown(_ emit:(String)throws->Void)throws {
    func lines(_ items:[String])throws{for item in items{try emit(item)}}
    func safe(_ s:String)->String {s.replacingOccurrences(of:"|",with:"\\|").replacingOccurrences(of:"\n",with:"<br>")}
    try lines(["# "+title,"",reportAppName(locale:snapshot.locale)+" · "+humanDate(snapshot.exported_at),"","- "+label("时区","時區","Timezone","タイムゾーン","시간대","Zeitzone")+": "+snapshot.timezone,"- "+label("范围","範圍","Date range","期間","기간","Zeitraum")+": "+rangeText,"- "+countLabel+": "+String(snapshot.measurements.count),"- "+label("来源","來源","Sources","データソース","출처","Quellen")+": "+Set(snapshot.measurements.map(sourceLabel)).sorted().joined(separator:", "),"",disclaimer,""])
    if snapshot.system_data_included {try lines(["- "+label("系统健康数据仅限可读取记录，无法判断未授权与无数据。","系統健康資料僅限可讀取記錄，無法判斷未授權與無資料。","System data is limited to readable records; absent data may reflect permissions.","システムデータは読み取り可能な記録のみです。","시스템 데이터는 읽을 수 있는 기록만 포함합니다.","Systemdaten enthalten nur lesbare Datensätze."),""])}
    if rule.aiPrompt {try lines(["## "+label("分析提示","分析提示","Analysis prompt","分析プロンプト","분석 프롬프트","Analysehinweis"),"",label("请依据以下数据描述趋势与缺失信息，不要诊断或虚构参考范围。","請依據以下資料描述趨勢與缺失資訊，不要診斷或虛構參考範圍。","Describe trends and missing information only from these records. Do not diagnose or invent reference ranges.","記録の傾向と欠落情報のみを説明し、診断や基準値の捏造はしないでください。","기록의 추세와 누락 정보만 설명하고 진단이나 기준 범위를 만들지 마세요.","Beschreibe nur Trends und fehlende Informationen, keine Diagnosen oder erfundenen Referenzbereiche."),""])}
    if rule.aiPrompt && !rule.prompt.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {try lines([safe(rule.prompt),""])}
    for d in snapshot.metrics {
      try lines(["## "+safe(d.name),"","| "+label("日期","日期","Date","日付","날짜","Datum")+" | "+label("数值","數值","Value","値","값","Wert")+" | "+label("来源","來源","Source","出典","출처","Quelle")+" | "+label("情境","情境","Context","条件","조건","Kontext")+" |"+(snapshot.notes_included ? " "+label("备注","備註","Note","メモ","메모","Notiz")+" |":""),"|---|---|---|---|"+(snapshot.notes_included ? "---|":"")])
      let rows=grouped[d.id] ?? []
      for r in rows {
        try Task.checkCancellation()
        try lines(["| "+safe(humanDate(r.measured_at))+" | "+safe(valueText(r))+" | "+safe(sourceLabel(r))+" | "+safe(conditionLabel(r))+" |"+(snapshot.notes_included ? " "+safe(r.note ?? "")+" |":"")])
      }
      try lines([""])
    }

  }
  func markdown()throws->String {
    var output:[String]=[]
    try writeMarkdown{output.append($0)}
    return output.joined(separator:"\n")
  }
  var workbookMetadata:[[Cell]] {
    let name=[Cell.text(label("应用","應用程式","App","アプリ","앱","App")),Cell.text(reportAppName(locale:snapshot.locale))]
    let rows=metadata.map{row -> [Cell] in
      guard row.count==2,case .text(let key)=row[0],case .text(let value)=row[1] else{return row}
      let human:String
      if value=="true"{human=label("是","是","Yes","はい","예","Ja")}
      else if value=="false"{human=label("否","否","No","いいえ","아니요","Nein")}
      else if key=="range_start" && value=="all"{human=label("全部时间","全部時間","All time","全期間","전체 기간","Gesamter Zeitraum")}
      else{human=value}
      return [.text(sheetLabel(key)),.text(human)]
    }
    return [name]+rows
  }
  func jsonEncoder()->JSONEncoder {
    let e=JSONEncoder()
    e.dateEncodingStrategy = .custom {date,encoder in
      var c=encoder.singleValueContainer()
      try c.encode(date.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds:true)))
    }
    e.outputFormatting=[.sortedKeys,.withoutEscapingSlashes]
    return e
  }
  /// Write to the final private destination. Large raw formats stream rows rather
  /// than materializing millions of cells, multiple full XML buffers or huge
  /// JSON strings. Nothing is published until the atomic move succeeds.
  @discardableResult func write(to url:URL) throws -> [URL] {
    try Task.checkCancellation()
    guard !snapshot.measurements.isEmpty else{throw snapshot.system_data_included && snapshot.unavailable_system_metrics>0 ? ReportExportError.healthReadFailed : ReportExportError.empty}
    if rule.format == .png {return try writePNGSet(to:url)}
    let part=url.deletingLastPathComponent().appending(path:"."+UUID().uuidString+".part")
    defer{try? FileManager.default.removeItem(at:part)}
    guard FileManager.default.createFile(atPath:part.path,contents:nil,attributes:[.protectionKey:FileProtectionType.complete]) else{throw ReportExportError.storageWrite}
    do{
      switch rule.format{
      case .pdf:
        try UIGraphicsPDFRenderer(bounds:pdfBounds).writePDF(to:part,withActions:drawPDF)
        try FileManager.default.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:part.path)
      case .md:
        let out=try BufferedReportFile(part);defer{try? out.close()}
        var first=true
        try writeMarkdown {line in
          if !first {try out.append(Data([10]))};first=false
          try out.append(Data(line.utf8))
        }
        try out.close()
      case .json:
        let out=try BufferedReportFile(part);defer{try? out.close()}
        let encoder=jsonEncoder()
        // Encode small metadata with the exact existing machine schema.
        let metadataOnly=ReportSnapshot(exported_at:snapshot.exported_at,locale:snapshot.locale,timezone:snapshot.timezone,metrics:snapshot.metrics,measurements:[],range_start:snapshot.range_start,range_end:snapshot.range_end,unavailable_system_metrics:snapshot.unavailable_system_metrics,system_data_included:snapshot.system_data_included,notes_included:snapshot.notes_included)
        guard var object=try JSONSerialization.jsonObject(with:encoder.encode(metadataOnly)) as? [String:Any] else{throw ReportExportError.failed}
        object.removeValue(forKey:"measurements")
        let prefix=try JSONSerialization.data(withJSONObject:object,options:[.sortedKeys,.withoutEscapingSlashes])
        try out.append(Data(prefix.dropLast()))
        try out.append(Data(",\"measurements\":[".utf8))
        for (i,r) in snapshot.measurements.enumerated(){
          if i%512==0{try Task.checkCancellation()}
          if i>0{try out.append(Data(",".utf8))}
          try out.append(encoder.encode(r))
        }
        try out.append(Data("]}\n".utf8));try out.close()
      case .csv:
        let out=try BufferedReportFile(part);defer{try? out.close()}
        try out.append(Data([0xef,0xbb,0xbf]))
        func line(_ cells:[Cell])throws{
          try out.append(Data((cells.map(Self.csvField).joined(separator:",")+"\r\n").utf8))
        }
        if rule.wide && rule.wideInterval != "exact" {
          for (i,row) in aggregatedTable(snapshot.metrics).enumerated(){if i%512==0{try Task.checkCancellation()};try line(row)}
        }else{
          try line(rule.wide ? exactWideHeader():header.map(Cell.text))
          for (i,r) in snapshot.measurements.enumerated(){
            if i%512==0{try Task.checkCancellation()}
            try line(rule.wide ? exactWideRow(r):cells(r))
          }
        }
        try out.close()
      case .xlsx:
        try ReportWorkbook.write(workbookSheets(),to:part)
      case .png: throw ReportExportError.failed // handled by writePNGSet above
      }
      try Task.checkCancellation()
      try FileManager.default.moveItem(at:part,to:url)
      return [url]
    }catch is CancellationError{throw CancellationError()}
    catch let error as ReportExportError{throw error}
    catch{
      let ns=error as NSError
      if ns.domain==NSCocoaErrorDomain || ns.domain==NSPOSIXErrorDomain {throw ReportExportError.diskError(error)}
      throw ReportExportError.failed
    }
  }
  func workbookSheets()->[ReportWorkbook.Sheet] {
    let headings=header.map{Cell.text(sheetLabel($0))}
    var sheets=[ReportWorkbook.Sheet(name:workbookTitle("Overview"),rows:summarySheet),
      .init(name:workbookTitle("Measurements"),count:snapshot.measurements.count+1,at:{i in i==0 ? headings:workbookRow(snapshot.measurements[i-1])}),
      .init(name:workbookTitle("Metrics"),rows:metricSheet),.init(name:workbookTitle("Metadata"),rows:workbookMetadata)]
    if rule.wide || rule.template=="comparison"{
      let localized=snapshot.locale != "en"
      if rule.wideInterval=="exact"{
        sheets.append(.init(name:workbookTitle("Comparison"),count:snapshot.measurements.count+1,at:{i in i==0 ? exactWideHeader(localized:localized):exactWideRow(snapshot.measurements[i-1],localized:localized)}))
      } else {
        let table=aggregatedTable(snapshot.metrics)
        if localized {
          let localizedRows=table.enumerated().map{index,row in row.enumerated().map{col,cell -> Cell in
            guard case .text(let value)=cell else{return cell}
            if index==0{return .text(sheetLabel(value))}
            if col==2{return .text(value=="apple_health" ? label("Apple 健康","Apple 健康","Apple Health","ヘルスケア","Apple 건강","Apple Health"):label("本地","本機","Local","ローカル","로컬","Lokal"))}
            if col==3 || (col>=5 && (col-5)%4==3){return .text(value.isEmpty ? "":aggregationLabel(value))}
            return cell
          }}
          sheets.append(.init(name:workbookTitle("Comparison"),rows:localizedRows))
        }else{sheets.append(.init(name:workbookTitle("Comparison"),rows:table))}
      }
    }
    return sheets
  }
  func render() throws -> Data {
    try Task.checkCancellation()
    guard !snapshot.measurements.isEmpty else{throw snapshot.system_data_included && snapshot.unavailable_system_metrics>0 ? ReportExportError.healthReadFailed : ReportExportError.empty}
    switch rule.format {
    case .json:
      let e=JSONEncoder()
      e.dateEncodingStrategy = .custom {date,encoder in
        let f=ISO8601DateFormatter();f.formatOptions=[.withInternetDateTime,.withFractionalSeconds]
        var c=encoder.singleValueContainer();try c.encode(f.string(from:date))
      }
      e.outputFormatting=[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes];return try e.encode(snapshot)
    case .csv: return Data(("\u{FEFF}"+table().map{$0.map(Self.csvField).joined(separator:",")}.joined(separator:"\r\n")+"\r\n").utf8)
    case .md: return try Data(markdown().utf8)
    case .xlsx:
      return try ReportWorkbook.build(workbookSheets().map{s in (s.name,(0..<s.count).map(s.at))})
    case .pdf:return UIGraphicsPDFRenderer(bounds:pdfBounds).pdfData(actions:drawPDF)
    case .png: return try png()
    }
  }
  func drawText(_ string:String,x:CGFloat,y:CGFloat,width:CGFloat,font:UIFont,color:UIColor = .black)->CGFloat {
    let a:[NSAttributedString.Key:Any]=[.font:font,.foregroundColor:color]
    let size=(string as NSString).boundingRect(with:CGSize(width:width,height:100000),options:[.usesLineFragmentOrigin,.usesFontLeading],attributes:a,context:nil)
    (string as NSString).draw(with:CGRect(x:x,y:y,width:width,height:ceil(size.height)+2),options:[.usesLineFragmentOrigin,.usesFontLeading],attributes:a,context:nil)
    return ceil(size.height)+5
  }
  func analyticalRows(_ records:[ReportMeasurement])->[ReportMeasurement] {
    let days=Set(records.filter{$0.aggregation=="daily_total" && $0.source["type"]=="apple_health"}.map{Calendar.current.startOfDay(for:$0.measured_at)})
    return records.filter{!($0.source["type"]=="local" && days.contains(Calendar.current.startOfDay(for:$0.measured_at)))}
  }
  struct ChartPoint:Sendable {
    let date:Date
    var count:Int=0
    var sum:Double=0
    var low=Double.infinity
    var high = -Double.infinity
    var last:Double=0
    mutating func add(_ value:Double){
      guard value.isFinite else{return}
      count += 1;sum += value;low=min(low,value);high=max(high,value);last=value
    }
    func value(_ policy:String)->Double { policy=="sum" ? sum:policy=="latest" ? last:sum/Double(max(1,count)) }
  }
  struct ChartSeries:Sendable {
    let source,aggregation,condition,policy:String
    let component:Int
    let points:[ChartPoint]
  }
  struct ChartResult:Sendable {
    let series:[ChartSeries]
    let component:Calendar.Component
    let step:Int
    let calendar:Calendar
  }
  func chartData(_ input:[ReportMeasurement])->ChartResult {
    let records=analyticalRows(input)
    var cal=Calendar(identifier:.gregorian);cal.timeZone=TimeZone(identifier:snapshot.timezone) ?? .current
    let first=records.first?.measured_at ?? snapshot.exported_at
    let last=records.last?.measured_at ?? first
    let selectedStart=snapshot.range_start ?? first
    let selectedEnd=snapshot.range_start == nil ? last:snapshot.range_end
    let span=max(0,selectedEnd.timeIntervalSince(selectedStart)/86400)
    let component:Calendar.Component
    var step=1
    if span<=2{component = .hour}
    else if span<=60{component = .day}
    else if span<=190{component = .weekOfYear}
    else if span<=365.25*4.8{component = .month}
    else {
      component = .year
      step=max(1,Int(ceil(span/365.25/58.0)))
    }
    func bucket(_ date:Date)->Date{
      if component == .year && step>1{
        let year=cal.component(.year,from:date)
        return cal.date(from:DateComponents(year:((year-1)/step)*step+1,month:1,day:1)) ?? date
      }
      return cal.dateInterval(of:component,for:date)?.start ?? date
    }
    struct Key:Hashable {
      let source,aggregation,condition:String
      let component:Int
    }
    var groups:[Key:[Date:ChartPoint]]=[:]
    for (index,row) in records.enumerated(){
      if index%2048==0 && Task.isCancelled {break}
      let date=bucket(row.measured_at)
      let base=Key(source:row.source["type"] ?? "",aggregation:row.aggregation,condition:row.condition?["meal_context"] ?? "",component:0)
      groups[base,default:[:]][date,default:ChartPoint(date:date)].add(row.normalized_value)
      if let second=row.secondary_normalized_value {
        let key=Key(source:base.source,aggregation:base.aggregation,condition:base.condition,component:1)
        groups[key,default:[:]][date,default:ChartPoint(date:date)].add(second)
      }
    }
    let policy=records.first.flatMap{definitions[$0.metric_id]?.policy} ?? "latest"
    let keys=groups.keys.sorted{($0.source,$0.aggregation,$0.condition,$0.component)<($1.source,$1.aggregation,$1.condition,$1.component)}
    let result=keys.compactMap{key -> ChartSeries? in
      let points=(groups[key] ?? [:]).values.sorted{$0.date<$1.date}
      guard !points.isEmpty else{return nil}
      // Range bins are bounded by policy above; coalesce any rare calendar edge
      // excess without dropping measurements. Preserve latest, sum and min/max.
      var bounded=points
      if points.count>60{
        let stride=max(1,Int(ceil(Double(points.count)/60.0)))
        bounded=[]
        for i in Swift.stride(from:0,to:points.count,by:stride){
          let slice=points[i..<min(i+stride,points.count)]
          var b=ChartPoint(date:slice.first!.date)
          for p in slice{b.count += p.count;b.sum += p.sum;b.low=min(b.low,p.low);b.high=max(b.high,p.high);b.last=p.last}
          bounded.append(b)
        }
      }
      return .init(source:key.source,aggregation:key.aggregation,condition:key.condition,policy:policy,component:key.component,points:bounded)
    }
    return .init(series:result,component:component,step:step,calendar:cal)
  }
  func intervalLabel(_ component:Calendar.Component)->String {
    switch component{
    case .hour:label("每小时","每小時","Hourly","時間別","시간별","Stündlich")
    case .day:label("每日","每日","Daily","日別","일별","Täglich")
    case .weekOfYear:label("每周","每週","Weekly","週別","주별","Wöchentlich")
    case .month:label("每月","每月","Monthly","月別","월별","Monatlich")
    default:label("每年","每年","Yearly","年別","연별","Jährlich")
    }
  }
  func chart(_ input:[ReportMeasurement],in rect:CGRect, context:CGContext) {
    let data=chartData(input)
    guard let first=data.series.flatMap(\.points).map(\.date).min(),let last=data.series.flatMap(\.points).map(\.date).max() else{return}
    let values=data.series.flatMap{series in series.points.flatMap{p -> [Double] in series.policy=="sum" ? [p.value(series.policy)]:[p.value(series.policy),p.low,p.high]}}
    guard let low=values.min(),let high=values.max(),low.isFinite,high.isFinite else{return}
    let pad=max((high-low)*0.12,max(abs(low)*0.04,0.01))
    let minV=low-pad;let maxV=high+pad
    let f=DateFormatter();f.locale=Locale(identifier:snapshot.locale);f.timeZone=data.calendar.timeZone
    switch data.component{
    case .hour:f.setLocalizedDateFormatFromTemplate("Hm")
    case .month:f.setLocalizedDateFormatFromTemplate("yMMM")
    case .year:f.setLocalizedDateFormatFromTemplate("y")
    default:f.setLocalizedDateFormatFromTemplate("MMMd")
    }
    let large=rect.width>700
    let smallFont:UIFont = .systemFont(ofSize:large ? 14:10)
    let legendFont:UIFont = .systemFont(ofSize:large ? 13:9)
    let colorGray=rule.format == .png && rule.dark ? UIColor.lightGray:UIColor.darkGray
    let palette:[UIColor]=[
      UIColor(red:0.92,green:0.39,blue:0.10,alpha:1),UIColor(red:0.12,green:0.42,blue:0.84,alpha:1),
      UIColor(red:0.52,green:0.31,blue:0.77,alpha:1),UIColor(red:0.10,green:0.58,blue:0.59,alpha:1),
      UIColor(red:0.79,green:0.25,blue:0.38,alpha:1),UIColor(red:0.32,green:0.57,blue:0.24,alpha:1),
      UIColor(red:0.62,green:0.40,blue:0.16,alpha:1),UIColor(red:0.25,green:0.32,blue:0.69,alpha:1)]
    let cols=large ? 4:3
    let rowHeight:CGFloat=large ? 20:14
    let legendHeight=CGFloat((data.series.count+cols-1)/cols)*rowHeight
    let plot=rect.inset(by:UIEdgeInsets(top:legendHeight+16,left:large ? 88:57,bottom:smallFont.lineHeight+9,right:large ? 40:28))
    guard plot.height>15 else{return}
    let labelText=intervalLabel(data.component)+" · "+aggregationLabel(data.series.first?.policy ?? "latest")
    _=drawText(labelText,x:rect.minX,y:rect.minY-12,width:rect.width,font:legendFont,color:colorGray)
    for i in 0...2 {
      let value=minV+(maxV-minV)*Double(i)/2
      let py=plot.maxY-plot.height*CGFloat(i)/2
      context.setStrokeColor(UIColor(red:0.76,green:0.78,blue:0.81,alpha:1).cgColor);context.setLineWidth(0.6)
      context.move(to:CGPoint(x:plot.minX,y:py));context.addLine(to:CGPoint(x:plot.maxX,y:py));context.strokePath()
      _=drawText(number(value),x:rect.minX,y:py-8,width:plot.minX-rect.minX-3,font:smallFont,color:colorGray)
    }
    _=drawText(f.string(from:first),x:plot.minX,y:plot.maxY+4,width:110,font:smallFont,color:colorGray)
    if last != first {_=drawText(f.string(from:last),x:max(plot.minX,plot.maxX-78),y:plot.maxY+4,width:110,font:smallFont,color:colorGray)}
    let duration=last.timeIntervalSince(first)
    func x(_ date:Date)->CGFloat{duration<=0 ? plot.midX : plot.minX+plot.width*CGFloat(date.timeIntervalSince(first)/duration)}
    func y(_ value:Double)->CGFloat{plot.maxY-plot.height*CGFloat((value-minV)/(maxV-minV))}
    for (index,series) in data.series.enumerated() {
      let color=palette[index%palette.count]
      let source=series.source=="apple_health" ? label("Apple 健康","Apple 健康","Apple Health","ヘルスケア","Apple 건강","Apple Health"):label("本地","本機","Local","ローカル","로컬","Lokal")
      let condition=series.condition=="fasting" ? label("空腹","空腹","Fasting","空腹時","공복","Nüchtern"):series.condition=="before_meal" ? label("餐前","餐前","Before meal","食前","식전","Vor dem Essen"):series.condition=="after_meal" ? label("餐后","餐後","After meal","食後","식후","Nach dem Essen"):""
      let paired=input.first?.secondary_normalized_value != nil
      let suffix=paired ? (series.component==0 ? label("收缩压","收縮壓","Systolic","収縮期","수축기","Systolisch"):label("舒张压","舒張壓","Diastolic","拡張期","이완기","Diastolisch")):""
      let text=[source,condition,suffix].filter{!$0.isEmpty}.joined(separator:" · ")
      let colWidth=rect.width/CGFloat(cols)
      _=drawText(text,x:rect.minX+CGFloat(index%cols)*colWidth,y:rect.minY+CGFloat(index/cols)*rowHeight+1,width:colWidth-2,font:legendFont,color:color)
      if series.policy != "sum" {
        context.setStrokeColor(color.withAlphaComponent(0.28).cgColor);context.setLineWidth(large ? 2:1.2)
        for p in series.points where p.count>1 && p.high>p.low {
          context.move(to:CGPoint(x:x(p.date),y:y(p.low)));context.addLine(to:CGPoint(x:x(p.date),y:y(p.high)));context.strokePath()
        }
      }
      context.setStrokeColor(color.cgColor);context.setFillColor(color.cgColor);context.setLineWidth(large ? 2.4:1.6)
      var prior:ChartPoint?
      context.beginPath()
      for p in series.points {
        let point=CGPoint(x:x(p.date),y:y(p.value(series.policy)))
        // Missing intervals remain gaps, not invented zeroes or interpolated lines.
        if let prev=prior,data.calendar.date(byAdding:data.component,value:data.step,to:prev.date)==p.date {context.addLine(to:point)}
        else{context.move(to:point)}
        prior=p
      }
      context.strokePath()
      let radius:CGFloat=large ? 3.4:2.3
      for p in series.points {context.fillEllipse(in:CGRect(x:x(p.date)-radius,y:y(p.value(series.policy))-radius,width:radius*2,height:radius*2))}
    }
  }
  private var pdfBounds:CGRect{CGRect(x:0,y:0,width:rule.paper=="Letter" ? 612:595,height:rule.paper=="Letter" ? 792:842)}
  private func drawPDF(_ ctx:UIGraphicsPDFRendererContext) {
    let bounds=pdfBounds
    let bottom=bounds.height-52
    let orange=UIColor(red:0.83,green:0.32,blue:0.08,alpha:1)
    let gray=UIColor(red:0.30,green:0.32,blue:0.36,alpha:1)
      var y:CGFloat=38;var pageNo=0
      func page(){
        ctx.beginPage();pageNo += 1;y=38
        _=drawText(reportAppName(locale:snapshot.locale),x:38,y:y,width:400,font:.boldSystemFont(ofSize:13),color:orange)
        _=drawText(String(pageNo),x:530,y:y,width:28,font:.systemFont(ofSize:10),color:gray)
        y += 21
        y += drawText(title,x:38,y:y,width:519,font:.boldSystemFont(ofSize:23))
        y += drawText(rangeText,x:38,y:y,width:519,font:.systemFont(ofSize:12),color:gray)
        y += drawText(humanDate(snapshot.exported_at)+" · "+snapshot.timezone+" · "+countLabel+": "+String(snapshot.measurements.count),x:38,y:y,width:519,font:.systemFont(ofSize:10),color:gray)
        ctx.cgContext.setStrokeColor(UIColor(red:0.76,green:0.78,blue:0.81,alpha:1).cgColor);ctx.cgContext.move(to:CGPoint(x:38,y:y+4));ctx.cgContext.addLine(to:CGPoint(x:557,y:y+4));ctx.cgContext.strokePath();y += 16
        _=drawText(disclaimer,x:38,y:bounds.height-30,width:519,font:.systemFont(ofSize:9),color:gray)
      }
      func line(_ s:String,font:UIFont = .systemFont(ofSize:11),color:UIColor = .black){
        let estimate=(s as NSString).boundingRect(with:CGSize(width:519,height:100000),options:[.usesLineFragmentOrigin,.usesFontLeading],attributes:[.font:font],context:nil).height
        if y+estimate+12>bottom{page()}
        y += drawText(s,x:38,y:y,width:519,font:font,color:color)
      }
      page()
      if rule.compact {line(overviewOnlyLabel,color:gray)}
      line(label("指标总览","指標總覽","Overview","概要","개요","Übersicht"),font:.boldSystemFont(ofSize:17))
      for d in snapshot.metrics {
        guard !Task.isCancelled else{return}
        let rows=grouped[d.id] ?? []
        guard let last=analyticalRows(rows).last ?? rows.last else{continue}
        if y+46>bottom{page()}
        let bg=UIColor(red:0.97,green:0.97,blue:0.98,alpha:1)
        bg.setFill();UIBezierPath(roundedRect:CGRect(x:38,y:y,width:519,height:42),cornerRadius:7).fill()
        _=drawText(d.name,x:47,y:y+5,width:235,font:.boldSystemFont(ofSize:11))
        _=drawText(humanDate(last.measured_at)+" · "+sourceLabel(last),x:47,y:y+20,width:270,font:.systemFont(ofSize:9),color:gray)
        _=drawText(valueText(last),x:330,y:y+5,width:220,font:.boldSystemFont(ofSize:12),color:orange)
        _=drawText(countLabel+": "+String(rows.count),x:330,y:y+21,width:220,font:.systemFont(ofSize:9),color:gray)
        y += 48
      }
      if snapshot.system_data_included {line(label("系统数据仅限可读记录；日总量与同日的本地记录不重复统计。","系統資料僅限可讀記錄；日總量與同日的本機記錄不重複統計。","System data includes readable records only. Local records overlapping daily totals are excluded from statistics.","読み取り可能なシステム記録のみ。同日のローカル記録との重複集計はしません。","읽을 수 있는 시스템 기록만 포함하며 일별 합계와 같은 날짜의 로컬 기록은 중복 집계하지 않습니다.","Nur lesbare Systemdaten. Lokale Werte bei Tagessummen werden nicht doppelt gezählt."),color:gray)}
      if snapshot.unavailable_system_metrics>0{line(label("未完成的系统查询","未完成的系統查詢","Incomplete system queries","未完了のシステム照会","미완료 시스템 조회","Unvollständige Systemabfragen")+": "+String(snapshot.unavailable_system_metrics),color:gray)}
      y += 12
      for d in snapshot.metrics {
        guard !Task.isCancelled else{return}
        let rows=grouped[d.id] ?? []
        let analysis=analyticalRows(rows)
        let showChart=rule.trend && analysis.count>1 && analysis.first!.measured_at<analysis.last!.measured_at
        if y+(showChart ? 210:85)>bottom{page()}
        line(d.name+" · "+unitLabel(d.canonical_unit,metricID:d.id),font:.boldSystemFont(ofSize:16),color:orange)
        if showChart {chart(rows,in:CGRect(x:38,y:y+18,width:519,height:145),context:ctx.cgContext);y += 164}
        if rule.statistics { for key in Set(analysis.map{($0.source["type"] ?? "")+" / "+$0.aggregation+" / "+($0.condition?["meal_context"] ?? "")}).sorted() {
          let group=analysis.filter{($0.source["type"] ?? "")+" / "+$0.aggregation+" / "+($0.condition?["meal_context"] ?? "") == key}
          let vals=group.map(\.normalized_value)
          if let lo=vals.min(),let hi=vals.max(),let last=group.last {
            line(sourceLabel(last)+(conditionLabel(last).isEmpty ? "":" · "+conditionLabel(last))+" · "+countLabel+": "+String(vals.count)+" · "+latestLabel+": "+number(last.normalized_value)+" "+unitLabel(d.canonical_unit,metricID:d.id),color:gray)
            if vals.count>1 {
              let mean=vals.reduce(0,+)/Double(vals.count)
              line(label("最小","最小","Min","最小","최소","Min")+": "+number(lo)+" · "+label("最大","最大","Max","最大","최대","Max")+": "+number(hi)+" · "+label("平均","平均","Mean","平均","평균","Mittel")+": "+number(mean),color:gray)
            }
          }
        }
        }
        if !rule.compact {
          for r in rows {
          guard !Task.isCancelled else{return}
          autoreleasepool {
          line(humanDate(r.measured_at)+" · "+valueText(r)+" · "+sourceLabel(r)+(conditionLabel(r).isEmpty ? "":" · "+conditionLabel(r)))
          if let note=r.note,!note.isEmpty {for segment in note.split(separator:"\n",omittingEmptySubsequences:false) {for start in stride(from:0,to:segment.count,by:160){line(String(segment.dropFirst(start).prefix(160)),color:gray)}}}
          }
        }
        }
        y += 14
      }
  }
  // Keep the RGBA canvas below 32 MiB (including four-byte pixels), and
  // reject no metric-count purely because of length. Page height is derived
  // from actual localized text and whether each metric needs a chart.
  static let pngWidth:CGFloat=1080
  static let pngMaxPixels=7_500_000
  static let pngMaxHeight:CGFloat=CGFloat(pngMaxPixels)/pngWidth
  struct PNGCard {
    let definition:ReportDefinition
    let rows:[ReportMeasurement]
    let title:String,value:String,detail:String,unit:String
    let chart:Bool
    let titleHeight:CGFloat,valueHeight:CGFloat,detailHeight:CGFloat,unitHeight:CGFloat
    let compact:Bool
    var inset:CGFloat{compact ? 15:22}
    var gap:CGFloat{compact ? 5:9}
    var chartGap:CGFloat{compact ? 7:13}
    var plotGap:CGFloat{compact ? 13:20}
    var plotHeight:CGFloat{compact ? 130:155}
    var bottom:CGFloat{compact ? 15:28}
    var height:CGFloat{inset+titleHeight+gap+valueHeight+gap+detailHeight+(chart ? chartGap+unitHeight+plotGap+plotHeight:0)+bottom+15}
  }
  struct PNGPage {
    let cards:[PNGCard]
    let height:CGFloat
    var metricIDs:[String]{cards.map{$0.definition.id}}
  }
  func textHeight(_ value:String,width:CGFloat,font:UIFont)->CGFloat {
    let r=(value as NSString).boundingRect(with:CGSize(width:width,height:100000),options:[.usesLineFragmentOrigin,.usesFontLeading],attributes:[.font:font],context:nil)
    return ceil(r.height)+5
  }
  var pngHeaderHeight:CGFloat {
    30+textHeight(reportAppName(locale:snapshot.locale),width:760,font:.boldSystemFont(ofSize:24))+8+textHeight(title,width:990,font:.boldSystemFont(ofSize:39))+6+textHeight(overviewOnlyLabel,width:990,font:.systemFont(ofSize:20))+4+textHeight(rangeText,width:990,font:.systemFont(ofSize:22))+4+textHeight(countLabel+": "+String(snapshot.measurements.count)+" · "+snapshot.timezone,width:990,font:.systemFont(ofSize:20))+18
  }
  var pngFooterHeight:CGFloat {textHeight(disclaimer,width:990,font:.systemFont(ofSize:19))+28}
  var pngCardTitleFont:UIFont{.boldSystemFont(ofSize:rule.square ? 27:29)}
  var pngCardValueFont:UIFont{.boldSystemFont(ofSize:rule.square ? 38:43)}
  var pngCardDetailFont:UIFont{.systemFont(ofSize:rule.square ? 19:20)}
  func pngPages() throws -> [PNGPage] {
    let width=Self.pngWidth
    let maxH=rule.square ? width:floor(Self.pngMaxHeight)
    let overhead=pngHeaderHeight+pngFooterHeight
    let maxCard=maxH-overhead
    var pages:[PNGPage]=[],current:[PNGCard]=[];var used:CGFloat=0
    func flush(){guard !current.isEmpty else{return};pages.append(.init(cards:current,height:rule.square ? width:ceil(overhead+used)));current=[];used=0}
    for d in snapshot.metrics {
      try Task.checkCancellation()
      let records=grouped[d.id] ?? [];let analysis=analyticalRows(records)
      guard let last=analysis.last ?? records.last else{continue}
      let chart=rule.trend && analysis.count>1 && analysis.first!.measured_at<analysis.last!.measured_at
      let value=valueText(last),detail=humanDate(last.measured_at)+" · "+countLabel+": "+String(records.count)+" · "+sourceLabel(last),unit=unitLabel(d.canonical_unit,metricID:d.id)
      // Long user-defined labels wrap; page decisions use actual text extents.
      let title=d.name
      let card=PNGCard(definition:d,rows:records,title:title,value:value,detail:detail,unit:unit,chart:chart,
        titleHeight:textHeight(title,width:900,font:pngCardTitleFont),valueHeight:textHeight(value,width:900,font:pngCardValueFont),detailHeight:textHeight(detail,width:920,font:pngCardDetailFont),unitHeight:textHeight(unit,width:880,font:.systemFont(ofSize:14)),compact:rule.square)
      guard card.height<=maxCard else{throw ReportExportError.failed}
      if used+card.height>maxCard {flush()}
      current.append(card);used += card.height
    }
    flush()
    guard !pages.isEmpty else{throw ReportExportError.empty}
    return pages
  }
  func pngPageLabel(_ index:Int,total:Int)->String {
    ["fr","es","it"].contains(snapshot.locale) ? localizedEnglish(#"Image \(index) of \(total)"#,locale:snapshot.locale).replacingOccurrences(of:#"\(index)"#,with:String(index)).replacingOccurrences(of:#"\(total)"#,with:String(total)) : label("第 \(index) / \(total) 张","第 \(index) / \(total) 張","Image \(index) of \(total)","\(index) / \(total) 枚","\(index) / \(total)장","Bild \(index) von \(total)")
  }
  func png(_ page:PNGPage,index:Int,total:Int) throws -> Data {
    try Task.checkCancellation()
    let width=Self.pngWidth,size=CGSize(width:width,height:page.height)
    guard Int(size.width*size.height)<=Self.pngMaxPixels else{throw ReportExportError.failed}
    let format=UIGraphicsImageRendererFormat();format.scale=1;format.opaque=true;format.preferredRange = .standard
    let orange=rule.dark ? UIColor.systemOrange : UIColor(red:0.83,green:0.32,blue:0.08,alpha:1)
    let foreground=rule.dark ? UIColor.white : UIColor.black
    let gray=rule.dark ? UIColor.lightGray : UIColor.darkGray
    let data=UIGraphicsImageRenderer(size:size,format:format).pngData{ctx in
      (rule.dark ? UIColor(red:0.08,green:0.09,blue:0.12,alpha:1) : UIColor(red:0.96,green:0.96,blue:0.98,alpha:1)).setFill();ctx.fill(CGRect(origin:.zero,size:size))
      var y:CGFloat=30
      if total>1 {_=drawText(pngPageLabel(index,total:total),x:795,y:y,width:240,font:.systemFont(ofSize:20),color:gray)}
      y += drawText(reportAppName(locale:snapshot.locale),x:45,y:y,width:760,font:.boldSystemFont(ofSize:24),color:orange)+8
      y += drawText(title,x:45,y:y,width:990,font:.boldSystemFont(ofSize:39),color:foreground)+6
      y += drawText(overviewOnlyLabel,x:45,y:y,width:990,font:.systemFont(ofSize:20),color:gray)+4
      y += drawText(rangeText,x:45,y:y,width:990,font:.systemFont(ofSize:22),color:gray)+4
      y += drawText(countLabel+": "+String(snapshot.measurements.count)+" · "+snapshot.timezone,x:45,y:y,width:990,font:.systemFont(ofSize:20),color:gray)+18
      for card in page.cards {
        guard !Task.isCancelled else{return}
        (rule.dark ? UIColor(red:0.15,green:0.16,blue:0.21,alpha:1) : UIColor.white).setFill();UIBezierPath(roundedRect:CGRect(x:34,y:y,width:1012,height:card.height-15),cornerRadius:24).fill()
        var pos=y+card.inset
        pos += drawText(card.title,x:65,y:pos,width:900,font:pngCardTitleFont,color:foreground)+card.gap
        pos += drawText(card.value,x:65,y:pos,width:900,font:pngCardValueFont,color:orange)+card.gap
        pos += drawText(card.detail,x:65,y:pos,width:920,font:pngCardDetailFont,color:gray)
        if card.chart {
          pos += card.chartGap+drawText(card.unit,x:65,y:pos+card.chartGap,width:880,font:.systemFont(ofSize:14),color:gray)+card.plotGap
          chart(card.rows,in:CGRect(x:65,y:pos,width:950,height:card.plotHeight),context:ctx.cgContext)
        }
        y += card.height
      }
      _=drawText(disclaimer,x:45,y:y+9,width:990,font:.systemFont(ofSize:19),color:gray)
    }
    try Task.checkCancellation()
    return data
  }
  func png() throws -> Data {
    let pages=try pngPages()
    // Legacy single-Data helper is only used by small fixtures; file writer
    // is the authoritative multi-page path and never silently drops pages.
    guard pages.count==1,let page=pages.first else{throw ReportExportError.failed}
    return try png(page,index:1,total:1)
  }
  func writePNGSet(to url:URL) throws -> [URL] {
    let pages=try pngPages(),total=pages.count
    let fm=FileManager.default,folder=url.deletingLastPathComponent(),stem=url.deletingPathExtension().lastPathComponent
    let names=(1...total).map{index in total==1 ? url:folder.appending(path:stem+String(format:"-%03d-of-%03d.png",index,total))}
    let staging=folder.appending(path:"."+UUID().uuidString+".png-set",directoryHint:.isDirectory)
    var published:[URL]=[]
    defer{try? fm.removeItem(at:staging)}
    do{
      try fm.createDirectory(at:staging,withIntermediateDirectories:false,attributes:[.protectionKey:FileProtectionType.complete])
      for (i,page) in pages.enumerated(){
        try Task.checkCancellation()
        try autoreleasepool{try png(page,index:i+1,total:total).write(to:staging.appending(path:names[i].lastPathComponent),options:[.atomic,.completeFileProtection])}
      }
      for target in names{
        try Task.checkCancellation()
        try fm.moveItem(at:staging.appending(path:target.lastPathComponent),to:target);published.append(target)
      }
      try Task.checkCancellation();return published
    }catch{
      for file in published{try? fm.removeItem(at:file)}
      if error is CancellationError{throw CancellationError()}
      if let typed=error as? ReportExportError{throw typed}
      throw ReportExportError.diskError(error)
    }
  }

}
private final class BufferedReportFile {
  let file:FileHandle
  private var buffer=Data()
  private var closed=false
  init(_ url:URL)throws{file=try FileHandle(forWritingTo:url)}
  func append(_ data:Data)throws {
    buffer.append(data)
    if buffer.count>=1024*1024{try flush()}
  }
  func flush()throws{
    guard !buffer.isEmpty else{return}
    try file.write(contentsOf:buffer);buffer.removeAll(keepingCapacity:true)
  }
  func close()throws{
    guard !closed else{return}
    try flush();try file.close();closed=true
  }
}
/// Minimal standards-compliant OOXML ZIP with stored entries; no dependency or network.
enum ReportWorkbook {
  static func escape(_ value:String)->String {
    String(value.unicodeScalars.filter { $0.value == 9 || $0.value == 10 || $0.value == 13 || $0.value >= 32 && $0.value != 0xfffe && $0.value != 0xffff })
      .replacingOccurrences(of:"&",with:"&amp;").replacingOccurrences(of:"<",with:"&lt;").replacingOccurrences(of:">",with:"&gt;").replacingOccurrences(of:"\"",with:"&quot;")
  }
  static func column(_ zero:Int)->String {var n=zero+1;var result="";while n>0{n-=1;result=String(UnicodeScalar(65+n%26)!)+result;n/=26};return result}
  struct Sheet {
    let name:String
    let count:Int
    let at:(Int)->[ReportRenderer.Cell]
    init(name:String,count:Int,at:@escaping(Int)->[ReportRenderer.Cell]){self.name=name;self.count=count;self.at=at}
    init(name:String,rows:[[ReportRenderer.Cell]]){self.init(name:name,count:rows.count,at:{rows[$0]})}
  }
  private static let crcTable:[UInt32]=(0..<256).map{index in
    var crc=UInt32(index);for _ in 0..<8{crc=(crc>>1)^((crc&1)==1 ? 0xedb88320:0)};return crc
  }
  static func write(_ sheets:[Sheet],to url:URL)throws {
    // ZIP32 stored members with patched lengths/CRC. Stream worksheet XML in
    // 1 MiB chunks, so native previews and ordinary spreadsheet tools can read
    // the same file without retaining the full workbook in memory.
    if let sheet=sheets.first(where:{$0.count>ReportExportError.excelRows}){throw ReportExportError.workbookRows(actual:sheet.count,limit:ReportExportError.excelRows)}
    let handle=try FileHandle(forWritingTo:url);defer{try? handle.close()}
    var directory=Data()
    var entries:UInt16=0
    let prefix="<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>"
    let ns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"
    func entry(_ path:String,_ body:(_ append:(String)throws->Void)throws->Void)throws{
      try Task.checkCancellation()
      let name=Data(path.utf8),start=try handle.offset()
      guard start<UInt64(UInt32.max) else{throw ReportExportError.workbookZipLimit}
      var header=Data()
      header.le(UInt32(0x04034b50));header.le(UInt16(20));header.le(UInt16(0x800));header.le(UInt16(0));header.le(UInt16(0));header.le(UInt16(33));header.le(UInt32(0));header.le(UInt32(0));header.le(UInt32(0));header.le(UInt16(name.count));header.le(UInt16(0));header.append(name)
      try handle.write(contentsOf:header)
      var crc:UInt32=0xffffffff
      var size:UInt64=0
      var buffer=Data()
      func flush()throws{
        if buffer.isEmpty{return}
        size += UInt64(buffer.count)
        guard size<UInt64(UInt32.max),start+UInt64(header.count)+size<UInt64(UInt32.max) else{throw ReportExportError.workbookZipLimit}
        for byte in buffer{crc=crcTable[Int((crc^UInt32(byte))&0xff)]^(crc>>8)}
        try handle.write(contentsOf:buffer);buffer.removeAll(keepingCapacity:true)
      }
      try body {text in
        buffer.append(contentsOf:text.utf8)
        if buffer.count>=1024*1024{try Task.checkCancellation();try flush()}
      }
      try flush()
      let end=try handle.offset(),checksum=crc ^ 0xffffffff,n=UInt32(size)
      try handle.seek(toOffset:start+14)
      var patch=Data();patch.le(checksum);patch.le(n);patch.le(n);try handle.write(contentsOf:patch)
      try handle.seek(toOffset:end)
      directory.le(UInt32(0x02014b50));directory.le(UInt16(20));directory.le(UInt16(20));directory.le(UInt16(0x800));directory.le(UInt16(0));directory.le(UInt16(0));directory.le(UInt16(33));directory.le(checksum);directory.le(n);directory.le(n);directory.le(UInt16(name.count));directory.le(UInt16(0));directory.le(UInt16(0));directory.le(UInt16(0));directory.le(UInt16(0));directory.le(UInt32(0));directory.le(UInt32(start));directory.append(name)
      entries += 1
    }
    func file(_ path:String,_ xml:String)throws{try entry(path){try $0(prefix+xml)}}
    try file("[Content_Types].xml","<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/>"+sheets.indices.map{"<Override PartName=\"/xl/worksheets/sheet\($0+1).xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>"}.joined()+"</Types>")
    try file("_rels/.rels","<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>")
    try file("xl/workbook.xml","<workbook xmlns=\""+ns+"\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\"><sheets>"+sheets.enumerated().map{"<sheet name=\""+escape($0.element.name)+"\" sheetId=\"\($0.offset+1)\" r:id=\"rId\($0.offset+1)\"/>"}.joined()+"</sheets></workbook>")
    try file("xl/_rels/workbook.xml.rels","<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">"+sheets.indices.map{"<Relationship Id=\"rId\($0+1)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet\($0+1).xml\"/>"}.joined()+"</Relationships>")
    for (index,sheet) in sheets.enumerated(){
      try entry("xl/worksheets/sheet\(index+1).xml"){append in
        try append(prefix+"<worksheet xmlns=\""+ns+"\"><sheetData>")
        for i in 0..<sheet.count{
          if i%512==0{try Task.checkCancellation()}
          let row=sheet.at(i)
          guard row.count<=ReportExportError.excelColumns else{throw ReportExportError.workbookColumns(actual:row.count,limit:ReportExportError.excelColumns)}
          var xml="<row r=\"\(i+1)\">"
          for (j,cell) in row.enumerated(){
            let ref=column(j)+String(i+1)
            switch cell{
            case .numeric(let v):xml += "<c r=\""+ref+"\"><v>\(v)</v></c>"
            case .text(let s):
              guard s.utf16.count<=ReportExportError.excelCell else{throw ReportExportError.workbookCell(actual:s.utf16.count,limit:ReportExportError.excelCell)}
              xml += "<c r=\""+ref+"\" t=\"inlineStr\"><is><t xml:space=\"preserve\">"+escape(s)+"</t></is></c>"
            }
          }
          try append(xml+"</row>")
        }
        try append("</sheetData></worksheet>")
      }
    }
    let offset=try handle.offset()
    guard offset+UInt64(directory.count)+22<UInt64(UInt32.max) else{throw ReportExportError.workbookZipLimit}
    try handle.write(contentsOf:directory)
    var end=Data();end.le(UInt32(0x06054b50));end.le(UInt16(0));end.le(UInt16(0));end.le(entries);end.le(entries);end.le(UInt32(directory.count));end.le(UInt32(offset));end.le(UInt16(0));try handle.write(contentsOf:end)
  }
  static func build(_ sheets:[(String,[[ReportRenderer.Cell]])]) throws -> Data {
    let prefix="<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>"
    let ns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"
    for (_,rows) in sheets{
      guard rows.count<=ReportExportError.excelRows else{throw ReportExportError.workbookRows(actual:rows.count,limit:ReportExportError.excelRows)}
      if let row=rows.first(where:{$0.count>ReportExportError.excelColumns}){throw ReportExportError.workbookColumns(actual:row.count,limit:ReportExportError.excelColumns)}
    }
    var files:[(String,Data)]=[]
    func file(_ path:String,_ xml:String){files.append((path,Data((prefix+xml).utf8)))}
    file("[Content_Types].xml","<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/>"+sheets.indices.map{"<Override PartName=\"/xl/worksheets/sheet\($0+1).xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>"}.joined()+"</Types>")
    file("_rels/.rels","<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>")
    file("xl/workbook.xml","<workbook xmlns=\""+ns+"\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\"><sheets>"+sheets.enumerated().map{"<sheet name=\""+escape($0.element.0)+"\" sheetId=\"\($0.offset+1)\" r:id=\"rId\($0.offset+1)\"/>"}.joined()+"</sheets></workbook>")
    file("xl/_rels/workbook.xml.rels","<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">"+sheets.indices.map{"<Relationship Id=\"rId\($0+1)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet\($0+1).xml\"/>"}.joined()+"</Relationships>")
    for (i,sheet) in sheets.enumerated(){
      let rows=sheet.1.enumerated().map{ r in "<row r=\"\(r.offset+1)\">"+r.element.enumerated().map{ c in
        let ref=column(c.offset)+String(r.offset+1)
        switch c.element{case .numeric(let v):return "<c r=\""+ref+"\"><v>\(v)</v></c>";case .text(let s):return "<c r=\""+ref+"\" t=\"inlineStr\"><is><t xml:space=\"preserve\">"+escape(s)+"</t></is></c>"}
      }.joined()+"</row>" }.joined()
      file("xl/worksheets/sheet\(i+1).xml","<worksheet xmlns=\""+ns+"\"><sheetData>"+rows+"</sheetData></worksheet>")
    }
    var result=Data(),directory=Data()
    func crc(_ data:Data)->UInt32 {var c:UInt32=0xffffffff;for b in data{c ^= UInt32(b);for _ in 0..<8{c=(c>>1)^((c&1) == 1 ? 0xedb88320:0)}};return c ^ 0xffffffff}
    for (path,data) in files {
      let name=Data(path.utf8);guard data.count<Int(UInt32.max),result.count<Int(UInt32.max) else{throw ReportExportError.workbookZipLimit}
      let size=UInt32(data.count),offset=UInt32(result.count),checksum=crc(data)
      result.le(UInt32(0x04034b50));result.le(UInt16(20));result.le(UInt16(0x800));result.le(UInt16(0));result.le(UInt16(0));result.le(UInt16(33));result.le(checksum);result.le(size);result.le(size);result.le(UInt16(name.count));result.le(UInt16(0));result.append(name);result.append(data)
      directory.le(UInt32(0x02014b50));directory.le(UInt16(20));directory.le(UInt16(20));directory.le(UInt16(0x800));directory.le(UInt16(0));directory.le(UInt16(0));directory.le(UInt16(33));directory.le(checksum);directory.le(size);directory.le(size);directory.le(UInt16(name.count));directory.le(UInt16(0));directory.le(UInt16(0));directory.le(UInt16(0));directory.le(UInt16(0));directory.le(UInt32(0));directory.le(offset);directory.append(name)
    }
    let offset=UInt32(result.count);let size=UInt32(directory.count);result.append(directory)
    result.le(UInt32(0x06054b50));result.le(UInt16(0));result.le(UInt16(0));result.le(UInt16(files.count));result.le(UInt16(files.count));result.le(size);result.le(offset);result.le(UInt16(0))
    return result
  }
}
private extension Data {
  mutating func le<T:FixedWidthInteger>(_ v:T){var n=v.littleEndian;Swift.withUnsafeBytes(of:&n){append(contentsOf:$0)}}
}

#if DEBUG && targetEnvironment(simulator)
@MainActor enum ReportExportCheck {
  static func run() {
    let root=URL.documentsDirectory.appending(path:"report-export-check",directoryHint:.isDirectory)
    if ProcessInfo.processInfo.arguments.contains("-reportDenseCheck") {
      let metrics=Metric.all.filter{["physicalEffort","HR"].contains($0.id)}
      let rule=ReportRule(format:.pdf,range:.year,includeSystem:true,language:"zh-Hans",compact:true)
      let defs=ReportSnapshot.definitions(metrics:metrics,rule:rule)
      let factor=Dictionary(uniqueKeysWithValues:metrics.map{($0.id,$0.factors)})
      Task.detached(priority:.userInitiated){
        do{
          let start=Date()
          try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
          let origin=Date(timeIntervalSince1970:1735689600),end=Date(timeIntervalSince1970:1767225600)
          var rows:[HealthDatum]=[];rows.reserveCapacity(216_777)
          for (key,count,unit) in [("physicalEffort",55_663,"kcal/kg/h"),("HR",161_114,"bpm")] {
            for i in 0..<count{
              let date=origin.addingTimeInterval(Double(i)*end.timeIntervalSince(origin)/Double(count))
              rows.append(HealthDatum(id:"synthetic-"+key+"-"+String(i),key:key,unit:unit,value:key=="HR" ? 60+Double(i%65):1+Double(i%36)/10,date:date))
            }
          }
          let snapshot=ReportSnapshot.assemble(definitions:defs,local:[],health:rows,rule:rule,start:origin,end:end,unavailable:0,timezone:"Asia/Shanghai")
          let renderer=ReportRenderer(snapshot:snapshot,rule:rule,preferred:[:],factors:factor)
          let effort=renderer.chartData(renderer.grouped["physicalEffort"] ?? [])
          let hr=renderer.chartData(renderer.grouped["HR"] ?? [])
          let maxPoints=(effort.series+hr.series).map{$0.points.count}.max() ?? 0
          guard snapshot.measurements.count==216_777,effort.component == .month,hr.component == .month,maxPoints<=13,
            effort.series.flatMap(\.points).reduce(0,{$0+$1.count})==55_663,
            hr.series.flatMap(\.points).reduce(0,{$0+$1.count})==161_114 else{throw ReportExportError.failed}
          try renderer.render().write(to:root.appending(path:"dense-annual.pdf"))
          var png=rule;png.format = .png
          try ReportRenderer(snapshot:snapshot,rule:png,preferred:[:],factors:factor).render().write(to:root.appending(path:"dense-annual.png"))
          let seconds=Date().timeIntervalSince(start)
          try Data("PASS rows=216777 effort=55663 maxPoints=\(maxPoints) elapsed=\(seconds)s".utf8).write(to:root.appending(path:"dense-result.txt"))
          if ProcessInfo.processInfo.arguments.contains("-reportDenseRawCheck") {
            var timing:[String]=[]
            for fmt in [ReportFormat.json,.csv,.xlsx] {
              var rawRule=rule;rawRule.format=fmt;rawRule.language="zh-Hans"
              let path=root.appending(path:"dense-raw."+fmt.rawValue)
              try? FileManager.default.removeItem(at:path)
              let began=Date()
              try ReportRenderer(snapshot:snapshot,rule:rawRule,preferred:[:],factors:factor).write(to:path)
              let size=try path.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
              timing.append(fmt.rawValue+" bytes=\(size) elapsed=\(Date().timeIntervalSince(began))s")
            }
            try Data(("PASS rows=216777\n"+timing.joined(separator:"\n")).utf8).write(to:root.appending(path:"dense-raw-result.txt"))
          }
        }catch{try? Data("FAIL: \(error)".utf8).write(to:root.appending(path:"dense-result.txt"))}
      }
      return
    }
    do {
      try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
      let metrics=Metric.all.filter{["UA","GLU","BP","steps"].contains($0.id)}
      let factor=Dictionary(uniqueKeysWithValues:metrics.map{($0.id,$0.factors)})
      let iso=ISO8601DateFormatter()
      func row(_ key:String,_ n:Double,_ unit:String,_ stamp:String,_ i:Int,_ secondary:Double?=nil)->Reading {
        let m=Metric.all.first{$0.id==key}!
        let r=Reading(m,n,unit,iso.date(from:stamp)!,"=Private note")
        r.id=UUID(uuidString:String(format:"00000000-0000-4000-8000-%012i",i))!
        r.secondary=secondary
        return r
      }
      let glu=row("FPG",100,"mg/dL","2026-12-28T17:00:00Z",4)
      glu.mealContext="before_meal"
      let local=[row("UA",6.2,"mg/dL","2026-12-28T15:59:59Z",1),row("UA",370,"μmol/L","2026-12-28T16:00:00Z",2),row("UA",370,"μmol/L","2026-12-28T16:00:00Z",3),glu,row("BP",125,"mmHg","2026-12-28T17:01:00Z",5,78),row("steps",100,"steps","2026-12-28T18:00:00Z",7)]
      let health=[HealthDatum(id:"system-daily-steps-2026-12-28",key:"steps",unit:"steps",value:1200,date:iso.date(from:"2026-12-28T16:00:00Z")!,daily:true)]
      // Regress the former implicit Markdown (>200 rows) / PDF (>100 rows)
      // caps with a full year and exact inclusive/exclusive endpoints. All
      // identifiers and notes below are synthetic; never read the user store.
      let yearStart=iso.date(from:"2026-01-01T00:00:00Z")!
      let yearEnd=iso.date(from:"2027-01-01T00:00:00Z")!
      let ua=metrics.first{$0.id=="UA"}!
      let annual=(0..<365).map{i in Reading(ua,Double(i+1),ua.unit,yearStart.addingTimeInterval(Double(i)*86400),String(format:"annual-fixture-%03d",i))}
      let outside=[Reading(ua,999,ua.unit,yearStart.addingTimeInterval(-1),"outside-annual-before"),Reading(ua,999,ua.unit,yearEnd,"outside-annual-after")]
      let localRule=ReportRule(format:.md,range:.thisYear,includeSystem:true,notes:true,language:"en",statistics:false,trend:false)
      let systemRows=[HealthDatum(id:"annual-system-inside",key:"UA",unit:ua.unit,value:123,date:yearEnd.addingTimeInterval(-1)),HealthDatum(id:"annual-system-outside",key:"UA",unit:ua.unit,value:123,date:yearEnd)]
      let annualSnapshot=ReportSnapshot.capture(metrics:[ua],rows:annual+outside,health:systemRows,rule:localRule,start:yearStart,end:yearEnd)
      guard annualSnapshot.measurements.count==366,annualSnapshot.measurements.first?.measured_at==yearStart,annualSnapshot.measurements.last?.measured_at==yearEnd.addingTimeInterval(-1) else{throw ReportExportError.failed}
      for format in [ReportFormat.md,.pdf] {
        var fullRule=localRule;fullRule.format=format
        let renderer=ReportRenderer(snapshot:annualSnapshot,rule:fullRule,preferred:[:],factors:factor)
        let url=root.appending(path:"full-annual."+format.rawValue);try? FileManager.default.removeItem(at:url);try renderer.write(to:url)
        let exported:String
        if format == .pdf {guard let document=PDFDocument(url:url),let content=document.string,document.pageCount>1 else{throw ReportExportError.failed};exported=content}
        else {exported=try String(contentsOf:url,encoding:.utf8);guard exported.split(separator:"\n").filter({$0.hasPrefix("| ")}).count==367 else{throw ReportExportError.failed}}
        guard (0..<365).allSatisfy({exported.contains(String(format:"annual-fixture-%03d",$0))}),!exported.contains("outside-annual-before"),!exported.contains("outside-annual-after") else{throw ReportExportError.failed}
      }
      var rule=ReportRule(format:.json,range:.all,includeSystem:true,language:"en")
      let snap=ReportSnapshot.capture(metrics:metrics,rows:local,health:health,rule:rule,start:nil,end:iso.date(from:"2026-12-30T00:00:00Z")!)
      guard snap.measurements.count==7,snap.measurements.filter({$0.note != nil}).isEmpty else{throw ReportExportError.failed}
      for fmt in ReportFormat.allCases{
        rule.format=fmt
        let renderer=ReportRenderer(snapshot:snap,rule:rule,preferred:[:],factors:factor)
        let url=root.appending(path:"fixture."+fmt.rawValue);try? FileManager.default.removeItem(at:url);try renderer.write(to:url)
      }
      for tag in ["zh-Hans","zh-Hant","en","ja","ko","de","fr","es","it"]{
        var localeRule=rule;localeRule.language=tag;localeRule.format = .pdf
        let localized=ReportSnapshot.capture(metrics:metrics,rows:local,health:health,rule:localeRule,start:nil,end:iso.date(from:"2026-12-30T00:00:00Z")!)
        for fmt in [ReportFormat.pdf,.md,.xlsx] {
          localeRule.format=fmt
          let renderer=ReportRenderer(snapshot:localized,rule:localeRule,preferred:[:],factors:factor)
          let url=root.appending(path:"fixture-"+tag+"."+fmt.rawValue);try? FileManager.default.removeItem(at:url);try renderer.write(to:url)
        }
      }
      var variation=rule;variation.format = .pdf;variation.paper="Letter"
      try ReportRenderer(snapshot:snap,rule:variation,preferred:[:],factors:factor).render().write(to:root.appending(path:"letter.pdf"))
      variation.format = .csv;variation.wide=true;variation.wideInterval="day"
      try ReportRenderer(snapshot:snap,rule:variation,preferred:[:],factors:factor).render().write(to:root.appending(path:"day-wide.csv"))
      rule.includeSystem=false;rule.format = .json
      let localOnly=ReportSnapshot.capture(metrics:metrics,rows:local,health:[],rule:rule,start:nil,end:iso.date(from:"2026-12-30T00:00:00Z")!)
      try ReportRenderer(snapshot:localOnly,rule:rule,preferred:[:],factors:factor).render().write(to:root.appending(path:"local-fixture.json"))
      rule.includeSystem=true
      rule.format = .csv;rule.notes=true
      let catalog=Metric.all.filter{$0.fields==nil && !Metric.componentIDs.contains($0.id) && canonicalMetricID($0.id)==$0.id}
      var summary:[String]=[]
      for count in [3,55,133] {
        let many=Array(catalog.prefix(count))
        guard many.count==count else{throw ReportExportError.failed}
        let populated=many.enumerated().flatMap{i,m in [Reading(m,Double(i+1),m.unit,Date(),""),Reading(m,Double(i+2),m.unit,Date().addingTimeInterval(-86400),"")]}
        for square in [false,true] {
          var imageRule=ReportRule(format:.png,range:.all,language:"en");imageRule.square=square
          let snap=ReportSnapshot.capture(metrics:many,rows:populated,health:[],rule:imageRule,start:nil,end:Date().addingTimeInterval(60))
          let renderer=ReportRenderer(snapshot:snap,rule:imageRule,preferred:[:],factors:[:])
          let pages=try renderer.pngPages(),ids=pages.flatMap(\.metricIDs)
          guard ids.count==count,Set(ids).count==count,Set(ids)==Set(many.map(\.id)) else{throw ReportExportError.failed}
          let base="png-\(count)-\(square ? "square":"long")"
          let folder=root.appending(path:base,directoryHint:.isDirectory)
          try? FileManager.default.removeItem(at:folder)
          try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
          let files=try renderer.write(to:folder.appending(path:base+".png"))
          guard files.count==pages.count else{throw ReportExportError.failed}
          var manifest:[[String:Any]]=[]
          for (i,file) in files.enumerated(){
            guard let source=CGImageSourceCreateWithURL(file as CFURL,nil),let props=CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [CFString:Any],let w=props[kCGImagePropertyPixelWidth] as? Int,let h=props[kCGImagePropertyPixelHeight] as? Int,w==1080,w*h<=ReportRenderer.pngMaxPixels,(!square || w==h) else{throw ReportExportError.failed}
            manifest.append(["name":file.lastPathComponent,"width":w,"height":h,"metricIDs":pages[i].metricIDs])
          }
          try JSONSerialization.data(withJSONObject:manifest,options:[.prettyPrinted,.sortedKeys]).write(to:folder.appending(path:"manifest.json"))
          summary.append("\(base) metrics=\(count) pages=\(pages.count) ids complete and unique")
        }
      }
      try Data(("PASS PNG pagination\n"+summary.joined(separator:"\n")).utf8).write(to:root.appending(path:"png-pagination-result.txt"))
      let withNotes=ReportSnapshot.capture(metrics:metrics,rows:local,health:health,rule:rule,start:nil,end:iso.date(from:"2026-12-30T00:00:00Z")!)
      try ReportRenderer(snapshot:withNotes,rule:rule,preferred:[:],factors:factor).render().write(to:root.appending(path:"notes.csv"))
      let c=Calendar.current;let now=iso.date(from:"2026-12-29T00:00:00Z")!;let b=ReportRange.week.bounds(now:now,from:now,to:now,calendar:c)
      guard c.dateComponents([.day],from:b.0!,to:b.1).day==7 else{throw ReportExportError.failed}
      let preset=ReportPreset(name:"Medical sample",rule:ReportRule(format:.pdf,range:.sixMonths,language:"en"))
      let transferred=Archive.ReportPresetArchive(preset:preset)
      let archive=Archive(custom:[],records:[],settings:.init(pins:[],recent:true,units:[:],reportPresets:[transferred]))
      let encrypted=try archive.encode(.healthmore,password:"synthetic-passphrase")
      let decoded=try Archive.decode(encrypted,password:"synthetic-passphrase")
      guard decoded == archive,decoded.settings?.reportPresets?.first?.preset()?.name==preset.name else{throw ReportExportError.failed}
      try encrypted.write(to:root.appending(path:"preset-fixture.healthmore"))
      let android=URL.documentsDirectory.appending(path:"android-presets.healthmore")
      if FileManager.default.fileExists(atPath:android.path) {
        let incoming=try Archive.decode(Data(contentsOf:android),password:"synthetic-passphrase")
        guard let p=incoming.settings?.reportPresets?.first?.preset(),p.name=="Synthetic preset",p.rule.format == .json,p.rule.range == .custom,p.rule.scope=="manual",p.rule.ids==["UA"],!p.rule.includeSystem,!p.rule.notes else{throw ReportExportError.failed}
        try Data("PASS Android preset".utf8).write(to:root.appending(path:"android-preset-result.txt"))
      }
      try Data("PASS".utf8).write(to:root.appending(path:"result.txt"))
    }catch{try? Data("FAIL: \(error)".utf8).write(to:root.appending(path:"result.txt"))}
  }
}
#endif
