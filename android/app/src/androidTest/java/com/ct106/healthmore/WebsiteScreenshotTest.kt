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
        val kidney:String,val creatinine:String,val export:String,val backup:String,val later:String)
    private val cases=listOf(
        LocaleCase("zh-Hans","摘要","浏览","设置","肾功能","肌酐","导出数据","加密备份","稍后"),
        LocaleCase("zh-Hant","摘要","瀏覽","設定","腎功能","肌酐","匯出資料","加密備份","稍後"),
        LocaleCase("en","Summary","Browse","Settings","Kidney","Creatinine","Export data","Encrypted backup","Later"),
        LocaleCase("ja","概要","ブラウズ","設定","腎機能","クレアチニン","データをエクスポート","暗号化バックアップ","後で"),
        LocaleCase("ko","요약","둘러보기","설정","신장 기능","크레아티닌","데이터 내보내기","암호화 백업","나중에"),
        LocaleCase("de","Zusammenfassung","Übersicht","Einstellungen","Nierenfunktion","Kreatinin","Daten exportieren","Verschlüsseltes Backup","Später")
    )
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
        val fixtureDb=Room.databaseBuilder(context,Store::class.java,"healthmore.db").addMigrations(STORE_MIGRATION_1_2).build()
        runBlocking {
            check(fixtureDb.records().allRows().isEmpty() && fixtureDb.records().allCustom().isEmpty()) { "Screenshot run requires a clean disposable emulator" }
            fixtureDb.records().insertRows(fixtureRows)
        }
        fixtureDb.close()
        context.getSharedPreferences("settings",0).edit().putBoolean("health_prompt_seen",true)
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
                val field=nodes().firstOrNull { it.isEditable && it.isVisibleToUser } ?: error("No editable search field")
                val args=Bundle().apply { putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,c.kidney) }
                assertTrue("Native localized search ${c.tag}",field.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT,args))
                waitFor(c.kidney)
                waitForMetric(c.creatinine)
                SystemClock.sleep(600)
                screenshot(output,c.tag,"13-browse")
                tap(c.summary,true)
                tap(c.settings)
                for(i in 0..5) { if(matching(c.export).isNotEmpty()) break; scroll() }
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
            val cleanup=Room.databaseBuilder(context,Store::class.java,"healthmore.db").addMigrations(STORE_MIGRATION_1_2).build()
            try { runBlocking { fixtureRows.forEach { cleanup.records().remove(it) } } } finally { cleanup.close() }
        }
    }
}
