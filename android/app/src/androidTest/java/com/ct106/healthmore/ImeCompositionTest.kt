package com.ct106.healthmore

import android.graphics.Rect
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import android.view.accessibility.AccessibilityNodeInfo
import androidx.compose.ui.text.input.EditProcessor
import androidx.compose.ui.text.input.SetComposingTextCommand
import androidx.compose.ui.text.input.CommitTextCommand
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.TextRange
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith

/** Real keyboard first-key regression plus native Compose composing-edit sequence. */
@RunWith(AndroidJUnit4::class)
class ImeCompositionTest {
    private val inst=InstrumentationRegistry.getInstrumentation()
    private val automation=inst.uiAutomation
    private fun nodes(n:AccessibilityNodeInfo?=automation.rootInActiveWindow):List<AccessibilityNodeInfo> =
        if(n==null) emptyList() else listOf(n)+(0 until n.childCount).flatMap{nodes(n.getChild(it))}
    private fun waitNode(predicate:(AccessibilityNodeInfo)->Boolean):AccessibilityNodeInfo {
        val end=SystemClock.uptimeMillis()+6000
        do { nodes().firstOrNull(predicate)?.let{return it}; SystemClock.sleep(120) }while(SystemClock.uptimeMillis()<end)
        error("Expected accessibility node unavailable: "+nodes().mapNotNull{it.text})
    }
    private fun tap(node:AccessibilityNodeInfo) {
        val r=Rect().also{node.getBoundsInScreen(it)}
        val now=SystemClock.uptimeMillis()
        listOf(MotionEvent.ACTION_DOWN,MotionEvent.ACTION_UP).forEach{action->
            val e=MotionEvent.obtain(now,SystemClock.uptimeMillis(),action,r.centerX().toFloat(),r.centerY().toFloat(),0)
            e.source=InputDevice.SOURCE_TOUCHSCREEN;automation.injectInputEvent(e,true);e.recycle()
        }
        SystemClock.sleep(400)
    }
    @Test fun firstComposingKeySurvivesSearchResultsRecomposition() {
        val context=inst.targetContext
        val prefs=context.getSharedPreferences("settings",0)
        val originalMode=if(prefs.contains("show_system_health"))prefs.getBoolean("show_system_health",false) else null
        val originalSeen=if(prefs.contains("health_mode_prompt_seen"))prefs.getBoolean("health_mode_prompt_seen",false) else null
        // Real UI smoke test without setting any health permission or touching records.
        prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).commit()
        try {
            ActivityScenario.launch(MainActivity::class.java).use { scenario ->
                val browse=t("浏览","瀏覽","Browse")
                tap(waitNode{it.isVisibleToUser && it.text?.toString()==browse})
                tap(waitNode{it.isVisibleToUser && it.isEditable})
                inst.sendStringSync("n")
                waitNode{it.isEditable && it.text?.toString()=="n"}
                inst.sendStringSync("iao")
                val field=waitNode{it.isEditable && it.text?.toString()=="niao"}
                assertTrue(field.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT,android.os.Bundle().apply {
                    putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,"血压")
                }))
                val names=catalog(context).associateBy{it.id}
                for(id in listOf("BP")) {
                    val title=names.getValue(id).title
                    waitNode { it.isVisibleToUser && it.text?.toString()?.contains(title)==true }
                }
                waitNode { it.isEditable && it.isFocused && it.text?.toString()=="血压" }
            }
        } finally {
            prefs.edit().apply {
                if(originalMode==null) remove("show_system_health") else putBoolean("show_system_health",originalMode)
                if(originalSeen==null) remove("health_mode_prompt_seen") else putBoolean("health_mode_prompt_seen",originalSeen)
            }.commit()
        }
    }
    @Test fun nativeCompositionRangesPreserveChineseAndJapaneseFirstKey() {
        val processor=EditProcessor()
        var value=TextFieldValue()
        processor.reset(value,null)
        fun compose(input:String,expected:String,range:TextRange) {
            value=processor.apply(listOf(SetComposingTextCommand(input,1)))
            assertEquals(expected,value.text);assertEquals(range,value.composition)
            // Match all app input callbacks: store the entire emitted value without normalization.
            processor.reset(value,null)
        }
        fun commit(input:String,expected:String) {
            value=processor.apply(listOf(CommitTextCommand(input,1)))
            assertEquals(expected,value.text);assertNull(value.composition)
            processor.reset(value,null)
        }
        compose("n","n",TextRange(0,1));compose("niao","niao",TextRange(0,4));commit("尿","尿")
        compose("s","尿s",TextRange(1,2));compose("suan","尿suan",TextRange(1,5));commit("酸","尿酸")
        value=TextFieldValue();processor.reset(value,null)
        compose("に","に",TextRange(0,1));compose("にょう","にょう",TextRange(0,3));commit("尿","尿")
        compose("さ","尿さ",TextRange(1,2));compose("さん","尿さん",TextRange(1,3));commit("酸","尿酸")
    }

}
