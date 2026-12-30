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
 private val uricLabel get()=catalog(ctx).first{it.id=="UA"}.title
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
 @Test fun realMetricSourceIconsAcrossNativeScreens(){
  if(InstrumentationRegistry.getArguments().getString("sourceUi")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0);val old=prefs.all
  val db=HealthDatabase.get(ctx);val dao=db.records()
  check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()}){"Use only a clean disposable emulator"}
  val customId=java.util.UUID.randomUUID().toString()
  val metrics=catalog(ctx).associateBy{it.id}
  val supplement=metrics.getValue("UA");val system=metrics.getValue("weight")
  val custom=Custom(customId,"Synthetic custom","count")
  val rows=listOf(
   Reading(metric=supplement.id,raw=320.0,unit=supplement.unit,value=320.0,base=supplement.unit,time=System.currentTimeMillis(),note=""),
   Reading(metric=system.id,raw=65.0,unit=system.unit,value=65.0,base=system.unit,time=System.currentTimeMillis(),note=""),
   Reading(metric=custom.id,raw=3.0,unit=custom.unit,value=3.0,base=custom.unit,time=System.currentTimeMillis(),note="")
  )
  val ids=listOf(supplement.id,system.id,custom.id)
  runBlocking{dao.create(custom);dao.insertRows(rows)}
  prefs.edit().putBoolean("show_system_health",true).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true)
   .putBoolean("health_scope_v2_seen",true).putStringSet("pins",ids.toSet())
   .putString(PIN_ORDER,org.json.JSONArray(ids).toString()).putString(QUICK_IDS,org.json.JSONArray(ids).toString()).commit()
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try {
   val extra=ctx.getString(R.string.browse_extra);val customLabel=ctx.getString(R.string.browse_custom);val sys=ctx.getString(R.string.browse_system)
   fun assertMark(label:String){
    ui.clearCache()
    waitNode{it.contentDescription?.toString()?.contains(label)==true}
   }
   waitNode{it.text?.toString()==supplement.title}
   assertMark(extra);assertMark(customLabel)
   capture("source-summary")
   tap("Browse",true);input(supplement.id)
   waitNode{it.text?.toString()==supplement.title};assertMark(extra);capture("source-supplement")
   tap(supplement.title);assertMark(extra);capture("source-detail")
   tap("Add data");assertMark(extra);capture("source-editor");tap("Cancel")
   tap("Browse",true);input(system.title)
   val connected=runBlocking(kotlinx.coroutines.Dispatchers.IO){loadHealth(ctx,metrics.values.toList()).granted}
   if(InstrumentationRegistry.getArguments().getString("sourceUiConnected")=="yes")assertTrue("Health Connect fixture grant required",connected)
   if(connected){waitNode{it.text?.toString()==system.title};ui.clearCache();assertTrue(nodes().none{it.isVisibleToUser && it.contentDescription?.toString()?.contains(sys)==true});capture("source-system")}
   else {SystemClock.sleep(700);ui.clearCache();assertTrue(matches(system.title).isEmpty())}
   tap("Browse",true);input(custom.title);waitNode{it.text?.toString()==custom.title};assertMark(customLabel);capture("source-custom")
   tap("Browse",true);tap("Filter metrics");waitNode{it.text?.toString()==extra};capture("source-filter");tap(extra)
   if(matches("Clear").isNotEmpty())tap("Clear")
   seek(supplement.group);tap(supplement.group)
   seek(supplement.title);assertMark(extra);capture("source-category")
  } finally {
   inst.runOnMainSync{activity.finishAndRemoveTask()}
   runBlocking(kotlinx.coroutines.Dispatchers.IO){
    rows.forEach{dao.remove(it)}
    db.openHelper.writableDatabase.execSQL("DELETE FROM Custom WHERE id=?",arrayOf(custom.id))
   }
   val edit=prefs.edit()
   for(key in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen","health_scope_v2_seen","pins",PIN_ORDER,QUICK_IDS)){
    when(val value=old[key]){
      is Boolean->edit.putBoolean(key,value)
      is String->edit.putString(key,value)
      is Set<*>->edit.putStringSet(key,value.filterIsInstance<String>().toSet())
      else->edit.remove(key)
    }
   }
   edit.commit()
  }
 }
 @Test fun clinicalSupplementalGroupsAndVariantEntryUseActualLocalCatalog(){
  if(InstrumentationRegistry.getArguments().getString("clinicalUi")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0);val old=prefs.all
  val dao=HealthDatabase.get(ctx).records();check(runBlocking{dao.allRows().isEmpty()})
  val metrics=catalog(ctx).associateBy{it.id}
  val feu=metrics.getValue("D-Dimer-FEU");val ddu=metrics.getValue("D-Dimer-DDU");val amy=metrics.getValue("AMY")
  prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true)
   .putBoolean("health_prompt_seen",true).commit()
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try{
   tap("Browse",true);seek(feu.group);capture("clinical-new-groups.png");tap(feu.group)
   seek(feu.title);seek(ddu.title);capture("clinical-coagulation.png");tap(feu.title)
   tap("Add data");input("0.4");tap("mg/L(FEU)")
   assertTrue(matches("mg/L(DDU)").isEmpty());capture("clinical-feu-entry.png")
   tap("Save")
   val row=runBlocking{dao.allRows().single()}
   assertEquals(feu.id,row.metric);assertEquals("mg/L(FEU)",row.unit);assertEquals("ng/mL(FEU)",row.base)
   assertEquals(0.4,row.raw,1e-9);assertEquals(400.0,row.value,1e-9)
   seek("Show All Data");tap("Show All Data");waitNode{it.text?.toString()=="0.4"};capture("clinical-feu-saved.png")
   tap("Browse",true);tap("Browse",true);seek(amy.group);tap(amy.group)
   seek(amy.title);capture("clinical-pancreas.png");tap(amy.title);tap("Add data");input("75");tap("Save")
   assertTrue(runBlocking{dao.allRows().any{it.metric==amy.id && it.unit=="U/L" && it.value==75.0}})
  }finally{
   inst.runOnMainSync{activity.finishAndRemoveTask()}
   runBlocking{dao.allRows().filter{it.metric in setOf(feu.id,amy.id)}.forEach{dao.remove(it)}}
   val e=prefs.edit()
   for(key in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen","unit."+feu.id,"unit."+amy.id)){
    when(val value=old[key]){is Boolean->e.putBoolean(key,value);is String->e.putString(key,value);else->e.remove(key)}
   }
   e.commit()
  }
 }
 @Test fun nativeStructuredRecordsUiReadsActualMealAndWorkout(){
  if(InstrumentationRegistry.getArguments().getString("structuredUi")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0);val old=prefs.all
  val dao=HealthDatabase.get(ctx).records();check(runBlocking{dao.allRows().isEmpty()})
  prefs.edit().putBoolean("show_system_health",true).putBoolean("health_mode_prompt_seen",true)
   .putBoolean("health_prompt_seen",true).putBoolean("health_scope_v2_seen",true).commit()
  val client=androidx.health.connect.client.HealthConnectClient.getOrCreate(ctx)
  val a=java.time.Instant.now().minusSeconds(3600);val b=a.plusSeconds(300)
  val z=java.time.ZoneOffset.UTC
  val key1="synthetic-ui-meal:"+java.util.UUID.randomUUID();val key2="synthetic-ui-workout:"+java.util.UUID.randomUUID()
  runBlocking{
   client.insertRecords(listOf(
    androidx.health.connect.client.records.NutritionRecord(a,z,b,z,androidx.health.connect.client.records.metadata.Metadata.manualEntry(key1),name="Synthetic lunch",mealType=androidx.health.connect.client.records.MealType.MEAL_TYPE_LUNCH,
     protein=androidx.health.connect.client.units.Mass.grams(16.0),energy=androidx.health.connect.client.units.Energy.kilocalories(230.0)),
    androidx.health.connect.client.records.ExerciseSessionRecord(a,z,b,z,androidx.health.connect.client.records.metadata.Metadata.manualEntry(key2),androidx.health.connect.client.records.ExerciseSessionRecord.EXERCISE_TYPE_WALKING,title="Synthetic walk",laps=listOf(androidx.health.connect.client.records.ExerciseLap(a,b,androidx.health.connect.client.units.Length.meters(425.0))))))
  }
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try{
   tap("Browse",true);waitNode{it.text?.toString()==ctx.getString(R.string.browse_section_system)};seek("System records",up=false);tap("System records")
   waitNode{it.text?.toString()=="Nutrition records"};capture("structured-categories.png")
   tap("Nutrition records");waitNode{it.text?.toString()=="Synthetic lunch"};tap("Synthetic lunch")
   waitNode{it.text?.toString()?.contains("16")==true};waitNode{it.text?.toString()?.contains("230")==true}
   capture("structured-meal-detail.png")
   tap("Back");tap("Back");tap("Exercise sessions");tap("Synthetic walk")
   waitNode{it.text?.toString()?.contains("425")==true};capture("structured-workout-detail.png")
   tap("Back");tap("Back");seek("Ovulation tests");tap("Ovulation tests")
   waitNode{it.text?.toString()=="Allow read access"};capture("structured-permission.png")
   assertFalse(runBlocking{structuredPermissions(ctx).contains(StructuredKind.OVULATION.permission)})
   assertTrue(runBlocking{dao.allRows().isEmpty()})
  }finally{
   inst.runOnMainSync{activity.finishAndRemoveTask()}
   runBlocking{
    client.deleteRecords(androidx.health.connect.client.records.NutritionRecord::class,emptyList(),listOf(key1))
    client.deleteRecords(androidx.health.connect.client.records.ExerciseSessionRecord::class,emptyList(),listOf(key2))
   }
   val e=prefs.edit()
   for(key in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen","health_scope_v2_seen")){
    val value=old[key];if(value is Boolean)e.putBoolean(key,value)else e.remove(key)
   }
   e.commit()
  }
 }
 @Test fun nativeIntervalEditorRequiresBothRealEndpoints(){
  if(InstrumentationRegistry.getArguments().getString("nativeIntervalUi")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0);val old=prefs.all
  val dao=HealthDatabase.get(ctx).records();check(runBlocking{dao.allRows().isEmpty()})
  val steps=catalog(ctx).single{it.id=="steps"}
  prefs.edit().putBoolean("show_system_health",true).putBoolean("health_mode_prompt_seen",true)
   .putBoolean("health_prompt_seen",true).putBoolean("health_scope_v2_seen",true)
   .putStringSet("pins",setOf(steps.id)).putString(PIN_ORDER,org.json.JSONArray(listOf(steps.id)).toString())
   .remove(QUICK_IDS).commit()
  val client=androidx.health.connect.client.HealthConnectClient.getOrCreate(ctx)
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  val day=java.time.LocalDate.now().minusDays(1)
  val zone=java.time.ZoneId.systemDefault()
  val start=day.atTime(10,0).atZone(zone).toInstant()
  val end=day.atTime(10,5).atZone(zone).toInstant()
  val range=androidx.health.connect.client.time.TimeRangeFilter.between(start.minusSeconds(10),end.plusSeconds(10))
  try{
   waitNode{it.text?.toString()==steps.title};tap(steps.title);tap("Add data")
   input("20")
   fun saveEnabled():Boolean{
    val node=waitNode{it.text?.toString()=="Save"};return generateSequence(node){it.parent}.firstOrNull{it.isClickable}?.isEnabled ?: node.isEnabled
   }
   assertFalse("Cannot save without actual endpoints",saveEnabled())
   capture("interval-required.png")
   fun chooseEndpoint(minute:String){
    tap("Choose date and time")
    // Date picker starts on today's month. Pick the actual prior date.
    if(day.monthValue!=java.time.LocalDate.now().monthValue)tap("Previous month")
    val dayNode=waitNode{it.text?.toString()==day.dayOfMonth.toString() && it.isClickable}
    assertTrue(dayNode.performAction(AccessibilityNodeInfo.ACTION_CLICK));SystemClock.sleep(300)
    tap("OK")
    val mode=waitNode{it.contentDescription?.toString()?.contains("text input",true)==true}
    assertTrue(mode.performAction(AccessibilityNodeInfo.ACTION_CLICK));SystemClock.sleep(300)
    input("10",0);input(minute,1)
    if(matches("AM").isNotEmpty() || matches("PM").isNotEmpty()){
     tap(if(matches("AM").isNotEmpty())"AM" else "PM")
     if(matches("OK").isEmpty())tap("AM")
    }
    tap("OK")
   }
   chooseEndpoint("00");assertFalse("Both endpoints required",saveEnabled())
   chooseEndpoint("05");assertTrue("Valid actual interval enables save",saveEnabled())
   capture("interval-complete.png")
   tap("Save");waitNode{it.text?.toString()?.contains("20")==true}
   val records=runBlocking{client.readRecords(androidx.health.connect.client.request.ReadRecordsRequest<androidx.health.connect.client.records.StepsRecord>(range)).records}
   val saved=records.single{it.metadata.dataOrigin.packageName==ctx.packageName && it.metadata.clientRecordId?.startsWith(NATIVE_ENTRY_PREFIX)==true}
   assertEquals(20L,saved.count)
   assertEquals(start,saved.startTime);assertEquals(end,saved.endTime)
   assertTrue(runBlocking{dao.allRows().isEmpty()})
   seek("Show All Data");tap("Show All Data");waitNode{it.text?.toString()=="20"};capture("interval-raw-record.png")
  }finally{
   inst.runOnMainSync{activity.finishAndRemoveTask()}
   runBlocking{
    val records=client.readRecords(androidx.health.connect.client.request.ReadRecordsRequest<androidx.health.connect.client.records.StepsRecord>(range)).records
    val idsToDelete=records.filter{it.metadata.dataOrigin.packageName==ctx.packageName && it.metadata.clientRecordId?.startsWith(NATIVE_ENTRY_PREFIX)==true}.map{it.metadata.id}
    if(idsToDelete.isNotEmpty())client.deleteRecords(androidx.health.connect.client.records.StepsRecord::class,idsToDelete,emptyList())
   }
   val e=prefs.edit()
   for(key in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen","health_scope_v2_seen","pins",PIN_ORDER,QUICK_IDS,"unit.steps")){
    when(val value=old[key]){
     is Boolean->e.putBoolean(key,value)
     is String->e.putString(key,value)
     is Set<*>->e.putStringSet(key,value.filterIsInstance<String>().toSet())
     else->e.remove(key)
    }
   }
   e.commit()
  }
 }
 @Test fun nativeBloodPressureEditorWritesOnlyHealthConnectAndLocalHistoryStaysConditional(){
  if(InstrumentationRegistry.getArguments().getString("nativeWriteUi")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0);val old=prefs.all
  val dao=HealthDatabase.get(ctx).records()
  check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()}){"Isolated clean emulator required"}
  val metrics=catalog(ctx).associateBy{it.id};val bp=metrics.getValue("BP");val ua=metrics.getValue("UA")
  val ids=listOf("BP","UA")
  val marker=Reading(metric=ua.id,raw=330.0,value=330.0,unit=ua.unit,base=ua.unit,time=System.currentTimeMillis()-600_000,note="Synthetic local")
  runBlocking{dao.add(marker)}
  prefs.edit().putBoolean("show_system_health",true).putBoolean("health_mode_prompt_seen",true)
   .putBoolean("health_prompt_seen",true).putBoolean("health_scope_v2_seen",true)
   .putStringSet("pins",ids.toSet()).putString(PIN_ORDER,org.json.JSONArray(ids).toString())
   .putString(QUICK_IDS,org.json.JSONArray(ids).toString()).commit()
  val client=androidx.health.connect.client.HealthConnectClient.getOrCreate(ctx)
  val start=java.time.Instant.now().minusSeconds(60)
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try{
   waitNode{it.text?.toString()==bp.title};capture("native-quick-cards.png")
   tap(bp.title,true);waitNode{it.contentDescription?.toString()=="Add data"}
   seek("Show All Data");ui.clearCache();assertTrue(matches("Show All Data").isNotEmpty())
   repeat(10){if(matches("Add data").isEmpty())swipe(false)}
   tap("Add data");input("123",0);input("78",1)
   waitNode{it.text?.toString()?.contains("Saved only in Health Connect")==true};capture("native-bp-editor.png")
   tap("Save");waitNode{it.text?.toString()?.contains("123/78")==true}
   assertEquals(listOf(marker.id),runBlocking{dao.allRows().map{it.id}})
   val provider=runBlocking{client.readRecords(androidx.health.connect.client.request.ReadRecordsRequest<androidx.health.connect.client.records.BloodPressureRecord>(androidx.health.connect.client.time.TimeRangeFilter.between(start,java.time.Instant.now()))).records}
   assertTrue(provider.any{it.metadata.dataOrigin.packageName==ctx.packageName && it.metadata.clientRecordId?.startsWith(NATIVE_ENTRY_PREFIX)==true && it.systolic.inMillimetersOfMercury==123.0 && it.diastolic.inMillimetersOfMercury==78.0})
   seek("Show All Data");tap("Show All Data");waitNode{it.text?.toString()=="123/78"}
   ui.clearCache();assertTrue(matches("Edit").isEmpty());assertTrue(matches("Delete").isEmpty())
   capture("native-bp-all-data-read-only.png")
   tap("Summary",true);seek(ua.title);tap(ua.title,true);seek("Show All Data");tap("Show All Data")
   waitNode{it.text?.toString()=="All Recorded Data"};capture("local-all-recorded-data.png")
   tap("Edit");waitNode{it.contentDescription?.toString()=="Delete"};capture("local-data-edit.png")
   tap("Delete");waitNode{it.text?.toString()=="Delete this record?"};tap("Delete",true)
   assertTrue(runBlocking{dao.allRows().isEmpty()})
   seek("Data Sources & Access");assertTrue(matches("Show All Data").isEmpty())
  }finally{
   inst.runOnMainSync{activity.finishAndRemoveTask()}
   runBlocking{
    if(dao.allRows().any{it.id==marker.id})dao.remove(marker)
    val fixture=client.readRecords(androidx.health.connect.client.request.ReadRecordsRequest<androidx.health.connect.client.records.BloodPressureRecord>(androidx.health.connect.client.time.TimeRangeFilter.between(start,java.time.Instant.now()))).records
    client.deleteRecords(androidx.health.connect.client.records.BloodPressureRecord::class,fixture.filter{it.metadata.dataOrigin.packageName==ctx.packageName && it.metadata.clientRecordId?.startsWith(NATIVE_ENTRY_PREFIX)==true}.map{it.metadata.id},emptyList())
   }
   val e=prefs.edit()
   for(key in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen","health_scope_v2_seen","pins",PIN_ORDER,QUICK_IDS,"unit.BP")){
    when(val value=old[key]){
     is Boolean->e.putBoolean(key,value)
     is String->e.putString(key,value)
     is Set<*>->e.putStringSet(key,value.filterIsInstance<String>().toSet())
     else->e.remove(key)
    }
   }
   e.commit()
  }
 }
 @Test fun systemModeOffHidesEmptyBloodPressureAndGlucosePinsAndQuickRecords(){
  if(InstrumentationRegistry.getArguments().getString("sourceUi")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0);val old=prefs.all
  val dao=HealthDatabase.get(ctx).records()
  check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()}){"Isolated clean emulator required"}
  val metrics=catalog(ctx).associateBy{it.id}
  val ids=listOf("BP","GLU","UA")
  prefs.edit().putBoolean("show_system_health",true).putBoolean("health_mode_prompt_seen",true)
   .putBoolean("health_prompt_seen",true).putBoolean("health_scope_v2_seen",true)
   .putStringSet("pins",ids.toSet()).putString(PIN_ORDER,org.json.JSONArray(ids).toString())
   .putString(QUICK_IDS,org.json.JSONArray(ids).toString()).commit()
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try{
   val bp=metrics.getValue("BP").title;val glu=metrics.getValue("GLU").title;val ua=metrics.getValue("UA").title
   waitNode{it.text?.toString()==bp};seek(glu)
   capture("empty-pressure-glucose-on")
   tap("Settings")
   val label=ctx.getString(R.string.hc_show_system)
   val header=waitNode{it.text?.toString()==label}
   fun children(n:AccessibilityNodeInfo):List<AccessibilityNodeInfo> = listOf(n)+(0 until n.childCount).flatMap{n.getChild(it)?.let(::children).orEmpty()}
   val toggle=generateSequence(header){it.parent}.take(5).mapNotNull{n->children(n).firstOrNull{it.isCheckable && it.isChecked}}.firstOrNull()?:error("Health visibility switch not found")
   val bounds=bounds(toggle);touch(bounds.centerX().toFloat(),bounds.centerY().toFloat())
   assertFalse("System visibility preference must be off",prefs.getBoolean("show_system_health",true))
   ui.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_BACK)
   waitNode{it.text?.toString()==ua}
   repeat(3){ui.clearCache();assertTrue(matches(bp).isEmpty());assertTrue(matches(glu).isEmpty());swipe(true)}
   capture("empty-pressure-glucose-off")
   assertEquals(ids.toSet(),prefs.getStringSet("pins",emptySet()))
   assertEquals(ids,loadOrderedIds(prefs,QUICK_IDS))
   assertTrue(runBlocking{dao.allRows().isEmpty()})
  }finally{
   inst.runOnMainSync{activity.finishAndRemoveTask()}
   val edit=prefs.edit()
   for(key in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen","health_scope_v2_seen","pins",PIN_ORDER,QUICK_IDS)){
    when(val value=old[key]){
     is Boolean->edit.putBoolean(key,value)
     is String->edit.putString(key,value)
     is Set<*>->edit.putStringSet(key,value.filterIsInstance<String>().toSet())
     else->edit.remove(key)
    }
   }
   edit.commit()
  }
 }
 @Test fun realEqualCategoryCardsAcrossLocales(){
  if(InstrumentationRegistry.getArguments().getString("categoryLocaleUi")!="yes")return
  require(Build.HARDWARE=="ranchu" && Build.VERSION.SDK_INT>=33)
  val prefs=ctx.getSharedPreferences("settings",0);val old=prefs.all
  check(runBlocking{HealthDatabase.get(ctx).records().allRows().isEmpty()})
  val localeManager=ctx.getSystemService(android.app.LocaleManager::class.java)
  val previous=localeManager.applicationLocales
  val font=shell("settings get system font_scale").trim()
  prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).commit()
  fun scenario(tag:String,browseLabel:String,large:Boolean=false){
   inst.runOnMainSync{localeManager.applicationLocales=android.os.LocaleList.forLanguageTags(tag)}
   SystemClock.sleep(700)
   val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
   try{
    SystemClock.sleep(900)
    tap(browseLabel,true)
    val cfg=android.content.res.Configuration(activity.resources.configuration).apply{setLocales(android.os.LocaleList.forLanguageTags(tag))}
    val localized=activity.createConfigurationContext(cfg)
    val definitions=catalog(localized)
    fun rect(key:String):Rect{
     val label=definitions.first{it.groupKey==key&&it.supplemental}.group
     seek(label)
     val node=waitNode{it.text?.toString()==label||it.contentDescription?.toString()==label}
     val card=generateSequence(node){it.parent}.firstOrNull{it.isClickable}?:error("No category card: $key $tag")
     return bounds(card)
    }
    val cbc=rect("CBC")
    val glu=rect("Glucose")
    val kidney=rect("Kidney")
    val electrolyte=rect("Electrolytes")
    if(!large){
     val heights=listOf(cbc,glu,kidney,electrolyte).map{it.height()}
     assertTrue("$tag normal card heights: $heights",heights.distinct().size==1)
     assertEquals(76.0,cbc.height()/activity.resources.displayMetrics.density.toDouble(),0.6)
     assertNotEquals("$tag has two columns",cbc.left,glu.left)
    }else{
     assertEquals("Large font one column",cbc.left,glu.left)
     assertEquals(cbc.width(),glu.width())
     assertTrue("Large font uses uncropped taller row",cbc.height()/activity.resources.displayMetrics.density>=80)
    }
    capture("category-equal-${tag}${if(large)"-large"else""}")
   }finally{inst.runOnMainSync{activity.finishAndRemoveTask()}}
  }
  try{
   shell("settings put system font_scale 1.0")
   for((tag,browse) in listOf("zh-CN" to "浏览","zh-TW" to "瀏覽","en" to "Browse","ja" to "ブラウズ","ko" to "둘러보기","de" to "Übersicht","zh-HK" to "瀏覽"))scenario(tag,browse)
   shell("settings put system font_scale 1.5");SystemClock.sleep(800);scenario("en","Browse",true)
  }finally{
   if(font=="null"||font.isBlank())shell("settings delete system font_scale")else shell("settings put system font_scale $font")
   inst.runOnMainSync{localeManager.applicationLocales=previous}
   val e=prefs.edit()
   for(k in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen")){val v=old[k];if(v is Boolean)e.putBoolean(k,v)else e.remove(k)};e.commit()
  }
 }
 @Test fun realBrowseSourceSections(){
  if(InstrumentationRegistry.getArguments().getString("sourceUi")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0);val old=prefs.all
  val dao=HealthDatabase.get(ctx).records()
  check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()}){"Isolated test emulator required"}
  prefs.edit().putBoolean("show_system_health",true).putBoolean("health_mode_prompt_seen",true)
   .putBoolean("health_prompt_seen",true).putBoolean("health_scope_v2_seen",true).commit()
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try{
   val connected=runBlocking(kotlinx.coroutines.Dispatchers.IO){loadHealth(ctx,catalog(ctx)).granted}
   val system=ctx.getString(R.string.browse_section_system)
   val supplemental=ctx.getString(R.string.browse_section_supplemental)
   val custom=ctx.getString(R.string.browse_custom)
   tap("Browse",true)
   if(connected){waitNode{it.text?.toString()==system};capture("browse-system-section")}
   else{
    waitNode{it.text?.toString()==supplemental};ui.clearCache();assertTrue(matches(system).isEmpty())
   }
   seek(supplemental)
   val firstCategory=catalog(ctx).first{it.groupKey=="CBC"}.group
   val firstTile=waitNode{it.text?.toString()==firstCategory}
   val clickableTile=generateSequence(firstTile){it.parent}.firstOrNull{it.isClickable}?:error("No category card")
   val heightDp=bounds(clickableTile).height()/ctx.resources.displayMetrics.density
   assertTrue("Single-line compact card must remain tappable but not oversized: ${heightDp}dp",heightDp in 48f..90f)
   if(!connected && ctx.resources.configuration.fontScale<1.25f){
    // Compare actual short and previously wrapping category rows, using full
    // accessible titles even though display-only labels are concise.
    val heights=listOf("CBC","Kidney","Electrolytes","Hormones").map{key->
     val fullTitle=catalog(ctx).first{it.groupKey==key}.group
     seek(fullTitle)
     val tile=waitNode{it.text?.toString()==fullTitle||it.contentDescription?.toString()==fullTitle}
     val card=generateSequence(tile){it.parent}.firstOrNull{it.isClickable}?:error("No category card: $key")
     bounds(card).height()
    }
    assertTrue("All normal supplemental category tiles must have equal height: $heights",heights.distinct().size==1)
   }
   capture("browse-supplemental-section")
   seek(custom);waitNode{it.text?.toString()==ctx.getString(R.string.browse_no_custom)}
   seek("New metric");capture("browse-custom-empty")
   repeat(16){if(matches("Filter metrics").isEmpty())swipe(false)}
   tap("Filter metrics")
   if(connected){
    tap(ctx.getString(R.string.browse_system));waitNode{it.text?.toString()==system};assertTrue(matches(supplemental).isEmpty())
    capture("browse-system-filter")
    tap("Filter metrics")
   }else assertTrue(matches(ctx.getString(R.string.browse_system)).isEmpty())
   tap(custom);waitNode{it.text?.toString()==ctx.getString(R.string.browse_no_custom)}
   assertTrue(matches(supplemental).isEmpty());assertTrue(matches(system).isEmpty())
   seek("New metric");tap("New metric");waitNode{it.text?.toString()=="Save"};tap("Cancel")
  }finally{
   inst.runOnMainSync{activity.finishAndRemoveTask()}
   val e=prefs.edit()
   for(key in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen","health_scope_v2_seen")){
    val v=old[key];if(v is Boolean)e.putBoolean(key,v)else e.remove(key)
   }
   e.commit()
  }
 }
 @Test fun realReminderDetailEditor(){
  if(InstrumentationRegistry.getArguments().getString("reminderUi")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0)
  val old=prefs.all
  check(RecordReminders.all(ctx).isEmpty()){"Use an isolated emulator with no reminders"}
  prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).commit()
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try {
   tap("Browse",true);input("UA");tap(uricLabel)
   seek("Reminders");tap("Reminders")
   tap("Add reminder")
   tap("Weekly")
   // The full editor is scrollable; save an actual recurring schedule.
   tap("Save")
   val first=RecordReminders.all(ctx).single()
   assertEquals("UA",first.metricId);assertEquals(ReminderRepeat.WEEKLY,first.repeat);assertTrue(first.enabled)
   tap("Add reminder");tap("Save")
   assertEquals(2,RecordReminders.all(ctx).size)
   tap("Edit reminder");tap("Daily");tap("Save")
   assertTrue(RecordReminders.all(ctx).any{it.repeat==ReminderRepeat.DAILY})
   tap("Pause reminder")
   SystemClock.sleep(350)
   assertTrue(RecordReminders.all(ctx).any{!it.enabled && it.scheduledAt==null})
   tap("Delete reminder")
   waitNode{it.text?.toString()=="Delete this reminder?"}
   tap("Delete reminder",true)
   assertEquals(1,RecordReminders.all(ctx).size)
   capture("reminder-detail")
  }finally {
   inst.runOnMainSync{activity.finishAndRemoveTask()}
   RecordReminders.all(ctx).forEach{RecordReminders.delete(ctx,it.id)}
   val e=prefs.edit()
   for(key in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen")){
    val v=old[key];if(v is Boolean)e.putBoolean(key,v)else e.remove(key)
   }
   e.commit()
  }
 }
 @Test fun realReminderCustomMonthlyEditor(){
  if(InstrumentationRegistry.getArguments().getString("reminderUi")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0)
  val old=prefs.all
  check(RecordReminders.all(ctx).isEmpty()){"Use isolated test emulator"}
  prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).commit()
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try {
   tap("Browse",true);input("UA");tap(uricLabel);seek("Reminders");tap("Reminders")
   tap("Add reminder");tap("Monthly")
   // Exercise platform date and time picker dialogs, including their native confirmation.
   val start=waitNode{it.text?.toString()?.startsWith("Start: ")==true}
   tap(start.text.toString());waitNode{it.text?.toString()=="OK"};tap("OK")
   val time=waitNode{it.text?.toString()?.startsWith("Time: ")==true}
   tap(time.text.toString());waitNode{it.text?.toString()=="OK"};tap("OK")
   fun descendants(n:AccessibilityNodeInfo):List<AccessibilityNodeInfo> = listOf(n)+(0 until n.childCount).flatMap{n.getChild(it)?.let(::descendants).orEmpty()}
   fun field(label:String,value:String){
    seek(label)
    ui.clearCache()
    val n=waitNode{it.text?.toString()==label||it.contentDescription?.toString()==label}
    val target=generateSequence(n){it.parent}.take(5).flatMap{descendants(it).asSequence()}.firstOrNull{it.isEditable && it.isVisibleToUser && !bounds(it).isEmpty}
      ?:error("No editable input for $label")
    val bundle=Bundle().apply{putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,value)}
    if(!target.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT,bundle)){
     val b=bounds(target);touch(b.centerX().toFloat(),b.centerY().toFloat())
     ui.clearCache()
     val focused=waitNode{it.isEditable && it.isFocused}
     assertTrue("Cannot input $label",focused.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT,bundle))
     ui.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_BACK)
    }
    SystemClock.sleep(300)
   }
   field("Repeat interval (1–365)","2")
   field("Day of the month (1–31)","31")
   seek("End date and time")
   val endSwitch=waitNode{it.isCheckable && it.contentDescription?.toString()=="End date and time"}
   assertTrue(endSwitch.performAction(AccessibilityNodeInfo.ACTION_CLICK));SystemClock.sleep(350)
   swipe(true);ui.clearCache()
   field("Optional reminder text","测试提醒")
   capture("reminder-monthly-editor")
   tap("Save")
   val r=RecordReminders.all(ctx).single()
   assertEquals(ReminderRepeat.MONTHLY,r.repeat);assertEquals(2,r.interval);assertEquals(31,r.monthDay)
   assertEquals("测试提醒",r.message);assertNotNull(r.end);assertNotNull(r.scheduledAt)
   capture("reminder-monthly-list")
  }finally {
   inst.runOnMainSync{activity.finishAndRemoveTask()}
   RecordReminders.all(ctx).forEach{RecordReminders.delete(ctx,it.id)}
   val e=prefs.edit()
   for(key in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen")){
    val v=old[key];if(v is Boolean)e.putBoolean(key,v)else e.remove(key)
   }
   e.commit()
  }
 }
 @Test fun realCreateAndEditCustomIcon(){
  if(InstrumentationRegistry.getArguments().getString("customIconUi")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0);val old=prefs.all
  val dao=HealthDatabase.get(ctx).records()
  check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()})
  prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).commit()
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try{
   tap("Browse",true);seek("New metric");tap("New metric");input("Synthetic hydration score")
   input("count",1);hideKeyboard();tap("Choose icon");waitNode{it.text?.toString()=="Moon"};capture("custom-icon-picker")
   tap("Moon");waitNode{it.text?.toString()=="Save"};tap("Save");SystemClock.sleep(500)
   val created=runBlocking{dao.allCustom().single()};assertEquals("moon",created.icon);assertEquals("Synthetic hydration score",created.title)
   seek("Custom");tap("Custom");tap("Synthetic hydration score")
   seek("Edit icon");tap("Edit icon");tap("Heart")
   waitNode{it.text?.toString()=="Heart"};assertEquals("heart",runBlocking{dao.allCustom().single().icon});capture("custom-icon-updated")
   seek("Add data",false);tap("Add data");input("3");hideKeyboard();tap("Save")
   assertEquals(created.id,runBlocking{dao.allRows().single().metric})
   capture("custom-icon-detail")
  }finally{
   inst.runOnMainSync{activity.finishAndRemoveTask()}
   runBlocking{dao.allRows().forEach{dao.remove(it)};dao.allCustom().forEach{HealthDatabase.get(ctx).openHelper.writableDatabase.execSQL("DELETE FROM Custom WHERE id=?",arrayOf(it.id))}}
   val e=prefs.edit();for(k in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen")){val v=old[k];if(v is Boolean)e.putBoolean(k,v)else e.remove(k)};e.commit()
  }
 }
 @Test fun realCompactCardTrendAndDetail(){
  if(InstrumentationRegistry.getArguments().getString("cardTrendUi")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0);val old=prefs.all
  val dao=HealthDatabase.get(ctx).records()
  check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()})
  val metrics=catalog(ctx).associateBy{it.id};val ua=metrics.getValue("UA");val cr=metrics.getValue("Cr")
  val now=System.currentTimeMillis()
  fun row(m:Metric,v:Double,days:Int)=Reading(metric=m.id,raw=v,unit=m.unit,value=v,base=m.unit,time=now-days*86400000L,note="")
  val rows=listOf(row(ua,355.0,0),row(ua,368.0,3),row(ua,330.0,12),row(ua,365.0,16),row(cr,86.0,1))
  val ids=listOf(ua.id,cr.id)
  runBlocking{dao.insertRows(rows)}
  prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true)
   .putStringSet("pins",ids.toSet()).putString(PIN_ORDER,org.json.JSONArray(ids).toString()).commit()
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try {
   waitNode{it.text?.toString()==ua.title};waitNode{it.text?.toString()==cr.title}
   capture("compact-trend-summary")
   tap("Browse",true);input("UA")
   waitNode{it.text?.toString()==ua.title};capture("compact-trend-search")
   tap(ua.title)
   waitNode{it.contentDescription?.toString()?.startsWith("History chart")==true}
   capture("compact-trend-detail")
   tap("Browse",true)
   if(matches("Clear").isNotEmpty())tap("Clear")
   seek(ua.group);tap(ua.group);seek(ua.title);capture("compact-trend-category")
  } finally {
   inst.runOnMainSync{activity.finishAndRemoveTask()}
   runBlocking{rows.forEach{dao.remove(it)}}
   val e=prefs.edit()
   for(key in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen","pins",PIN_ORDER)){
    when(val v=old[key]){is Boolean->e.putBoolean(key,v);is String->e.putString(key,v);is Set<*>->e.putStringSet(key,v.filterIsInstance<String>().toSet());else->e.remove(key)}
   }
   e.commit()
  }
 }
 @Test fun realChartFollowsFingerAndCoasts(){
  if(InstrumentationRegistry.getArguments().getString("fullUi")!="yes")return
  require(Build.HARDWARE=="ranchu")
  val prefs=ctx.getSharedPreferences("settings",0)
  val db=Room.databaseBuilder(ctx,Store::class.java,"healthmore.db").addMigrations(STORE_MIGRATION_1_2,STORE_MIGRATION_2_3,STORE_MIGRATION_3_4).build()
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
   tap("Browse",true);input("UA");tap(uricLabel)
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
  val db=Room.databaseBuilder(ctx,Store::class.java,"healthmore.db").addMigrations(STORE_MIGRATION_1_2,STORE_MIGRATION_2_3,STORE_MIGRATION_3_4).build()
  val dao=db.records()
  check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()}){"Requires clean isolated emulator"}
  prefs.edit().remove(QUICK_IDS).remove(PIN_ORDER).remove("pins").remove("unit.UA").remove("detailPeriod").putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).commit()
  val activity=inst.startActivitySync(Intent(ctx,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
  try{
   waitNode{it.text?.toString()=="Summary"}
   tap("Browse",true)
   tap("Filter metrics");tap("Additional")
   input("UA")
   waitNode{it.text?.toString()==uricLabel&&!it.isEditable}
   tap(uricLabel)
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
   seek(uricLabel)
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
   input("UA");tap(uricLabel)
   seek("Show All Data");tap("Show All Data")
   tap("Edit");seek("Delete");tap("Delete")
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
   waitNode{it.text?.toString()=="Share"};val en=latestReport("md").readText();assertTrue(en.startsWith("# HealthMore"));assertTrue(en.contains("Measured at (UTC)"));assertFalse(en.contains("测量时间"));assertTrue(en.contains(localizedReportMetrics(ctx,listOf(catalog(ctx).first{it.id=="UA"}),java.util.Locale.ENGLISH).single().title));assertTrue(en.contains("μmol/L"));capture("06-default-english-markdown.png");tap("Close")
   seekWithSystemSwipe("App language");tap("简体中文");tap("Generate");waitNode{it.text?.toString()=="Share"};val zh=latestReport("md").readText();assertTrue(zh.startsWith("# 健康益"));assertTrue(zh.contains("测量时间"));assertTrue(zh.contains("血尿酸"));capture("07-chinese-markdown.png");tap("Close")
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
