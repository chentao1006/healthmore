package com.ct106.healthmore

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Test
import android.os.SystemClock
import org.junit.Assert.*
import org.junit.runner.RunWith
import org.json.JSONObject
import java.io.File
import java.time.*
import java.util.Locale
import java.util.zip.ZipFile

@RunWith(AndroidJUnit4::class)
class ReportExportTest {
 @Test fun historyAndPresets(){
  val context=InstrumentationRegistry.getInstrumentation().targetContext
  context.getSharedPreferences("report_presets",0).edit().clear().commit()
  val state=ReportPanelState(context)
  val cfg=ReportConfig(kind=ReportKind.JSON,notes=false,ids=setOf("UA"),system=false)
  state.savePreset("Synthetic preset",cfg)
  assertEquals(cfg,ReportPanelState(context).presets.single().second)
  val backup=Archive(emptyList(),emptyList(),Preferences(emptyList(),true,emptyMap(),state.portablePresets()))
  val encrypted=backup.encode(FileKind.BACKUP,"synthetic-passphrase")
  assertEquals("HSET1",encrypted.copyOfRange(0,5).decodeToString())
  val restored=Archive.decode(encrypted,"synthetic-passphrase")
  assertEquals(backup,restored)
  context.getSharedPreferences("report_presets",0).edit().clear().commit()
  val restoredState=ReportPanelState(context);restoredState.restorePortable(restored.settings?.reportPresets)
  assertEquals(cfg,restoredState.presets.single().second)
  restoredState.editPreset("Synthetic preset","Synthetic preset",cfg.copy(notes=true))
  restoredState.restorePortable(restored.settings?.reportPresets)
  assertTrue(restoredState.presets.single().second.notes)
  assertFalse(restoredState.savePreset("Synthetic preset",cfg))
  restoredState.duplicatePreset("Synthetic preset")
  assertEquals("Synthetic preset (2)",restoredState.presets.last().first)
  restoredState.movePreset("Synthetic preset (2)",-1)
  assertEquals("Synthetic preset (2)",restoredState.presets.first().first)
  restoredState.removePreset("Synthetic preset (2)")
  restoredState.openConfig(cfg.copy(system=true,local=false),resolved=false)
  assertFalse(restoredState.config!!.system);assertTrue(restoredState.config!!.local)
  val anchor=LocalDate.of(2026,12,29)
  assertEquals(anchor.plusDays(1).minusMonths(6),cfg.copy(range="sixMonths").resolved(anchor).from)
  for(i in 1..19)restoredState.savePreset("Existing $i",cfg)
  val incoming=org.json.JSONArray().put(org.json.JSONObject().put("name","Additional").put("config",cfg.portable()))
  restoredState.restorePortable(incoming.toString())
  assertEquals(20,restoredState.presets.size)
  assertTrue(restoredState.presets.any{it.first=="Synthetic preset"})
  assertFalse(restoredState.presets.any{it.first=="Additional"})
  val fixture=File(context.filesDir,"report-fixture").apply{mkdirs()}
  File(fixture,"hm-android-presets.healthmore").writeBytes(encrypted)
  assertNull(Archive.decode(Archive(emptyList(),emptyList(),Preferences(emptyList(),true,emptyMap())).encode(FileKind.BACKUP,"synthetic-passphrase"),"synthetic-passphrase").settings?.reportPresets)
  val files=(0..11).map{i->File(state.dir,"fixture-$i.json").apply{writeText("fixture");setLastModified(System.currentTimeMillis()-i*1000)}}
  state.rememberFile(files[0],cfg);state.clean()
  assertEquals(10,state.history.size);assertEquals(cfg,state.originalConfig(files[0]));assertFalse(files.last().exists())
  val renamed=File(state.dir,"renamed.json")
  assertTrue(files[0].renameTo(renamed));state.originalConfig(files[0])?.let{state.rememberFile(renamed,it)};state.removeFile(files[0])
  assertEquals(cfg,state.originalConfig(renamed));assertFalse(files[0].exists())
  val expired=File(state.dir,"expired.json").apply{writeText("old");setLastModified(System.currentTimeMillis()-8*86400000L)}
  state.clean();assertFalse(expired.exists());state.removeFile(renamed)
  state.history.forEach{state.removeFile(it)}
  context.getSharedPreferences("report_presets",0).edit().clear().commit()
 }
 @Test fun crossPlatformPreset(){
  if(InstrumentationRegistry.getArguments().getString("crossPreset")!="yes")return
  val context=InstrumentationRegistry.getInstrumentation().targetContext
  val file=File(context.filesDir,"ios-preset-fixture.healthmore")
  val archive=Archive.decode(file.readBytes(),"synthetic-passphrase")
  val a=org.json.JSONArray(archive.settings!!.reportPresets)
  assertEquals(1,a.length())
  val entry=a.getJSONObject(0)
  assertEquals("Medical sample",entry.getString("name"))
  val cfg=ReportConfig.fromPortable(entry.getJSONObject("config"))
  assertEquals(ReportKind.PDF,cfg.kind);assertEquals("sixMonths",cfg.range);assertEquals("en",cfg.locale)
 }
 @Test fun emptyReportRejected(){
  val context=InstrumentationRegistry.getInstrumentation().targetContext
  val file=File(context.cacheDir,"blank-report.json");file.delete()
  val snap=reportSnapshot(emptyList(),catalog(context),ReportConfig(kind=ReportKind.JSON))
  assertTrue(runCatching{generateReport(snap,file)}.isFailure)
  assertFalse(file.exists())
 }
 @Test fun selectedLocaleActuallyRendersEachHumanFormat(){
  val ctx=InstrumentationRegistry.getInstrumentation().targetContext
  val base=catalog(ctx);val zone=ZoneId.of("Asia/Shanghai")
  val day=LocalDate.of(2026,12,29);val start=day.atStartOfDay(zone).toInstant().toEpochMilli()
  val row=Reading(metric="UA",raw=368.0,unit="μmol/L",value=368.0,base="μmol/L",time=start+3600000,note="original note")
  val out=File(ctx.filesDir,"report-localized").apply{mkdirs()}
  for(tag in listOf("zh-Hans","zh-Hant","en","ja","ko","de","fr","es","it")){
   val locale=Locale.forLanguageTag(tag);val ms=localizedReportMetrics(ctx,base,locale)
   val cfg=ReportConfig(from=day,to=day,locale=tag)
   val snap=reportSnapshot(listOf(row),ms,cfg,zone,locale)
   val brand=when(tag){"zh-Hans"->"衡记";"zh-Hant"->"衡記";else->"HealthMore"}
   assertEquals(brand,reportAppName(snap))
   val markdown=reportMarkdown(snap)
   assertTrue(markdown.startsWith("# $brand"))
   assertTrue(markdown.contains(reportWord(snap,"measured_at")))
   assertTrue(markdown.contains(reportWord(snap,"local")))
   assertTrue(markdown.contains(reportWord(snap,"disclaimer")))
   assertFalse(markdown.contains("original note"))
   for(kind in listOf(ReportKind.PDF,ReportKind.PNG,ReportKind.MARKDOWN,ReportKind.XLSX,ReportKind.CSV,ReportKind.JSON)){
    val file=File(out,"$tag.${kind.ext}")
    generateReport(snap.copy(config=cfg.copy(kind=kind)),file)
    assertTrue(file.length()>10)
    when(kind){
     ReportKind.PDF->android.os.ParcelFileDescriptor.open(file,android.os.ParcelFileDescriptor.MODE_READ_ONLY).use{fd->android.graphics.pdf.PdfRenderer(fd).use{assertTrue(it.pageCount>0)}}
     ReportKind.PNG->assertNotNull(android.graphics.BitmapFactory.decodeFile(file.path))
     ReportKind.XLSX->ZipFile(file).use{z->
       val workbook=z.getInputStream(z.getEntry("xl/workbook.xml")).bufferedReader().readText()
       val worksheet=z.getInputStream(z.getEntry("xl/worksheets/sheet3.xml")).bufferedReader().readText()
       assertTrue(workbook.contains(brand));assertTrue(workbook.contains(reportWord(snap,"summary")))
       assertTrue(worksheet.contains(reportWord(snap,"measured_at")));assertTrue(worksheet.contains(reportWord(snap,"local")))
     }
     ReportKind.CSV->assertTrue(file.readText().startsWith("\uFEFF"+34.toChar()+"record_id"+34.toChar()+","+34.toChar()+"metric_id"+34.toChar()))
     ReportKind.JSON->{val j=JSONObject(file.readText());assertEquals("healthmore.export",j.getString("format"));assertEquals("μmol/L",j.getJSONArray("measurements").getJSONObject(0).getString("unit"))}
     else->Unit
    }
   }
  }
 }
 @Test fun largeAnnualReportUsesBoundedAdaptiveTrend(){
  val ctx=InstrumentationRegistry.getInstrumentation().targetContext
  val locale=Locale.forLanguageTag("zh-Hans");val zone=ZoneId.of("Asia/Shanghai")
  val ms=localizedReportMetrics(ctx,catalog(ctx),locale);val m=ms.first{it.id=="HR"}
  val first=LocalDate.of(2026,1,1);val last=LocalDate.of(2026,12,31)
  val start=first.atStartOfDay(zone).toInstant().toEpochMilli();val end=last.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli()
  val count=55663
  val rows=List(count){i->val value=65.0+(i%25);Reading(metric=m.id,raw=value,unit=m.unit,value=value,base=m.unit,time=start+(end-start)*i/count,note="")}
  val cfg=ReportConfig(from=first,to=last,range="thisYear",compact=true)
  val snap=reportSnapshot(rows,ms,cfg,zone,locale)
  val trendStart=SystemClock.elapsedRealtime()
  val trend=reportTrendSeries(snap.rows,snap)
  val trendMillis=SystemClock.elapsedRealtime()-trendStart
  assertEquals(ReportTrendBin.MONTH,trend.bin);assertEquals(12,trend.points.size);assertEquals(count,trend.points.sumOf{it.count})
  assertEquals(count,snap.rows.size);assertEquals(count+1,reportCells(snap).size)
  assertTrue(trend.points.all{it.low<=it.value&&it.value<=it.high})
  val gaps=reportTrendSeries(snap.rows.filter{Instant.ofEpochMilli(it.row.time).atZone(zone).monthValue!=4},snap)
  assertEquals(11,gaps.points.size);assertTrue(gaps.points.zipWithNext().any{(a,b)->a.end!=b.start})
  val old=rows.take(1).map{it.copy(time=LocalDate.of(1900,1,1).atStartOfDay(zone).toInstant().toEpochMilli())}
  val all=reportSnapshot(old+rows.takeLast(1),ms,cfg.copy(from=LocalDate.of(1900,1,1),range="all"),zone,locale)
  assertTrue(reportTrendSeries(all.rows,all).points.size<=60)
  val out=File(ctx.filesDir,"report-density").apply{mkdirs()}
  val timings=mutableListOf("raw_rows=$count","chart_points=${trend.points.size}","trend_ms=$trendMillis","locale=zh-Hans","compact=true")
  for(kind in listOf(ReportKind.PDF,ReportKind.PNG)){
   val file=File(out,"annual-55663.${kind.ext}");val created=SystemClock.elapsedRealtime();generateReport(snap.copy(config=cfg.copy(kind=kind)),file);val elapsed=SystemClock.elapsedRealtime()-created
   assertTrue(file.length()>100);timings+="${kind.ext}_ms=$elapsed";timings+="${kind.ext}_bytes=${file.length()}"
   if(kind==ReportKind.PNG)assertNotNull(android.graphics.BitmapFactory.decodeFile(file.path))
  }
  File(out,"benchmark.txt").writeText(timings.joinToString("\n"))
 }
 @Test fun annualMarkdownContainsEveryRecordEvenForLegacyCompactPreset(){
  val ctx=InstrumentationRegistry.getInstrumentation().targetContext
  val zone=ZoneId.of("Asia/Shanghai");val first=LocalDate.of(2026,1,1);val last=LocalDate.of(2026,12,31)
  val start=first.atStartOfDay(zone).toInstant().toEpochMilli();val end=last.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli()
  val metrics=catalog(ctx);val hr=metrics.first{it.id=="HR"};val ua=metrics.first{it.id=="UA"}
  // Three high-frequency readings each day exercise the old opt-in summary path,
  // including legacy Markdown presets carrying compact=true. Unique timestamps
  // allow every original row to be counted independently.
  val daily=List(365){i->Reading(metric=ua.id,raw=1.0+i,unit=ua.unit,value=1.0+i,base=ua.unit,time=start+i*86400000L,note="annual-fixture-$i")}
  val high=List(365*3){i->Reading(metric=hr.id,raw=60.0+i%5,unit=hr.unit,value=60.0+i%5,base=hr.unit,time=start+(i/3)*86400000L+(i%3)*60000L,note="")}
  val outside=listOf(daily.first().copy(id=java.util.UUID.randomUUID().toString(),time=start-1,note="outside-before"),daily.first().copy(id=java.util.UUID.randomUUID().toString(),time=end,note="outside-after"))
  val all=daily+high+outside
  val cfg=ReportConfig(kind=ReportKind.MARKDOWN,from=first,to=last,range="thisYear",compact=true)
  val snap=reportSnapshot(all,metrics,cfg,zone,Locale.ENGLISH)
  assertEquals(1460,snap.rows.size)
  assertEquals(start,snap.rows.first().row.time)
  assertTrue(snap.rows.last().row.time<end)
  val f=File(ctx.cacheDir,"full-annual-test.md")
  try{generateReport(snap,f);assertEquals(snap.rows.size,f.useLines{lines->lines.count{it.startsWith("| 202")}})}finally{f.delete()}
  val withNotes=snap.copy(config=cfg.copy(notes=true))
  val content=reportMarkdown(withNotes)
  assertEquals(365,content.lineSequence().count{it.contains("annual-fixture-")})
  assertFalse(content.contains("outside-before"));assertFalse(content.contains("outside-after"))
  val selected=reportSnapshot(all,metrics,cfg.copy(ids=setOf("UA")),zone,Locale.ENGLISH)
  assertEquals(365,selected.rows.size)
 }
 @Test fun generateAllFormats(){
  val context=InstrumentationRegistry.getInstrumentation().targetContext
  val ms=catalog(context)
  val m=ms.associateBy{it.id}
  val time=Instant.parse("2026-12-28T16:00:00Z").toEpochMilli()
  fun reading(id:String,key:String,value:Double,unit:String,t:Long=time,second:Double?=null,condition:String?=null):Reading{
   val metric=m.getValue(key)
   return Reading(id,key,value,unit,value*metric.factors.getValue(unit),metric.unit,t,"=secret, \"quoted\"\nsecond",condition,second)
  }
  val rows=listOf(reading("00000000-0000-4000-8000-000000000001","UA",6.2,"mg/dL",time-1000),
   reading("00000000-0000-4000-8000-000000000002","UA",370.0,m.getValue("UA").unit),
   reading("00000000-0000-4000-8000-000000000003","UA",370.0,m.getValue("UA").unit),
   reading("00000000-0000-4000-8000-000000000004","GLU",100.0,"mg/dL",time+3600000,condition="before_meal"),
   reading("00000000-0000-4000-8000-000000000005","BP",125.0,"mmHg",time+3660000,78.0),
   reading("00000000-0000-4000-8000-000000000007","steps",100.0,"steps",time+7200000),
   reading("health-connect:steps:day:2026-12-29","steps",1200.0,"steps",time))
  val zone=ZoneId.of("Asia/Shanghai");val d=LocalDate.of(2026,12,29)
  val snap=reportSnapshot(rows,ms,ReportConfig(from=d,to=d),zone,Locale.ENGLISH)
  assertEquals(5,snap.rows.size)
  val both=reportSnapshot(rows,ms,ReportConfig(from=d.minusDays(1),to=d),zone,Locale.ENGLISH)
  assertEquals(6,both.rows.size)
  val system=reportSnapshot(rows,ms,ReportConfig(from=d,to=d,system=true),zone,Locale.ENGLISH)
  assertEquals(1,system.rows.count{it.source=="health_connect" && it.aggregation=="daily_total"})
  for(interval in listOf("day","week","month")){
   val wide=reportWideCells(system.copy(config=system.config.copy(wide=true,wideInterval=interval)))
   assertEquals("period_start",wide.first().first())
   val steps=wide.first().indexOfFirst{it.toString().startsWith("Steps (")}
   assertTrue(steps>=0)
   assertTrue(wide.drop(1).any{it[2]=="local" && it[steps]==100.0})
   assertTrue(wide.drop(1).any{it[2]=="health_connect" && it[steps]==1200.0})
   assertFalse(wide.drop(1).any{it[steps]==1300.0})
  }
  val out=File(context.filesDir,"report-fixture").apply{mkdirs()}
  for(kind in ReportKind.entries){
   val f=File(out,"hm-android.${kind.ext}");generateReport(both.copy(config=both.config.copy(kind=kind)),f)
   assertTrue(kind.name,f.length()>20)
   when(kind){
    ReportKind.PDF->assertTrue(f.inputStream().use{String(it.readNBytes(4))}=="%PDF")
    ReportKind.JSON->{val j=JSONObject(f.readText());assertEquals(6,j.getJSONArray("measurements").length());assertFalse(f.readText().contains("secret"))}
    ReportKind.CSV->assertTrue(f.readText().startsWith("\uFEFFrecord_id") || f.readText().startsWith("\uFEFF\"record_id\""))
    ReportKind.XLSX->ZipFile(f).use{assertNotNull(it.getEntry("xl/workbook.xml"))}
    ReportKind.PNG->assertNotNull(android.graphics.BitmapFactory.decodeFile(f.path))
    ReportKind.MARKDOWN->assertFalse(f.readText().contains("secret"))
   }
  }
  val letter=File(out,"hm-android-letter.pdf");generateReport(both.copy(config=both.config.copy(kind=ReportKind.PDF,paper="Letter")),letter)
  android.os.ParcelFileDescriptor.open(letter,android.os.ParcelFileDescriptor.MODE_READ_ONLY).use{fd->android.graphics.pdf.PdfRenderer(fd).use{r->r.openPage(0).use{page->assertEquals(612,page.width);assertEquals(792,page.height)}}}
  val notes=File(out,"hm-android-notes.csv");generateReport(both.copy(config=both.config.copy(kind=ReportKind.CSV,notes=true)),notes)
  assertTrue(notes.readText().contains("'=secret"))
 }
}
