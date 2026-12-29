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
import androidx.room.Room
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.util.UUID

internal fun widgetKey(id: Int) = "widget.metric.$id"
internal fun widgetSelection(prefs: SharedPreferences, id: Int): String? =
    if (desktopAllowed(prefs)) prefs.getString(widgetKey(id), null) else null

internal const val DESKTOP_ENABLED="desktopEnabled"
private const val OPEN="com.ct106.healthmore.OPEN"
private const val ADD="com.ct106.healthmore.ADD"

internal object HealthDatabase {
    @Volatile private var store:Store?=null
    fun get(context:Context):Store=store ?: synchronized(this) {
        store ?: Room.databaseBuilder(context.applicationContext,Store::class.java,"healthmore.db")
            .addMigrations(STORE_MIGRATION_1_2,STORE_MIGRATION_2_3).build().also {store=it}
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
    prefs.getBoolean(DESKTOP_ENABLED,false) && !prefs.getBoolean(SECURITY_ENABLED,false)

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

internal data class DesktopRow(val key:String,val name:String,val text:String,val unit:String,val time:String,val points:List<Reading>)

internal suspend fun widgetCatalog(context: Context): List<Metric> = withContext(Dispatchers.IO) {
    val prefs = context.getSharedPreferences("settings", Context.MODE_PRIVATE)
    if (!desktopAllowed(prefs)) return@withContext emptyList()
    val custom = HealthDatabase.get(context).records().allCustom().map {
        Metric(it.id,it.title,"",it.unit,mapOf(it.unit to 1.0),it.title,isCustom=true)
    }
    val system = prefs.getBoolean("show_system_health",false)
    val definitions=catalog(context)
    val componentIds=definitions.flatMap{it.fields}.toSet()
    custom + definitions.filter { it.id !in legacyGlucoseIds && ((system || it.availableLocally) && it.id !in componentIds) }
}

private suspend fun desktopRow(context: Context, id: Int): DesktopRow? = withContext(Dispatchers.IO) {
    val prefs = context.getSharedPreferences("settings", Context.MODE_PRIVATE)
    val key = widgetSelection(prefs,id) ?: return@withContext null
    val m = widgetCatalog(context).firstOrNull { it.id == key } ?: return@withContext null
    val dao = HealthDatabase.get(context).records()
    val ids=if(m.id=="GLU") listOf("GLU","FPG","PPG") else listOf(m.id)
    val points=dao.desktopHistory(ids)
    val latest=points.firstOrNull()
    val (text,unit)=latest?.let {
        val (v,u)=displayReading(m,it,prefs.getString("unit."+m.id,null))
        m.readingText(v,it.secondary,u) to displayUnit(u,m)
    } ?: (context.getString(R.string.desktop_empty) to "")
    if (widgetSelection(prefs,id) == key)
        DesktopRow(m.id,m.title,text,unit,latest?.let{timestamp(it.time)} ?: "",points)
    else null
}

internal fun miniChart(rows:List<Reading>):Bitmap {
    val image=Bitmap.createBitmap(360,94,Bitmap.Config.ARGB_8888)
    if(rows.isEmpty()) return image
    val canvas=Canvas(image)
    val paint=Paint(Paint.ANTI_ALIAS_FLAG).apply {color=0xffeb8500.toInt();strokeWidth=6f;strokeCap=Paint.Cap.ROUND}
    val start=rows.minOf{it.time}
    val end=rows.maxOf{it.time}
    val values=rows.flatMap { listOfNotNull(it.value,it.secondary) }
    val low=values.min()
    val high=values.max()
    var previous:Pair<Float,Float>?=null
    for(r in rows) {
        val x=if(start==end)180f else 9f+342f*((r.time-start).toDouble()/(end-start)).toFloat()
        val y=if(high==low)47f else 85f-76f*((r.value-low)/(high-low)).toFloat()
        if(r.secondary!=null) {
            val bottom=if(high==low)47f else 85f-76f*((r.secondary-low)/(high-low)).toFloat()
            canvas.drawLine(x,y,x,bottom,paint)
            canvas.drawCircle(x,bottom,7f,paint)
        } else previous?.let {canvas.drawLine(it.first,it.second,x,y,paint)}
        canvas.drawCircle(x,y,7f,paint)
        previous=x to y
    }
    return image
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
        appWidgetIds.forEach { editor.remove(widgetKey(it)) }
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
                Text(context.getString(R.string.app_name),style=TextStyle(color=accent,fontSize=18.sp,fontWeight=FontWeight.Bold))
                Text(context.getString(if(enabled) R.string.widget_metrics else R.string.desktop_setup),style=TextStyle(color=main,fontSize=13.sp))
            }
        } else {
            val compact = size.width < 240.dp
            val open = actionStartActivity(desktopIntent(context,r.key,false))
            Row(GlanceModifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                Text(r.name,modifier=GlanceModifier.defaultWeight().clickable(open),
                    style=TextStyle(color=main,fontWeight=FontWeight.Bold,fontSize=15.sp),maxLines=2)
                Image(ImageProvider(android.R.drawable.ic_input_add),context.getString(R.string.desktop_log)+" "+r.name,
                    modifier=GlanceModifier.size(32.dp).clickable(actionStartActivity(desktopIntent(context,r.key,true))).padding(4.dp),
                    colorFilter=ColorFilter.tint(accent))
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
                if(r.time.isNotEmpty()) Text(r.time,style=TextStyle(color=subtle,fontSize=11.sp),maxLines=2)
                if(size.height>=136.dp && r.points.isNotEmpty()) {
                    Image(ImageProvider(miniChart(r.points)),r.name,
                        modifier=GlanceModifier.fillMaxWidth().defaultWeight())
                }
            }
        }
    }
}
