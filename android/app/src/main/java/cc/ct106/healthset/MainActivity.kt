package cc.ct106.healthset

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.health.connect.client.PermissionController
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.activity.enableEdgeToEdge
import java.text.NumberFormat
import android.os.Bundle
import android.content.Context
import androidx.activity.ComponentActivity
import androidx.activity.compose.*
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.unit.dp
import androidx.room.Room
import kotlinx.coroutines.launch
import kotlinx.coroutines.Job
import androidx.lifecycle.lifecycleScope
import org.json.JSONArray
import java.util.*
import java.text.DateFormat

private var languageTag = "en"
private fun languageTag(locale:Locale) = locale.let {
    if (it.language=="zh") {
        if(it.script=="Hant" || it.country in listOf("TW","HK","MO")) "zh-Hant" else "zh-Hans"
    } else it.language
}
private var translations = org.json.JSONObject()
private fun loadTranslations(context:Context) {
    languageTag=languageTag(context.resources.configuration.locales[0])
    translations=org.json.JSONObject(context.assets.open("translations.json").bufferedReader().use { it.readText() })
}
fun t(a:String,b:String,c:String):String = when(languageTag) {
    "zh-Hans" -> a
    "zh-Hant" -> b
    else -> translations.optJSONObject(languageTag)?.optString(c,c) ?: c
}
fun importedSummary(records:Int,metrics:Int) =
    t("已导入 {n} 条记录，{m} 个自定义指标。","已匯入 {n} 筆記錄，{m} 個自訂指標。","Imported {n} records and {m} custom metrics.")
        .replace("{n}",records.toString()).replace("{m}",metrics.toString())
data class Metric(val id:String,val title:String,val group:String,val unit:String,
                  val factors:Map<String,Double>,val search:String)

fun catalog(context:Context):List<Metric> {
    loadTranslations(context)
    val data=JSONArray(context.assets.open("v1.json").bufferedReader().use { it.readText() })
    return List(data.length()) {
        val row=data.getJSONObject(it)
        val f=row.getJSONObject("factors")
        val names=row.getJSONArray("name")
        val groups=row.getJSONArray("group")
        val title=t(names.getString(0),names.getString(1),names.getString(2))
        val group=t(groups.getString(0),groups.getString(1),groups.getString(2))
        Metric(row.getString("id"),title,group,row.getString("unit"),
            f.keys().asSequence().associateWith { key -> f.getDouble(key) },listOf(names,groups,title,group,row.getString("id")).joinToString(" "))
    }
}
class MainActivity:ComponentActivity() {
    companion object { private var store:Store?=null }
    private var healthResume by mutableIntStateOf(0)
    private var usageJob:Job?=null
    private lateinit var settingsPrefs:android.content.SharedPreferences
    private val usageListener=android.content.SharedPreferences.OnSharedPreferenceChangeListener { _,key ->
        if(key==USAGE_ENABLED) {
            usageJob?.cancel(); usageJob=null
            if(settingsPrefs.getBoolean(USAGE_ENABLED,USAGE_DEFAULT)) startUsage()
            else UsageAnalytics.disable(applicationContext)
        }
    }
    private fun startUsage() {
        usageJob?.cancel()
        usageJob=lifecycleScope.launch { UsageAnalytics.run(applicationContext,settingsPrefs) }
    }
    override fun onResume() { super.onResume(); healthResume++; startUsage() }
    override fun onPause() { usageJob?.cancel(); usageJob=null; super.onPause() }
    override fun onDestroy() { settingsPrefs.unregisterOnSharedPreferenceChangeListener(usageListener); super.onDestroy() }
    override fun onCreate(savedInstanceState:Bundle?) {
        super.onCreate(savedInstanceState)
        val db=store ?: Room.databaseBuilder(applicationContext,Store::class.java,"healthset.db").build().also { store=it }
        val metrics=catalog(this)
        val prefs=getSharedPreferences("settings",MODE_PRIVATE)
        settingsPrefs=prefs
        prefs.registerOnSharedPreferenceChangeListener(usageListener)
        enableEdgeToEdge()
        setContent {
            val dark=isSystemInDarkTheme()
            val colors=if(dark) darkColorScheme(
                primary=Color(0xffff9f0a),onPrimary=Color(0xff211500),
                primaryContainer=Color(0xffff9f0a),onPrimaryContainer=Color(0xff211500),
                secondary=Color(0xffd2d3d7),onSecondary=Color(0xff242529),
                secondaryContainer=Color(0xffff9f0a),onSecondaryContainer=Color(0xff211500),
                tertiary=Color(0xffbbc8d6),onTertiary=Color(0xff22282e),
                tertiaryContainer=Color(0xff343c46),onTertiaryContainer=Color(0xffe1e9f1),
                background=Color(0xff151519),surface=Color(0xff232329),
                surfaceTint=Color(0xffff9f0a),surfaceVariant=Color(0xff38383e),
                onSurfaceVariant=Color(0xffc2c2c8),inversePrimary=Color(0xffb34b00)
            ) else lightColorScheme(
                primary=Color(0xffff9500),onPrimary=Color(0xff211500),
                primaryContainer=Color(0xffff9500),onPrimaryContainer=Color(0xff211500),
                secondary=Color(0xff58595f),onSecondary=Color.White,
                secondaryContainer=Color(0xffff9500),onSecondaryContainer=Color(0xff211500),
                tertiary=Color(0xff536477),onTertiary=Color.White,
                tertiaryContainer=Color(0xffe1e9f1),onTertiaryContainer=Color(0xff22282e),
                background=Color(0xfff5f5f7),surface=Color.White,
                surfaceTint=Color(0xffff9500),surfaceVariant=Color(0xffe7e7ec),
                onSurfaceVariant=Color(0xff4a4a52),inversePrimary=Color(0xffff9f0a)
            )
            MaterialTheme(colorScheme=colors) {
                Home(remember { db.records() },metrics,prefs,healthResume)
            }
        }
    }
}

