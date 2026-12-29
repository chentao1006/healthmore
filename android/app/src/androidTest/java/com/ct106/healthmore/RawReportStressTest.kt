package com.ct106.healthmore

import android.os.Build
import android.os.SystemClock
import android.util.JsonReader
import android.util.Xml
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.xmlpull.v1.XmlPullParser
import java.io.File
import java.io.Reader
import java.time.*
import java.util.Locale
import java.util.UUID
import java.util.zip.ZipFile

@RunWith(AndroidJUnit4::class)
class RawReportStressTest {
 private val ctx=InstrumentationRegistry.getInstrumentation().targetContext
 /** RFC4180 records including quoted line breaks; no file-wide load. */
 private fun countCsv(reader:Reader):Int{
  var count=0;var quoted=false;var previous=0
  val buffer=CharArray(65536)
  while(true){
   val n=reader.read(buffer);if(n<0)break
   for(i in 0 until n){val ch=buffer[i]
    if(ch=='"')quoted=!quoted
    if(ch=='\n' && previous==13 && !quoted)count++
    previous=ch.code
   }
  }
  assertFalse("unterminated CSV string",quoted)
  return count
 }
 private fun readJson(file:File,first:String,last:String,expected:Int):Int{
  var count=0;var schema=0;var format=""
  JsonReader(file.bufferedReader(Charsets.UTF_8,65536)).use{j->
   j.beginObject()
   while(j.hasNext())when(j.nextName()){
    "schema_version"->schema=j.nextInt()
    "format"->format=j.nextString()
    "measurements"->{j.beginArray();while(j.hasNext()){
     var id="";var note:String?=null;var unit="";var value=Double.NaN
     j.beginObject();while(j.hasNext())when(j.nextName()){
      "id"->id=j.nextString();"note"->note=j.nextString();"unit"->unit=j.nextString();"value"->value=j.nextDouble();else->j.skipValue()
     };j.endObject();count++
     if(count==1){assertEquals(first,id);assertEquals("=synthetic, quote \"line\"\nnext",note)}
     if(count==expected)assertEquals(last,id)
     assertTrue(unit.isNotEmpty()&&value.isFinite())
    };j.endArray()}
    else->j.skipValue()
   }
   j.endObject()
  }
  assertEquals(1,schema);assertEquals("healthmore.export",format);return count
 }
 private fun worksheetRows(z:ZipFile,path:String,firstId:String?=null,lastId:String?=null,expected:Int=0):Int{
  var count=0;var currentId="";var idCell=false
  z.getInputStream(z.getEntry(path)).use{input->
   val parser=Xml.newPullParser();parser.setInput(input,"UTF-8")
   while(parser.eventType!=XmlPullParser.END_DOCUMENT){
    if(parser.eventType==XmlPullParser.START_TAG)when(parser.name){
     "row"->{count++;currentId=""}
     "c"->idCell=parser.getAttributeValue(null,"r")=="A$count"
     "t"->if(idCell)currentId=parser.nextText()
    }
    if(parser.eventType==XmlPullParser.END_TAG&&parser.name=="row"){
     if(firstId!=null&&count==2)assertEquals(firstId,currentId)
     if(lastId!=null&&count==expected)assertEquals(lastId,currentId)
    }
    parser.next()
   }
  }
  return count
 }
 @Test fun fullRaw216777NoTruncation(){
  if(InstrumentationRegistry.getArguments().getString("largeRaw")!="yes")return
  require(Build.FINGERPRINT.contains("generic")||Build.HARDWARE=="ranchu")
  val zone=ZoneId.of("Asia/Shanghai");val first=LocalDate.of(2026,1,1);val last=LocalDate.of(2026,12,31)
  val start=first.atStartOfDay(zone).toInstant().toEpochMilli();val end=last.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli()
  val metrics=catalog(ctx);val byId=metrics.associateBy{it.id}
  val count=216777
  val input=List(count){i->
   val m=byId.getValue(when(i%4){0->"UA";1->"HR";2->"BP";else->"GLU"})
   val v=when(m.id){"UA"->320.0+(i%80);"HR"->65.0+i%25;"BP"->115.0+i%18;else->5.0+(i%20)*.1}
   Reading(id=UUID(0,i.toLong()+1).toString(),metric=m.id,raw=v,unit=m.unit,value=v,base=m.unit,time=start+(end-start)*i/count,note=if(i%50000==0)"=synthetic, quote \"line\"\nnext"else "",mealContext=if(m.id=="GLU")"before_meal"else null,secondary=if(m.id=="BP")78.0 else null)
  }
  val cfg=ReportConfig(from=first,to=last,range="thisYear",notes=true,locale="en")
  val snapshot=reportSnapshot(input,metrics,cfg,zone,Locale.ENGLISH)
  assertEquals(count,snapshot.rows.size)
  val out=File(ctx.filesDir,"report-raw-stress").apply{mkdirs()}
  val stats=mutableListOf("raw_rows=$count","metrics=${snapshot.metrics.size}","java_heap_max_bytes=${Runtime.getRuntime().maxMemory()}")
  val firstId=input.first().id;val lastId=input.last().id
  for(kind in listOf(ReportKind.CSV,ReportKind.JSON,ReportKind.XLSX)){
   val f=File(out,"raw-216777.${kind.ext}");val startTime=SystemClock.elapsedRealtime()
   generateReport(snapshot.copy(config=cfg.copy(kind=kind)),f)
   val elapsed=SystemClock.elapsedRealtime()-startTime
   val observed=when(kind){
    ReportKind.CSV->f.bufferedReader(Charsets.UTF_8,65536).use{countCsv(it)-1}
    ReportKind.JSON->readJson(f,firstId,lastId,count)
    ReportKind.XLSX->ZipFile(f).use{z->
     assertEquals(count+1,worksheetRows(z,"xl/worksheets/sheet2.xml"))
     worksheetRows(z,"xl/worksheets/sheet3.xml",firstId,lastId,count+1)-1
    }
    else->error("not a raw format")
   }
   assertEquals(kind.name,count,observed)
   stats+="${kind.ext}_rows=$observed";stats+="${kind.ext}_ms=$elapsed";stats+="${kind.ext}_bytes=${f.length()}"
   File(out,"benchmark.txt").writeText(stats.joinToString("\n"))
  }
 }
 @Test fun pngAutomaticPaginationAndWriteErrorAreDistinct(){
  val chosen=catalog(ctx).filter{displayMetricId(it.id)==it.id}.take(133)
  assertEquals(133,chosen.size)
  val now=System.currentTimeMillis();val date=LocalDate.now()
  val rows=chosen.map{m->Reading(metric=m.id,raw=1.0,unit=m.unit,value=1.0,base=m.unit,time=now,note="",secondary=if(m.fields.isNotEmpty())2.0 else null)}
  val cfg=ReportConfig(ReportKind.PNG,from=date,to=date)
  val output=File(ctx.filesDir,"report-png-pagination").apply{deleteRecursively();mkdirs()}
  val bounds=android.graphics.BitmapFactory.Options().apply{inJustDecodeBounds=true}
  for(count in listOf(1,55,133)) for(square in listOf(false,true)) {
   val snap=reportSnapshot(rows.take(count),chosen,cfg.copy(square=square))
   val pages=pngReportPages(snap,192L*1024*1024)
   val ids=pages.flatten().map{it.first().metric.id}
   assertEquals(count,ids.size);assertEquals(ids.size,ids.distinct().size);assertEquals(snap.metrics.map{it.id}.toSet(),ids.toSet())
   val target=File(output,"${count}-${if(square)"square"else"vertical"}.png")
   generateReport(snap,target)
   val files=reportOutputFiles(target);assertTrue(files.isNotEmpty());assertEquals(count==1,!target.isDirectory)
   var expectedCards=0
   for(file in files){
    assertTrue(file.length()>10);android.graphics.BitmapFactory.decodeFile(file.path,bounds)
    assertEquals(1200,bounds.outWidth);assertTrue(bounds.outHeight<=REPORT_PNG_MAX_HEIGHT)
    if(square)assertEquals(1200,bounds.outHeight)else if(bounds.outHeight>650)expectedCards+=(bounds.outHeight-245)/200
   }
   if(!square && count>1)assertEquals(count,expectedCards)
   android.util.Log.i("ReportPagination","${count} ${square} ${files.size} pages: ${files.map{f->android.graphics.BitmapFactory.decodeFile(f.path,bounds);bounds.outWidth.toString()+"x"+bounds.outHeight}}")
  }
  val missing=File(ctx.cacheDir,"no-parent-"+UUID.randomUUID()+"/report.csv")
  assertTrue(runCatching{generateReport(reportSnapshot(rows,chosen,cfg.copy(kind=ReportKind.CSV)),missing)}.exceptionOrNull() is java.io.IOException)
  assertFalse(missing.exists())
 }
 @Test fun excelCellLimitFailsExplicitlyWithoutPartialFile(){
  val m=catalog(ctx).first{it.id=="UA"}
  val day=LocalDate.now();val row=Reading(metric="UA",raw=370.0,unit=m.unit,value=370.0,base=m.unit,time=System.currentTimeMillis(),note="A".repeat(32_768))
  val cfg=ReportConfig(ReportKind.XLSX,from=day,to=day,notes=true)
  val snap=reportSnapshot(listOf(row),listOf(m),cfg)
  val file=File(ctx.cacheDir,"excel-cell-limit.xlsx")
  assertTrue(runCatching{generateReport(snap,file)}.exceptionOrNull() is ReportFormatLimit)
  assertFalse(file.exists())
  val json=File(ctx.cacheDir,"excel-cell-limit.json")
  generateReport(snap.copy(config=cfg.copy(kind=ReportKind.JSON)),json)
  assertTrue(json.length()>32_768)
  json.delete()
 }
}
