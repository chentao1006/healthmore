package com.ct106.healthmore

import android.content.SharedPreferences
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.text.input.TextFieldValue
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.Calendar
import java.util.TimeZone
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.platform.LocalConfiguration
import java.util.Date

internal const val QUICK_IDS="quickMetricIds"
internal const val PIN_ORDER="pinMetricOrder"
internal fun loadOrderedIds(prefs:SharedPreferences,key:String):List<String> = runCatching {
    val json=JSONArray(prefs.getString(key,"[]"))
    (0 until json.length()).mapNotNull{json.optString(it).takeIf(String::isNotBlank)}.distinct()
}.getOrDefault(emptyList())
internal fun saveOrderedIds(prefs:SharedPreferences,key:String,ids:List<String>) {
    prefs.edit().putString(key,JSONArray(ids.distinct()).toString()).apply()
}
internal fun normalizedPinOrder(stored:List<String>,members:Set<String>,catalog:List<String>):List<String> =
    (stored.filter{it in members}+catalog.filter{it in members}+members.sorted()).distinct()
internal fun changeOrderedId(ids:List<String>,id:String,enabled:Boolean):List<String> =
    if(enabled)(ids+id).distinct() else ids.filter{it!=id}
internal fun moveVisibleId(ids:List<String>,id:String,visible:Set<String>,direction:Int):List<String> {
    val shown=ids.filter{it in visible}
    val index=shown.indexOf(id)
    val next=index+direction
    if(index<0 || next !in shown.indices)return ids
    val copy=ids.toMutableList()
    val a=copy.indexOf(id)
    val b=copy.indexOf(shown[next])
    copy[a]=shown[next];copy[b]=id
    return copy
}

internal fun displayReading(metric:Metric,reading:Reading,preferred:String?):Pair<Double,String> {
    val factor=preferred?.let(metric.factors::get)
    if(preferred!=null && factor!=null && factor>0 && factor.isFinite()) {
        val value=reading.value/factor
        if(value.isFinite())return value to preferred
    }
    return reading.raw to reading.unit
}

internal fun quickRecordDate(time:Long,now:Long=System.currentTimeMillis(),locale:Locale=Locale.getDefault(),zone:TimeZone=TimeZone.getDefault()):String {
    fun year(value:Long)=Calendar.getInstance(zone,locale).apply{timeInMillis=value}.get(Calendar.YEAR)
    val skeleton=if(year(time)==year(now))"MMMd" else "yMMMd"
    val pattern=android.text.format.DateFormat.getBestDateTimePattern(locale,skeleton)
    return SimpleDateFormat(pattern,locale).apply{timeZone=zone}.format(Date(time))
}