fun number(n:Double):String = NumberFormat.getNumberInstance().apply {
    maximumFractionDigits=8
}.format(n)
fun timestamp(time:Long):String = DateFormat.getDateTimeInstance(
    DateFormat.MEDIUM,DateFormat.SHORT
).format(Date(time))

@Composable fun surfaceColor()=CardDefaults.cardColors(containerColor=MaterialTheme.colorScheme.surface)
@Composable fun header(text:String) {
    Text(text,style=MaterialTheme.typography.titleSmall,color=MaterialTheme.colorScheme.onSurfaceVariant,
        modifier=Modifier.padding(top=8.dp,start=4.dp))
}
@Composable fun action(icon:ImageVector,title:String,onClick:()->Unit) {
    IconButton(onClick=onClick) { Icon(icon,title,tint=MaterialTheme.colorScheme.primary) }
}
@Composable fun Home(dao:Records,metrics:List<Metric>,prefs:android.content.SharedPreferences,healthResume:Int=0) {
    val manualRows by remember { dao.readings() }.collectAsState(emptyList())
    val context=LocalContext.current
    var health by remember { mutableStateOf(HealthSnapshot(available=healthAccess(context))) }
    var refresh by remember { mutableIntStateOf(0) }
    var loading by remember { mutableStateOf(false) }
    var prompt by rememberSaveable { mutableStateOf(!prefs.getBoolean("health_prompt_seen",false)) }
    val permissionRequest=rememberLauncherForActivityResult(PermissionController.createRequestPermissionResultContract()) { refresh++ }
    fun connect() {
        try { val perms=healthPermissions(context); if(perms.isNotEmpty()) permissionRequest.launch(perms) } catch(_:Exception) { health=health.copy(failed=true) }
    }
    fun finishPrompt() { prompt=false; prefs.edit().putBoolean("health_prompt_seen",true).apply() }
    LaunchedEffect(healthResume,refresh) {
        loading=true
        try { health=withContext(Dispatchers.IO){loadHealth(context,metrics)} } finally { loading=false }
    }
    val rows=remember(manualRows,health.rows){mergeHealthReadings(manualRows,health.rows)}
    val custom by remember { dao.custom() }.collectAsState(emptyList())
    val all=remember(custom,metrics) {
        custom.map { Metric(it.id,it.title,t("自定义","自訂","Custom"),it.unit,mapOf(it.unit to 1.0),it.title) }+metrics
    }
    var pins by remember { mutableStateOf(prefs.getStringSet("pins",emptySet())!!.toSet()) }
    var excluded by remember { mutableStateOf(prefs.getStringSet("auto_excluded_pins",emptySet())!!.toSet()) }
    val visiblePins=summaryPins(pins,excluded,rows)
    fun togglePin(id:String) {
        if(id in visiblePins) { pins=pins-id; excluded=excluded+id }
        else { pins=pins+id; excluded=excluded-id }
        prefs.edit().putStringSet("pins",pins).putStringSet("auto_excluded_pins",excluded).apply()
    }
    var recent by remember { mutableStateOf(prefs.getBoolean("recent",true)) }
    var usageEnabled by remember { mutableStateOf(prefs.getBoolean(USAGE_ENABLED,USAGE_DEFAULT)) }
    var settings by rememberSaveable { mutableStateOf(false) }
    var browse by rememberSaveable { mutableStateOf(false) }
    var query by rememberSaveable { mutableStateOf("") }
    var detail by rememberSaveable { mutableStateOf<String?>(null) }
    var editor by rememberSaveable { mutableStateOf<String?>(null) }
    var editId by rememberSaveable { mutableStateOf<String?>(null) }
    var creating by rememberSaveable { mutableStateOf(false) }
    val summary=t("摘要","摘要","Summary")
    val library=t("浏览","瀏覽","Browse")
    val config=t("设置","設定","Settings")
    val add=t("添加数据","加入資料","Add data")
    val m=all.find{it.id==detail}
    fun back() {
        when {
            settings -> settings=false
            detail!=null -> detail=null
            query.isNotEmpty() -> query=""
            else -> browse=false
        }
    }
    BackHandler(detail!=null || browse || settings) { back() }
    Scaffold(bottomBar={
        if(m==null && !settings) NavigationBar(containerColor=MaterialTheme.colorScheme.surface) {
            listOf(summary,library).forEachIndexed { i,label ->
                NavigationBarItem(selected=browse==(i==1),onClick={browse=i==1},
                    icon={Icon(if(i==0) Icons.Default.Favorite else Icons.Default.List,null)},label={Text(label)})
            }
        }
    }) { inset ->
        Box(Modifier.padding(inset).fillMaxSize(),contentAlignment=Alignment.TopCenter) {
            val frame=Modifier.widthIn(max=680.dp).fillMaxSize().padding(horizontal=18.dp)
            when {
                settings -> Column(frame.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(14.dp)) {
                    action(Icons.Default.ArrowBack,t("返回","返回","Back")){back()}
                    Text(config,style=MaterialTheme.typography.headlineLarge,fontWeight=FontWeight.Bold)
                    header(summary)
                    Card(colors=surfaceColor()) {
                        ListItem(headlineContent={Text(t("显示最近记录","顯示最近記錄","Show recent records"))},
                            supportingContent={Text(t("在摘要页显示最近 10 条测量记录；关闭仅隐藏列表。","在摘要頁顯示最近 10 筆測量記錄；關閉僅隱藏列表。","Show the last 10 measurements in Summary. Turning this off only hides the list."))},trailingContent={
                            Switch(recent,{
                                recent=it
                                prefs.edit().putBoolean("recent",it).apply()
                            })
                        })
                    }
                    header(t("数据与隐私","資料與隱私","Data and privacy"))
                    Card(colors=surfaceColor()) {
                        Column(Modifier.padding(16.dp),verticalArrangement=Arrangement.spacedBy(8.dp)) {
                            Text(stringResource(R.string.hc_title),style=MaterialTheme.typography.titleMedium)
                            Text(stringResource(when {
                                !health.available -> R.string.hc_unavailable
                                loading -> R.string.hc_loading
                                health.failed -> R.string.hc_failed
                                health.rows.isNotEmpty() -> R.string.hc_available
                                else -> R.string.hc_empty
                            }))
                            if(health.available) {
                                HealthTextButton(onClick={connect()}) {Text(stringResource(R.string.hc_connect))}
                                HealthTextButton(onClick={openHealthSettings(context)}) {Text(stringResource(R.string.hc_manage))}
                                HealthTextButton(onClick={refresh++}) {Text(stringResource(R.string.hc_refresh))}
                            }
                        }
                    }
                    Card(colors=surfaceColor()) {
                        ListItem(headlineContent={Text(stringResource(R.string.usage_stats))},
                            supportingContent={Text(stringResource(R.string.usage_stats_desc))},
                            trailingContent={Switch(usageEnabled,{ value ->
                                usageEnabled=value
                                prefs.edit().putBoolean(USAGE_ENABLED,value).apply()
                            })})
                    }
                    TransferPanel(dao,metrics,all,manualRows,prefs,pins,recent) { options ->
                        pins=options.pins.toSet()
                        recent=options.recent
                        prefs.edit().putStringSet("pins",pins).putBoolean("recent",recent).apply {
                            options.units.forEach { (key,unit) -> putString("unit."+key,unit) }
                        }.apply()
                    }
                    Card(colors=surfaceColor()) {
                        ListItem(leadingContent={Icon(Icons.Default.Lock,null)},headlineContent={Text(t("本地存储","本機儲存","Local storage"))},
                            supportingContent={Text(t("记录保存在此设备上。卸载应用会同时删除本地记录。","記錄儲存在此裝置上。解除安裝會一併刪除本機記錄。","Records are stored on this device. Uninstalling removes local records."))})
                    }
                    Text("HealthSet · 0.1",style=MaterialTheme.typography.bodySmall)
                }
                m!=null -> Detail(frame,m,rows.filter{it.metric==m.id},m.id in visiblePins,dao,
                    onBack={back()},onEdit={editId=it?.id;editor=m.id},onPin={
                        togglePin(m.id)
                    })
                else -> key(browse) {
                    LazyColumn(frame,contentPadding=PaddingValues(vertical=16.dp),verticalArrangement=Arrangement.spacedBy(12.dp)) {
                        item {
                            Row(verticalAlignment=Alignment.CenterVertically) {
                                Text(if(browse) library else summary,Modifier.weight(1f),style=MaterialTheme.typography.headlineLarge,fontWeight=FontWeight.Bold)
                                if(!browse) action(Icons.Default.Settings,config){settings=true}
                                else action(Icons.Default.Add,t("创建指标","建立指標","New metric")){creating=true}
                            }
                        }
                        if(browse) {
                            item {
                                OutlinedTextField(query,{query=it},singleLine=true,placeholder={Text(t("名称、缩写或分类","名稱、縮寫或分類","Name, abbreviation or category"))},
                                    leadingIcon={Icon(Icons.Default.Search,null)},trailingIcon={
                                        if(query.isNotEmpty()) action(Icons.Default.Clear,t("清除","清除","Clear")) {query=""}
                                    },modifier=Modifier.fillMaxWidth(),shape=MaterialTheme.shapes.extraLarge)

                            }
                            val shown=all.filter { it.search.contains(query.trim(),true) }
                            if(shown.isEmpty()) item { Text(t("没有匹配的指标","沒有符合的指標","No matching metrics")) }
                            shown.groupBy { it.group }.forEach { (group,list) ->
                                item { header(group) }
                                items(list,key={it.id}) { metric ->
                                    Card(Modifier.fillMaxWidth().clickable {detail=metric.id},colors=surfaceColor()) {
                                        Row(Modifier.padding(16.dp),verticalAlignment=Alignment.CenterVertically) {
                                            Text(metric.title,Modifier.weight(1f),style=MaterialTheme.typography.titleMedium)
                                            Text(metric.unit,color=MaterialTheme.colorScheme.onSurfaceVariant)
                                            Icon(Icons.Default.KeyboardArrowRight,null)
                                        }
                                    }
                                }
                            }
                        } else {
                            if(visiblePins.isEmpty()) item {
                                Text(stringResource(R.string.hc_summary_empty))
                                if(health.available) HealthTextButton(onClick={connect()}) { Text(stringResource(R.string.hc_connect)) }
                            }
                            if(health.failed) item { Text(stringResource(R.string.hc_failed)) }
                            items(all.filter{it.id in visiblePins},key={it.id}) { metric ->
                                val history=rows.filter{it.metric==metric.id}
                                val latest=history.firstOrNull()
                                Card(Modifier.fillMaxWidth().clickable {detail=metric.id},colors=surfaceColor(),shape=MaterialTheme.shapes.large) {
                                    Column(Modifier.padding(start=18.dp,end=10.dp,top=4.dp,bottom=16.dp)) {
                                        Row(verticalAlignment=Alignment.CenterVertically) {
                                            Text(metric.title,Modifier.weight(1f),style=MaterialTheme.typography.titleMedium,color=healthAccentText())
                                            action(Icons.Default.AddCircle,add+" "+metric.title){editor=metric.id}
                                        }
                                        if(latest==null) Text(t("暂无记录","暫無記錄","No records")+if(metric.unit.isBlank()) "" else "  ·  "+metric.unit,color=MaterialTheme.colorScheme.onSurfaceVariant)
                                        else {
                                            Row(verticalAlignment=Alignment.CenterVertically) {
                                                Text(number(latest.raw)+" "+latest.unit,Modifier.weight(1f),style=MaterialTheme.typography.titleLarge,fontWeight=FontWeight.Bold)
                                                Spark(history.take(14),Modifier.width(88.dp).height(32.dp))
                                            }
                                            Text(timestamp(latest.time),style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant)
                                        }
                                    }
                                }
                            }
                            if(recent && (visiblePins.isNotEmpty() || rows.isNotEmpty())) {
                                item { header(t("最近记录","最近記錄","Recent")) }
                                if(rows.isEmpty()) item {Text(t("轻点加号，记录第一次测量。","點一下加號，記錄第一次測量。","Tap plus to add your first measurement."))}
                                items(rows.take(10),key={it.id}) { r ->
                                    all.find{it.id==r.metric}?.let { metric ->
                                        Card(Modifier.clickable {detail=metric.id},colors=surfaceColor()) {
                                            ListItem(headlineContent={Text(metric.title)},supportingContent={Text(timestamp(r.time))},
                                                trailingContent={Text(number(r.raw)+" "+r.unit,fontWeight=FontWeight.Bold)})
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    if(prompt) AlertDialog(
        onDismissRequest={finishPrompt()},
        title={Text(stringResource(R.string.hc_title))},
        text={Text(stringResource(if(health.available) R.string.hc_intro else R.string.hc_unavailable))},
        confirmButton={HealthTextButton(onClick={finishPrompt(); if(health.available)connect()}) {
            Text(stringResource(if(health.available) R.string.hc_connect else android.R.string.ok))
        }},
        dismissButton={if(health.available) HealthTextButton(onClick={finishPrompt()}){Text(stringResource(R.string.hc_later))}}
    )
    val selected=all.find{it.id==editor}
    val existing=manualRows.find{it.id==editId}
    if(creating || (selected!=null && (editId==null || existing!=null))) {
        Editor(selected,existing,dao,prefs){creating=false; editor=null;editId=null}
    }
}
