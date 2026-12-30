package com.ct106.healthmore

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Bundle
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import androidx.glance.appwidget.GlanceAppWidgetManager
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.launch

class WidgetConfigurationActivity : ComponentActivity() {
    private val prefs by lazy { getSharedPreferences("settings", MODE_PRIVATE) }
    private val widgetId by lazy {
        intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
    }
    private fun validWidget() =
        AppWidgetManager.getInstance(this).getAppWidgetInfo(widgetId)?.provider ==
            ComponentName(this, HealthWidgetReceiver::class.java)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)
        if (!validWidget()) { finish(); return }
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        setContent {
            val orange = Color(0xffff9500)
            MaterialTheme(colorScheme = if (isSystemInDarkTheme()) darkColorScheme(primary=orange)
                else lightColorScheme(primary=Color(0xffb34b00))) {
                Surface(Modifier.fillMaxSize()) {
                    var metrics by remember { mutableStateOf(emptyList<Metric>()) }
                    var search by rememberSaveable(stateSaver=TextFieldValue.Saver) { mutableStateOf(TextFieldValue()) }
                    var saving by remember { mutableStateOf(false) }
                    var showQuick by rememberSaveable { mutableStateOf(widgetShowsQuick(prefs,widgetId)) }
                    val allowed = desktopAllowed(prefs)
                    LaunchedEffect(allowed) {
                        if (allowed) metrics = widgetCatalog(this@WidgetConfigurationActivity)
                    }
                    Column(Modifier.safeDrawingPadding().padding(horizontal=20.dp, vertical=16.dp),
                        verticalArrangement=Arrangement.spacedBy(12.dp)) {
                        Text(stringResource(R.string.widget_metrics), style=MaterialTheme.typography.headlineSmall)
                        if (!allowed) {
                            Text(stringResource(R.string.desktop_setup))
                            Button(onClick={
                                startActivity(Intent(this@WidgetConfigurationActivity,MainActivity::class.java))
                                finish()
                            }) { Text(stringResource(R.string.app_name)) }
                        } else {
                            OutlinedTextField(search, { search=it }, singleLine=true,
                                modifier=Modifier.fillMaxWidth(), placeholder={
                                    Text(t("名称、缩写或分类","名稱、縮寫或分類","Name, abbreviation or category"))
                                })
                            Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceBetween,verticalAlignment=androidx.compose.ui.Alignment.CenterVertically) {
                                Text(stringResource(R.string.widget_quick_button));Switch(checked=showQuick,onCheckedChange={showQuick=it})
                            }
                            // Reconfiguration can change only the button setting without reselecting the metric.
                            val previous=widgetSelection(prefs,widgetId)?.takeIf {id->metrics.any{it.id==id}}
                            if(previous!=null) Button(onClick={if(validWidget()&&desktopAllowed(prefs)){saving=true;save(previous,showQuick)}},enabled=!saving,modifier=Modifier.fillMaxWidth()) {
                                Text(t("完成","完成","Done"))
                            }
                            val matches = metrics.filter { it.search.contains(search.text.trim(),true) }
                            LazyColumn(Modifier.weight(1f)) {
                                val orderedPins=normalizedDisplayIds(normalizedPinOrder(loadOrderedIds(prefs,PIN_ORDER),
                                    prefs.getStringSet("pins",emptySet())!!.toSet(),metrics.map{it.id}))
                                val pinned=orderedPins.mapNotNull{id->matches.firstOrNull{it.id==id}}
                                val pinnedIds=pinned.map{it.id}.toSet()
                                if(pinned.isNotEmpty()) {
                                    item(key="header:pinned"){Text(t("置顶","置頂","Pinned"),modifier=Modifier.padding(top=12.dp,bottom=4.dp),style=MaterialTheme.typography.titleSmall,color=MaterialTheme.colorScheme.onSurfaceVariant)}
                                    items(pinned,key={it.id}){metric->
                                        ListItem(headlineContent={MetricName(metric)},trailingContent={RadioButton(selected=widgetSelection(prefs,widgetId)==metric.id,onClick=null)},modifier=Modifier.clickable(enabled=!saving){
                                            if(!validWidget()||!desktopAllowed(prefs))finish()
                                            else {saving=true;save(metric.id,showQuick)}
                                        })
                                    }
                                }
                                val sources = browseSourceSections(matches.filter{it.id !in pinnedIds},0,true,
                                    matches.filter { metricSource(it)==MetricSource.SYSTEM }.map { it.id }.toSet(),
                                    nativeCategoryLabels(this@WidgetConfigurationActivity))
                                for(section in sources) for(category in section.categories) {
                                    item(key="header:"+section.route(category)) {
                                        Text(stringResource(section.source.sectionRes) + if(section.source==MetricSource.CUSTOM) "" else " · " + category.title,
                                            modifier=Modifier.padding(top=12.dp,bottom=4.dp),
                                            style=MaterialTheme.typography.titleSmall,color=MaterialTheme.colorScheme.onSurfaceVariant)
                                    }
                                    items(category.metrics, key={ it.id }) { metric ->
                                    ListItem(headlineContent={MetricName(metric)}, trailingContent={
                                        RadioButton(selected=widgetSelection(prefs,widgetId)==metric.id,onClick=null)
                                    }, modifier=Modifier.clickable(enabled=!saving) {
                                        if (!validWidget() || !desktopAllowed(prefs)) { finish() }
                                        else {
                                            saving=true
                                            save(metric.id,showQuick)
                                        }
                                    })
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    override fun onResume() {
        super.onResume()
        if (prefs.getBoolean(SECURITY_ENABLED,false)) finish()
    }

    private fun save(metricId: String, showQuick:Boolean) {
        prefs.edit().putString(widgetKey(widgetId),metricId).putBoolean(widgetQuickKey(widgetId),showQuick).apply()
        desktopRevision++
        lifecycleScope.launch {
            val glanceId = GlanceAppWidgetManager(this@WidgetConfigurationActivity).getGlanceIdBy(widgetId)
            HealthMoreWidget().update(this@WidgetConfigurationActivity,glanceId)
            setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID,widgetId))
            finish()
        }
    }
}
