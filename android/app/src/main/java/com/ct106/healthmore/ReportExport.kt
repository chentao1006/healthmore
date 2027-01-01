package com.ct106.healthmore

import android.content.Context
import android.graphics.*
import android.graphics.pdf.PdfDocument
import org.json.*
import java.io.File
import java.io.Writer
import java.io.StringWriter
import java.io.OutputStreamWriter
import android.util.JsonWriter
import java.time.*
import java.util.Locale
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

internal enum class ReportKind(val ext:String,val mime:String) {
 PDF("pdf","application/pdf"), MARKDOWN("md","text/markdown"), CSV("csv","text/csv"), XLSX("xlsx","application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"), JSON("json","application/json"), PNG("png","image/png")
}
internal data class ReportConfig(val kind:ReportKind=ReportKind.PDF,val from:LocalDate=LocalDate.now().minusMonths(6),val to:LocalDate=LocalDate.now(),val ids:Set<String> = emptySet(),val local:Boolean=true,val system:Boolean=false,val notes:Boolean=false,val retain:Boolean=true,val statistics:Boolean=true,val trend:Boolean=true,val compact:Boolean=false,val prompt:String="",val unitMode:String="raw",val locale:String="",val dark:Boolean=false,val square:Boolean=false,val wide:Boolean=false,val range:String="custom",val wideInterval:String="exact",val paper:String="A4") {
 fun json()=JSONObject().put("kind",kind.name).put("from",from.toString()).put("to",to.toString()).put("ids",JSONArray(ids.toList())).put("local",local).put("system",system).put("notes",notes).put("retain",retain).put("statistics",statistics).put("trend",trend).put("compact",compact).put("prompt",prompt).put("unitMode",unitMode).put("locale",locale).put("dark",dark).put("square",square).put("wide",wide).put("range",range).put("wideInterval",wideInterval).put("paper",paper)
 companion object { fun decode(j:JSONObject)=ReportConfig(ReportKind.valueOf(j.getString("kind")),LocalDate.parse(j.getString("from")),LocalDate.parse(j.getString("to")),j.optJSONArray("ids")?.let {a->(0 until a.length()).map{a.getString(it)}.toSet()}?:emptySet(),j.optBoolean("local",true),j.optBoolean("system"),j.optBoolean("notes"),j.optBoolean("retain",true),j.optBoolean("statistics",true),j.optBoolean("trend",true),j.optBoolean("compact"),j.optString("prompt"),j.optString("unitMode","raw"),j.optString("locale"),j.optBoolean("dark"),j.optBoolean("square"),j.optBoolean("wide"),j.optString("range","custom"),j.optString("wideInterval","exact"),j.optString("paper","A4")) }
}
internal fun ReportConfig.resolved(today:LocalDate=LocalDate.now()):ReportConfig {
 val start=when(range){"today"->today;"week"->today.minusDays(6);"month"->today.minusDays(29);"threeMonths"->today.plusDays(1).minusMonths(3);"sixMonths"->today.plusDays(1).minusMonths(6);"year"->today.plusDays(1).minusYears(1);"thisMonth"->today.withDayOfMonth(1);"thisYear"->today.withDayOfYear(1);"all"->LocalDate.of(1900,1,1);else->return this}
 return copy(from=start,to=today)
}
internal fun ReportConfig.portable()=JSONObject().put("format",kind.ext).put("range",range).put("scope",if(ids.isEmpty())"all" else "manual").put("ids",JSONArray(ids.toList())).put("from",from.toString()).put("to",to.toString()).put("includeSystem",system).put("notes",notes).put("language",locale).put("units",when(unitMode){"display"->"display";"standard"->"canonical";else->"original"}).put("template",if(kind==ReportKind.XLSX)"comparison" else "medical").put("aiPrompt",prompt.isNotBlank()).put("wide",wide).put("prompt",prompt).put("local",local).put("retain",retain).put("statistics",statistics).put("trend",trend).put("compact",compact).put("dark",dark).put("square",square).put("wideInterval",wideInterval).put("paper",paper)
internal fun ReportConfig.Companion.fromPortable(j:JSONObject):ReportConfig {
 val kind=ReportKind.entries.first{it.ext==j.getString("format")}
 val a=j.optJSONArray("ids")?:JSONArray();val ids=(0 until a.length()).map{a.getString(it)}.toSet()
 val now=LocalDate.now()
 val cfg=ReportConfig(kind,runCatching{LocalDate.parse(j.getString("from"))}.getOrDefault(now),runCatching{LocalDate.parse(j.getString("to"))}.getOrDefault(now),ids,j.optBoolean("local",true),j.optBoolean("includeSystem"),j.optBoolean("notes"),j.optBoolean("retain",true),j.optBoolean("statistics",true),j.optBoolean("trend",true),j.optBoolean("compact"),j.optString("prompt"),when(j.optString("units")){"canonical"->"standard";"display"->"display";else->"raw"},j.optString("language"),j.optBoolean("dark"),j.optBoolean("square"),j.optBoolean("wide"),j.optString("range","custom"),j.optString("wideInterval","exact"),j.optString("paper","A4"))
 require(!cfg.to.isBefore(cfg.from));return cfg.resolved()
}
internal data class ReportRow(val row:Reading,val metric:Metric) {
 val id get()=if(row.isHealthReading())row.id else row.id.lowercase(Locale.ROOT)
 val source get()=if(row.isHealthReading())"health_connect" else "local"
 val aggregation get()=if(row.isHealthReading() && row.id.contains("day:"))"daily_total" else "raw"
 val condition get()=row.mealContext ?: when(row.metric){"FPG"->"fasting";"PPG"->"after_meal";else->null}
}
internal data class ReportSnapshot(val rows:List<ReportRow>,val config:ReportConfig,val zone:ZoneId=ZoneId.systemDefault(),val locale:Locale=Locale.getDefault(),val coverage:String="",val exportedAt:Instant=Instant.now(),val preferredUnits:Map<String,String> = emptyMap()) {
 val metrics=rows.asSequence().map{it.metric}.distinctBy{it.id}.toList()
}
internal fun reportSnapshot(rows:List<Reading>,metrics:List<Metric>,config:ReportConfig,zone:ZoneId=ZoneId.systemDefault(),locale:Locale=Locale.getDefault(),coverage:String=""):ReportSnapshot {
 val lookup=metrics.associateBy{it.id}
 val start=config.from.atStartOfDay(zone).toInstant().toEpochMilli();val end=config.to.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli()
 return ReportSnapshot(rows.asSequence().filter{it.time in start until end && if(it.isHealthReading())config.system else config.local}.mapNotNull{r->lookup[displayMetricId(r.metric)]?.let{ReportRow(r,it)}}.filter{config.ids.isEmpty() || it.metric.id in config.ids}.filter{it.row.raw.isFinite() && it.row.value.isFinite() && it.row.secondary?.isFinite()!=false}.distinctBy{it.source to it.row.id}.sortedWith(compareBy({it.row.time},{it.row.id})).toList(),config,zone,locale,coverage)
}
private fun ReportRow.instant()=Instant.ofEpochMilli(row.time).toString()
private fun guard(s:String)=if(s.trimStart().firstOrNull() in listOf('=','+','-','@','\t','\r'))"'"+s else s
private fun quoted(s:String)="\""+s.replace("\"","\"\"")+"\""
private fun reportHeader(s:ReportSnapshot)=listOf("record_id","metric_id","metric_name","category","measured_at","timezone","value_type","value","unit","normalized_value","normalized_unit","secondary_value","secondary_normalized_value","condition","source","aggregation") + if(s.config.notes)listOf("note")else emptyList()
private fun recordCells(r:ReportRow,notes:Boolean):List<Any?> {
 val x=r.row
 return listOf(r.id,r.metric.id,r.metric.title,r.metric.groupKey,r.instant(),null,"decimal",x.raw,x.unit,x.value,x.base,x.secondary,x.secondary?.let{it*(r.metric.factors[x.unit]?:1.0)},r.condition,r.source,r.aggregation)+if(notes)listOf(if(x.isHealthReading())"" else x.note)else emptyList()
}
internal fun reportCellSequence(s:ReportSnapshot):Sequence<List<Any?>> = sequence {
 yield(reportHeader(s));for(r in s.rows)yield(recordCells(r,s.config.notes))
}
internal fun reportCells(s:ReportSnapshot)=reportCellSequence(s).toList()
private fun writeReportJson(s:ReportSnapshot,writer:Writer){
 // Android JsonWriter emits incremental UTF-8 through the caller's buffered writer.
 val j=JsonWriter(writer);j.setIndent("  ")
 j.beginObject()
 j.name("format").value("healthmore.export");j.name("schema_version").value(1L)
 j.name("exported_at").value(s.exportedAt.toString());j.name("locale").value(s.locale.toLanguageTag());j.name("timezone").value(s.zone.id)
 j.name("metrics").beginArray()
 for(m in s.metrics){
  j.beginObject();j.name("id").value(m.id);j.name("name").value(m.title);j.name("category").value(m.groupKey);j.name("canonical_unit").value(m.unit);j.name("value_type").value("decimal")
  if(m.fields.isNotEmpty()){j.name("fields").beginArray();m.fields.forEach{j.value(it)};j.endArray()};j.endObject()
 }
 j.endArray();j.name("measurements").beginArray()
 for(r in s.rows){
  val x=r.row
  j.beginObject();j.name("id").value(r.id);j.name("metric_id").value(r.metric.id);j.name("measured_at").value(r.instant());j.name("timezone").nullValue()
  j.name("value").value(x.raw);j.name("unit").value(x.unit);j.name("normalized_value").value(x.value);j.name("normalized_unit").value(x.base)
  j.name("source").beginObject();j.name("type").value(r.source);j.endObject();j.name("aggregation").value(r.aggregation)
  if(x.metric!=r.metric.id)j.name("original_metric_id").value(x.metric)
  x.secondary?.let{j.name("secondary_value").value(it);j.name("secondary_normalized_value").value(it*(r.metric.factors[x.unit]?:1.0))}
  r.condition?.let{j.name("condition").beginObject();j.name("meal_context").value(it);j.endObject()}
  if(s.config.notes&&!x.isHealthReading())j.name("note").value(x.note)
  j.endObject()
 }
 j.endArray();j.name("coverage").value(s.coverage);j.endObject();j.flush()
}
internal fun reportJson(s:ReportSnapshot):String=StringWriter().also{writeReportJson(s,it)}.toString()
private fun md(s:String)=s.replace("\\","\\\\").replace("|","\\|").replace("\r","").replace("\n","<br>")
private fun valText(r:ReportRow,s:ReportSnapshot):String {
 val x=r.row
 val preferred=when(s.config.unitMode){"standard"->r.metric.unit;"display"->s.preferredUnits[r.metric.id];else->null}
 val factor=preferred?.let(r.metric.factors::get)
 val numbers=if(factor!=null && factor>0) listOfNotNull(x.value/factor,x.secondary?.let{it*(r.metric.factors[x.unit]?:1.0)/factor}) else listOfNotNull(x.raw,x.secondary)
 return numbers.joinToString("/") { java.text.NumberFormat.getNumberInstance(s.locale).apply{maximumFractionDigits=8;isGroupingUsed=false}.format(it) }+" "+localizedUnit(preferred?.takeIf{factor!=null}?:x.unit,reportLocaleCode(s),r.metric.isCustom)
}
private data class WideGroup(val source:String,val aggregation:String,val condition:String?)
private class WideAggregate(private val policy:String){
 var count=0L;var mean=0.0;var sum=0.0;var last=0.0
 fun add(value:Double){count++;when(policy){"sum"->sum+=value;"latest"->last=value;else->mean+=(value-mean)/count}}
 fun result():Double?=if(count==0L)null else when(policy){"sum"->sum;"latest"->last;else->mean}
}
private class WidePair(metric:Metric){
 val main=WideAggregate(metric.aggregation);val second=WideAggregate(metric.aggregation)
}
internal fun reportWideCellSequence(s:ReportSnapshot):Sequence<List<Any?>> = sequence {
 val labels=s.metrics.flatMap{m->listOf(m.title+" ("+m.unit+")")+if(m.fields.isNotEmpty())listOf(m.title+" secondary ("+m.unit+")")else emptyList()}
 val exact=s.config.wideInterval=="exact"
 yield((if(exact)listOf("date","measured_at","source","aggregation","condition")else listOf("period_start","period","source","aggregation","condition"))+labels)
 if(!exact){
  fun bucket(r:ReportRow):LocalDate {
   val date=Instant.ofEpochMilli(r.row.time).atZone(s.zone).toLocalDate()
   return when(s.config.wideInterval){"week"->date.minusDays((date.dayOfWeek.value-1).toLong());"month"->date.withDayOfMonth(1);else->date}
  }
  var period:LocalDate?=null
  val groups=linkedMapOf<WideGroup,MutableMap<String,WidePair>>()
  suspend fun SequenceScope<List<Any?>>.emit(){
   for((key,group)in groups){
    yield(listOf(period.toString(),s.config.wideInterval,key.source,key.aggregation,key.condition)+s.metrics.flatMap{m->
     val pair=group[m.id];listOf(pair?.main?.result())+if(m.fields.isNotEmpty())listOf(pair?.second?.result())else emptyList()
    })
   }
   groups.clear()
  }
  for(r in s.rows){
   val next=bucket(r);if(period!=null&&next!=period)emit()
   period=next
   val group=groups.getOrPut(WideGroup(r.source,r.aggregation,r.condition)){mutableMapOf()}
   val pair=group.getOrPut(r.metric.id){WidePair(r.metric)}
   pair.main.add(r.row.value);r.row.secondary?.let{pair.second.add(it*(r.metric.factors[r.row.unit]?:1.0))}
  }
  if(groups.isNotEmpty())emit()
 }else{
  // Sorted snapshot permits streaming only one exact-time group at a time,
  // preserving duplicate readings as separate output rows.
  var at=0
  while(at<s.rows.size){
   val time=s.rows[at].row.time;var end=at+1
   while(end<s.rows.size&&s.rows[end].row.time==time)end++
   val groups=s.rows.subList(at,end).groupBy{WideGroup(it.source,it.aggregation,it.condition)}
   val instant=Instant.ofEpochMilli(time);val date=instant.atZone(s.zone).toLocalDate().toString()
   for((key,group)in groups){
    val byMetric=group.groupBy{it.metric.id}
    for(index in 0 until (byMetric.values.maxOfOrNull{it.size}?:0)){
     yield(listOf(date,instant.toString(),key.source,key.aggregation,key.condition)+s.metrics.flatMap{m->
      val r=byMetric[m.id]?.getOrNull(index)
      listOf(r?.row?.value)+if(m.fields.isNotEmpty())listOf(r?.row?.secondary?.let{it*(m.factors[r.row.unit]?:1.0)})else emptyList()
     })
    }
   }
   at=end
  }
 }
}
internal fun reportWideCells(s:ReportSnapshot)=reportWideCellSequence(s).toList()
private val highFrequencyReportMetrics=setOf("HR","RR","SpO2","RHR","hrv_rmssd","speed","power","steps_cadence","cycling_cadence")
private fun compactReportRows(rs:List<ReportRow>,s:ReportSnapshot):Pair<List<ReportRow>,List<String>> {
 if(!s.config.compact || s.config.notes || rs.first().metric.id !in highFrequencyReportMetrics || rs.any{it.row.secondary!=null || it.condition!=null})return rs to emptyList()
 val samples=rs.filter{it.aggregation=="raw"}.groupBy{Instant.ofEpochMilli(it.row.time).atZone(s.zone).toLocalDate() to it.source}
 val keep=rs.filter{it.aggregation!="raw"}.toMutableList()
 val lines=mutableListOf<String>()
 samples.forEach{(key,rows)->
 if(rows.size<=2)keep+=rows else {
 val values=rows.map{it.row.value}
 lines+="${reportDate(s,key.first)} · ${reportWord(s,key.second)} · ${reportWord(s,"records")}: ${values.size} · ${reportWord(s,"mean")}: ${reportNumber(values.average(),s)} · ${reportWord(s,"minimum")}: ${reportNumber(values.minOrNull()!!,s)} · ${reportWord(s,"maximum")}: ${reportNumber(values.maxOrNull()!!,s)} ${localizedUnit(rows.first().metric.unit,reportLocaleCode(s),rows.first().metric.isCustom)}"
 }
 }
 return keep.sortedBy{it.row.time} to lines
}
private fun writeReportMarkdown(s:ReportSnapshot,target:Appendable)=with(target) {
 appendLine("# "+reportAppName(s));appendLine("${reportDate(s,s.config.from)} – ${reportDate(s,s.config.to)} · ${s.zone.id}")
 appendLine("${reportWord(s,"metrics")}: ${s.metrics.size} · ${reportWord(s,"records")}: ${s.rows.size}");appendLine(md(reportCoverage(s)))
 if(s.config.prompt.isNotBlank()){appendLine("## "+reportWord(s,"analysis_prompt"));appendLine(s.config.prompt)}
 s.rows.groupBy{it.metric.id}.values.forEach{rs->
 appendLine("## "+md(rs.first().metric.title))
 val header=listOf("measured_at","value","condition","source","aggregation")+if(s.config.notes)listOf("note")else emptyList()
 appendLine(header.joinToString(" | ",prefix="| ",postfix=" |"){reportWord(s,it)})
 appendLine(header.joinToString("|",prefix="|",postfix="|"){"---"})
 // Markdown is a complete data table even when an older preset carries compact=true.
 rs.forEach{r->
 val cells=listOf(r.instant(),valText(r,s),r.condition?.let{reportWord(s,it)}.orEmpty(),reportWord(s,r.source),reportWord(s,r.aggregation))+if(s.config.notes)listOf(if(r.row.isHealthReading())""else r.row.note)else emptyList()
 appendLine(cells.joinToString(" | ",prefix="| ",postfix=" |"){md(it)})}
 }
 appendLine("\n"+reportWord(s,"disclaimer"))
}
internal fun reportMarkdown(s:ReportSnapshot):String=buildString{writeReportMarkdown(s,this)}
private fun xml(s:String)=s.filter{it=='\n'||it=='\r'||it=='\t'||it>=' '}.replace("&","&amp;").replace("<","&lt;").replace(">","&gt;").replace("\"","&quot;")
private fun col(n:Int):String {var x=n+1;var out="";while(x>0){x--;out=('A'+x%26)+out;x/=26};return out}
internal class ReportFormatLimit(message:String):IllegalArgumentException(message)
private const val XLSX_MAX_ROWS=1_048_576
private const val XLSX_MAX_COLUMNS=16_384
private const val XLSX_MAX_CELL=32_767
/** OOXML escaped control characters and literal escape tokens preserved. */
private fun excelText(value:String):String {
 if(value.length>XLSX_MAX_CELL)throw ReportFormatLimit("Excel cell text exceeds $XLSX_MAX_CELL UTF-16 characters; use CSV or JSON.")
 val escaped=buildString{
  var index=0
  while(index<value.length){
   val ch=value[index]
   val literal=ch=='_' && index+6<value.length && value[index+1].lowercaseChar()=='x' &&
       value[index+6]=='_' && value.substring(index+2,index+6).all{it.digitToIntOrNull(16)!=null}
   if(literal)append("_x005F_")
   else if((ch<' '&&ch!='\n'&&ch!='\r'&&ch!='\t')||ch=='\uFFFE'||ch=='\uFFFF')append("_x").append(ch.code.toString(16).uppercase(Locale.ROOT).padStart(4,'0')).append('_')
   else append(ch)
   index++
  }
 }
 return xml(escaped)
}
private fun writeSheet(rows:Sequence<List<Any?>>,target:Writer){
 target.append("""<?xml version="1.0" encoding="UTF-8"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews><sheetData>""")
 var count=0;var columns=0
 for(rr in rows){
  if(++count>XLSX_MAX_ROWS)throw ReportFormatLimit("Excel worksheet exceeds $XLSX_MAX_ROWS rows; use CSV or JSON.")
  if(rr.size>XLSX_MAX_COLUMNS)throw ReportFormatLimit("Excel worksheet exceeds $XLSX_MAX_COLUMNS columns; use CSV or JSON.")
  columns=maxOf(columns,rr.size)
  target.append("<row r=\"").append(count.toString()).append("\">")
  rr.forEachIndexed{index,value->if(value!=null){val ref=col(index)+count
   target.append("<c r=\"").append(ref)
   if(value is Number){
    require(value.toDouble().isFinite());target.append("\"><v>").append(value.toString()).append("</v></c>")
   }else target.append("\" t=\"inlineStr\"><is><t xml:space=\"preserve\">").append(excelText(value.toString())).append("</t></is></c>")
  }}
  target.append("</row>")
 }
 target.append("</sheetData><autoFilter ref=\"A1:").append(col((columns-1).coerceAtLeast(0))).append(count.toString()).append("\"/></worksheet>")
}
internal fun localizedTabularSequence(s:ReportSnapshot,rows:Sequence<List<Any?>>):Sequence<List<Any?>> = sequence{
 val iterator=rows.iterator()
 if(!iterator.hasNext())return@sequence
 val keys=iterator.next().map{it.toString()}
 val header=keys.map{key->if(key.contains(" secondary ("))key.replace(" secondary "," "+reportWord(s,"secondary_value")+" ")else reportWord(s,key)}
 val groups=s.metrics.associate{it.groupKey to it.group}
 val localValues=setOf("source","aggregation","condition","period","value_type")
 yield(header)
 while(iterator.hasNext()){
  val row=iterator.next()
  yield(row.mapIndexed{i,value->
   when{value==null->null;keys.getOrNull(i)=="category"->groups[value.toString()]?:value;keys.getOrNull(i) in localValues->reportWord(s,value.toString());else->value}
  })
 }
}
internal fun localizedTabularRows(s:ReportSnapshot,rows:List<List<Any?>>)=localizedTabularSequence(s,rows.asSequence()).toList()
private fun xlsx(s:ReportSnapshot,f:File){
 // IEEE numeric and inline string cells written directly into each ZIP entry;
 // the only full snapshot in memory is the user-approved immutable record selection.
 if(s.rows.size>=XLSX_MAX_ROWS)throw ReportFormatLimit("Excel worksheet exceeds $XLSX_MAX_ROWS rows (including header); use CSV or JSON.")
 val summaryHeader=listOf("metric","records","latest_utc","latest","unit").map{reportWord(s,it)}
 val counts=s.rows.groupingBy{it.metric.id}.eachCount()
 val latest=s.rows.associateBy{it.metric.id}
 val summary=listOf(summaryHeader)+latest.values.map{r->listOf(r.metric.title,counts.getValue(r.metric.id),r.instant(),r.row.raw,r.row.unit)}
 val sheets=listOf(
  (reportAppName(s)+" · "+reportWord(s,"summary")) to summary.asSequence(),
  reportWord(s,"comparison") to localizedTabularSequence(s,reportWideCellSequence(s)),
  reportWord(s,"records") to localizedTabularSequence(s,reportCellSequence(s)),
  reportWord(s,"metrics") to (listOf(listOf("metric_id","metric_name","category","unit").map{reportWord(s,it)})+s.metrics.map{listOf(it.id,it.title,it.group,it.unit)}).asSequence())
 ZipOutputStream(f.outputStream().buffered(65536)).use{z->
 fun part(n:String,t:String){z.putNextEntry(ZipEntry(n));z.write(t.toByteArray(Charsets.UTF_8));z.closeEntry()}
 part("[Content_Types].xml","<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/>"+sheets.indices.joinToString(""){"<Override PartName=\"/xl/worksheets/sheet${it+1}.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>"}+"</Types>")
 part("_rels/.rels","<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>")
 part("xl/workbook.xml","<workbook xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\"><sheets>"+sheets.mapIndexed{i,p->"<sheet name=\"${xml(p.first)}\" sheetId=\"${i+1}\" r:id=\"rId${i+1}\"/>"}.joinToString("")+"</sheets></workbook>")
 part("xl/_rels/workbook.xml.rels","<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">"+sheets.indices.joinToString(""){"<Relationship Id=\"rId${it+1}\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet${it+1}.xml\"/>"}+"</Relationships>")
 sheets.forEachIndexed{i,p->
  z.putNextEntry(ZipEntry("xl/worksheets/sheet${i+1}.xml"))
  val writer=OutputStreamWriter(z,Charsets.UTF_8).buffered(65536)
  writeSheet(p.second,writer);writer.flush();z.closeEntry()
 }
 }
}
private fun wrapped(text:String,paint:Paint,width:Float):List<String> = text.split('\n').flatMap{line->if(line.isEmpty())listOf("")else buildList{var rest=line;while(rest.isNotEmpty()){val n=paint.breakText(rest,true,width,null).coerceAtLeast(1);add(rest.take(n));rest=rest.drop(n)}}}
private fun reportNumber(v:Double,s:ReportSnapshot)=java.text.NumberFormat.getNumberInstance(s.locale).apply{maximumFractionDigits=2;isGroupingUsed=false}.format(v)
private fun reportLabel(s:ReportSnapshot,en:String,zh:String,tw:String,ja:String,ko:String,de:String)=when(reportLocaleCode(s)){"zh-Hans"->zh;"zh-Hant"->tw;"ja"->ja;"ko"->ko;"de"->de;else->localizedEnglish(en,reportLocaleCode(s))}
private fun visualSource(r:ReportRow,s:ReportSnapshot):String {
 val source=if(r.row.isHealthReading())reportLabel(s,"System health","系统健康","系統健康","システムヘルス","시스템 건강","Systemgesundheit") else reportLabel(s,"Local","本地","本機","ローカル","로컬","Lokal")
 return if(r.aggregation=="daily_total")source+" · "+reportLabel(s,"Daily total","每日合计","每日合計","日別合計","일일 합계","Tagessumme")else source
}
private fun pdf(s:ReportSnapshot,f:File){
 val doc=PdfDocument();try{
 val paint=Paint(Paint.ANTI_ALIAS_FLAG);val accent=Color.rgb(240,105,16);val ink=Color.rgb(32,35,40);val muted=Color.rgb(100,107,116);val rule=Color.rgb(222,227,231)
 val letter=s.config.paper=="Letter";val pageWidth=if(letter)612 else 595;val pageHeight=if(letter)792 else 842;val bottom=pageHeight-52f
 var pageNo=0;var page:PdfDocument.Page?=null;var y=0f
 fun text(t:String,x:Float,yy:Float,size:Float=11f,bold:Boolean=false,color:Int=ink){paint.color=color;paint.textSize=size;paint.typeface=if(bold)Typeface.DEFAULT_BOLD else Typeface.DEFAULT;page!!.canvas.drawText(t,x,yy,paint)}
 fun line(x:Float,yy:Float,x2:Float){paint.color=rule;paint.strokeWidth=0.7f;page!!.canvas.drawLine(x,yy,x2,yy,paint)}
 fun next(){page?.let{doc.finishPage(it)};page=doc.startPage(PdfDocument.PageInfo.Builder(pageWidth,pageHeight,++pageNo).create());page!!.canvas.drawColor(Color.WHITE);text(reportAppName(s),36f,31f,14f,true,accent);line(36f,40f,559f);text(reportLabel(s,"Health data report · not medical advice","健康数据报告 · 不构成医疗建议","健康資料報告 · 不構成醫療建議","健康データ報告 · 医療助言ではありません","건강 데이터 보고서 · 의학적 조언 아님","Gesundheitsbericht · keine medizinische Beratung"),36f,pageHeight-25f,9f,false,muted);text("$pageNo",543f,pageHeight-25f,9f,false,muted);y=63f}
 fun need(h:Float){if(y+h>bottom)next()}
 fun paragraph(line:String,size:Float=11f,color:Int=ink){paint.textSize=size;paint.typeface=Typeface.DEFAULT;wrapped(line,paint,523f).forEach{part->need(size+5);text(part,36f,y,size,false,color);y+=size+5}}
 next()
 text(reportLabel(s,"Health report","健康报告","健康報告","健康レポート","건강 보고서","Gesundheitsbericht"),36f,y,25f,true);y+=32f
 paragraph("${reportDate(s,s.config.from)} – ${reportDate(s,s.config.to)} · ${s.zone.id}",11f,muted)
 paragraph("${s.metrics.size} "+reportLabel(s,"metrics","项指标","項指標","指標","개 지표","Messwerte")+" · ${s.rows.size} "+reportLabel(s,"measurements","条记录","筆記錄","件の記録","개 기록","Messungen"),12f)
 if(s.coverage.isNotBlank())paragraph(reportCoverage(s),10f,muted)
 if(s.config.compact)paragraph(reportLabel(s,"High-frequency summaries","高频数据摘要","高頻資料摘要","高頻度データの要約","고빈도 데이터 요약","Häufige Daten zusammenfassen"),10f,muted)
 y+=14
 fun tableHeader(){need(33f);paint.color=Color.rgb(243,245,247);page!!.canvas.drawRect(36f,y-13,559f,y+9,paint)
 text(reportLabel(s,"Metric","指标","指標","指標","지표","Messwert"),42f,y,10f,true);text(reportLabel(s,"Latest","最新","最新","最新値","최근 값","Letzter Wert"),225f,y,10f,true);text(reportLabel(s,"Date","日期","日期","日付","날짜","Datum"),385f,y,10f,true);text("Δ",487f,y,10f,true);text("n",536f,y,10f,true);y+=25}
 tableHeader()
 val grouped=s.rows.groupBy{it.metric.id}.values
 grouped.forEach{rs->if(y>bottom-15f){next();tableHeader()};val r=rs.last();paint.textSize=10f;val name=wrapped(r.metric.title,paint,170f).take(2);val value=wrapped(valText(r,s),paint,151f).take(2);val h=maxOf(name.size,value.size)*13f+10
 name.forEachIndexed{i,v->text(v,42f,y+i*13,10f,true)};value.forEachIndexed{i,v->text(v,225f,y+i*13,10f)};text(reportDate(s,Instant.ofEpochMilli(r.row.time).atZone(s.zone).toLocalDate()),385f,y,10f);val previous=rs.dropLast(1).lastOrNull{it.source==r.source && it.aggregation==r.aggregation && it.row.secondary==null && r.row.secondary==null && it.condition==r.condition};text(previous?.let{reportNumber(r.row.value-it.row.value,s)}?:"–",487f,y,10f);text(rs.size.toString(),536f,y,10f);line(36f,y+h-8,559f);y+=h}
 grouped.forEach{rs->
 need(70f);y+=16f;text(rs.first().metric.title,36f,y,17f,true,accent);y+=21f
 if(s.config.statistics)rs.groupBy{it.source to it.aggregation}.forEach{(key,g)->val v=g.map{it.row.value};val sum=g.first().metric.aggregation=="sum"
 val source=visualSource(g.first(),s)
 val statistic=if(sum)reportLabel(s,"Total","合计","合計","合計","합계","Summe")+" "+reportNumber(v.sum(),s)else "${reportWord(s,"minimum")} ${reportNumber(v.minOrNull()!!,s)} · ${reportWord(s,"maximum")} ${reportNumber(v.maxOrNull()!!,s)} · ${reportWord(s,"mean")} ${reportNumber(v.average(),s)}"
 val second=g.mapNotNull{r->r.row.secondary?.let{it*(r.metric.factors[r.row.unit]?:1.0)}}
 paragraph("$source | n=${g.size} | $statistic ${localizedUnit(g.first().metric.unit,reportLocaleCode(s),g.first().metric.isCustom)}"+if(second.isNotEmpty())" · ${reportWord(s,"second_mean")} ${reportNumber(second.average(),s)}"else "",10f,muted)}
 if(s.config.trend)rs.groupBy{Triple(it.source,it.aggregation,it.condition)}.values.filter{it.size>=2}.forEach{g->
 val derived=reportTrendSeries(g,s);if(derived.points.isNotEmpty()){need(178f);paragraph(visualSource(g.first(),s)+(g.first().condition?.let{" · "+reportWord(s,it)}?:"")+" · "+reportTrendLabel(s,derived),10f,muted);drawTrend(page!!.canvas,derived,65f,y+5,475f,100f,accent,s);y+=143}}
 val (show,compact)=compactReportRows(rs,s);compact.forEach{paragraph(it,10f)}
 show.forEach{r->
 need(45f)
 val date=reportDateTime(s,Instant.ofEpochMilli(r.row.time))
 paint.textSize=10f;paint.typeface=Typeface.DEFAULT
 val dates=wrapped(date,paint,172f)
 dates.forEachIndexed{i,v->text(v,42f,y+i*14,10f,false,muted)}
 paint.textSize=11f;paint.typeface=Typeface.DEFAULT
 val parts=wrapped(valText(r,s),paint,180f)
 parts.forEachIndexed{i,v->text(v,222f,y+i*14,11f,true)}
 val context=(r.condition?.let{reportWord(s,it)+" · "}?:"")+visualSource(r,s)
 paint.textSize=10f;paint.typeface=Typeface.DEFAULT
 val ctx=wrapped(context,paint,145f)
 ctx.forEachIndexed{i,v->text(v,411f,y+i*14,10f,false,muted)}
 y+=maxOf(dates.size,parts.size,ctx.size)*14+8
 if(s.config.notes && !r.row.isHealthReading() && r.row.note.isNotBlank())paragraph(r.row.note,10f,muted)
 line(36f,y-5f,559f)
 }

 }
 page?.let{doc.finishPage(it)};f.outputStream().use(doc::writeTo)
 }finally{doc.close()}
}
private fun drawTrend(c:Canvas,series:ReportTrendSeries,left:Float,top:Float,w:Float,h:Float,color:Int,s:ReportSnapshot){
 val points=series.points
 if(points.isEmpty())return
 val values=points.flatMap{listOfNotNull(it.value,it.secondary)+(if(series.policy=="sum")emptyList()else listOf(it.low,it.high))}
 val min=values.minOrNull()!!;val max=values.maxOrNull()!!
 val start=series.start;val end=series.end
 val p=Paint(Paint.ANTI_ALIAS_FLAG);p.color=Color.rgb(175,180,187);p.strokeWidth=1f;c.drawLine(left,top,left,top+h,p);c.drawLine(left,top+h,left+w,top+h,p)
 p.textSize=if(w>500f)12f else 11f;c.drawText(reportNumber(max,s),left,top-3,p);c.drawText(reportNumber(min,s),left,top+h-3,p)
 val firstDate=Instant.ofEpochMilli(start).atZone(s.zone);val lastDate=Instant.ofEpochMilli(end-1).atZone(s.zone)
 val same=firstDate.toLocalDate()==lastDate.toLocalDate()
 fun axis(t:ZonedDateTime)=when(series.bin){ReportTrendBin.HOUR->if(same)t.toLocalTime().toString().take(5)else t.toLocalDate().toString().drop(5)+" "+t.toLocalTime().toString().take(5);else->t.toLocalDate().toString()}
 c.drawText(axis(firstDate),left,top+h+12,p);val last=axis(lastDate);c.drawText(last,left+w-p.measureText(last),top+h+12,p)
 fun x(b:ReportTrendPoint)=left+((b.start+(b.end-b.start)/2-start).toDouble()/(end-start).coerceAtLeast(1)).toFloat()*w
 fun y(v:Double)=top+h-(if(max==min)0.5 else (v-min)/(max-min)).toFloat()*h
 if(series.policy!="sum"){
  p.color=(color and 0x00ffffff) or 0x60000000;p.strokeWidth=1.5f
  points.filter{it.count>1 && it.low!=it.high}.forEach{b->c.drawLine(x(b),y(b.low),x(b),y(b.high),p)}
 }
 fun plotted(second:Boolean,ink:Int){val path=Path();var previous:ReportTrendPoint?=null
 points.forEach{b->val value=if(second)b.secondary else b.value
 if(value!=null){val x=x(b);val y=y(value);p.style=Paint.Style.FILL;p.color=ink;c.drawCircle(x,y,2.5f,p)
 if(previous?.end==b.start)path.lineTo(x,y)else path.moveTo(x,y);previous=b}else previous=null}
 p.color=ink;p.style=Paint.Style.STROKE;p.strokeWidth=2f;c.drawPath(path,p);p.style=Paint.Style.FILL}
 plotted(false,color);if(points.any{it.secondary!=null})plotted(true,Color.rgb(51,122,198))
}
/** Actual pixel budget, not a restriction on the number of selected metrics. */
internal const val REPORT_PNG_MAX_HEIGHT=6250
internal class ReportPngMemoryLimit(val actual:Int):IllegalStateException()
internal fun reportPngDimensions(populated:Int,square:Boolean):Pair<Int,Int>{
 require(populated>0)
 return 1200 to if(square)1200 else (245+populated*200).coerceAtLeast(650)
}
internal fun pngPageCapacity(square:Boolean,available:Long):Int {
 val pixels=(available-8L*1024*1024).coerceAtLeast(0)/4L/2L // reserve half for UI, compression and transient objects
 val height=minOf(REPORT_PNG_MAX_HEIGHT.toLong(),pixels/1200L).toInt()
 return if(square){if(height>=1200)5 else 0}else if(height>=650)(height-245)/200 else 0
}
private fun currentImageBudget():Long=Runtime.getRuntime().run{maxMemory()-(totalMemory()-freeMemory())}
internal fun pngReportPages(s:ReportSnapshot,available:Long=currentImageBudget()):List<List<List<ReportRow>>> {
 val groups=s.rows.groupBy{it.metric.id}.values.toList()
 val capacity=pngPageCapacity(s.config.square,available)
 if(capacity<1)throw ReportPngMemoryLimit(groups.size)
 return groups.chunked(capacity)
}
internal fun reportOutputFiles(file:File):List<File> = if(file.isDirectory)file.listFiles()?.filter{it.isFile&&it.extension=="png"}?.sortedBy{it.name}.orEmpty() else listOf(file)
private fun png(s:ReportSnapshot,f:File,groups:List<List<ReportRow>>,page:Int=1,total:Int=1){
 val (width,height)=reportPngDimensions(groups.size,s.config.square)
 val available=currentImageBudget()
 if(available<width.toLong()*height*4L+8L*1024*1024)throw ReportPngMemoryLimit(groups.size)
 val b=try{Bitmap.createBitmap(width,height,Bitmap.Config.ARGB_8888)}catch(_:OutOfMemoryError){throw ReportPngMemoryLimit(groups.size)}
 try{
 val c=Canvas(b)
 val fg=if(s.config.dark)Color.WHITE else Color.BLACK;c.drawColor(if(s.config.dark)Color.rgb(24,24,28)else Color.WHITE)
 val p=Paint(Paint.ANTI_ALIAS_FLAG).apply{color=fg;textSize=50f;typeface=Typeface.DEFAULT_BOLD}
 c.drawText(reportAppName(s),55f,85f,p);p.textSize=28f;c.drawText("${reportDate(s,s.config.from)} – ${reportDate(s,s.config.to)}",55f,135f,p)
 if(total>1){val number=reportLabel(s,"Page $page / $total","第 $page / $total 页","第 $page / $total 頁","$page / $total ページ","$page / $total 페이지","Seite $page / $total");p.textSize=24f;c.drawText(number,1145f-p.measureText(number),85f,p)}
 val step=if(s.config.square)minOf(300f,(height-185f)/groups.size)else 200f
 groups.forEachIndexed{i,rs->val y=200f+i*step;p.textSize=35f;p.color=if(s.config.dark)Color.rgb(44,44,50)else Color.rgb(245,246,249);c.drawRoundRect(30f,y-42,1170f,y+step-62,23f,23f,p);p.color=fg
 val title=wrapped(rs.last().metric.title,p,640f).first();c.drawText(title,55f,y,p);p.textSize=45f;c.drawText(wrapped(valText(rs.last(),s),p,640f).first(),55f,y+52,p);p.textSize=22f;c.drawText(reportDate(s,Instant.ofEpochMilli(rs.last().row.time).atZone(s.zone).toLocalDate())+" · "+reportWord(s,"records")+": "+rs.size,55f,y+85,p);if(s.config.trend && rs.size>=2)rs.filter{it.source==rs.last().source && it.aggregation==rs.last().aggregation && it.condition==rs.last().condition}.takeIf{it.size>=2}?.let{series->
 val derived=reportTrendSeries(series,s)
 drawTrend(c,derived,705f,y-10,420f,90f,Color.rgb(255,113,20),s)
 p.textSize=17f;p.color=fg;wrapped(reportTrendLabel(s,derived),p,440f).take(2).forEachIndexed{i,line->c.drawText(line,705f,y+108+i*17,p)}
 }
 else if(rs.size==1){p.color=if(s.config.dark)Color.rgb(190,194,199)else Color.rgb(100,107,116);p.textSize=22f;val hint=reportLabel(s,"One measurement","单次记录","單次記錄","1 件の記録","기록 1개","Eine Messung");c.drawText(hint,1120f-p.measureText(hint),y+50,p)}
 p.color=fg}
 val overview=reportLabel(s,"Overview & trends only","仅总览和趋势","僅總覽與趨勢","概要と推移のみ","개요 및 추세만","Nur Übersicht & Verlauf")
 p.textSize=20f;p.color=fg;c.drawText(overview,55f,height-35f,p)
 f.outputStream().use{if(!b.compress(Bitmap.CompressFormat.PNG,100,it))throw java.io.IOException("PNG compression failed")}
 }finally{b.recycle()}
}
internal fun generateReport(s:ReportSnapshot,file:File){
 require(s.rows.isNotEmpty());require(!s.config.to.isBefore(s.config.from))
 try{when(s.config.kind){
 ReportKind.JSON->file.bufferedWriter(Charsets.UTF_8,65536).use{writeReportJson(s,it)}
 ReportKind.CSV->file.bufferedWriter(Charsets.UTF_8,65536).use{out->
  out.write("\uFEFF")
  val records=if(s.config.wide)localizedTabularSequence(s,reportWideCellSequence(s))else reportCellSequence(s)
  for(row in records){row.forEachIndexed{i,v->if(i>0)out.write(",");out.write(when(v){null->"";is Number->v.toString();else->quoted(guard(v.toString()))})};out.write("\r\n")}
 }
 ReportKind.MARKDOWN->file.bufferedWriter(Charsets.UTF_8,65536).use{writeReportMarkdown(s,it)}
 ReportKind.XLSX->xlsx(s,file)
 ReportKind.PDF->pdf(s,file)
 ReportKind.PNG->{
  val groups=s.rows.groupBy{it.metric.id}.values.toList()
  var capacity=pngPageCapacity(s.config.square,currentImageBudget())
  if(capacity<1)throw ReportPngMemoryLimit(groups.size)
  while(true){
   val pages=groups.chunked(capacity)
   try{
    if(pages.size==1)png(s,file,pages.single()) else {
     if(!file.mkdir())throw java.io.IOException("Cannot create image report directory")
     val digits=pages.size.toString().length.coerceAtLeast(2)
     for((idx,page) in pages.withIndex()) {
      val part=(idx+1).toString().padStart(digits,'0')
      png(s,File(file,"${file.nameWithoutExtension}-$part.png"),page,idx+1,pages.size)
     }
    }
    break
   }catch(e:ReportPngMemoryLimit){
    file.deleteRecursively()
    if(capacity==1 || s.config.square)throw ReportPngMemoryLimit(groups.size)
    // Actual headroom can change while the report is generated. Retry at a smaller
    // pixel budget with a fresh numbered set; never omit cards or leave partial output.
    capacity=(capacity/2).coerceAtLeast(1)
   }
  }
 }
 }}catch(e:Exception){if(file.exists())file.deleteRecursively();throw e}
}

