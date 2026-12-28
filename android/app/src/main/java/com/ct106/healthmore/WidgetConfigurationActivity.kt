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
                            val matches = metrics.filter { it.search.contains(search.text.trim(),true) }
                            LazyColumn(Modifier.weight(1f)) {
                                items(matches, key={ it.id }) { metric ->
                                    ListItem(headlineContent={Text(metric.title)}, trailingContent={
                                        RadioButton(selected=widgetSelection(prefs,widgetId)==metric.id,onClick=null)
                                    }, modifier=Modifier.clickable(enabled=!saving) {
                                        if (!validWidget() || !desktopAllowed(prefs)) { finish() }
                                        else {
                                            saving=true
                                            save(metric.id)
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

    override fun onResume() {
        super.onResume()
        if (prefs.getBoolean(SECURITY_ENABLED,false)) finish()
    }

    private fun save(metricId: String) {
        prefs.edit().putString(widgetKey(widgetId),metricId).apply()
        desktopRevision++
        lifecycleScope.launch {
            val glanceId = GlanceAppWidgetManager(this@WidgetConfigurationActivity).getGlanceIdBy(widgetId)
            HealthMoreWidget().update(this@WidgetConfigurationActivity,glanceId)
            setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID,widgetId))
            finish()
        }
    }
}
