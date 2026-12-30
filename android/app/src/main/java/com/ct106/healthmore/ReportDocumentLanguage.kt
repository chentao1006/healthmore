package com.ct106.healthmore

import java.time.*
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle

internal fun reportLocaleCode(s:ReportSnapshot):String=if(s.locale.language=="zh")
 if(s.locale.script=="Hant"||s.locale.country in listOf("TW","HK","MO"))"zh-Hant" else "zh-Hans"
 else s.locale.language
internal fun reportAppName(s:ReportSnapshot)=when(reportLocaleCode(s)){"zh-Hans"->"衡记";"zh-Hant"->"衡記";else->"HealthMore"}
private val words=mapOf(
 "hourly" to listOf("Hourly","每小时","每小時","時間別","시간별","Stündlich"),
 "year" to listOf("Yearly","每年","每年","年別","연별","Jährlich"),
 "years" to listOf("years","年","年","年","년","Jahre"),
 "bins" to listOf("intervals","时间段","時間段","期間","기간","Zeiträume"),
 "total" to listOf("Total","合计","合計","合計","합계","Summe"),
 "summary" to listOf("Summary","概览","概覽","概要","요약","Übersicht"),
 "comparison" to listOf("Comparison","比较","比較","比較","비교","Vergleich"),
 "records" to listOf("Records","记录","記錄","記録","기록","Datensätze"),
 "metrics" to listOf("Metrics","指标","指標","指標","지표","Messwerte"),
 "metric" to listOf("Metric","指标","指標","指標","지표","Messwert"),
 "metric_id" to listOf("Metric ID","指标 ID","指標 ID","指標 ID","지표 ID","Messwert-ID"),
 "record_id" to listOf("Record ID","记录 ID","記錄 ID","記録 ID","기록 ID","Datensatz-ID"),
 "metric_name" to listOf("Metric name","指标名称","指標名稱","指標名","지표 이름","Messwertname"),
 "category" to listOf("Category","分类","分類","カテゴリー","카테고리","Kategorie"),
 "measured_at" to listOf("Measured at (UTC)","测量时间（UTC）","測量時間（UTC）","測定日時（UTC）","측정 시각(UTC)","Messzeit (UTC)"),
 "timezone" to listOf("Time zone","时区","時區","タイムゾーン","시간대","Zeitzone"),
 "value_type" to listOf("Value type","数值类型","數值類型","値の種類","값 유형","Werttyp"),
 "value" to listOf("Value","数值","數值","値","값","Wert"),
 "unit" to listOf("Unit","单位","單位","単位","단위","Einheit"),
 "normalized_value" to listOf("Normalized value","标准数值","標準數值","標準値","표준값","Standardwert"),
 "normalized_unit" to listOf("Normalized unit","标准单位","標準單位","標準単位","표준 단위","Standardeinheit"),
 "secondary_value" to listOf("Secondary value","第二数值","第二數值","第2の値","두 번째 값","Zweiter Wert"),
 "secondary_normalized_value" to listOf("Normalized secondary value","标准第二数值","標準第二數值","標準化された第2の値","표준 두 번째 값","Zweiter Standardwert"),
 "condition" to listOf("Condition","测量条件","測量條件","測定条件","측정 조건","Messbedingung"),
 "source" to listOf("Source","来源","來源","データ元","출처","Quelle"),
 "aggregation" to listOf("Aggregation","汇总方式","彙總方式","集計方法","집계 방식","Aggregation"),
 "note" to listOf("Note","备注","備註","メモ","메모","Notiz"),
 "date" to listOf("Date","日期","日期","日付","날짜","Datum"),
 "period_start" to listOf("Period start","周期开始","週期開始","期間の開始","기간 시작","Zeitraumbeginn"),
 "period" to listOf("Period","周期","週期","期間","기간","Zeitraum"),
 "latest_utc" to listOf("Latest (UTC)","最新时间（UTC）","最新時間（UTC）","最新日時（UTC）","최근 시각(UTC)","Letzte Messung (UTC)"),
 "latest" to listOf("Latest","最新","最新","最新値","최근 값","Letzter Wert"),
 "minimum" to listOf("Minimum","最小值","最小值","最小値","최솟값","Minimum"),
 "maximum" to listOf("Maximum","最大值","最大值","最大値","최댓값","Maximum"),
 "mean" to listOf("Average","平均值","平均值","平均値","평균값","Mittelwert"),
 "second_mean" to listOf("Second average","第二数值均值","第二數值均值","第2の値の平均","두 번째 평균","Zweiter Mittelwert"),
 "local" to listOf("Local records","本地记录","本機記錄","ローカル記録","로컬 기록","Lokale Daten"),
 "health_connect" to listOf("System health","系统健康","系統健康","システムの健康データ","시스템 건강 데이터","Systemgesundheit"),
 "raw" to listOf("Raw measurement","原始记录","原始記錄","元の記録","원래 기록","Originalmessung"),
 "daily_total" to listOf("Daily total","每日合计","每日合計","日別合計","일일 합계","Tagessumme"),
 "fasting" to listOf("Fasting","空腹","空腹","空腹時","공복","Nüchtern"),
 "before_meal" to listOf("Before meal","餐前","餐前","食前","식전","Vor dem Essen"),
 "after_meal" to listOf("After meal","餐后","餐後","食後","식후","Nach dem Essen"),
 "unspecified" to listOf("Unspecified","未指定","未指定","未指定","미지정","Nicht angegeben"),
 "day" to listOf("Daily","每日","每日","日別","일별","Täglich"),
 "week" to listOf("Weekly","每周","每週","週別","주별","Wöchentlich"),
 "month" to listOf("Monthly","每月","每月","月別","월별","Monatlich"),
 "decimal" to listOf("Decimal","数值","數值","数値","수치","Dezimalzahl"),
 "analysis_prompt" to listOf("Analysis prompt","分析提示词","分析提示詞","分析プロンプト","분석 프롬프트","Analyseprompt"),
 "coverage" to listOf("System health: permission/provider coverage may be partial.","系统健康：授权或数据源可能仅覆盖部分时间范围。","系統健康：授權或資料來源可能僅涵蓋部分時間範圍。","システムの健康データ：権限やデータ元により取得範囲が限定される場合があります。","시스템 건강 데이터: 권한 또는 데이터 출처에 따라 일부 기간만 제공될 수 있습니다.","Systemgesundheit: Berechtigungen oder Anbieter können den Zeitraum einschränken."),
 "disclaimer" to listOf("Health data report · not medical advice","健康数据报告 · 不构成医疗建议","健康資料報告 · 不構成醫療建議","健康データ報告 · 医療助言ではありません","건강 데이터 보고서 · 의학적 조언 아님","Gesundheitsbericht · keine medizinische Beratung")
)
internal fun reportWord(s:ReportSnapshot,key:String):String {
 val index=when(reportLocaleCode(s)){"zh-Hans"->1;"zh-Hant"->2;"ja"->3;"ko"->4;"de"->5;else->0}
 val english=words[key]?.get(0)?:key
 return if(reportLocaleCode(s) in listOf("fr","es","it"))localizedEnglish(english,reportLocaleCode(s)) else words[key]?.get(index)?:key
}
internal fun reportCoverage(s:ReportSnapshot)=if(s.coverage=="System health: permission/provider coverage may be partial.")reportWord(s,"coverage")else s.coverage
internal fun reportDate(s:ReportSnapshot,date:LocalDate)=date.format(DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM).withLocale(s.locale))
internal fun reportDateTime(s:ReportSnapshot,instant:Instant,zone:ZoneId=s.zone)=instant.atZone(zone).format(DateTimeFormatter.ofLocalizedDateTime(FormatStyle.MEDIUM,FormatStyle.MEDIUM).withLocale(s.locale))
