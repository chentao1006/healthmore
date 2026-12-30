package com.ct106.healthmore

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.res.painterResource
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
import androidx.compose.ui.text.input.TextFieldValue
import androidx.glance.appwidget.updateAll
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
private var metricDescriptions: org.json.JSONObject? = null
internal fun metricAbout(metric: Metric): String? {
    if (metric.isCustom) return null
    val localized = metricDescriptions?.optJSONObject(metric.id) ?: return null
    return localized.optString(languageTag, localized.optString("en"))
}
private fun loadTranslations(context:Context) {
    if (metricDescriptions == null) {
        metricDescriptions = context.assets.open("about.json").bufferedReader().use { org.json.JSONObject(it.readText()) }
    }
    languageTag=languageTag(context.resources.configuration.locales[0])
    translations=org.json.JSONObject(context.assets.open("translations.json").bufferedReader().use { it.readText() })
}
internal fun currentHealthMoreLanguage()=languageTag
internal fun localizedEnglish(key:String,locale:String=languageTag):String = translations.optJSONObject(locale)?.optString(key,key) ?: key
fun t(a:String,b:String,c:String):String = when(languageTag) {
    "zh-Hans" -> a
    "zh-Hant" -> b
    else -> translations.optJSONObject(languageTag)?.optString(c,c) ?: c
}
fun importedSummary(records:Int,metrics:Int) =
    t("已导入 {n} 条记录，{m} 个自定义指标。","已匯入 {n} 筆記錄，{m} 個自訂指標。","Imported {n} records and {m} custom metrics.")
        .replace("{n}",records.toString()).replace("{m}",metrics.toString())
data class Metric(val id:String,val title:String,val group:String,val unit:String,
                  val factors:Map<String,Double>,val search:String,val aliases:Set<String> = emptySet(),val isCustom:Boolean=false,val groupKey:String=group,val supplemental:Boolean=false,
                  val fields:List<String> = emptyList(),val fieldLabels:List<String> = emptyList(),
                  val separator:String=" ",val manual:Boolean=false,val aggregation:String="mean",val customIcon:String?=null)

// Entry capability is not origin: BP supports manual entry, but is a system metric.
internal val Metric.availableLocally get() = isCustom || supplemental
internal fun hiddenSystemMetricIds(metrics:List<Metric>)=metrics.filter{metricSource(it)==MetricSource.SYSTEM}.map{it.id}.toSet()
internal fun Metric.readingText(first:Double,second:Double?,unit:String):String =
    listOfNotNull(first,second).joinToString(separator) { metricDisplayValue(it,this,unit) }

fun catalog(context:Context):List<Metric> {
    loadTranslations(context)
    val data=JSONArray(context.assets.open("v1.json").bufferedReader().use { it.readText() })
    val catalog=List(data.length()) {
        val row=data.getJSONObject(it)
        val f=row.getJSONObject("factors")
        val names=row.getJSONArray("name")
        val groups=row.getJSONArray("group")
        val title=t(names.getString(0),names.getString(1),names.getString(2))
        val group=t(groups.getString(0),groups.getString(1),groups.getString(2))
        fun strings(key:String):List<String> = row.optJSONArray(key)?.let { a -> List(a.length()){a.getString(it)} } ?: emptyList()
        val aliases=(strings("aliases")+strings("fields")+List(names.length()){names.getString(it)}+
            listOf("ja","ko","de","fr","es","it").map{translations.optJSONObject(it)?.optString(names.getString(2),names.getString(2)) ?: names.getString(2)}+
            if(row.getString("id")=="GLU")listOf("随机血糖","隨機血糖","Random glucose","空腹血糖","餐后血糖","餐後血糖","Fasting glucose","Postprandial glucose","FPG","PPG") else emptyList()).toSet()
        Metric(row.getString("id"),title,group,row.getString("unit"),
            f.keys().asSequence().associateWith { key -> f.getDouble(key) },
            listOf(names,groups,title,group,row.getString("id"),aliases).joinToString(" "),aliases,groupKey=row.optString("groupKey",groups.getString(2)),supplemental=row.optBoolean("supplemental",false),
            fields=strings("fields"),separator=row.optString("separator"," "),manual=row.optBoolean("manual"),aggregation=row.optString("aggregation","mean"))
    }
    val lookup=catalog.associateBy { it.id }
    return catalog.map { m -> if(m.fields.isEmpty()) m else m.copy(fieldLabels=m.fields.map {lookup.getValue(it).title}) }
}
class MainActivity:ComponentActivity() {
    private var desktop by mutableStateOf<DesktopRequest?>(null)
    override fun onNewIntent(intent:android.content.Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        desktop=desktopRequest(intent)
    }
    private var healthResume by mutableIntStateOf(0)
    private lateinit var appSecurity:AppSecurity
    override fun onResume() {
        super.onResume(); healthResume++
        runCatching{RecordReminders.reconcile(this)}
        window.decorView.post { if(!isFinishing && !isDestroyed) appSecurity.foreground() }
    }
    override fun onStop() { appSecurity.background(); super.onStop() }
    override fun onDestroy() { appSecurity.dispose(); super.onDestroy() }
    override fun onCreate(savedInstanceState:Bundle?) {
        super.onCreate(savedInstanceState)
        val db=HealthDatabase.get(this)
        if(savedInstanceState==null) desktop=desktopRequest(intent)
        val metrics=catalog(this)
        val prefs=getSharedPreferences("settings",MODE_PRIVATE)
        appSecurity=AppSecurity(this,prefs)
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
                SecurityGate(appSecurity) { Home(remember { db.records() },metrics,prefs,healthResume,appSecurity,desktop){desktop=null} }
            }
        }
    }
}

