package com.ct106.healthmore

import android.content.Intent
import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import android.view.accessibility.AccessibilityNodeInfo
import androidx.room.Room
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith

/** Real native UI regression, only the explicitly isolated synthetic emulator. */
@RunWith(AndroidJUnit4::class)
class FullUiRegressionTest {
 private val inst=InstrumentationRegistry.getInstrumentation()
 private val ctx=inst.targetContext
 private val ui=inst.uiAutomation
 private fun nodes():List<AccessibilityNodeInfo>{
  fun walk(n:AccessibilityNodeInfo):List<AccessibilityNodeInfo> = listOf(n)+(0 until n.childCount).flatMap{n.getChild(it)?.let(::walk).orEmpty()}
  return ui.rootInActiveWindow?.let(::walk).orEmpty()
 }
 private fun bounds(n:AccessibilityNodeInfo)=Rect().apply{n.getBoundsInScreen(this)}
 private fun matches(s:String)=nodes().filter{it.isVisibleToUser && !it.isEditable && !bounds(it).isEmpty && (it.text?.toString()==s||it.contentDescription?.toString()==s)}
 private fun waitNode(predicate:(AccessibilityNodeInfo)->Boolean):AccessibilityNodeInfo{
  val end=SystemClock.uptimeMillis()+6500
  do{nodes().firstOrNull{it.isVisibleToUser && predicate(it)}?.let{return it};SystemClock.sleep(200)}while(SystemClock.uptimeMillis()<end)
  error("Expected control not found; visible: "+nodes().mapNotNull{it.text?.toString()?:it.contentDescription?.toString()}.take(30))
 }
 private fun touch(x:Float,y:Float){
  val now=SystemClock.uptimeMillis()
  for(action in listOf(MotionEvent.ACTION_DOWN,MotionEvent.ACTION_UP)){MotionEvent.obtain(now,SystemClock.uptimeMillis(),action,x,y,0).apply{source=InputDevice.SOURCE_TOUCHSCREEN;ui.injectInputEvent(this,true);recycle()}}
  SystemClock.sleep(350)
 }
 private fun tap(s:String,bottom:Boolean=false){
  waitNode{it.text?.toString()==s||it.contentDescription?.toString()==s}
  val n=if(bottom)matches(s).maxBy{bounds(it).centerY()}else matches(s).first()
  var p:AccessibilityNodeInfo?=n
  repeat(5){val current=p?:return@repeat;if(current.isClickable && current.performAction(AccessibilityNodeInfo.ACTION_CLICK)){SystemClock.sleep(500);return};p=current.parent}
  val b=bounds(n);touch(b.centerX().toFloat(),b.centerY().toFloat())
 }
 private fun input(value:String,index:Int=0){
  waitNode{it.isEditable}
  val field=nodes().filter{it.isEditable && it.isVisibleToUser}.getOrElse(index){error("No editable field $index")}
  assertTrue(field.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT,Bundle().apply{putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,value)}))
  SystemClock.sleep(400)
 }
 private fun swipe(up:Boolean){
  val screenshot=ui.takeScreenshot()?:error("No screenshot")
  val x=screenshot.width*.52f;val high=screenshot.height*.24f;val low=screenshot.height*.75f;screenshot.recycle()
  val start=if(up)low else high;val end=if(up)high else low;val now=SystemClock.uptimeMillis()
  for(i in 0..14){val action=when(i){0->MotionEvent.ACTION_DOWN;14->MotionEvent.ACTION_UP;else->MotionEvent.ACTION_MOVE}
   MotionEvent.obtain(now,SystemClock.uptimeMillis(),action,x,start+(end-start)*i/14,0).apply{source=InputDevice.SOURCE_TOUCHSCREEN;ui.injectInputEvent(this,true);recycle()};SystemClock.sleep(20)}
  SystemClock.sleep(500)
 }
 private fun chartSwipe(older:Boolean){
  val chart=waitNode{it.contentDescription?.toString()?.startsWith("History chart") == true}
  val b=bounds(chart);val y=b.centerY().toFloat()
  val left=b.left+b.width()*.18f;val right=b.left+b.width()*.82f
  val start=if(older)left else right;val end=if(older)right else left
  val now=SystemClock.uptimeMillis()
  for(i in 0..18){
   val action=when(i){0->MotionEvent.ACTION_DOWN;18->MotionEvent.ACTION_UP;else->MotionEvent.ACTION_MOVE}
   MotionEvent.obtain(now,SystemClock.uptimeMillis(),action,start+(end-start)*i/18,y,0).apply{source=InputDevice.SOURCE_TOUCHSCREEN;ui.injectInputEvent(this,true);recycle()};SystemClock.sleep(18)
  }
  SystemClock.sleep(500)
 }
 private fun seek(s:String,up:Boolean=true){
  repeat(15){if(matches(s).isNotEmpty())return;swipe(up)}
  error("Could not scroll to $s; visible: "+nodes().mapNotNull{it.text?.toString()?:it.contentDescription?.toString()}.take(24))
 }
 private fun hideKeyboard(){val root=ui.rootInActiveWindow; if(root?.packageName?.toString()?.contains("inputmethod")==true || nodes().any{it.isEditable && it.isFocused}) {ui.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_BACK);SystemClock.sleep(400)}}
 @Test fun realChartFollowsFingerAndCoasts(){
  if(InstrumentationRegistry.getArguments().getString("fullUi")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0)
  val db=Room.databaseBuilder(ctx,Store::class.java,"healthmore.db").addMigrations(STORE_MIGRATION_1_2,STORE_MIGRATION_2_3).build()
  val dao=db.records()
  check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()}){"Requires clean isolated emulator"}
  val oldState=prefs.all
  val today=java.time.LocalDate.now()
  val zone=java.time.ZoneId.systemDefault()
  val seed=(0..15).map { offset->
   Reading(metric="UA",raw=300.0+offset,unit="μmol/L",value=300.0+offset,base="μmol/L",
    time=today.minusDays(offset.toLong()).atTime(12,0).atZone(zone).toInstant().toEpochMilli(),note="")
  }
  runBlocking{dao.insertRows(seed)}
  prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).putInt("detailPeriod",1).commit()
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try {
   tap("Browse",true);input("Uric acid");tap("Uric acid")
   fun chart()=waitNode{it.contentDescription?.toString()?.startsWith("History chart · ")==true}
   fun start():Long {
    ui.clearCache()
    val txt=chart().contentDescription.toString().substringAfter("History chart · ").substringBefore(" – ")
    return java.text.DateFormat.getDateTimeInstance(java.text.DateFormat.SHORT,java.text.DateFormat.SHORT).parse(txt)!!.time
   }
   SystemClock.sleep(1000)
   val initial=start()
   val r=bounds(chart());val x=r.left+r.width()*.18f;val y=r.centerY().toFloat()
   val now=SystemClock.uptimeMillis()
   fun event(action:Int,position:Float,down:Long=now){
    MotionEvent.obtain(down,SystemClock.uptimeMillis(),action,position,y,0).apply{source=InputDevice.SOURCE_TOUCHSCREEN;assertTrue(ui.injectInputEvent(this,true));recycle()}
   }
   fun blueMarker(bitmap:android.graphics.Bitmap):Double {
    var sum=0L;var count=0
    for(y in r.top until r.bottom)for(x in r.left until r.right){
     val c=bitmap.getPixel(x,y);val red=android.graphics.Color.red(c);val green=android.graphics.Color.green(c);val blue=android.graphics.Color.blue(c)
     if(blue>80 && blue>red*1.2 && blue>green*1.02){sum+=x;count++}
    }
    assertTrue("Expected real plotted blue marker",count>8)
    return sum.toDouble()/count
   }
   fun screenshot(name:String):android.graphics.Bitmap {
    val bitmap=ui.takeScreenshot()?:error("No screenshot")
    java.io.File(ctx.cacheDir,name).outputStream().use{bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG,100,it)}
    return bitmap
   }
   val before=screenshot("chart-before.png")
   val markerBefore=blueMarker(before);before.recycle()
   event(MotionEvent.ACTION_DOWN,x)
   repeat(12){i->event(MotionEvent.ACTION_MOVE,x+r.width()*.25f*(i+1)/12f);SystemClock.sleep(55)}
   SystemClock.sleep(250)
   // UIAutomation caches accessibility semantics while a finger is held. Verify
   // the rendered marker has actually translated before releasing the pointer.
   val held=screenshot("chart-held.png")
   val markerHeld=blueMarker(held);held.recycle()
   assertTrue("Marker must follow a quarter-width finger drag before release: ${markerHeld-markerBefore}",markerHeld-markerBefore in r.width()*.20..r.width()*.30)
   event(MotionEvent.ACTION_UP,x+r.width()*.25f)
   SystemClock.sleep(700)
   val settledImage=screenshot("chart-settled.png")
   val markerSettled=blueMarker(settledImage);settledImage.recycle()
   assertTrue("Slow release must preserve the rendered marker",kotlin.math.abs(markerSettled-markerHeld)<r.width()*.04)
   val settled=start()
   assertTrue("Slow drag should move 4–8 hours, not snap: ${initial-settled}",initial-settled in 4*3600000L..8*3600000L)
   val fast=SystemClock.uptimeMillis()
   event(MotionEvent.ACTION_DOWN,x,fast)
   repeat(6){i->event(MotionEvent.ACTION_MOVE,x+r.width()*.32f*(i+1)/6f,fast);SystemClock.sleep(11)}
   event(MotionEvent.ACTION_UP,x+r.width()*.32f,fast)
   SystemClock.sleep(900)
   val coasted=start()
   // Finger motion alone is about 7.8h; >9h proves a decaying inertial tail.
   assertTrue("Fast fling must coast beyond direct finger travel: ${settled-coasted}",settled-coasted>9*3600000L)
   screenshot("chart-coasted.png").recycle()
   println("Actual marker travel=${markerHeld-markerBefore}px; slow scroll=${(initial-settled)/3600000.0}h; fast scroll=${(settled-coasted)/3600000.0}h")
   assertTrue(coasted<settled)
   assertEquals(16,runBlocking{dao.allRows().size})
  } finally {
   inst.runOnMainSync{activity.finishAndRemoveTask()}
   runBlocking{seed.forEach{dao.remove(it)}};db.close()
   val edit=prefs.edit()
   for(key in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen","detailPeriod")){
    when(val value=oldState[key]){is Boolean->edit.putBoolean(key,value);is Int->edit.putInt(key,value);else->edit.remove(key)}
   }
   edit.commit()
  }
 }
 @Test fun localRecordAndNativeExportFlow(){
  if(InstrumentationRegistry.getArguments().getString("fullUi")!="yes")return
  require(Build.FINGERPRINT.contains("generic")||Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0)
  val db=Room.databaseBuilder(ctx,Store::class.java,"healthmore.db").addMigrations(STORE_MIGRATION_1_2,STORE_MIGRATION_2_3).build()
  val dao=db.records()
  check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()}){"Requires clean isolated emulator"}
  prefs.edit().remove(QUICK_IDS).remove(PIN_ORDER).remove("pins").remove("unit.UA").remove("detailPeriod").putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).commit()
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try{
   waitNode{it.text?.toString()=="Summary"}
   tap("Browse",true)
   tap("Filter metrics");tap("Additional")
   input("Uric acid")
   waitNode{it.text?.toString()=="Uric acid"&&!it.isEditable}
   tap("Uric acid")
   tap("Add data")
   input("382")
   tap("Save")
   var row=runBlocking{dao.allRows().single()}
   assertEquals("UA",row.metric);assertEquals(382.0,row.raw,0.0)
   tap("Y");assertEquals(365,prefs.getInt("detailPeriod",30))
   // The actual record anchors the viewport. Bounds prevent scrolling into
   // inaccessible empty history; a separate synthetic swipe test exercises movement.
   val expectedStart=java.text.DateFormat.getDateInstance(java.text.DateFormat.MEDIUM).format(java.util.Date(java.time.LocalDate.now().withDayOfYear(1).atStartOfDay(java.time.ZoneId.systemDefault()).toInstant().toEpochMilli()))
   val originalLabel=waitNode{it.contentDescription?.toString()?.startsWith("History chart · $expectedStart")==true}.contentDescription.toString()
   chartSwipe(true)
   assertEquals(originalLabel,waitNode{it.contentDescription?.toString()?.startsWith("History chart")==true}.contentDescription.toString())
   chartSwipe(false)
   assertEquals(originalLabel,waitNode{it.contentDescription?.toString()?.startsWith("History chart")==true}.contentDescription.toString())
   val chart=waitNode{it.contentDescription?.toString()?.startsWith("History chart")==true}
   val rect=bounds(chart);touch(rect.centerX().toFloat(),rect.centerY().toFloat())
   val bucket=java.time.Instant.ofEpochMilli(row.time).atZone(java.time.ZoneId.systemDefault()).toLocalDate().withDayOfMonth(1).atStartOfDay(java.time.ZoneId.systemDefault()).toInstant().toEpochMilli()
   val selectedDate=java.text.DateFormat.getDateInstance(java.text.DateFormat.MEDIUM).format(java.util.Date(bucket))
   waitNode{it.text?.toString()==selectedDate}
   seek("Unit");tap("Unit");tap("mg/dL")
   assertEquals("mg/dL",prefs.getString("unit.UA",null))
   assertEquals(382.0,runBlocking{dao.allRows().single()}.raw,0.0)
   seek("Add to Quick Record",up=false)
   seek("Add to Quick Record");tap("Add to Quick Record")
   seek("Pin");tap("Pin")
   seek("Show All Data");tap("Show All Data")
   seek("Edit record");tap("Edit record");input("391");tap("Save")
   row=runBlocking{dao.allRows().single()};assertEquals(391.0,row.raw,0.0)
   tap("Summary",true)
   waitNode{it.text?.toString()=="Quick record"}
   seek("Uric acid")
   tap("Export",true)
   tap("Medical report")
   seek("Keep recent files")
   val retention=matches("Keep recent files").first()
   val parent=retention.parent
   fun children(n:AccessibilityNodeInfo):List<AccessibilityNodeInfo> = listOf(n)+(0 until n.childCount).flatMap{n.getChild(it)?.let(::children).orEmpty()}
   val toggle=generateSequence(parent){it.parent}.take(4).mapNotNull{node->children(node).firstOrNull{it.isCheckable && it.isChecked}}.firstOrNull()?:error("Retention switch not found")
   assertTrue(toggle.performAction(AccessibilityNodeInfo.ACTION_CLICK));SystemClock.sleep(300)
   seek("Generate",up=false)
   tap("Generate")
   waitNode{it.text?.toString()?.endsWith(".pdf")==true}
   waitNode{it.text?.toString()=="Share"}
   // Explicit close returns to the same options/scroll; generation action stays top-right.
   tap("Close")
   waitNode{it.text?.toString()=="Keep recent files"}
   val generate=waitNode{it.text?.toString()=="Generate"}
   assertTrue(bounds(generate).centerY()<ui.takeScreenshot()!!.height*.12f)
   assertTrue(bounds(generate).centerX()>ui.takeScreenshot()!!.width*.55f)
   assertTrue(matches("Share").isEmpty())
   assertTrue(ctx.filesDir.resolve("reports").listFiles().orEmpty().none{it.extension=="pdf"})
   assertTrue(ctx.cacheDir.resolve("reports").listFiles().orEmpty().any{it.extension=="pdf"})
   tap("Browse",true)
   input("Uric acid");tap("Uric acid")
   seek("Show All Data");tap("Show All Data")
   seek("Delete");tap("Delete")
   waitNode{it.text?.toString()=="Delete this record?"}
   tap("Delete",true)
   assertTrue(runBlocking{dao.allRows().isEmpty()})
   tap("Export",true)
   seek("Generate",up=false)
   tap("Generate")
   waitNode{it.text?.toString()=="No records in selected range"}
   assertTrue(matches("System health data").isEmpty())
  }finally{
   inst.runOnMainSync{activity.finishAndRemoveTask()}
   runBlocking{dao.allRows().filter{it.metric=="UA"}.forEach{dao.remove(it)}};db.close()
   prefs.edit().remove(PIN_ORDER).remove(QUICK_IDS).remove("pins").remove("unit.UA").remove("detailPeriod").commit()
   ctx.filesDir.resolve("reports").listFiles()?.forEach{it.delete()}
   ctx.cacheDir.resolve("reports").listFiles()?.forEach{it.delete()}
  }
 }
 private fun capture(name:String){
   SystemClock.sleep(800)
   val bitmap=ui.takeScreenshot()?:error("No screenshot")
   ctx.filesDir.resolve("pagination-acceptance").apply{mkdirs()}.resolve(name).outputStream().use{bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG,100,it)};bitmap.recycle()
 }
 private fun latestReport(ext:String)=ctx.filesDir.resolve("reports").listFiles().orEmpty().filter{it.extension==ext}.maxByOrNull{it.lastModified()}?:error("No $ext report")
 @Test fun paginatedPngShareAndSaveThroughRealUI(){
  if(InstrumentationRegistry.getArguments().getString("pngUI")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0);val dao=HealthDatabase.get(ctx).records()
  check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()})
  val selected=catalog(ctx).filter{displayMetricId(it.id)==it.id}.take(133)
  val now=System.currentTimeMillis()
  val records=selected.map{m->Reading(metric=m.id,raw=1.0,unit=m.unit,value=1.0,base=m.unit,time=now,note="",secondary=if(m.fields.isNotEmpty())2.0 else null)}
  val fixture=records+Reading(metric="UA",raw=382.0,unit="μmol/L",value=382.0,base="μmol/L",time=now,note="")
  runBlocking{dao.insertRows(fixture)}
  prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).commit()
  val localeManager=ctx.getSystemService(android.app.LocaleManager::class.java);val previous=localeManager.applicationLocales
  inst.runOnMainSync{localeManager.applicationLocales=android.os.LocaleList.forLanguageTags("en")}
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try{
   waitNode{it.text?.toString()=="Summary"};tap("Export",true);seek("PNG");tap("PNG");tap("Generate")
   waitNode{it.text?.toString()=="Share all"}
   val f=latestReport("png");val pages=reportOutputFiles(f);assertTrue(pages.size>1)
   assertTrue(matches("1/${pages.size}").isNotEmpty());capture("01-png-multipage.png")
   tap("›");waitNode{it.text?.toString()=="2/${pages.size}"};capture("02-png-page-2.png")
   val intent=reportShareIntent(ctx,f);assertEquals(Intent.ACTION_SEND_MULTIPLE,intent.action);assertEquals(pages.size,intent.clipData!!.itemCount)
   for(i in pages.indices){ctx.contentResolver.openInputStream(intent.clipData!!.getItemAt(i).uri)!!.use{assertEquals(137,it.read())}}
   tap("Share all");SystemClock.sleep(900);capture("03-share-all.png");ui.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_BACK);SystemClock.sleep(500)
   tap("Save all");SystemClock.sleep(1500);capture("04-save-all-folder.png")
   tap("Documents");val useFolder=waitNode{it.text?.toString()?.equals("Use this folder",true)==true};tap(useFolder.text.toString());val allow=waitNode{it.text?.toString()?.equals("Allow",true)==true};tap(allow.text.toString());SystemClock.sleep(1200)
   val saved=shell("ls -1 /sdcard/Documents/${f.nameWithoutExtension}").lineSequence().map{it.trim()}.filter{it.endsWith(".png")}.toList();assertEquals(pages.map{it.name},saved)
   for(part in pages){val source=java.security.MessageDigest.getInstance("SHA-256").digest(part.readBytes()).joinToString(""){"%02x".format(it)};assertTrue(shell("sha256sum /sdcard/Documents/${f.nameWithoutExtension}/${part.name}").startsWith(source))}
   capture("04b-saved-all.png")
   tap("Close");waitNode{it.text?.toString()=="Generate"};assertTrue(matches("PNG").isNotEmpty());capture("05-configuration-return.png")
  }finally{
   inst.runOnMainSync{activity.finishAndRemoveTask();localeManager.applicationLocales=previous}
   runBlocking{fixture.forEach{dao.remove(it)}}
   ctx.filesDir.resolve("reports").listFiles()?.forEach{it.deleteRecursively()}
  }
 }

 @Test fun markdownFollowsAppLanguageThroughRealUI(){
  if(InstrumentationRegistry.getArguments().getString("pngUI")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0);val dao=HealthDatabase.get(ctx).records()
  check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()})
  val now=System.currentTimeMillis()
  val fixture=listOf(Reading(metric="UA",raw=382.0,unit="μmol/L",value=382.0,base="μmol/L",time=now,note=""))
  runBlocking{dao.insertRows(fixture)}
  prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).commit()
  val localeManager=ctx.getSystemService(android.app.LocaleManager::class.java);val previous=localeManager.applicationLocales
  inst.runOnMainSync{localeManager.applicationLocales=android.os.LocaleList.forLanguageTags("en")}
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try{
   waitNode{it.text?.toString()=="Summary"};tap("Export",true);seek("Markdown");tap("Markdown");tap("Generate")
   waitNode{it.text?.toString()=="Share"};val en=latestReport("md").readText();assertTrue(en.startsWith("# HealthMore"));assertTrue(en.contains("Measured at (UTC)"));assertFalse(en.contains("测量时间"));assertTrue(en.contains("Uric acid"));assertTrue(en.contains("μmol/L"));capture("06-default-english-markdown.png");tap("Close")
   seekWithSystemSwipe("App language");tap("简体中文");tap("Generate");waitNode{it.text?.toString()=="Share"};val zh=latestReport("md").readText();assertTrue(zh.startsWith("# 健康益"));assertTrue(zh.contains("测量时间"));assertTrue(zh.contains("尿酸"));capture("07-chinese-markdown.png");tap("Close")
   tap("App language");tap("Generate");waitNode{it.text?.toString()=="Share"};assertTrue(latestReport("md").readText().startsWith("# HealthMore"));capture("08-restored-english-markdown.png")
  }finally{
   inst.runOnMainSync{activity.finishAndRemoveTask();localeManager.applicationLocales=previous}
   runBlocking{fixture.forEach{dao.remove(it)}}
   ctx.filesDir.resolve("reports").listFiles()?.forEach{it.deleteRecursively()}
  }
 }

 private fun seekWithSystemSwipe(label:String){
  repeat(30){if(matches(label).isNotEmpty())return;val bitmap=ui.takeScreenshot()?:error("No screenshot");val x=bitmap.width/2;val start=(bitmap.height*.75).toInt();val end=(bitmap.height*.23).toInt();bitmap.recycle();shell("input swipe $x $start $x $end 400");SystemClock.sleep(350)}
  error("Could not reach $label; visible: "+nodes().mapNotNull{it.text?.toString()?:it.contentDescription?.toString()}.take(30))
 }
 private fun shell(command:String):String = android.os.ParcelFileDescriptor.AutoCloseInputStream(ui.executeShellCommand(command)).bufferedReader().use{it.readText()}
 private fun saveCurrentDocument(extension:String):String {
   waitNode{it.text?.toString()?.equals("Save",true)==true && it.packageName?.contains("documentsui")==true}
   val input=nodes().first{it.isEditable && it.isVisibleToUser};val filename=input.text.toString()
   tap(nodes().first{it.text?.toString()?.equals("Save",true)==true && it.packageName?.contains("documentsui")==true}.text.toString())
   SystemClock.sleep(1000);return shell("ls -1t /sdcard/Download").lineSequence().map{it.trim()}.firstOrNull{it.startsWith("HealthMore-") && it.endsWith(".$extension")}?:error("Saved file not found; picker name=$filename")
 }
 private fun openSavedDocument(filename:String){
   tap("Import from file");waitNode{it.packageName?.contains("documentsui")==true}
   val listToggle=nodes().firstOrNull{it.contentDescription?.toString()=="List view"};if(listToggle!=null){val b=bounds(listToggle);touch(b.centerX().toFloat(),b.centerY().toFloat());SystemClock.sleep(400)}
   val deadline=SystemClock.uptimeMillis()+5000
   while(SystemClock.uptimeMillis()<deadline){
    nodes().firstOrNull{it.isVisibleToUser && it.text?.toString()==filename}?.let{capture("picker-before.png");val r=bounds(it);shell("input tap ${r.centerX()} ${r.centerY()}");SystemClock.sleep(1200);capture("picker-after.png");return};SystemClock.sleep(250)
   }
   // If picker opened its Recent view, the most recent file may be excluded by MIME filter.
   val drawer=nodes().firstOrNull{it.contentDescription?.toString()=="Show roots" || it.contentDescription?.toString()=="Open navigation drawer"}
   if(drawer!=null){drawer.performAction(AccessibilityNodeInfo.ACTION_CLICK);SystemClock.sleep(400);tap("Downloads")}
   val doc=waitNode{it.text?.toString()==filename};val box=bounds(doc);shell("input tap ${box.centerX()} ${box.centerY()}");SystemClock.sleep(1000)
 }
 @Test fun releasePrivacyAvailableWithoutHealthConnection(){
   if(InstrumentationRegistry.getArguments().getString("privacyUI")!="yes")return
   require(Build.HARDWARE=="ranchu")
   val prefs=ctx.getSharedPreferences("settings",0)
   val old=prefs.all.toMap()
   val localeManager=ctx.getSystemService(android.app.LocaleManager::class.java);val previous=localeManager.applicationLocales
   prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).commit()
   inst.runOnMainSync{localeManager.applicationLocales=android.os.LocaleList.forLanguageTags("en")}
   val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
   try {
     waitNode{it.text?.toString()=="Summary"};tap("Settings")
     seek("HealthMore privacy policy");tap("HealthMore privacy policy")
     waitNode{it.text?.toString()=="HealthMore privacy policy"}
     val text=waitNode{it.text?.toString()?.contains("AES-256-GCM")==true}.text.toString()
     assertTrue(text.contains("HealthMore"));assertTrue(text.contains("healthmore.ct106.com/en/privacy/"))
     assertTrue(text.contains("developer server"));assertTrue(text.contains("reports"))
     ui.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_BACK)
     seek("HealthMore · 1.0");assertTrue(matches("HealthMore · 1.0").isNotEmpty())
   }finally{
     inst.runOnMainSync{activity.finishAndRemoveTask();localeManager.applicationLocales=previous}
     val edit=prefs.edit().clear();old.forEach{(k,v)->when(v){is Boolean->edit.putBoolean(k,v);is String->edit.putString(k,v);is Int->edit.putInt(k,v);is Long->edit.putLong(k,v);is Float->edit.putFloat(k,v);is Set<*>->edit.putStringSet(k,v.filterIsInstance<String>().toSet())}};edit.commit()
   }
 }

 @Test fun realSettingsBackupAndRestore(){
   if(InstrumentationRegistry.getArguments().getString("backupUI")!="yes")return
   require(Build.HARDWARE=="ranchu")
   val prefs=ctx.getSharedPreferences("settings",0);val dao=HealthDatabase.get(ctx).records()
   check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()})
   val row=Reading(metric="UA",raw=382.0,unit="μmol/L",value=382.0,base="μmol/L",time=System.currentTimeMillis(),note="synthetic test")
   runBlocking{dao.add(row)}
   prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).commit()
   val localeManager=ctx.getSystemService(android.app.LocaleManager::class.java);val previous=localeManager.applicationLocales
   inst.runOnMainSync{localeManager.applicationLocales=android.os.LocaleList.forLanguageTags("en")}
   val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
   try{
    waitNode{it.text?.toString()=="Summary"};tap("Settings");seek("Export data");capture("09-settings-transfer.png");tap("Export data");waitNode{it.text?.toString()=="Encrypted backup"};input("synthetic-passphrase",0);input("synthetic-passphrase",1);capture("10-backup-password.png");tap("Export data",true)
    val filename=saveCurrentDocument("healthmore");waitNode{it.text?.toString()=="Export complete"};tap("OK");capture("11-backup-exported.png")
    val path="/sdcard/Download/$filename"
    val magic=shell("head -c 5 $path");assertTrue("Actual backup magic: $magic path=$path",magic.startsWith("HSET1"))
    runBlocking{dao.remove(row)};assertTrue(runBlocking{dao.allRows().isEmpty()})
    openSavedDocument(filename);waitNode{it.text?.toString()=="Unlock backup"};input("wrong-password");tap("Preview import");waitNode{it.text?.toString()=="Wrong password or damaged backup"};capture("12-backup-wrong-password.png");tap("OK");input("synthetic-passphrase");tap("Preview import");waitNode{it.text?.toString()=="Import preview"};capture("13-backup-restore-preview.png");tap("Confirm merge");waitNode{it.text?.toString()?.startsWith("Imported 1 record")==true};tap("OK");assertEquals(row,runBlocking{dao.allRows().single()});capture("14-backup-restored.png")
    openSavedDocument(filename);waitNode{it.text?.toString()=="Unlock backup"};input("synthetic-passphrase");tap("Preview import");waitNode{it.text?.toString()?.startsWith("Duplicates skipped")==true};assertTrue(nodes().any{it.text?.toString()?.replace(Regex("\\s+")," ")=="Duplicates skipped 1"});capture("15-backup-duplicate-preview.png");tap("Cancel");assertEquals(1,runBlocking{dao.allRows().size})
    // Both existing lossless transport formats are retained, unlike human report JSON/CSV.
    for(format in listOf("JSON","CSV")){
      tap("Export data");tap(format);tap("Export data",true);val name=saveCurrentDocument(format.lowercase());waitNode{it.text?.toString()=="Export complete"};tap("OK")
      runBlocking{dao.remove(row)};openSavedDocument(name);waitNode{it.text?.toString()=="Import preview"};capture("16-${format.lowercase()}-import-preview.png");tap("Confirm merge");waitNode{it.text?.toString()?.startsWith("Imported 1 record")==true};tap("OK");assertEquals(row,runBlocking{dao.allRows().single()})
    }
   }finally{
    inst.runOnMainSync{activity.finishAndRemoveTask();localeManager.applicationLocales=previous};runBlocking{dao.allRows().forEach{dao.remove(it)}}
   }
 }

 @Test fun realSettingsUpdateEntry(){
  if(InstrumentationRegistry.getArguments().getString("updateUI")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val dao=HealthDatabase.get(ctx).records();check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()})
  val prefs=ctx.getSharedPreferences("settings",0)
  prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).commit()
  val localeManager=ctx.getSystemService(android.app.LocaleManager::class.java);val previous=localeManager.applicationLocales
  inst.runOnMainSync{localeManager.applicationLocales=android.os.LocaleList.forLanguageTags("en")}
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try {
   waitNode{it.text?.toString()=="Summary"};tap("Settings");seekWithSystemSwipe("Check for updates")
   val description=if(UpdateDistribution.direct) "Manually check the official website for a new version." else "Open the Google Play listing to check for updates."
   assertTrue(matches(description).isNotEmpty());assertTrue(matches("Checking for updates…").isEmpty());capture(if(UpdateDistribution.direct)"direct-update-settings.png"else"play-update-settings.png")
   tap("Check for updates")
   val end=SystemClock.uptimeMillis()+25000
   if(UpdateDistribution.direct){
    var actual:String?=null
    do{
     val labels=nodes().mapNotNull{it.text?.toString()}
     actual=labels.firstOrNull{it=="You have the latest version." || it.startsWith("Version ")&&it.endsWith(" is available") || it.startsWith("The update server returned HTTP") || it.startsWith("The version check timed out") || it.startsWith("The update information is invalid") || it.startsWith("Could not connect to the update server")}
     if(actual!=null)break
     SystemClock.sleep(300)
    }while(SystemClock.uptimeMillis()<end)
    assertNotNull("Direct click must produce explicit result",actual)
    android.util.Log.i("HealthMoreUpdateAcceptance","Direct Settings result: $actual")
    capture("direct-update-result.png")
    if(actual!!.startsWith("Version ")){assertTrue(matches("Download in browser").isNotEmpty());tap("Cancel")}
   }else{
    var pkg:String?=null
    do{pkg=ui.rootInActiveWindow?.packageName?.toString();if(pkg=="com.android.vending"||pkg=="com.android.chrome")break;SystemClock.sleep(250)}while(SystemClock.uptimeMillis()<end)
    assertTrue("Play release opens Play or browser, actual package=$pkg",pkg=="com.android.vending"||pkg=="com.android.chrome")
    android.util.Log.i("HealthMoreUpdateAcceptance","Play Settings opened: $pkg")
    capture("play-update-store.png")
   }
   assertTrue(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()})
  }finally{inst.runOnMainSync{activity.finishAndRemoveTask();localeManager.applicationLocales=previous}}
 }

}
