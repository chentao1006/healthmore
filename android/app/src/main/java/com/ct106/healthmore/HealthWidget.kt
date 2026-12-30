package com.ct106.healthmore

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.drawable.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.*
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.*
import androidx.glance.action.clickable
import androidx.glance.appwidget.*
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.layout.*
import androidx.glance.text.*
import androidx.glance.color.ColorProvider
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.graphics.drawscope.CanvasDrawScope
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.room.Room
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.util.UUID

internal fun widgetKey(id: Int) = "widget.metric.$id"
internal fun widgetQuickKey(id: Int) = "widget.quick.$id"
internal fun widgetShowsQuick(prefs:SharedPreferences,id:Int)=prefs.getBoolean(widgetQuickKey(id),true)
// Bounded display-only cache in private non-backed-up storage, never Room.
internal object WidgetHealthPreview {
    private const val name="widget-health-preview.json"
    private fun file(context:Context)=android.util.AtomicFile(java.io.File(context.noBackupFilesDir,name))
    @Synchronized fun clear(context:Context){file(context).delete()}
    @Synchronized fun publish(context:Context,health:HealthSnapshot,enabled:Boolean) {
        val prefs=context.getSharedPreferences("settings",Context.MODE_PRIVATE)
        if(!enabled || !desktopAllowed(prefs) || !health.granted){clear(context);return}
        val obj=org.json.JSONObject()
        obj.put("ids",org.json.JSONArray(health.systemMetrics.sorted()))
        val rows=org.json.JSONObject()
        health.rows.filter {it.isHealthReading() && it.value.isFinite() && it.secondary?.isFinite()!=false}
            .groupBy {it.metric}.forEach { (id,values)->
                rows.put(id,org.json.JSONArray(values.sortedByDescending{it.time}.take(14).map {r->
                    org.json.JSONObject().put("value",r.value).put("time",r.time).put("unit",r.unit).apply {
                        r.secondary?.let{put("secondary",it)}
                    }
                }))
            }
        obj.put("rows",rows)
        val target=file(context)
        var stream:java.io.FileOutputStream?=null
        try {stream=target.startWrite();stream.write(obj.toString().toByteArray());target.finishWrite(stream)}
        catch(_:Exception){stream?.let{target.failWrite(it)};target.delete()}
    }
    @Synchronized private fun read(context:Context):org.json.JSONObject? {
        val prefs=context.getSharedPreferences("settings",Context.MODE_PRIVATE)
        if(!desktopAllowed(prefs) || !prefs.getBoolean("show_system_health",false))return null
        return runCatching{org.json.JSONObject(String(file(context).readFully()))}.getOrNull()
    }
    fun ids(context:Context):Set<String> {
        val ids=read(context)?.optJSONArray("ids")?:return emptySet()
        return (0 until ids.length()).map{ids.getString(it)}.toSet()
    }
    fun rows(context:Context,id:String):List<Reading> {
        val array=read(context)?.optJSONObject("rows")?.optJSONArray(id)?:return emptyList()
        return (0 until array.length()).mapNotNull {i-> runCatching {
            val r=array.getJSONObject(i);val value=r.getDouble("value");val unit=r.getString("unit")
            Reading("health-connect:widget:$id:$i",id,value,unit,value,unit,r.getLong("time"),"",secondary=r.optDouble("secondary").takeIf{it.isFinite()})
        }.getOrNull() }
    }
}
internal fun widgetSelection(prefs: SharedPreferences, id: Int): String? =
    if (desktopAllowed(prefs)) prefs.getString(widgetKey(id), null) else null

internal const val DESKTOP_ENABLED="desktopEnabled"
private const val OPEN="com.ct106.healthmore.OPEN"
private const val ADD="com.ct106.healthmore.ADD"

internal object HealthDatabase {
    @Volatile private var store:Store?=null
    fun get(context:Context):Store=store ?: synchronized(this) {
        store ?: Room.databaseBuilder(context.applicationContext,Store::class.java,"healthmore.db")
            .addMigrations(STORE_MIGRATION_1_2,STORE_MIGRATION_2_3,STORE_MIGRATION_3_4).build().also {store=it}
    }
}