fun number(n:Double):String = NumberFormat.getNumberInstance().apply {
    maximumFractionDigits=8
}.format(n)
fun displayUnit(unit:String,metric:Metric?=null):String =
    localizedUnit(unit,languageTag,metric?.isCustom==true)
fun measurementText(metric:Metric,value:Double,unit:String=metric.unit):String =
    listOf(metricDisplayValue(value,metric,unit),displayUnit(unit,metric)).filter{it.isNotBlank()}.joinToString(" ")
fun timestamp(time:Long):String = DateFormat.getDateTimeInstance(
    DateFormat.MEDIUM,DateFormat.SHORT
).format(Date(time))

@Composable fun surfaceColor()=CardDefaults.cardColors(containerColor=MaterialTheme.colorScheme.surface)
@Composable fun header(text:String) {
    Text(text,style=MaterialTheme.typography.titleSmall,color=MaterialTheme.colorScheme.onSurface,
        modifier=Modifier.padding(top=8.dp,start=4.dp))
}
@Composable fun action(icon:ImageVector,title:String,onClick:()->Unit) {
    IconButton(onClick=onClick) { Icon(icon,title,tint=MaterialTheme.colorScheme.primary) }
}
@OptIn(ExperimentalMaterial3Api::class)
@Composable internal fun Home(dao:Records,metrics:List<Metric>,prefs:android.content.SharedPreferences,healthResume:Int=0,security:AppSecurity,desktop:DesktopRequest?=null,consume:()->Unit={}) {
    val manualRows by remember { dao.readings() }.collectAsState(emptyList())
    val context=LocalContext.current
    val initialMode=remember {
        initialHealthMode(
            if(prefs.contains("show_system_health"))prefs.getBoolean("show_system_health",false) else null,
            prefs.getBoolean("health_mode_prompt_seen",false),
            prefs.getBoolean("health_prompt_seen",false),
            context.getSharedPreferences("health_access",Context.MODE_PRIVATE).contains("first_observed_grant"))
    }
    var showSystemHealth by remember { mutableStateOf(initialMode==InitialHealthMode.ON) }
    var modeResolved by remember { mutableStateOf(initialMode!=InitialHealthMode.VERIFY_LEGACY) }
    var pendingConsent by remember { mutableStateOf(false) }
    var modePrompt by rememberSaveable { mutableStateOf(initialMode==InitialHealthMode.ASK) }
    var health by remember { mutableStateOf(HealthSnapshot()) }
    val connected=showSystemHealth && health.granted
    val nativeIds=remember{nativeMetricIds()}
    val componentIds=remember(metrics){metrics.flatMap{it.fields}.toSet()}
    val hiddenPlatformIds=remember(metrics){hiddenSystemMetricIds(metrics)}
    var refresh by remember { mutableIntStateOf(0) }
    var loading by remember { mutableStateOf(false) }
    var expansionPrompt by rememberSaveable { mutableStateOf(false) }
    val permissionRequest=rememberLauncherForActivityResult(PermissionController.createRequestPermissionResultContract()) { refresh++ }
    fun connect() {
        if(!showSystemHealth)return
        try { val perms=healthPermissions(context); if(perms.isNotEmpty()) permissionRequest.launch(perms) } catch(_:Exception) { health=health.copy(failed=true) }
    }
    fun saveMode(enabled:Boolean,firstChoice:Boolean=false,requestConsent:Boolean=true) {
        showSystemHealth=enabled
        pendingConsent=enabled && requestConsent
        modePrompt=false
        prefs.edit().putBoolean("show_system_health",enabled).putBoolean("health_mode_prompt_seen",true)
            .putBoolean("health_prompt_seen",true).apply {
                if(firstChoice)putBoolean("health_scope_v2_seen",true)
            }.apply()
    }
    LaunchedEffect(Unit) {
        if(initialMode==InitialHealthMode.VERIFY_LEGACY) {
            val granted=withContext(Dispatchers.IO){legacyHealthGrant(context)}
            saveMode(granted,requestConsent=false)
            modeResolved=true
        } else if(initialMode==InitialHealthMode.ON && !prefs.contains("show_system_health")) {
            saveMode(true,requestConsent=false)
        }
    }
    fun finishExpansion(accept:Boolean) {
        expansionPrompt=false
        prefs.edit().putBoolean("health_scope_v2_seen",true).apply()
        if(showSystemHealth && accept && health.expansion.isNotEmpty()) try {
            permissionRequest.launch(health.expansion)
        } catch(_:Exception) { health=health.copy(failed=true) }
    }
    LaunchedEffect(showSystemHealth,health.granted,health.expansion,modePrompt,loading) {
        if(showSystemHealth && !modePrompt && !loading && health.granted && health.expansion.isNotEmpty() &&
            !prefs.getBoolean("health_scope_v2_seen",false)) expansionPrompt=true
    }
    LaunchedEffect(showSystemHealth,modeResolved,healthResume,refresh) {
        if(!modeResolved || !showSystemHealth) {
            health=HealthSnapshot()
            loading=false
        } else {
            loading=true
            try {
                health=withContext(Dispatchers.IO){loadHealth(context,metrics)}
                if(pendingConsent) {
                    pendingConsent=false
                    if(health.available && !health.granted)connect()
                }
            } finally { loading=false }
        }
    }
    val rows=remember(manualRows,health.rows,showSystemHealth,hiddenPlatformIds){visibleHealthRows(manualRows,health.rows,hiddenPlatformIds,showSystemHealth)}
    val custom by remember { dao.custom() }.collectAsState(emptyList())
    val all=remember(custom,metrics) {
        custom.map { Metric(it.id,it.title,t("自定义","自訂","Custom"),it.unit,mapOf(it.unit to 1.0),it.title,isCustom=true,groupKey="Custom",customIcon=normalizedCustomIcon(it.icon)) }+metrics
    }
    var pinIds by remember { mutableStateOf(normalizedDisplayIds(normalizedPinOrder(loadOrderedIds(prefs,PIN_ORDER),
        prefs.getStringSet("pins",emptySet())!!.toSet(),metrics.map{it.id}))) }
    val pins=pinIds.toSet()
    var quickIds by remember {mutableStateOf(normalizedDisplayIds(loadOrderedIds(prefs,QUICK_IDS)))}
    val visiblePins=visibleHealthPins(pins,hiddenPlatformIds,showSystemHealth)
    var orderedEdit by rememberSaveable {mutableStateOf<String?>(null)}
    var unitRevision by remember {mutableIntStateOf(0)}
    val unitChoices=remember(all,unitRevision){all.mapNotNull{metric->
        (prefs.getString("unit."+metric.id,null) ?: if(metric.id=="GLU")prefs.getString("unit.FPG",null) ?: prefs.getString("unit.PPG",null) else null)
            ?.takeIf{it in metric.factors}?.let{metric.id to it}
    }.toMap()}
    fun setUnit(id:String,unit:String) {
        prefs.edit().putString("unit."+id,unit).apply();unitRevision++
    }
    fun displayRow(metric:Metric,row:Reading):String {
        val (value,unit)=displayReading(metric,row,unitChoices[metric.id])
        return if(row.secondary==null) measurementText(metric,value,unit)
        else metric.readingText(value,row.secondary,unit)+" "+displayUnit(unit,metric)
    }
    fun setQuick(ids:List<String>) {
        quickIds=normalizedDisplayIds(ids);saveOrderedIds(prefs,QUICK_IDS,quickIds)
    }
    fun setPins(ids:List<String>) {
        pinIds=normalizedDisplayIds(ids)
        prefs.edit().putStringSet("pins",pinIds.toSet()).apply()
        saveOrderedIds(prefs,PIN_ORDER,pinIds)
    }
    val historyByMetric=remember(rows){rows.groupBy{displayMetricId(it.metric)}}
    val latestByMetric=remember(historyByMetric){historyByMetric.mapValues{(_,values)->values.first()}}
    val nativeLabels=remember(context.resources.configuration.locales){nativeCategoryLabels(context)}
    val localMetricIds=remember(manualRows,showSystemHealth){manualRows.map{displayMetricId(it.metric)}.filter{showSystemHealth || it !in hiddenPlatformIds}.toSet()}
    val duplicateNativeNames=remember(metrics,hiddenPlatformIds){nativeMetricNames(metrics,hiddenPlatformIds+componentIds+metrics.filter{it.manual}.map{it.id})}
    val listEligible=browseMetrics(all,0,health.systemMetrics,"",connected,nativeIds,localMetricIds,nativeLabels)
    val listEligibleIds=listEligible.map{it.id}.toSet()
    val editableMetrics=all.filter{it.id !in legacyGlucoseIds && (it.id in listEligibleIds || (showSystemHealth && (it.id in pins || it.id in quickIds)))}
    val eligibleById=editableMetrics.associateBy{it.id}
    val quickVisible=quickIds.mapNotNull{eligibleById[it]}.filter{it.canCreateReading()}
    fun togglePin(id:String) {setPins(changeOrderedId(pinIds,id,id !in pins))}
    var settings by rememberSaveable { mutableStateOf(false) }
    var browse by rememberSaveable { mutableStateOf(false) }
    var structuredOpen by rememberSaveable{mutableStateOf(false)}
    var export by rememberSaveable { mutableStateOf(false) }
    val reportState=remember { ReportPanelState(context) }
    val reportScope=rememberCoroutineScope()
    var queryField by rememberSaveable(stateSaver=TextFieldValue.Saver) { mutableStateOf(TextFieldValue()) }
    val query=queryField.text
    var browseSegment by rememberSaveable { mutableIntStateOf(0) }
    var browseCategory by rememberSaveable { mutableStateOf<String?>(null) }
    var filterOpen by remember { mutableStateOf(false) }
    val currentFilter=if(!connected && browseSegment==1)0 else browseSegment
    LaunchedEffect(showSystemHealth,connected,loading) {
        if(!loading && !connected && browseSegment==1) browseSegment=0
        if(!loading && !connected && browseCategory?.startsWith("SYSTEM:")==true)browseCategory=null
    }
    var detail by rememberSaveable { mutableStateOf<String?>(null) }
    var editor by rememberSaveable { mutableStateOf<String?>(null) }
    var editId by rememberSaveable { mutableStateOf<String?>(null) }
    var creating by rememberSaveable { mutableStateOf(false) }
    val browseRootState=rememberLazyListState()
    val summaryRootState=rememberLazyListState()
    val configuration=LocalConfiguration.current
    val categoryColumns=if(configuration.screenWidthDp<360 || configuration.fontScale>=1.4f)1 else 2
    val browseCategoryColumns=if(configuration.fontScale>=1.25f)1 else categoryColumns
    val summary=t("摘要","摘要","Summary")
    val library=t("浏览","瀏覽","Browse")
    val config=t("设置","設定","Settings")
    val add=t("添加数据","加入資料","Add data")
    LaunchedEffect(showSystemHealth) {
        withContext(Dispatchers.IO){runCatching{RecordReminders.reconcile(context)}}
        if(!showSystemHealth) {
            structuredOpen=false;expansionPrompt=false;browseCategory=null
            if(detail?.let(::displayMetricId) in hiddenPlatformIds)detail=null
            if(editor?.let(::displayMetricId) in hiddenPlatformIds){editor=null;editId=null}
        }
    }
    LaunchedEffect(all,quickVisible,manualRows,health,unitChoices,security.state.enabled,showSystemHealth) {
        desktopRevision++
        withContext(Dispatchers.IO) {
            WidgetHealthPreview.publish(context,health,showSystemHealth)
            runCatching { publishShortcuts(context,quickVisible) }
            HealthMoreWidget().updateAll(context)
        }
    }
    LaunchedEffect(desktop,all,modeResolved,modePrompt,showSystemHealth,creating,editor,orderedEdit) {
        val route=desktop ?: return@LaunchedEffect
        if(modePrompt || !modeResolved) return@LaunchedEffect
        val target=all.firstOrNull{it.id==route.metric} ?: return@LaunchedEffect
        if(!showSystemHealth && target.id in hiddenPlatformIds){consume();return@LaunchedEffect}
        if(creating || editor!=null || orderedEdit!=null) return@LaunchedEffect
        consume()
        settings=false
        browse=false
        export=false
        browseCategory=null
        editId=null
        if(route.add && target.canCreateReading()) {detail=target.id;editor=target.id} else detail=target.id
    }
    val m=all.find{it.id==detail && (showSystemHealth || displayMetricId(it.id) !in hiddenPlatformIds)}
    var rangeRequest by remember(detail) { mutableStateOf<Pair<Long,Long>?>(null) }
    var historical by remember(detail,health,showSystemHealth) { mutableStateOf<HealthRangeResult?>(null) }
    var historyLoading by remember(detail,health,showSystemHealth) { mutableStateOf(false) }
    LaunchedEffect(detail,rangeRequest,health,showSystemHealth) {
        val metric=m
        val range=rangeRequest
        val cutoff=health.historyStartMillis
        if(showSystemHealth && metric!=null && range!=null && cutoff!=null && health.granted &&
            metric.id in health.systemMetrics && range.first<cutoff) {
            val cached=historical
            if(cached?.complete==true && cached.coveredStart?.let{it<=range.first}==true &&
                cached.coveredEnd?.let{it>=minOf(range.second,cutoff)}==true)return@LaunchedEffect
            historyLoading=true
            try {
                val width=range.second-range.first
                val result=withContext(Dispatchers.IO){loadHealthRange(context,metric,range.first-width/2,range.second+width/2,cutoff)}
                if(result.complete || result.rows.isNotEmpty())historical=result
            } finally { historyLoading=false }
        } else historyLoading=false
    }
    val historyRows=remember(m,historyByMetric,historical){
        if(m==null)emptyList() else (historyByMetric[m.id].orEmpty()+historical?.rows.orEmpty()).distinctBy{it.id}.sortedByDescending{it.time}
    }
    val confirmedRange=rangeRequest?.takeIf{range ->
        val result=historical
        val base=health.historyStartMillis
        val coveredStart=result?.coveredStart
        val coveredEnd=result?.coveredEnd
        result?.complete==true && base!=null && coveredStart!=null && coveredEnd!=null &&
            coveredStart<=range.first && coveredEnd>=minOf(range.second,base)
    }
    val detailCutoff=health.historyStartMillis
    fun back() {
        when {
            settings -> settings=false
            structuredOpen -> structuredOpen=false
            detail!=null -> detail=null
            export -> if(reportState.config!=null)reportState.config=null else export=false
            browseCategory!=null -> browseCategory=null
            query.isNotEmpty() -> queryField=TextFieldValue()
            else -> browse=false
        }
    }
    BackHandler(detail!=null || browse || export || settings || structuredOpen) { back() }
    Scaffold(bottomBar={
        if(!settings) NavigationBar(containerColor=MaterialTheme.colorScheme.surface) {
            listOf(summary,library,reportUiLabel("导出","匯出","Export")).forEachIndexed { i,label ->
                NavigationBarItem(selected=if(i==2)export else !export && browse==(i==1),onClick={detail=null;structuredOpen=false;if(i==1 && browse && !export)browseCategory=null;export=i==2;if(!export)browse=i==1},
                    icon={Icon(when(i){0->Icons.Default.Favorite;1->Icons.Default.List;else->Icons.Default.Share},null)},label={Text(label)})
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
                        ListItem(headlineContent={Text(stringResource(R.string.hc_show_system))},
                            supportingContent={Text(stringResource(R.string.hc_show_system_desc))},trailingContent={
                            Switch(showSystemHealth,{value->
                                saveMode(value,requestConsent=true)
                            })
                        })
                    }
                    SecuritySettingsSection(security)
                    header(t("数据与隐私","資料與隱私","Data and privacy"))
                    if(showSystemHealth) Card(colors=surfaceColor()) {
                        Column(Modifier.padding(16.dp),verticalArrangement=Arrangement.spacedBy(8.dp)) {
                            Text(stringResource(R.string.hc_title),style=MaterialTheme.typography.titleMedium)
                            Text(stringResource(when {
                                !health.available -> R.string.hc_unavailable
                                loading -> R.string.hc_loading
                                health.rows.isNotEmpty() -> R.string.hc_available
                                else -> R.string.hc_connect_hint
                            }))
                            if(health.available) {
                                HealthTextButton(onClick={connect()}) {Text(stringResource(R.string.hc_connect))}
                                HealthTextButton(onClick={openHealthSettings(context)}) {Text(stringResource(R.string.hc_manage))}
                                HealthTextButton(onClick={refresh++}) {Text(stringResource(R.string.hc_refresh))}
                            }
                        }
                    }
                    Card(colors=surfaceColor()) {
                        ListItem(leadingContent={Icon(Icons.Default.Lock,null)},headlineContent={Text(t("本地存储","本機儲存","Local storage"))},
                            supportingContent={Text(t("记录保存在此设备上。卸载应用会同时删除本地记录。","記錄儲存在此裝置上。解除安裝會一併刪除本機記錄。","Records are stored on this device. Uninstalling removes local records."))})
                    }
                    Card(colors=surfaceColor()) {
                        ListItem(modifier=Modifier.clickable {
                            context.startActivity(android.content.Intent(context,HealthPrivacyActivity::class.java))
                        },leadingContent={Icon(Icons.Default.Lock,null)},
                            headlineContent={Text(stringResource(R.string.hc_privacy_title))})
                    }
                    header(reportUiLabel("备份与恢复","備份與還原","Backup & restore"))
                    TransferPanel(dao,metrics,all,manualRows,prefs,pins,true,
                        selectableMetrics=editableMetrics,reportPresets=reportState.portablePresets()) { options ->
                        reportState.restorePortable(options.reportPresets)
                        setPins(options.pins)
                        prefs.edit().apply {
                            options.units.forEach { (key,unit) -> putString("unit."+key,unit) }
                        }.apply()
                        unitRevision++
                    }
                    UpdateSettingsSection()
                    val appVersion = remember(context) {
                        context.packageManager.getPackageInfo(context.packageName,0).versionName.orEmpty()
                    }
                    Text(stringResource(R.string.app_name)+" · "+appVersion,style=MaterialTheme.typography.bodySmall)
                }
                structuredOpen && connected -> StructuredRecordsPanel(frame,metrics){structuredOpen=false}
                m!=null -> Detail(frame,m,historyRows,m.id in visiblePins,dao,
                    onBack={back()},onEdit={editId=it?.id;editor=it?.metric ?: m.id},onPin={
                        togglePin(m.id)
                    },healthHistoryStart=detailCutoff.takeIf{m.id in health.systemMetrics},
                    healthHistoryLimited=health.historyLimited && m.id in health.systemMetrics,
                    healthRangeStart=confirmedRange?.first,healthRangeEnd=confirmedRange?.second,healthRangeLoading=historyLoading,
                    onRangeRequested={start,end -> rangeRequest=start to end},
                    quickRecorded=m.id in quickIds,onToggleQuick={setQuick(changeOrderedId(quickIds,m.id,m.id !in quickIds))},
                    preferredUnit=unitChoices[m.id],onUnitChange={setUnit(m.id,it)},
                    showSystemHealth=showSystemHealth,systemMetric=m.id in health.systemMetrics,
                    onManageHealth={if(showSystemHealth)openHealthSettings(context)},reminderSystemOnly=m.id in hiddenPlatformIds)
                export -> ReportPanel(reportState,frame,dao,all,metrics,manualRows,health,connected,visiblePins,prefs,unitChoices,reportScope,showSystemHealth)
                else -> key(browse,browseCategory) {
                    val categoryState=rememberLazyListState()
                    val shown=visibleBrowseSourceMetrics(browseMetrics(all,currentFilter,health.systemMetrics,query,connected,nativeIds,localMetricIds,nativeLabels),connected)
                    val sourceSections=browseSourceSections(shown,currentFilter,connected,health.systemMetrics,nativeLabels)
                    val selectedCategory=sourceSections.firstNotNullOfOrNull{section->section.categories.firstOrNull{section.route(it)==browseCategory}}
                    LazyColumn(frame,state=when{!browse->summaryRootState;browseCategory!=null->categoryState;else->browseRootState},
                        contentPadding=PaddingValues(vertical=16.dp),verticalArrangement=Arrangement.spacedBy(12.dp)) {
                        item {
                            Row(verticalAlignment=Alignment.CenterVertically) {
                                if(browse && browseCategory!=null)
                                    action(Icons.Default.ArrowBack,t("返回","返回","Back")){browseCategory=null}
                                Text(if(browse) selectedCategory?.title ?: library else summary,Modifier.weight(1f),
                                    style=if(browseCategory!=null && browse)MaterialTheme.typography.headlineMedium else MaterialTheme.typography.headlineLarge,fontWeight=FontWeight.Bold)
                                if(browse && browseCategory==null) Box {
                                    IconButton(onClick={filterOpen=true}) {
                                        Icon(painterResource(R.drawable.ic_filter_list),stringResource(R.string.browse_filter),
                                            tint=healthAccentText())
                                    }
                                    DropdownMenu(expanded=filterOpen,onDismissRequest={filterOpen=false}) {
                                        val labels=listOf(0 to stringResource(R.string.browse_all),
                                            1 to stringResource(R.string.browse_system),2 to stringResource(R.string.browse_extra),
                                            3 to stringResource(R.string.browse_custom))
                                        labels.filter{connected || it.first!=1}.forEach { (i,label) ->
                                            DropdownMenuItem(text={Text(label)},onClick={browseSegment=i;browseCategory=null;filterOpen=false},
                                                leadingIcon=if(i==0)null else ({MetricSourceMark(when(i){1->MetricSource.SYSTEM;2->MetricSource.SUPPLEMENTAL;else->MetricSource.CUSTOM},size=16.dp,describe=false)}),
                                                trailingIcon={if(currentFilter==i) Icon(Icons.Default.Check,null)})
                                        }
                                    }
                                }
                                if(!browse) action(Icons.Default.Settings,config){settings=true}
                            }
                        }
                        if(browse) {
                            if(browseCategory==null) item(key="browse-search") {
                                if(showSystemHealth && !health.granted && health.available && !loading) {
                                    Card(colors=surfaceColor(),modifier=Modifier.fillMaxWidth()) {
                                        Column(Modifier.padding(14.dp)) {
                                            Text(stringResource(R.string.hc_connect_hint))
                                            HealthTextButton(onClick={connect()}) {Text(stringResource(R.string.hc_connect))}
                                        }
                                    }
                                    Spacer(Modifier.height(8.dp))
                                }
                                OutlinedTextField(queryField,{queryField=it},singleLine=true,placeholder={Text(t("名称、缩写或分类","名稱、縮寫或分類","Name, abbreviation or category"))},
                                    leadingIcon={Icon(Icons.Default.Search,null)},trailingIcon={
                                        if(query.isNotEmpty()) action(Icons.Default.Clear,t("清除","清除","Clear")) {queryField=TextFieldValue()}
                                    },modifier=Modifier.fillMaxWidth(),shape=MaterialTheme.shapes.extraLarge)

                            }
                            if((browseCategory==null && query.isNotBlank() && shown.isEmpty()) || (browseCategory!=null && selectedCategory==null)) item {
                                Text(t("没有匹配的指标","沒有符合的指標","No matching metrics"))
                            }
                            if(browseCategory==null && query.trim().isNotEmpty()) {
                                val (withData,withoutData)=shown.partition{latestByMetric.containsKey(it.id)}
                                if(withData.isNotEmpty()) {
                                    item { header(stringResource(R.string.search_has_data)) }
                                    items(withData,key={it.id}) { metric ->
                                        val history=historyByMetric[metric.id].orEmpty()
                                        val latest=history.first()
                                        Card(Modifier.fillMaxWidth().clickable{detail=metric.id},colors=surfaceColor()) {
                                            Column(Modifier.padding(14.dp),verticalArrangement=Arrangement.spacedBy(6.dp)) {
                                                Row(verticalAlignment=Alignment.CenterVertically) {
                                                    MetricCategoryGlyph(metric,Modifier.size(20.dp))
                                                    Spacer(Modifier.width(6.dp))
                                                    MetricName(metric,Modifier.weight(1f),style=MaterialTheme.typography.titleMedium,color=metricCategoryColor(metric),fontWeight=FontWeight.SemiBold)
                                                    Text(DateFormat.getDateInstance(DateFormat.MEDIUM).format(Date(latest.time)),style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant)
                                                    Icon(Icons.Default.KeyboardArrowRight,null,tint=MaterialTheme.colorScheme.onSurfaceVariant)
                                                }
                                                Row(verticalAlignment=Alignment.CenterVertically) {
                                                    if(metric.fields.isNotEmpty()) {
                                                        Row(Modifier.weight(1f).padding(top=22.dp),verticalAlignment=Alignment.Bottom) {
                                                            Text(metric.readingText(latest.value,latest.secondary,metric.unit),
                                                                style=MaterialTheme.typography.headlineMedium,fontWeight=FontWeight.Bold)
                                                            Text(displayUnit(metric.unit,metric),Modifier.padding(start=4.dp,bottom=3.dp),
                                                                style=MaterialTheme.typography.bodyMedium,color=MaterialTheme.colorScheme.onSurfaceVariant)
                                                        }
                                                    } else Text(displayRow(metric,latest),Modifier.weight(1f),style=MaterialTheme.typography.titleLarge,fontWeight=FontWeight.Bold)
                                                    Spark(history.take(14),Modifier.width(92.dp).height(34.dp),ink=metricCategoryColor(metric),paired=metric.fields.isNotEmpty())
                                                }
                                                mealContextText(context,latest)?.let{Text(it,style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant)}
                                            }
                                        }
                                    }
                                }
                                if(withoutData.isNotEmpty()) {
                                    item { header(stringResource(R.string.search_no_data)) }
                                    items(withoutData,key={it.id}) { metric ->
                                        Card(Modifier.fillMaxWidth().clickable{detail=metric.id},colors=surfaceColor()) {
                                            Row(Modifier.padding(16.dp),verticalAlignment=Alignment.CenterVertically) {
                                                if(metric.isCustom){CustomIconGlyph(metric.customIcon,Modifier.size(22.dp));Spacer(Modifier.width(8.dp))}
                                                MetricName(metric,Modifier.weight(1f),style=MaterialTheme.typography.titleMedium)
                                                Icon(Icons.Default.KeyboardArrowRight,null)
                                            }
                                        }
                                    }
                                }
                            } else if(browseCategory==null) {
                                sourceSections.forEach{section->
                                    item(key="source-header:"+section.source.name){
                                        Row(Modifier.fillMaxWidth().padding(top=8.dp),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(7.dp)){
                                            MetricSourceMark(section.source,size=16.dp,describe=false)
                                            Text(stringResource(section.source.sectionRes),style=MaterialTheme.typography.titleLarge,
                                                fontWeight=FontWeight.SemiBold,color=MaterialTheme.colorScheme.onSurface)
                                        }
                                    }
                                    if(section.categories.isEmpty())item(key="source-empty:"+section.source.name){
                                        Text(if(section.source==MetricSource.CUSTOM)stringResource(R.string.browse_no_custom)
                                            else t("暂无指标","暫無指標","No metrics"),color=MaterialTheme.colorScheme.onSurfaceVariant)
                                    }
                                    if(section.source==MetricSource.SYSTEM && connected) item(key="native-structured-records"){
                                        Card(Modifier.fillMaxWidth().clickable{structuredOpen=true},colors=surfaceColor()){
                                            ListItem(headlineContent={Text(stringResource(R.string.structured_records))},
                                                supportingContent={Text(stringResource(R.string.structured_browse_description))},
                                                leadingContent={MetricSourceMark(MetricSource.SYSTEM,size=18.dp,describe=false)},
                                                trailingContent={Icon(Icons.Default.KeyboardArrowRight,null)})
                                        }
                                    }
                                    items(section.categories.chunked(browseCategoryColumns),key={row->section.route(row.first())}) { row ->
                                        Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.spacedBy(12.dp)) {
                                            row.forEach{category ->
                                                CategoryTile(category,Modifier.weight(1f)){browseCategory=section.route(category)}
                                            }
                                            if(row.size<browseCategoryColumns)Spacer(Modifier.weight(1f))
                                        }
                                    }
                                }
                            } else {
                                items(selectedCategory?.metrics ?: emptyList(),key={it.id}) { metric ->
                                    Card(Modifier.fillMaxWidth().clickable {detail=metric.id},colors=surfaceColor()) {
                                        val history=historyByMetric[metric.id].orEmpty()
                                        val latest=history.firstOrNull()
                                        Column(Modifier.padding(16.dp),verticalArrangement=Arrangement.spacedBy(4.dp)) {
                                            Row(verticalAlignment=Alignment.CenterVertically) {
                                                MetricCategoryGlyph(metric,Modifier.size(22.dp))
                                                Spacer(Modifier.width(8.dp))
                                                MetricName(metric,Modifier.weight(1f),style=MaterialTheme.typography.titleMedium)
                                                if(latest!=null) Text(DateFormat.getDateInstance(DateFormat.MEDIUM).format(Date(latest.time)),
                                                    style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant)
                                                else Text(displayUnit(metric.unit,metric),color=MaterialTheme.colorScheme.onSurfaceVariant)
                                                Icon(Icons.Default.KeyboardArrowRight,null)
                                            }
                                            if(latest!=null) Row(verticalAlignment=Alignment.CenterVertically) {
                                                Text(displayRow(metric,latest),Modifier.weight(1f),style=MaterialTheme.typography.titleLarge,fontWeight=FontWeight.Bold)
                                                Spark(history.take(14),Modifier.width(88.dp).height(32.dp),ink=metricCategoryColor(metric),paired=metric.fields.isNotEmpty())
                                            }
                                        }
                                    }
                                }
                            }
                            if(query.isBlank() && ((browseCategory==null && currentFilter in setOf(0,3)) || browseCategory?.startsWith("CUSTOM:")==true)) item {
                                Box(Modifier.fillMaxWidth(),contentAlignment=Alignment.Center) {
                                    OutlinedButton(onClick={creating=true},modifier=Modifier.widthIn(min=180.dp).heightIn(min=48.dp),
                                        shape=MaterialTheme.shapes.large,colors=ButtonDefaults.outlinedButtonColors(contentColor=healthAccentText())) {
                                        Icon(Icons.Default.Add,null,Modifier.size(18.dp))
                                        Spacer(Modifier.width(8.dp))
                                        Text(t("创建指标","建立指標","New metric"),fontWeight=FontWeight.SemiBold)
                                    }
                                }
                            }
                        } else {
                            item {
                                Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                                    Text(stringResource(R.string.quick_title),Modifier.weight(1f),style=MaterialTheme.typography.titleLarge,fontWeight=FontWeight.SemiBold,color=MaterialTheme.colorScheme.onSurface)
                                    HealthTextButton(onClick={orderedEdit="quick"}) {Text(stringResource(R.string.quick_edit_action))}
                                }
                                if(quickVisible.isEmpty())Text(stringResource(R.string.quick_empty),color=MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                            items(quickVisible.chunked(categoryColumns),key={group->"quick:"+group.first().id}) { group ->
                                Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min),horizontalArrangement=Arrangement.spacedBy(12.dp)) {
                                    group.forEach{metric ->
                                        QuickRecordCard(metric,latestByMetric[metric.id],Modifier.weight(1f).fillMaxHeight()) {editor=metric.id;editId=null}
                                    }
                                    if(group.size<categoryColumns)Spacer(Modifier.weight(1f))
                                }
                            }
                            item {
                                Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                                    Text(stringResource(R.string.pin_title),Modifier.weight(1f),style=MaterialTheme.typography.titleLarge,fontWeight=FontWeight.SemiBold,color=MaterialTheme.colorScheme.onSurface)
                                    HealthTextButton(onClick={orderedEdit="pins"}) {Text(stringResource(R.string.quick_edit_action))}
                                }
                            }
                            if(visiblePins.isEmpty()) item {
                                Text(stringResource(R.string.hc_pin_hint))
                                HealthTextButton(onClick={browse=true}) { Text(library) }
                                if(showSystemHealth && health.available && !loading && !health.granted) {
                                    Text(stringResource(R.string.hc_connect_hint))
                                    HealthTextButton(onClick={connect()}) { Text(stringResource(R.string.hc_connect)) }
                                }
                            }
                            if(showSystemHealth && health.available && !loading && !health.granted && visiblePins.isNotEmpty()) item {
                                Card(colors=surfaceColor(),modifier=Modifier.fillMaxWidth()) {
                                    Column(Modifier.padding(16.dp)) {
                                        Text(stringResource(R.string.hc_connect_hint))
                                        HealthTextButton(onClick={connect()}) {Text(stringResource(R.string.hc_connect))}
                                    }
                                }
                            }
                            items(pinIds.filter{it in visiblePins}.mapNotNull{id->all.find{it.id==id}},key={it.id}) { metric ->
                                val history=historyByMetric[metric.id].orEmpty()
                                val latest=history.firstOrNull()
                                Card(Modifier.fillMaxWidth().clickable {detail=metric.id},colors=surfaceColor(),shape=MaterialTheme.shapes.large) {
                                    Column(Modifier.padding(start=18.dp,end=10.dp,top=4.dp,bottom=16.dp)) {
                                        Row(verticalAlignment=Alignment.CenterVertically) {
                                            MetricCategoryGlyph(metric,Modifier.size(22.dp))
                                            Spacer(Modifier.width(8.dp))
                                            MetricName(metric,Modifier.weight(1f),style=MaterialTheme.typography.titleMedium,color=metricCategoryColor(metric))
                                            if(metric.canCreateReading())action(Icons.Default.AddCircle,add+" "+metric.title){editor=metric.id}
                                        }
                                        if(latest==null) Text(t("暂无记录","暫無記錄","No records")+if(metric.unit.isBlank()) "" else "  ·  "+displayUnit(metric.unit,metric),color=MaterialTheme.colorScheme.onSurfaceVariant)
                                        else {
                                            Row(verticalAlignment=Alignment.CenterVertically) {
                                                Text(displayRow(metric,latest),Modifier.weight(1f),style=MaterialTheme.typography.titleLarge,fontWeight=FontWeight.Bold)
                                                Spark(history.take(14),Modifier.width(88.dp).height(32.dp),ink=metricCategoryColor(metric),paired=metric.fields.isNotEmpty())
                                            }
                                            Text(timestamp(latest.time)+(mealContextText(context,latest)?.let{" · "+it}?:""),style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant)
                                        }
                                    }
                                }
                            }
                            if(visiblePins.isNotEmpty() || rows.isNotEmpty()) {
                                item { header(t("最近记录","最近記錄","Recent")) }
                                if(rows.isEmpty()) item {Text(t("轻点加号，记录第一次测量。","點一下加號，記錄第一次測量。","Tap plus to add your first measurement."))}
                                items(rows.take(10),key={it.id}) { r ->
                                    all.find{it.id==displayMetricId(r.metric)}?.let { metric ->
                                        Card(Modifier.clickable {detail=metric.id},colors=surfaceColor()) {
                                            ListItem(headlineContent={MetricName(metric)},supportingContent={Text(timestamp(r.time)+(mealContextText(context,r)?.let{" · "+it}?:""))},
                                                trailingContent={Text(displayRow(metric,r),fontWeight=FontWeight.Bold)})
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
    if(modePrompt) AlertDialog(
        onDismissRequest={saveMode(false,firstChoice=true)},
        title={Text(stringResource(R.string.hc_mode_prompt_title))},
        text={Text(stringResource(R.string.hc_mode_prompt_desc))},
        confirmButton={HealthTextButton(onClick={saveMode(true,firstChoice=true)}){Text(stringResource(R.string.hc_mode_enable))}},
        dismissButton={HealthTextButton(onClick={saveMode(false,firstChoice=true)}){Text(stringResource(R.string.hc_later))}}
    )
    if(showSystemHealth && expansionPrompt && !modePrompt) AlertDialog(
        onDismissRequest={finishExpansion(false)},
        title={Text(stringResource(R.string.hc_expanded_title))},
        text={Text(stringResource(R.string.hc_expanded_intro))},
        confirmButton={HealthTextButton(onClick={finishExpansion(true)}){Text(stringResource(R.string.hc_connect))}},
        dismissButton={HealthTextButton(onClick={finishExpansion(false)}){Text(stringResource(R.string.hc_later))}}
    )
    orderedEdit?.let{kind->
        OrderedMetricEditor(
            title=stringResource(if(kind=="quick")R.string.quick_edit else R.string.pin_edit),
            ids=if(kind=="quick")quickIds else pinIds,eligible=if(kind=="quick")editableMetrics.filter{it.canCreateReading()}else editableMetrics,
            systemIds=health.systemMetrics.takeIf{connected}.orEmpty(),labels=nativeLabels,
            onChange={if(kind=="quick")setQuick(it) else setPins(it)},onDismiss={orderedEdit=null})
    }
    val selected=all.find{it.id==editor && (showSystemHealth || displayMetricId(it.id) !in hiddenPlatformIds)}
    val existing=manualRows.find{it.id==editId}
    if(creating || (selected!=null && (editId==null || existing!=null))) {
        Editor(selected,existing,dao,prefs,duplicateNativeNames){if(selected?.let{metricSource(it)==MetricSource.SYSTEM}==true)refresh++;creating=false; editor=null;editId=null;unitRevision++}
    }
}