@Composable internal fun QuickRecordCard(metric:Metric,latest:Reading?,modifier:Modifier=Modifier,onClick:()->Unit) {
    val locale=LocalConfiguration.current.locales[0]
    Card(onClick=onClick,modifier=modifier.heightIn(min=68.dp),colors=surfaceColor(),shape=MaterialTheme.shapes.large) {
        Row(Modifier.fillMaxWidth().padding(horizontal=12.dp,vertical=8.dp),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(9.dp)) {
            MetricCategoryGlyph(metric)
            Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(3.dp)) {
                MetricName(metric,style=MaterialTheme.typography.titleMedium,fontWeight=FontWeight.SemiBold,color=MaterialTheme.colorScheme.onSurface)
                Text(latest?.let{quickRecordDate(it.time,locale=locale)}
                    ?: t("暂无记录","暫無記錄","No records"),style=MaterialTheme.typography.bodySmall,
                    color=MaterialTheme.colorScheme.onSurfaceVariant,maxLines=1,softWrap=false,overflow=TextOverflow.Ellipsis)
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable internal fun OrderedMetricEditor(
    title:String,ids:List<String>,eligible:List<Metric>,systemIds:Set<String>,labels:Map<HealthConnectCategory,String>,
    onChange:(List<String>)->Unit,onDismiss:()->Unit
) {
    var queryField by rememberSaveable(stateSaver=TextFieldValue.Saver) {mutableStateOf(TextFieldValue())}
    val query=queryField.text
    val sheet=rememberModalBottomSheetState(skipPartiallyExpanded=true)
    val lookup=eligible.associateBy{it.id}
    val selected=ids.mapNotNull{lookup[it]}
    val visible=lookup.keys
    val available=eligible.filter{it.id !in ids && it.search.contains(query.trim(),true)}
    val colors=MaterialTheme.colorScheme
    val controls=IconButtonDefaults.iconButtonColors(contentColor=colors.onSurfaceVariant,disabledContentColor=colors.onSurfaceVariant.copy(alpha=0.28f))
    ModalBottomSheet(onDismissRequest=onDismiss,sheetState=sheet,containerColor=colors.surface,contentColor=colors.onSurface,tonalElevation=0.dp) {
        Column(Modifier.fillMaxWidth().heightIn(min=280.dp,max=700.dp).padding(horizontal=18.dp)) {
            Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                Text(title,Modifier.weight(1f),style=MaterialTheme.typography.titleLarge,fontWeight=FontWeight.SemiBold,color=colors.onSurface)
                HealthTextButton(onClick=onDismiss){Text(stringResource(R.string.quick_done))}
            }
            LazyColumn(Modifier.weight(1f,fill=false).fillMaxWidth(),verticalArrangement=Arrangement.spacedBy(5.dp)) {
                item { header(stringResource(R.string.quick_selected)) }
                if(selected.isEmpty()) item {Text(stringResource(R.string.quick_none_selected),color=MaterialTheme.colorScheme.onSurfaceVariant)}
                itemsIndexed(selected,key={_,m->"selected:"+m.id}) { index,m ->
                    Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                        MetricCategoryGlyph(m,Modifier.padding(end=8.dp))
                        MetricName(m,Modifier.weight(1f),style=MaterialTheme.typography.titleMedium,color=colors.onSurface)
                        IconButton(colors=controls,enabled=index>0,onClick={onChange(moveVisibleId(ids,m.id,visible,-1))}) {
                            Icon(Icons.Default.KeyboardArrowUp,stringResource(R.string.quick_move_up))
                        }
                        IconButton(colors=controls,enabled=index<selected.lastIndex,onClick={onChange(moveVisibleId(ids,m.id,visible,1))}) {
                            Icon(Icons.Default.KeyboardArrowDown,stringResource(R.string.quick_move_down))
                        }
                        IconButton(colors=controls,onClick={onChange(changeOrderedId(ids,m.id,false))}) {
                            Icon(Icons.Default.Close,stringResource(R.string.quick_remove),tint=colors.onSurfaceVariant)
                        }
                    }
                }
                item(key="quick-search") {
                    header(stringResource(R.string.quick_available))
                    OutlinedTextField(queryField,{queryField=it},singleLine=true,placeholder={Text(t("名称、缩写或分类","名稱、縮寫或分類","Name, abbreviation or category"))},
                        leadingIcon={Icon(Icons.Default.Search,null,tint=colors.onSurfaceVariant)},trailingIcon={
                            if(query.isNotEmpty())IconButton(colors=controls,onClick={queryField=TextFieldValue()}){Icon(Icons.Default.Clear,t("清除","清除","Clear"))}
                        },modifier=Modifier.fillMaxWidth(),shape=MaterialTheme.shapes.extraLarge,
                        colors=OutlinedTextFieldDefaults.colors(focusedBorderColor=colors.onSurfaceVariant,focusedTextColor=colors.onSurface,unfocusedTextColor=colors.onSurface))
                }
                if(available.isEmpty()) item {Text(t("没有匹配的指标","沒有符合的指標","No matching metrics"),color=MaterialTheme.colorScheme.onSurfaceVariant)}
                browseCategories(available,systemIds,labels).forEach{category->
                    item(key="header:"+category.key){header(category.title)}
                    items(category.metrics,key={"add:"+it.id}){m->
                        ListItem(headlineContent={MetricName(m,color=colors.onSurface)},leadingContent={MetricCategoryGlyph(m)},
                            colors=ListItemDefaults.colors(containerColor=Color.Transparent,headlineColor=colors.onSurface,leadingIconColor=colors.onSurfaceVariant,trailingIconColor=colors.onSurfaceVariant),
                            trailingContent={IconButton(colors=controls,onClick={onChange(changeOrderedId(ids,m.id,true))}){Icon(Icons.Default.Add,stringResource(R.string.quick_add))}})
                    }
                }
                item {Spacer(Modifier.height(20.dp))}
            }
        }
    }
}