internal data class DesktopRequest(val metric:String,val add:Boolean)
internal fun desktopRequest(intent:Intent?):DesktopRequest? {
    if(intent?.action!=ADD && intent?.action!=OPEN) return null
    val key=intent.getStringExtra("metric")?.takeIf { it.isNotBlank() && it.length<=64 } ?: return null
    return DesktopRequest(key,intent.action==ADD)
}
internal fun desktopIntent(context:Context,key:String,add:Boolean):Intent =
    Intent(context,MainActivity::class.java).apply {
        action=if(add) ADD else OPEN
        identifier=UUID.nameUUIDFromBytes((action+key).toByteArray()).toString()
        putExtra("metric",key)
        flags=Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
    }

internal fun desktopAllowed(prefs:SharedPreferences)=
    !prefs.getBoolean(SECURITY_ENABLED,false)

internal fun publishShortcuts(context:Context,metrics:List<Metric>) {
    val service=context.getSystemService(ShortcutManager::class.java) ?: return
    val prefs=context.getSharedPreferences("settings",Context.MODE_PRIVATE)
    val allowed=if(desktopAllowed(prefs)) metrics.take(5) else emptyList()
    val shortcuts=allowed.flatMap { m ->
        listOf(true,false).map { add ->
            val launch=desktopIntent(context,m.id,add)
            val text=if(add) "+ "+m.title else m.title
            ShortcutInfo.Builder(context,requireNotNull(launch.identifier))
                .setShortLabel(text)
                .setLongLabel(context.getString(if(add) R.string.desktop_log else R.string.desktop_open)+" · "+m.title)
                .setActivity(ComponentName(context,MainActivity::class.java))
                .setIcon(Icon.createWithResource(context,if(add) android.R.drawable.ic_input_add else R.mipmap.ic_launcher))
                .setIntent(launch).build()
        }
    }.take(service.maxShortcutCountPerActivity)
    val ids=shortcuts.map{it.id}.toSet()
    val outdated=(service.dynamicShortcuts+service.pinnedShortcuts).map{it.id}.distinct().filterNot(ids::contains)
    if(outdated.isNotEmpty()) service.disableShortcuts(outdated)
    if(shortcuts.isEmpty()) { service.removeAllDynamicShortcuts();return }
    service.enableShortcuts(ids.toList())
    val existing=service.dynamicShortcuts.map{it.id to it.shortLabel.toString()}
    if(existing!=shortcuts.map{it.id to it.shortLabel.toString()}) service.setDynamicShortcuts(shortcuts)
}

internal data class DesktopRow(val key:String,val name:String,val text:String,val unit:String,val time:String,val points:List<Reading>,val customIcon:String?=null,val custom:Boolean=false,val colorKey:String="",val canRecord:Boolean=true,val paired:Boolean=false)

internal suspend fun widgetCatalog(context: Context): List<Metric> = withContext(Dispatchers.IO) {
    val prefs = context.getSharedPreferences("settings", Context.MODE_PRIVATE)
    if (!desktopAllowed(prefs)) return@withContext emptyList()
    val custom = HealthDatabase.get(context).records().allCustom().map {
        Metric(it.id,it.title,"",it.unit,mapOf(it.unit to 1.0),it.title,isCustom=true,customIcon=normalizedCustomIcon(it.icon))
    }
    val system = WidgetHealthPreview.ids(context)
    val definitions=catalog(context)
    val componentIds=definitions.flatMap{it.fields}.toSet()
    custom + definitions.filter { it.id !in legacyGlucoseIds && ((it.id in system || it.availableLocally) && it.id !in componentIds) }
}

private suspend fun desktopRow(context: Context, id: Int): DesktopRow? = withContext(Dispatchers.IO) {
    val prefs = context.getSharedPreferences("settings", Context.MODE_PRIVATE)
    val key = widgetSelection(prefs,id) ?: return@withContext null
    val m = widgetCatalog(context).firstOrNull { it.id == key } ?: return@withContext null
    val dao = HealthDatabase.get(context).records()
    val ids=if(m.id=="GLU") listOf("GLU","FPG","PPG") else listOf(m.id)
    val native = if(metricSource(m)==MetricSource.SYSTEM && canReadWidgetMetric(context,m.id)) WidgetHealthPreview.rows(context,m.id) else emptyList()
    val points=mergeHealthReadings(dao.desktopHistory(ids),native).take(14)
    val latest=points.firstOrNull()
    val (text,unit)=latest?.let {
        val (v,u)=displayReading(m,it,prefs.getString("unit."+m.id,null))
        m.readingText(v,it.secondary,u) to displayUnit(u,m)
    } ?: (context.getString(R.string.desktop_empty) to "")
    if (widgetSelection(prefs,id) == key)
        DesktopRow(m.id,m.title,text,unit,latest?.let{timestamp(it.time)} ?: "",points,m.customIcon,m.isCustom,metricGlyphKey(m),m.canCreateReading(),m.fields.isNotEmpty())
    else null
}

