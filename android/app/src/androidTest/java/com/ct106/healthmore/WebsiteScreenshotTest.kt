package com.ct106.healthmore

import android.app.LocaleManager
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import android.os.LocaleList
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import android.view.accessibility.AccessibilityNodeInfo
import androidx.room.Room
import kotlinx.coroutines.runBlocking
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File

/** Real native captures only, for a disposable Android emulator with synthetic data. */
@RunWith(AndroidJUnit4::class)
class WebsiteScreenshotTest {
    private val inst=InstrumentationRegistry.getInstrumentation()
    private val context=inst.targetContext
    private val automation=inst.uiAutomation
    private data class LocaleCase(val tag:String,val summary:String,val browse:String,val settings:String,
        val kidney:String,val export:String,val backup:String,val later:String,val exportTab:String)
    private val cases=listOf(
        LocaleCase("zh-Hans","摘要","浏览","设置","肾功能","导出数据","加密备份","稍后","导出"),
        LocaleCase("zh-Hant","摘要","瀏覽","設定","腎功能","匯出資料","加密備份","稍後","匯出"),
        LocaleCase("en","Summary","Browse","Settings","Kidney","Export data","Encrypted backup","Later","Export"),
        LocaleCase("ja","概要","ブラウズ","設定","腎機能","データをエクスポート","暗号化バックアップ","後で","書き出し"),
        LocaleCase("ko","요약","둘러보기","설정","신장 기능","데이터 내보내기","암호화 백업","나중에","내보내기"),
        LocaleCase("de","Zusammenfassung","Übersicht","Einstellungen","Nierenfunktion","Daten exportieren","Verschlüsseltes Backup","Später","Export"),
        LocaleCase("fr","Résumé","Parcourir","Réglages","Reins","Exporter les données","Sauvegarde chiffrée","Plus tard","Exporter"),
        LocaleCase("es","Resumen","Explorar","Ajustes","Riñón","Exportar datos","Copia cifrada","Más tarde","Exportar"),
        LocaleCase("it","Riepilogo","Sfoglia","Impostazioni","Reni","Esporta dati","Backup crittografato","Più tardi","Esporta")
    )
    private fun creatinineTitle(c:LocaleCase):String =
        localizedReportMetrics(context,listOf(catalog(context).first{it.id=="Cr"}),java.util.Locale.forLanguageTag(c.tag)).single().title
    private fun nodes():List<AccessibilityNodeInfo> {
        val root=automation.rootInActiveWindow ?: return emptyList()
        fun descend(n:AccessibilityNodeInfo):List<AccessibilityNodeInfo> = listOf(n)+(0 until n.childCount).flatMap { n.getChild(it)?.let(::descend) ?: emptyList() }
        return descend(root)
    }
    private fun bounds(node:AccessibilityNodeInfo)=Rect().apply { node.getBoundsInScreen(this) }
    private fun matching(s:String)=nodes().filter { it.isVisibleToUser && (it.text?.toString()==s || it.contentDescription?.toString()==s) && !bounds(it).isEmpty }
    private fun waitFor(label:String,timeout:Long=6000): List<AccessibilityNodeInfo> {
        val end=SystemClock.uptimeMillis()+timeout
        do { val result=matching(label); if(result.isNotEmpty()) return result; SystemClock.sleep(250) } while(SystemClock.uptimeMillis()<end)
        error("Missing $label; visible labels: ${nodes().mapNotNull { it.text?.toString() ?: it.contentDescription?.toString() }.take(25)}")
    }
    private fun waitForMetric(label:String) {
        val end=SystemClock.uptimeMillis()+6000
        do {
            if(nodes().any{it.isVisibleToUser && !it.isEditable && listOf(it.text?.toString(),it.contentDescription?.toString()).any{v->v?.contains(label)==true}}) return
            SystemClock.sleep(200)
        }while(SystemClock.uptimeMillis()<end)
        error("No localized native metric row: $label")
    }
    private fun touch(x:Float,y:Float) {
        val now=SystemClock.uptimeMillis()
        for(action in listOf(MotionEvent.ACTION_DOWN,MotionEvent.ACTION_UP)) {
            val event=MotionEvent.obtain(now,SystemClock.uptimeMillis(),action,x,y,0).apply { source=InputDevice.SOURCE_TOUCHSCREEN }
            automation.injectInputEvent(event,true);event.recycle()
        }
        SystemClock.sleep(450)
    }
    private fun tap(label:String,bottom:Boolean=false) {
        val matches=waitFor(label)
        val node=if(bottom) matches.maxBy { bounds(it).centerY() } else matches.first()
        if(bottom){val b=bounds(node);touch(b.centerX().toFloat(),b.centerY().toFloat());return}
        // Compose often exposes the text separately from the actionable parent.
        // Use the actual accessibility click when available, including clipped settings rows.
        var current:AccessibilityNodeInfo?=node
        repeat(4) {
            val target=current ?: return@repeat
            if(target.isClickable && target.performAction(AccessibilityNodeInfo.ACTION_CLICK)) {
                SystemClock.sleep(500);return
            }
            current=target.parent
        }
        val rect=bounds(node);touch(rect.centerX().toFloat(),rect.centerY().toFloat())
    }
    private fun scroll() {
        val image=automation.takeScreenshot() ?: error("No screenshot")
        val x=image.width*.5f; val from=image.height*.79f; val to=image.height*.32f; image.recycle()
        val start=SystemClock.uptimeMillis()
        for(i in 0..15) {
            val action=when(i){0->MotionEvent.ACTION_DOWN;15->MotionEvent.ACTION_UP;else->MotionEvent.ACTION_MOVE}
            val event=MotionEvent.obtain(start,SystemClock.uptimeMillis(),action,x,from+(to-from)*i/15,0).apply { source=InputDevice.SOURCE_TOUCHSCREEN }
            automation.injectInputEvent(event,true);event.recycle();SystemClock.sleep(23)
        }
        SystemClock.sleep(500)
    }
    private fun screenshot(output:File,tag:String,name:String) {
        SystemClock.sleep(850)
        val bitmap=automation.takeScreenshot() ?: error("No screenshot")
        val dest=File(output,"website-$tag-android-$name.png")
        dest.outputStream().use { check(bitmap.compress(Bitmap.CompressFormat.PNG,100,it)) }
        bitmap.recycle()
        assertTrue(dest.length()>0)
    }
    @Test fun sixLocales() {
        if(InstrumentationRegistry.getArguments().getString("websiteFixtures")!="yes") return
        require(Build.VERSION.SDK_INT>=33 && (Build.FINGERPRINT.contains("generic") || Build.HARDWARE=="ranchu")) { "A disposable emulator is required" }
        val fixtureRows=listOf(
            Reading("website-demo-ua","UA",382.0,"μmol/L",382.0,"μmol/L",System.currentTimeMillis(),""),
            Reading("website-demo-cr","Cr",80.0,"μmol/L",80.0,"μmol/L",System.currentTimeMillis(),""),
            Reading("website-demo-alt","ALT",25.0,"U/L",25.0,"U/L",System.currentTimeMillis(),"")
        )
        // Refuse to capture any existing records. Only this test creates and removes its named fixtures.
        val fixtureDb=Room.databaseBuilder(context,Store::class.java,"healthmore.db").addMigrations(STORE_MIGRATION_1_2,STORE_MIGRATION_2_3,STORE_MIGRATION_3_4).build()
        runBlocking {
            check(fixtureDb.records().allRows().isEmpty() && fixtureDb.records().allCustom().isEmpty()) { "Screenshot run requires a clean disposable emulator" }
            fixtureDb.records().insertRows(fixtureRows)
        }
        fixtureDb.close()
        context.getSharedPreferences("settings",0).edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true)
            .putBoolean("health_scope_v2_seen",true).commit()
        val output=File(context.filesDir,"website-screenshots").apply { mkdirs() }
        val localeManager=context.getSystemService(LocaleManager::class.java)
        val previous=localeManager.applicationLocales
        val requested=InstrumentationRegistry.getArguments().getString("websiteLocales")?.split(',')?.filter { it.isNotBlank() }?.toSet()
        val selectedCases=if(requested==null) cases else cases.filter { it.tag in requested }
        require(selectedCases.isNotEmpty())
        try {
            for(c in selectedCases) {
                inst.runOnMainSync { localeManager.applicationLocales=LocaleList.forLanguageTags(c.tag) }
                SystemClock.sleep(650)
                val activity=inst.startActivitySync(Intent(context,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
                SystemClock.sleep(1400)
                matching(c.later).firstOrNull()?.let { r-> val b=bounds(r);touch(b.centerX().toFloat(),b.centerY().toFloat()) }
                waitFor(c.summary)
                tap(c.browse,true)
                waitFor(c.browse)
                var field:AccessibilityNodeInfo?=null
                val searchDeadline=SystemClock.uptimeMillis()+6000
                while(SystemClock.uptimeMillis()<searchDeadline){
                    field=nodes().firstOrNull{it.isEditable&&it.isVisibleToUser}
                    if(field!=null)break
                    SystemClock.sleep(250)
                }
                val search=field?:error("No editable search field ${c.tag}: "+nodes().mapNotNull{it.text?.toString()?:it.contentDescription?.toString()}.take(24))
                val args=Bundle().apply { putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,c.kidney) }
                assertTrue("Native localized search ${c.tag}",search.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT,args))
                waitFor(c.kidney)
                waitForMetric(creatinineTitle(c))
                SystemClock.sleep(600)
                screenshot(output,c.tag,"13-browse")
                tap(c.summary,true)
                tap(c.settings)
                for(i in 0..15) { if(matching(c.export).isNotEmpty()) break; scroll() }
                for(i in 0..2) {
                    if(matching(c.backup).isNotEmpty()) break
                    if(matching(c.export).isEmpty()) scroll()
                    tap(c.export)
                    SystemClock.sleep(850)
                }
                waitFor(c.backup)
                screenshot(output,c.tag,"34-backup")
                inst.runOnMainSync { activity.finishAndRemoveTask() }
                SystemClock.sleep(350)
            }
        } finally {
            inst.runOnMainSync { localeManager.applicationLocales=previous }
            val cleanup=Room.databaseBuilder(context,Store::class.java,"healthmore.db").addMigrations(STORE_MIGRATION_1_2,STORE_MIGRATION_2_3,STORE_MIGRATION_3_4).build()
            try { runBlocking { fixtureRows.forEach { cleanup.records().remove(it) } } } finally { cleanup.close() }
        }
    }
    /** Store captures use real app surfaces with a carefully seeded, entirely synthetic lab record. */
    @Test fun storeLocales() {
        if(InstrumentationRegistry.getArguments().getString("storeFixtures")!="yes")return
        require(Build.VERSION.SDK_INT>=33 && Build.HARDWARE=="ranchu")
        val requested=InstrumentationRegistry.getArguments().getString("storeLocales")?.split(',')?.toSet()
        val compact=InstrumentationRegistry.getArguments().getString("storeCompact")=="yes"
        val exportOnly=InstrumentationRegistry.getArguments().getString("storeExportOnly")=="yes"
        val captureFormats=InstrumentationRegistry.getArguments().getString("storeFormats")!="no"
        val foldMode=InstrumentationRegistry.getArguments().getString("storeFold").orEmpty()
        val chosen=cases.filter{requested==null || it.tag in requested};require(chosen.isNotEmpty())
        val db=HealthDatabase.get(context);val dao=db.records()
        check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()})
        val now=java.time.LocalDate.now().atTime(8,30).atZone(java.time.ZoneId.systemDefault()).toInstant().toEpochMilli()
        val metrics=catalog(context).associateBy{it.id}
        val values=mapOf("UA" to listOf(358.0,346.0,362.0,352.0,371.0,359.0,345.0,361.0,354.0),
            "Cr" to listOf(78.0,81.0,76.0,83.0,80.0,79.0,82.0,78.0,81.0),"ALT" to listOf(27.0,28.0,24.0,26.0,22.0,25.0),
            "HbA1c" to listOf(5.5,5.4,5.3),"TC" to listOf(4.6,4.5,4.7,4.5),"TG" to listOf(1.2,1.3,1.1,1.2),"CysC" to listOf(0.83,0.80,0.86,0.82),"BUN" to listOf(14.2,13.8,14.5,14.0),"AST" to listOf(22.0,24.0,21.0,22.0))
        val rows=values.flatMap{(id,list)->val metric=metrics.getValue(id);list.mapIndexed{i,v->Reading(metric=id,raw=v,unit=metric.unit,value=v,base=metric.unit,time=now-(list.lastIndex-i)*3L*86400000L,note="")}}
        runBlocking{dao.insertRows(rows)}
        val prefs=context.getSharedPreferences("settings",0);val pins=listOf("UA","HbA1c","Cr","ALT","TC","TG")
        prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).putBoolean("health_scope_v2_seen",true).putStringSet("pins",pins.toSet()).putInt("detailPeriod",30).commit()
        saveOrderedIds(prefs,PIN_ORDER,pins);saveOrderedIds(prefs,QUICK_IDS,listOf("UA","Cr"))
        val out=File(context.filesDir,"store-screenshots").apply{mkdirs()}
        val lm=context.getSystemService(LocaleManager::class.java);val old=lm.applicationLocales
        fun storeShot(locale:String,name:String){
            SystemClock.sleep(500)
            var shot:Bitmap?=null
            repeat(5){if(shot==null){shot=automation.takeScreenshot();if(shot==null)SystemClock.sleep(500)}}
            val b=shot?:error("Screenshot unavailable")
            val dest=File(out,locale).apply{mkdirs()}.resolve("$name.png")
            b.setHasAlpha(false);dest.outputStream().use{check(b.compress(Bitmap.CompressFormat.PNG,100,it))};b.recycle()
            assertTrue(dest.length()>1000)
        }
        fun back(){automation.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_BACK);SystemClock.sleep(400)}
        fun shell(cmd:String):String=android.os.ParcelFileDescriptor.AutoCloseInputStream(automation.executeShellCommand(cmd)).bufferedReader().use{it.readText()}
        fun captureExports(c:LocaleCase){
            tap(c.exportTab,true);waitFor(c.exportTab);storeShot(c.tag,"06-export")
            if(!captureFormats)return
            repeat(7){if(matching("PNG").isNotEmpty())return@repeat;scroll()}
            waitFor("PNG");storeShot(c.tag,"08-formats")
        }
        try{
            for(c in chosen){
                inst.runOnMainSync{lm.applicationLocales=LocaleList.forLanguageTags(c.tag)};SystemClock.sleep(500)
                val activity=inst.startActivitySync(Intent(context,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
                try{
                    waitFor(c.summary);if(exportOnly){captureExports(c);continue};val ua=localizedReportMetrics(context,listOf(metrics.getValue("UA")),java.util.Locale.forLanguageTag(c.tag)).single().title
                    waitForMetric(ua)
                    if(foldMode!="wide")storeShot(c.tag,"01-summary")
                    if(foldMode=="outer"){captureExports(c);continue}
                    tap(c.browse,true);waitFor(c.browse);storeShot(c.tag,"02-supplemental")
                    if(foldMode=="square")continue
                    val search=nodes().first{it.isEditable&&it.isVisibleToUser}
                    assertTrue(search.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT,Bundle().apply{putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,c.kidney)}))
                    waitForMetric(creatinineTitle(c));if(foldMode!="wide")storeShot(c.tag,"05-search")
                    tap(ua);waitFor(t("添加数据","加入資料","Add data"));storeShot(c.tag,"03-trend")
                    if(foldMode=="wide")continue
                    if(!compact){tap(t("添加数据","加入資料","Add data"));SystemClock.sleep(700)
                    val fields=nodes().filter{it.isEditable&&it.isVisibleToUser}
                    assertTrue(fields.isNotEmpty());fields.first().performAction(AccessibilityNodeInfo.ACTION_SET_TEXT,Bundle().apply{putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,"365")})
                    SystemClock.sleep(350);if(shell("dumpsys input_method").contains("mInputShown=true"))back()
                    storeShot(c.tag,"04-quick-record")}
                    // A fresh Summary route avoids stale keyboard/search scroll between screenshot pages.
                    inst.runOnMainSync{activity.finishAndRemoveTask()};SystemClock.sleep(350)
                    val next=inst.startActivitySync(Intent(context,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
                    try{
                        waitFor(c.summary);captureExports(c)
                        if(!compact){tap(c.summary,true);tap(c.settings);waitFor(c.settings);storeShot(c.tag,"07-privacy")}
                    }finally{inst.runOnMainSync{next.finishAndRemoveTask()}}
                }finally{if(!activity.isFinishing)inst.runOnMainSync{activity.finishAndRemoveTask()}}
                SystemClock.sleep(200)
            }
        }finally{
            inst.runOnMainSync{lm.applicationLocales=old};runBlocking{rows.forEach{dao.remove(it)}}
            prefs.edit().remove("pins").remove(PIN_ORDER).remove(QUICK_IDS).remove("detailPeriod").commit()
        }
    }

}