internal fun localizedReportMetrics(context:Context,metrics:List<Metric>,locale:Locale):List<Metric>{
 val code=if(locale.language=="zh") if(locale.script=="Hant"||locale.country in listOf("TW","HK","MO"))"zh-Hant"else "zh-Hans" else locale.language
 val translations=JSONObject(context.assets.open("translations.json").bufferedReader().use{it.readText()}).optJSONObject(code)
 val a=JSONArray(context.assets.open("v1.json").bufferedReader().use{it.readText()})
 val lookup=(0 until a.length()).associate{val o=a.getJSONObject(it);o.getString("id") to o}
 fun localized(values:JSONArray):String=when(code){"zh-Hans"->values.getString(0);"zh-Hant"->values.getString(1);else->translations?.optString(values.getString(2),values.getString(2))?:values.getString(2)}
 return metrics.map{m->lookup[m.id]?.let{m.copy(title=localized(it.getJSONArray("name")),group=localized(it.getJSONArray("group")),fieldLabels=m.fields.map{key->lookup[key]?.getJSONArray("name")?.let(::localized)?:key})}?:m}
}

internal fun selectedReportLocale(context:Context,c:ReportConfig):Locale = Locale.forLanguageTag(c.locale.ifBlank{currentHealthMoreLanguage()}).takeIf{it.language.isNotBlank()}?:context.resources.configuration.locales[0]