internal fun miniChart(rows:List<Reading>,ink:Color,subtle:Color,paired:Boolean,widthDp:Float,heightDp:Float,density:Float):Bitmap {
    val width=(widthDp*density).toInt().coerceAtLeast(1)
    val height=(heightDp*density).toInt().coerceAtLeast(1)
    val image=ImageBitmap(width,height)
    val points=cardTrendPoints(rows,paired)
    CanvasDrawScope().draw(Density(density),LayoutDirection.Ltr,androidx.compose.ui.graphics.Canvas(image),Size(width.toFloat(),height.toFloat())) {
        drawCardTrend(points,ink,subtle)
    }
    return image.asAndroidBitmap()
}

internal fun widgetCategoryGlyph(key:String,ink:Long):Bitmap {
    val image=ImageBitmap(96,96)
    CanvasDrawScope().draw(Density(1f),LayoutDirection.Ltr,androidx.compose.ui.graphics.Canvas(image),Size(96f,96f)) {
        drawCategoryGlyph(key,Color(ink))
    }
    return image.asAndroidBitmap()
}

internal var desktopRevision by mutableIntStateOf(0)

class HealthMoreWidget:GlanceAppWidget() {
    override val sizeMode=SizeMode.Exact
    override suspend fun provideGlance(context:Context,id:GlanceId) {
        val widgetId = GlanceAppWidgetManager(context).getAppWidgetId(id)
        val initialRevision=desktopRevision
        val initial=runCatching { desktopRow(context,widgetId) }.getOrNull()
        provideContent {
            val revision=desktopRevision
            var row by remember(revision) { mutableStateOf(if(revision==initialRevision) initial else null) }
            LaunchedEffect(revision) {
                if(revision!=initialRevision) row=runCatching { desktopRow(context,widgetId) }.getOrNull()
            }
            WidgetBody(row,widgetId)
        }
    }
}
class HealthWidgetReceiver:GlanceAppWidgetReceiver() {
    override val glanceAppWidget=HealthMoreWidget()
    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        val editor = context.getSharedPreferences("settings", Context.MODE_PRIVATE).edit()
        appWidgetIds.forEach { editor.remove(widgetKey(it)).remove(widgetQuickKey(it)) }
        editor.apply()
        super.onDeleted(context, appWidgetIds)
    }
}

