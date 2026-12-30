package com.ct106.healthmore

import android.widget.FrameLayout
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.glance.appwidget.compose
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.provideContent
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Test

class DesktopTest {
    @Test fun widgetUnitTypography() {
        val test = InstrumentationRegistry.getInstrumentation()
        val context = test.targetContext
        val points = listOf(295.0,317.0,308.0,344.0,322.0,350.0,320.0).mapIndexed { i,v ->
            Reading(metric="UA",raw=v,unit="μmol/L",value=v,base="μmol/L",time=i.toLong(),note="")
        }
        val row = DesktopRow("UA","尿酸","320","微摩尔/升","12月29日 09:30",points,colorKey="Kidney")
        val widget = object: GlanceAppWidget() {
            override suspend fun provideGlance(context: android.content.Context, id: androidx.glance.GlanceId) {
                provideContent { WidgetBody(row,1) }
            }
        }
        val prefs=context.getSharedPreferences("settings",0)
        val previous=prefs.getBoolean(widgetQuickKey(1),true)
        val baselines=mutableMapOf<Int,Int>()
        try { for(width in listOf(136,160,320)) for(show in listOf(true,false)) {
            prefs.edit().putBoolean(widgetQuickKey(1),show).commit()
            val remote = runBlocking { widget.compose(context,size=DpSize(width.dp,160.dp)) }
            test.runOnMainSync {
                val view = remote.apply(context,FrameLayout(context))
                val density = context.resources.displayMetrics.density
                fun exact(dp:Int) = View.MeasureSpec.makeMeasureSpec((dp*density).toInt(),View.MeasureSpec.EXACTLY)
                view.measure(exact(width),exact(160))
                view.layout(0,0,view.measuredWidth,view.measuredHeight)
                val labels = mutableListOf<TextView>()
                fun collect(v:View) {
                    if(v is TextView) labels.add(v)
                    if(v is ViewGroup) repeat(v.childCount) { collect(v.getChildAt(it)) }
                }
                collect(view)
                val number = labels.first { it.text.toString()==row.text }
                val unit = labels.first { it.text.toString()==row.unit }
                assertTrue(number.textSize > unit.textSize)
                assertTrue(unit.width > 0 && unit.height > 0)
                assertEquals(0,unit.layout.getEllipsisCount(0))
                val date=labels.first{it.text.toString()==row.time}
                var y=date.baseline
                var child:View=date
                while(child !== view){y+=child.top;child=child.parent as View}
                if(show)baselines[width]=y else assertEquals("Date baseline at width "+width,baselines[width],y)
                val image = android.graphics.Bitmap.createBitmap(view.width,view.height,android.graphics.Bitmap.Config.ARGB_8888)
                view.draw(android.graphics.Canvas(image))
                context.cacheDir.resolve("unit-$width-$show.png").outputStream().use {
                    image.compress(android.graphics.Bitmap.CompressFormat.PNG,100,it)
                }
            }
        } } finally {prefs.edit().putBoolean(widgetQuickKey(1),previous).commit()}
    }