@Composable internal fun WidgetBody(r:DesktopRow?, widgetId:Int) {
    val context=LocalContext.current
    val size=LocalSize.current

    // Glance 1.1's resource-ID ColorProvider overload is restricted. Resolve the existing
    // resource day/night palette through configuration contexts and use its public API.
    fun themed(id:Int):androidx.glance.unit.ColorProvider {
        fun mode(night:Int):Color {
            val configuration=android.content.res.Configuration(context.resources.configuration)
            configuration.uiMode=(configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK.inv()) or night
            return Color(context.createConfigurationContext(configuration).getColor(id))
        }
        return ColorProvider(day=mode(android.content.res.Configuration.UI_MODE_NIGHT_NO),night=mode(android.content.res.Configuration.UI_MODE_NIGHT_YES))
    }
    val main=themed(R.color.desktop_foreground)
    val subtle=themed(R.color.desktop_secondary)
    val accent=themed(R.color.desktop_accent)
    Column(GlanceModifier.fillMaxSize().background(themed(R.color.desktop_surface)).padding(12.dp),
        verticalAlignment=Alignment.CenterVertically) {
        if(r == null) {
            val enabled = desktopAllowed(context.getSharedPreferences("settings", Context.MODE_PRIVATE))
            val target = if (enabled) Intent(context,WidgetConfigurationActivity::class.java)
                .putExtra(android.appwidget.AppWidgetManager.EXTRA_APPWIDGET_ID,widgetId)
                .setIdentifier("widget.$widgetId") else Intent(context,MainActivity::class.java)
            Column(GlanceModifier.fillMaxSize().clickable(actionStartActivity(target)),
                verticalAlignment=Alignment.CenterVertically) {
                Row(verticalAlignment=Alignment.CenterVertically) {
                    Image(ImageProvider(R.mipmap.ic_launcher),null,modifier=GlanceModifier.size(29.dp).padding(end=5.dp))
                    Text(context.getString(R.string.app_name),style=TextStyle(color=main,fontSize=16.sp,fontWeight=FontWeight.Bold))
                }
                Text(context.getString(if(enabled) R.string.widget_metrics else R.string.desktop_setup),style=TextStyle(color=main,fontSize=13.sp))
            }
        } else {
            val compact = size.width < 240.dp
            val palette = categoryColorPair(r.colorKey)
            val ink = ColorProvider(day=Color(palette.first),night=Color(palette.second))
            val night = (context.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK)==android.content.res.Configuration.UI_MODE_NIGHT_YES
            val open = actionStartActivity(desktopIntent(context,r.key,false))
            Row(GlanceModifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                if(r.custom)Image(ImageProvider(customIcon(r.customIcon).drawable),null,modifier=GlanceModifier.size(20.dp).padding(end=3.dp).clickable(open),colorFilter=ColorFilter.tint(ink))
                else Image(ImageProvider(widgetCategoryGlyph(r.colorKey,if(night)palette.second else palette.first)),null,modifier=GlanceModifier.size(20.dp).padding(end=3.dp).clickable(open))
                Text(r.name,modifier=GlanceModifier.defaultWeight().clickable(open),
                    style=TextStyle(color=main,fontWeight=FontWeight.Bold,fontSize=if(compact)14.sp else 15.sp),maxLines=2)
            }
            Column(GlanceModifier.fillMaxWidth().defaultWeight().clickable(open)) {
                Row(GlanceModifier.fillMaxWidth(), verticalAlignment=Alignment.Bottom) {
                    Text(r.text,style=TextStyle(color=main,fontSize=if(compact)20.sp else 26.sp,
                        fontWeight=FontWeight.Bold),maxLines=2)
                    if(r.unit.isNotBlank()) {
                        Text(r.unit,modifier=GlanceModifier.padding(start=4.dp,bottom=2.dp),
                            style=TextStyle(color=subtle,fontSize=if(compact)12.sp else 14.sp,
                                fontWeight=FontWeight.Normal),maxLines=2)
                    }
                }
                if(size.height>=136.dp && r.points.isNotEmpty() && !r.paired) {
                    Box(GlanceModifier.fillMaxWidth().defaultWeight(),contentAlignment=Alignment.Center) {
                        Image(ImageProvider(miniChart(r.points,Color(if(night)palette.second else palette.first),Color(if(night)0xffc2c2c8 else 0xff4a4a52),r.paired,(size.width.value-24).coerceAtLeast(1f),34f,context.resources.displayMetrics.density)),r.name,
                            modifier=GlanceModifier.fillMaxWidth().height(34.dp))
                    }
                }
            }
            Row(GlanceModifier.fillMaxWidth().height(28.dp),verticalAlignment=Alignment.CenterVertically) {
                if(r.time.isNotEmpty())Text(r.time,modifier=GlanceModifier.defaultWeight(),style=TextStyle(color=subtle,fontSize=10.sp),maxLines=1)
                else Spacer(GlanceModifier.defaultWeight())
                if(r.canRecord && widgetShowsQuick(context.getSharedPreferences("settings",Context.MODE_PRIVATE),widgetId)) {
                    Image(ImageProvider(android.R.drawable.ic_input_add),context.getString(R.string.desktop_log)+" "+r.name,
                        modifier=GlanceModifier.size(28.dp).clickable(actionStartActivity(desktopIntent(context,r.key,true))).padding(2.dp),colorFilter=ColorFilter.tint(ink))
                }
            }
        }
    }
}