    // Only run with a disposable emulator and a temporary appwidget grantbind.
    @Test fun configuredHostInstances() {
        org.junit.Assume.assumeTrue(InstrumentationRegistry.getArguments().getString("widgetHost")=="true")
        val test=InstrumentationRegistry.getInstrumentation()
        val context=test.targetContext
        val prefs=context.getSharedPreferences("settings",0)
        check(!prefs.contains(DESKTOP_ENABLED) && !prefs.getBoolean(SECURITY_ENABLED,false))
        val manager=android.appwidget.AppWidgetManager.getInstance(context)
        val provider=android.content.ComponentName(context,HealthWidgetReceiver::class.java)
        val host=android.appwidget.AppWidgetHost(context,7901)
        val ids=List(2){host.allocateAppWidgetId()}
        try {
            assertTrue(desktopAllowed(prefs))
            for(id in ids) {
                assertTrue(manager.bindAppWidgetIdIfAllowed(id,provider))
                assertEquals(android.content.ComponentName(context,WidgetConfigurationActivity::class.java),
                    manager.getAppWidgetInfo(id).configure)
            }
            val metrics=catalog(context)
            for((id,key) in listOf(ids[0] to "UA",ids[1] to "ALT",ids[0] to "Cr")) {
                val intent=android.content.Intent(context,WidgetConfigurationActivity::class.java)
                    .putExtra(android.appwidget.AppWidgetManager.EXTRA_APPWIDGET_ID,id)
                    .addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                val activity=test.startActivitySync(intent)
                test.waitForIdleSync()
                val title=metrics.first { it.id==key }.title
                val ui=test.uiAutomation
                var clicked=false
                var phase="launch"
                for(step in 1..40) {
                    Thread.sleep(150)
                    val root=ui.rootInActiveWindow ?: continue
                    fun findInput(n:android.view.accessibility.AccessibilityNodeInfo, label:String?=null):android.view.accessibility.AccessibilityNodeInfo? {
                        if(if(label==null) n.isEditable else n.text?.toString()?.contains(label)==true && !n.isEditable) return n
                        for(i in 0 until n.childCount) {
                            val child=n.getChild(i) ?: continue
                            findInput(child,label)?.let {return it}
                        }
                        return null
                    }
                    phase="root"
                    val input=findInput(root) ?: continue
                    phase="input"
                    if(input.text?.toString()!=key) {
                        input.performAction(android.view.accessibility.AccessibilityNodeInfo.ACTION_SET_TEXT,android.os.Bundle().apply {
                            putCharSequence(android.view.accessibility.AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,key)
                        })
                        continue
                    }
                    phase="results"
                    var node=findInput(root,title) ?: continue
                    phase="click"
                    while(!node.isClickable && node.parent!=null) node=node.parent
                    clicked=node.performAction(android.view.accessibility.AccessibilityNodeInfo.ACTION_CLICK)
                    if(clicked) break
                }
                assertTrue("Configure widget: $phase",clicked)
                for(step in 1..40) {
                    if(activity.isFinishing) break
                    Thread.sleep(150)
                }
                assertEquals(key,widgetSelection(prefs,id))
                assertTrue(activity.isFinishing)
            }
            assertEquals("ALT",widgetSelection(prefs,ids[1]))
        } finally {
            for(id in ids) host.deleteAppWidgetId(id)
            host.deleteHost()
            prefs.edit().remove(DESKTOP_ENABLED).apply()
        }
    }
    @Test fun independentWidgets() {
        val prefs=InstrumentationRegistry.getInstrumentation().targetContext.getSharedPreferences("widgetSelectionTest",0)
        prefs.edit().clear().putBoolean(DESKTOP_ENABLED,true)
            .putString(widgetKey(42),"UA").putString(widgetKey(43),"ALT").apply()
        assertEquals("UA", widgetSelection(prefs,42))
        assertEquals("ALT", widgetSelection(prefs,43))
        assertTrue(widgetShowsQuick(prefs,42))
        prefs.edit().putBoolean(widgetQuickKey(42),false).apply()
        assertFalse(widgetShowsQuick(prefs,42));assertTrue(widgetShowsQuick(prefs,43))
        assertNull(widgetSelection(prefs,44))
        prefs.edit().putString(widgetKey(42),"Cr").apply()
        assertEquals("Cr", widgetSelection(prefs,42))
        assertEquals("ALT", widgetSelection(prefs,43))
        prefs.edit().remove(widgetKey(42)).apply()
        assertNull(widgetSelection(prefs,42))
        assertEquals("ALT", widgetSelection(prefs,43))
        prefs.edit().putBoolean(SECURITY_ENABLED,true).apply()
        assertNull(widgetSelection(prefs,43))
    }
    @Test fun routesAndLockedWidget() {
        val test=InstrumentationRegistry.getInstrumentation()
        val context=test.targetContext
        val prefs=context.getSharedPreferences("desktopTest",0)
        assertNull(desktopRequest(android.content.Intent()))
        for(add in listOf(false,true)) {
            assertEquals(DesktopRequest("UA",add),desktopRequest(desktopIntent(context,"UA",add)))
        }
        prefs.edit().clear().apply()
        assertTrue(desktopAllowed(prefs))
        prefs.edit().putBoolean(DESKTOP_ENABLED,false).apply()
        assertTrue(desktopAllowed(prefs))
        prefs.edit().putBoolean(SECURITY_ENABLED,true).apply()
        assertFalse(desktopAllowed(prefs))
        for(width in listOf(160,320)) {
            val remote=runBlocking { HealthMoreWidget().compose(context,size=DpSize(width.dp,160.dp)) }
            test.runOnMainSync { assertNotNull(remote.apply(context,FrameLayout(context))) }
        }
    }
}
