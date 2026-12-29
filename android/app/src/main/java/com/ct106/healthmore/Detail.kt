package com.ct106.healthmore

import androidx.activity.compose.BackHandler
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.platform.LocalContext
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import java.util.*
import java.text.DateFormat
import java.text.NumberFormat
import java.time.*
import java.time.temporal.ChronoUnit
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.foundation.gestures.detectTapGestures
import kotlin.math.abs
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.selection.selectable
import androidx.compose.ui.draw.clip
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import org.json.JSONArray

@Composable fun Spark(rows:List<Reading>,modifier:Modifier,selected:String?=null,ink:Color?=null) {
    if(rows.isEmpty()) return
    val low=rows.minOf{it.value}; val range=rows.maxOf{it.value}-low
    val start=rows.last().time; val duration=rows.first().time-start
    val color=ink?:MaterialTheme.colorScheme.primary
    val line=MaterialTheme.colorScheme.outline.copy(alpha=.24f)
    Canvas(modifier.padding(7.dp)) {
        if(selected!=null) repeat(3) {
            val y=size.height*it/2
            drawLine(line,Offset(0f,y),Offset(size.width,y),1.dp.toPx())
        }
        var last:Offset?=null
        rows.forEach { r ->
            val p=Offset(size.width*(if(duration==0L) .5f else (r.time-start).toFloat()/duration),
                size.height*(if(range==0.0) .5f else 1f-((r.value-low)/range).toFloat()))
            last?.let { prev -> drawLine(color,prev,p,2.dp.toPx()) }
            drawCircle(color,(if(selected==r.id) 5 else if(selected==null) 2 else 3).dp.toPx(),p)
            last=p
        }
    }
}

internal enum class TrendPolicy { MEAN,SUM,LATEST }
internal const val DETAIL_PERIOD_KEY="detailPeriod"
internal fun normalizedDetailPeriod(value:Int):Int=if(value in setOf(1,7,30,180,365))value else 30
internal fun readDetailPeriod(prefs:android.content.SharedPreferences):Int =
    normalizedDetailPeriod(prefs.getInt(DETAIL_PERIOD_KEY,30))
internal fun writeDetailPeriod(prefs:android.content.SharedPreferences,value:Int) {
    prefs.edit().putInt(DETAIL_PERIOD_KEY,normalizedDetailPeriod(value)).apply()
}
internal data class TrendSample(val time:Long,val value:Double,val daily:Boolean=false)
internal data class TrendBucket(val time:Long,val value:Double,val count:Int,val series:Int)
internal data class MetricTrend(val start:Long,val end:Long,val ticks:List<Long>,
    val buckets:List<TrendBucket>,val summary:Double?,val bin:ChronoUnit,val policy:TrendPolicy)
internal fun metricTrend(samples:List<TrendSample>,period:Int,policy:TrendPolicy,
                         now:Long=System.currentTimeMillis(),zone:ZoneId=ZoneId.systemDefault()):MetricTrend {
    fun z(time:Long)=Instant.ofEpochMilli(time).atZone(zone)
    fun millis(value:ZonedDateTime)=value.toInstant().toEpochMilli()
    val today=z(now).toLocalDate().atStartOfDay(zone)
    val month=today.withDayOfMonth(1)
    val year=today.withDayOfYear(1)
    val (start,end)=when(period) {
        1 -> today to today.plusDays(1)
        7 -> today.minusDays(6) to today.plusDays(1)
        30 -> month to month.plusMonths(1)
        180 -> month.minusMonths(5) to month.plusMonths(1)
        else -> year to year.plusYears(1)
    }
    var valid=samples.filter{it.time in millis(start) until millis(end)&&it.value.isFinite()}
    if(policy==TrendPolicy.SUM) {
        val covered=valid.filter{it.daily}.map{z(it.time).toLocalDate()}.toSet()
        valid=valid.filter{it.daily || z(it.time).toLocalDate() !in covered}
    }
    val bin=if(period==1 && valid.none{it.daily}) ChronoUnit.HOURS else if(period<=30) ChronoUnit.DAYS else ChronoUnit.MONTHS
    fun edge(time:Long)=when(bin) {
        ChronoUnit.HOURS -> z(time).truncatedTo(ChronoUnit.HOURS)
        ChronoUnit.DAYS -> z(time).toLocalDate().atStartOfDay(zone)
        else -> z(time).toLocalDate().withDayOfMonth(1).atStartOfDay(zone)
    }
    fun aggregate(rows:List<TrendSample>):Double? = if(rows.isEmpty()) null else when(policy) {
        TrendPolicy.MEAN -> rows.sumOf{it.value/rows.size}
        TrendPolicy.SUM -> rows.sumOf{it.value}
        TrendPolicy.LATEST -> rows.maxBy{it.time}.value
    }
    var series=0; var previous:ZonedDateTime?=null
    val buckets=valid.groupBy{edge(it.time)}.toSortedMap().mapNotNull { (date,rows) ->
        if(previous?.plus(1,bin)?.let{it!=date}==true) series++
        previous=date
        aggregate(rows)?.takeIf{it.isFinite()}?.let{TrendBucket(millis(date),it,rows.size,series)}
    }
    val ticks=mutableListOf<Long>(); var d=start
    while(d<end) {
        ticks.add(millis(d))
        d=when(period) {1->d.plusHours(6);7->d.plusDays(1);30->d.plusDays(7);else->d.plusMonths(1)}
    }
    return MetricTrend(millis(start),millis(end),ticks,buckets,aggregate(valid),bin,policy)
}
// Same calendar anchoring rule as iOS. Do not manufacture dates or values.
internal fun preferredTrendAnchor(samples:List<TrendSample>,period:Int,now:Long=System.currentTimeMillis(),zone:ZoneId=ZoneId.systemDefault()):Long {
    val current=metricTrend(emptyList(),period,TrendPolicy.MEAN,now,zone)
    val valid=samples.filter{it.value.isFinite()}
    if(valid.any{it.time in current.start until current.end})return now
    return valid.filter{it.time<=now}.maxOfOrNull{it.time} ?: now
}
/** Move one non-overlapping calendar page. Weeks keep their rolling seven-day
 * alignment, months and six-month periods use calendar boundaries, never milliseconds. */
internal fun pageTrendAnchor(anchor:Long,period:Int,direction:Int,
                             now:Long=System.currentTimeMillis(),zone:ZoneId=ZoneId.systemDefault()):Long {
    if(direction==0)return anchor
    val p=normalizedDetailPeriod(period)
    val present=metricTrend(emptyList(),p,TrendPolicy.MEAN,now,zone)
    val current=metricTrend(emptyList(),p,TrendPolicy.MEAN,anchor,zone)
    if(direction>0 && current.start>=present.start)return anchor
    val delta=if(direction<0)-1L else 1L
    val date=Instant.ofEpochMilli(anchor).atZone(zone).toLocalDate()
    val candidate=when(p) {
        1->date.plusDays(delta)
        7->date.plusDays(delta*7)
        30->date.withDayOfMonth(1).plusMonths(delta)
        180->date.withDayOfMonth(1).plusMonths(delta*6)
        else->date.withDayOfYear(1).plusYears(delta)
    }.atStartOfDay(zone).toInstant().toEpochMilli()
    val target=metricTrend(emptyList(),p,TrendPolicy.MEAN,candidate,zone)
    return if(direction>0 && target.start>=present.start)now else candidate
}

/** Horizontal drag pages on release. Ordinary taps are independent and continue
 * to select a plotted point; no vertical scroll gesture is consumed. */
private fun Modifier.trendPagingGesture(start:Long,end:Long,page:(Int)->Unit):Modifier =
    pointerInput(start,end) {
        var distance=0f
        detectHorizontalDragGestures(
            onDragStart={distance=0f},
            onDragCancel={distance=0f},
            onDragEnd={
                val threshold=maxOf(42.dp.toPx(),size.width*.13f)
                if(abs(distance)>=threshold)page(if(distance>0f)-1 else 1)
                distance=0f
            },
            onHorizontalDrag={change,amount->change.consume();distance+=amount}
        )
    }

@Composable private fun policy(metric:Metric):TrendPolicy {
    val context=LocalContext.current
    return remember(metric.id) {
        runCatching {
            val json=JSONArray(context.assets.open("v1.json").bufferedReader().use{it.readText()})
            val item=(0 until json.length()).map{json.getJSONObject(it)}.first{it.getString("id")==metric.id}
            TrendPolicy.valueOf(item.optString("aggregation","mean").uppercase(Locale.ROOT))
        }.getOrDefault(TrendPolicy.MEAN)
    }
}
private fun plotted(value:Double,precision:Int=4):String {
    if(value!=0.0 && abs(value)<0.0001) return value.toString()
    return NumberFormat.getNumberInstance().apply { maximumFractionDigits=precision }.format(value)
}
// Display-only precision; stored raw and canonical values are unchanged.
fun metricDisplayPrecision(metric:Metric,unit:String=metric.unit):Int {
    if(metric.id=="BMI")return 1
    if(metric.id in setOf("FPG","PPG","GLU","bloodGlucose","preMealGlucose")) return if(unit=="mg/dL")0 else 1
    return when(unit) {
        "bpm","/min","steps/min","rpm","mmHg","steps","floors","strokes","pushes","drinks","count" -> 0
        "kg","cm","m","km","%","°C","μmol/L","kcal","min","h" -> 1
        else -> 3
    }
}
fun metricDisplayValue(value:Double,metric:Metric,unit:String=metric.unit):String {
    val digits=metricDisplayPrecision(metric,unit)
    val fixed=metric.id=="BMI" || (metric.id in setOf("FPG","PPG","GLU") && unit=="mmol/L")
    return NumberFormat.getNumberInstance().apply {
        maximumFractionDigits=digits
        minimumFractionDigits=if(fixed)digits else 0
    }.format(value)
}
private fun levels(data:List<TrendBucket>,policy:TrendPolicy):List<Double> {
    val low=if(policy==TrendPolicy.SUM) minOf(0.0,data.minOf{it.value}) else data.minOf{it.value}
    val high=data.maxOf{it.value}
    val raw=if(high>low) (high-low)/3 else maxOf(abs(low)*0.01,0.1)
    val base=Math.pow(10.0,kotlin.math.floor(kotlin.math.log10(raw)))
    val step=(listOf(1.0,2.0,2.5,5.0,10.0).firstOrNull { it*base>=raw } ?: 10.0)*base
    val bottom=kotlin.math.floor(low/step)*step
    return (0..4).map{bottom+it*step}
}
// Display conversion is linear and uses the original stored canonical value.
fun metricPreferredUnit(metric:Metric,candidate:String?):String =
    candidate?.takeIf { key -> metric.factors[key]?.let { it.isFinite() && it>0.0 }==true } ?: metric.unit
fun metricConvertedValue(canonical:Double,metric:Metric,unit:String):Double {
    val valid=metricPreferredUnit(metric,unit)
    return metric.factors[valid]?.takeIf{it.isFinite()&&it>0.0}?.let{canonical/it} ?: canonical
}
@Composable private fun HealthPlot(trend:MetricTrend,period:Int,ink:Color,selected:Long?,other:MetricTrend?,rangeLabel:String,canMoveNewer:Boolean,page:(Int)->Unit,select:(Long)->Unit) {
    val data=trend.buckets
    val lines=levels(data+other?.buckets.orEmpty(),trend.policy)
    val axis=MaterialTheme.colorScheme.onSurfaceVariant
    val paper=MaterialTheme.colorScheme.surface
    val span=trend.end-trend.start
    val pattern=when(period) {1->"HH";7->"EEEEE";30->"d";else->"M"}
    val formatter=java.text.SimpleDateFormat(pattern,Locale.getDefault())
    val captions=lines.map { plotted(it) }
    val paint=android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply {
        color=axis.toArgb()
        textSize=with(androidx.compose.ui.platform.LocalDensity.current){10.sp.toPx()}
    }
    val margin=with(androidx.compose.ui.platform.LocalDensity.current) {
        captions.maxOf{paint.measureText(it)}.toDp().coerceAtMost(90.dp)+8.dp
    }
    val olderLabel=t("上一段时间","上一段時間","Previous period")
    val newerLabel=t("下一段时间","下一段時間","Next period")
    val chartLabel=t("历史趋势图","歷史趨勢圖","History chart")
    val currentPage by rememberUpdatedState(page)
    Canvas(Modifier.fillMaxWidth().height(244.dp).padding(end=margin,bottom=24.dp)
        .semantics {
            contentDescription=chartLabel+" · "+rangeLabel+" · "+data.joinToString { timestamp(it.time)+" "+plotted(it.value) }
            customActions=listOf(CustomAccessibilityAction(olderLabel){currentPage(-1);true})+
                if(canMoveNewer)listOf(CustomAccessibilityAction(newerLabel){currentPage(1);true})else emptyList()
        }
        .pointerInput(trend) {
            detectTapGestures { pt ->
                val target=trend.start+span*(pt.x/size.width).coerceIn(0f,1f).toDouble()
                select(data.minBy {abs(it.time-target)}.time)
            }
        }.trendPagingGesture(trend.start,trend.end){currentPage(it)}) {
        val pad=3.dp.toPx()
        val grid=axis.copy(alpha=.23f)
        val right=size.width-pad
        fun x(time:Long)=pad+(right-pad)*((time-trend.start).toDouble()/span).toFloat()
        fun y(value:Double)=pad+(size.height-pad*2)*((lines.last()-value)/(lines.last()-lines.first())).toFloat()
        for(i in 0..4) {
            val h=y(lines[i])
            drawLine(grid,Offset(pad,h),Offset(right,h),.65.dp.toPx())
            drawContext.canvas.nativeCanvas.drawText(captions[i],size.width+3.dp.toPx(),h-(paint.ascent()+paint.descent())/2,paint)
        }
        trend.ticks.forEach { time ->
            val pos=x(time)
            drawLine(grid,Offset(pos,pad),Offset(pos,size.height-pad),.5.dp.toPx(),
                pathEffect=PathEffect.dashPathEffect(floatArrayOf(3.dp.toPx(),3.dp.toPx())))
            drawContext.canvas.nativeCanvas.drawText(formatter.format(Date(time)),pos,size.height+13.dp.toPx(),paint)
        }
        if(trend.policy==TrendPolicy.SUM) {
            data.forEach { b ->
                val next=Instant.ofEpochMilli(b.time).atZone(ZoneId.systemDefault()).plus(1,trend.bin).toInstant().toEpochMilli()
                val left=x(b.time); val width=(x(next)-left).coerceAtLeast(1f)
                val baseline=y(0.0); val top=y(b.value); val h=abs(baseline-top)
                drawRoundRect(ink.copy(alpha=.86f),Offset(left+width*.12f,minOf(top,baseline)),
                    androidx.compose.ui.geometry.Size(width*.76f,h.coerceAtLeast(0f)),androidx.compose.ui.geometry.CornerRadius(2.dp.toPx()))
            }
        } else if(other!=null) {
            val byTime=other.buckets.associateBy { it.time }
            for(b in data) {
                val second=byTime[b.time] ?: continue
                val top=Offset(x(b.time),y(b.value))
                val bottom=Offset(x(b.time),y(second.value))
                drawLine(ink.copy(alpha=.45f),top,bottom,5.dp.toPx())
                drawCircle(ink,3.dp.toPx(),top)
                drawCircle(ink,3.dp.toPx(),bottom)
            }
        } else {
            data.zipWithNext().forEach{(a,b)->if(a.series==b.series) drawLine(ink,Offset(x(a.time),y(a.value)),Offset(x(b.time),y(b.value)),2.dp.toPx())}
            data.forEach { b ->
                val p=Offset(x(b.time),y(b.value));drawCircle(ink,3.6.dp.toPx(),p);drawCircle(paper,1.7.dp.toPx(),p)
            }
        }
        data.firstOrNull{it.time==selected}?.let {
            val p=Offset(x(it.time),y(it.value));drawLine(axis.copy(alpha=.6f),Offset(p.x,pad),Offset(p.x,size.height-pad),1.dp.toPx());drawCircle(ink,5.dp.toPx(),p)
        }
    }
}
@Composable fun Trend(rows:List<Reading>,metric:Metric,healthHistoryStart:Long?=null,healthHistoryLimited:Boolean=false,
              onRangeRequested:(Long,Long)->Unit={_,_->},healthRangeStart:Long?=null,healthRangeEnd:Long?=null,
              healthRangeLoading:Boolean=false,preferredUnit:String?=null) {
    val selectedUnit=metricPreferredUnit(metric,preferredUnit)
    val unit=displayUnit(selectedUnit,metric)
    val ink=metricCategoryColor(metric)
    val context=LocalContext.current
    val prefs=remember(context){context.getSharedPreferences("settings",android.content.Context.MODE_PRIVATE)}
    var period by remember(metric.id) { mutableIntStateOf(readDetailPeriod(prefs)) }
    var selected by rememberSaveable(metric.id) { mutableStateOf<Long?>(null) }
    var viewportAnchor by rememberSaveable(metric.id) { mutableStateOf<Long?>(null) }
    var explicitPage by rememberSaveable(metric.id) { mutableStateOf(false) }
    val policy=policy(metric)
    val samples=remember(rows,selectedUnit){rows.map{TrendSample(it.time,metricConvertedValue(it.value,metric,selectedUnit),it.isHealthReading() && it.id.startsWith("health-connect:"+it.metric+":day:"))}}
    val usable=samples.any{it.value.isFinite()}
    val resolvedAnchor=viewportAnchor ?: preferredTrendAnchor(samples,period)
    // An initially empty screen may receive records asynchronously once. A later
    // refresh may update values, but must not move an already chosen period.
    LaunchedEffect(usable,metric.id) {
        if(viewportAnchor==null && usable)viewportAnchor=preferredTrendAnchor(samples,period)
    }
    val trend=remember(samples,period,policy,resolvedAnchor) {
        metricTrend(samples,period,policy,resolvedAnchor)
    }
    LaunchedEffect(metric.id,trend.start,trend.end) { onRangeRequested(trend.start,trend.end) }
    val currentWindow=metricTrend(emptyList(),period,policy)
    val canMoveNewer=trend.start<currentWindow.start
    val page:(Int)->Unit={ direction->
        val next=pageTrendAnchor(resolvedAnchor,period,direction)
        if(next!=resolvedAnchor){viewportAnchor=next;explicitPage=true;selected=null}
    }
    val olderLabel=t("上一段时间","上一段時間","Previous period")
    val newerLabel=t("下一段时间","下一段時間","Next period")
    val chartLabel=t("历史趋势图","歷史趨勢圖","History chart")
    val requestedRangeCovered=healthRangeStart!=null && healthRangeEnd!=null && healthRangeStart<=trend.start && healthRangeEnd>=trend.end
    val muted=MaterialTheme.colorScheme.onSurfaceVariant
    Column(Modifier.fillMaxWidth(),verticalArrangement=Arrangement.spacedBy(12.dp)) {
        val items=listOf(1 to t("日","日","D"),7 to t("周","週","W"),30 to t("月","月","M"),
            180 to t("6个月","6個月","6M"),365 to t("年","年","Y"))
        Row(Modifier.fillMaxWidth().background(muted.copy(alpha=.11f),CircleShape).padding(2.dp)) {
            items.forEach { (p,label) ->
                val active=period==p
                Box(Modifier.weight(1f).heightIn(min=34.dp).clip(CircleShape)
                    .background(if(active) MaterialTheme.colorScheme.surface else Color.Transparent)
                    .selectable(active){
                        if(period!=p){period=p;writeDetailPeriod(prefs,p);selected=null
                            if(!explicitPage)viewportAnchor=if(usable)preferredTrendAnchor(samples,p) else null
                        }
                    },contentAlignment=Alignment.Center) {
                    Text(label,fontSize=13.sp,fontWeight=if(active) FontWeight.Bold else FontWeight.Medium)
                }
            }
        }
        if(!requestedRangeCovered && healthHistoryStart!=null && trend.start<healthHistoryStart) {
            Text(t("系统健康的可读取记录从此日期开始：","系統健康的可讀取記錄從此日期開始：","System health records are available from:")+" "+DateFormat.getDateInstance(DateFormat.MEDIUM).format(Date(healthHistoryStart)),
                 color=muted,fontSize=13.sp)
        }
        val other=remember(rows,period,policy,resolvedAnchor) {
            if(metric.fields.isEmpty()) null else metricTrend(rows.mapNotNull { row ->
                row.secondary?.let { TrendSample(row.time,it) }
            },period,policy,resolvedAnchor)
        }
        val current=trend.buckets.firstOrNull{it.time==selected}
        val value=current?.value ?: trend.summary
        val format=DateFormat.getDateInstance(DateFormat.MEDIUM)
        val rangeLabel=when(period) {
            365 -> java.text.SimpleDateFormat(if(Locale.getDefault().language=="zh")"yyyy年" else "yyyy",Locale.getDefault()).format(Date(trend.start))
            30 -> java.text.SimpleDateFormat(if(Locale.getDefault().language=="zh")"yyyy年M月" else "MMMM yyyy",Locale.getDefault()).format(Date(trend.start))
            1 -> format.format(Date(trend.start))
            else -> format.format(Date(trend.start))+" – "+format.format(Date(trend.end-1))
        }
        val emptyArea=Modifier.fillMaxWidth().height(245.dp).semantics {
            contentDescription=chartLabel+" · "+rangeLabel
            customActions=listOf(CustomAccessibilityAction(olderLabel){page(-1);true})+
                if(canMoveNewer)listOf(CustomAccessibilityAction(newerLabel){page(1);true})else emptyList()
        }.trendPagingGesture(trend.start,trend.end,page)
        if(healthRangeLoading && !requestedRangeCovered && healthHistoryStart!=null && trend.start<healthHistoryStart) {
            Text(rangeLabel,color=muted,fontSize=14.sp)
            Box(emptyArea,contentAlignment=Alignment.Center) {CircularProgressIndicator()}
        } else if(value==null) {
            Text(rangeLabel,color=muted,fontSize=14.sp)
            Box(emptyArea,contentAlignment=Alignment.Center) {Text(t("这段时间没有记录","這段時間沒有記錄","No records in this period"),color=muted)}
        } else {
            Column {
                Text(when(policy){TrendPolicy.SUM->t("总计","總計","Total");TrendPolicy.LATEST->t("最新","最新","Latest");else->t("平均","平均","Average")},color=muted,fontWeight=FontWeight.Medium,fontSize=15.sp)
                Row(verticalAlignment=Alignment.Bottom) {
                    Text(metric.readingText(value,other?.buckets?.firstOrNull{it.time==selected}?.value ?: other?.summary,selectedUnit),fontWeight=FontWeight.Bold,fontSize=37.sp,lineHeight=43.sp)
                    Text(" "+unit,Modifier.padding(bottom=5.dp),fontWeight=FontWeight.SemiBold,color=muted)
                }
                Text(current?.let{format.format(Date(it.time))} ?: rangeLabel,color=muted,fontSize=14.sp)
            }
            HealthPlot(trend,period,ink,selected,other,rangeLabel,canMoveNewer,page){ selected=it }
        }
    }
}
@Composable private fun DetailPanelTitle(text:String) {
    Text(text,Modifier.padding(start=16.dp),style=MaterialTheme.typography.titleLarge,fontWeight=FontWeight.Bold,
        color=MaterialTheme.colorScheme.onSurface)
}
@Composable private fun DetailOptionRow(
    title:String,accessory:String?=null,disclosure:Boolean=false,selected:Boolean?=null,
    onClick:(()->Unit)?=null
) {
    val mod=if(onClick!=null)Modifier.clickable(onClick=onClick) else Modifier
    Row(Modifier.fillMaxWidth().heightIn(min=52.dp).then(mod).padding(horizontal=16.dp,vertical=8.dp),
        verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(8.dp)) {
        Text(title,Modifier.weight(1f),style=MaterialTheme.typography.bodyLarge,color=MaterialTheme.colorScheme.onSurface)
        if(accessory!=null)Text(accessory,style=MaterialTheme.typography.bodyLarge,color=MaterialTheme.colorScheme.onSurfaceVariant)
        if(selected!=null) {
            if(selected) {
                Box(Modifier.size(22.dp).background(MaterialTheme.colorScheme.onSurfaceVariant,CircleShape),contentAlignment=Alignment.Center) {
                    Text("−",color=MaterialTheme.colorScheme.surface,fontSize=16.sp,fontWeight=FontWeight.Bold)
                }
            } else {
                Icon(Icons.Default.Star,null,tint=Color(0xffffc400),modifier=Modifier.size(22.dp))
            }
        }
        if(disclosure)Icon(Icons.Default.KeyboardArrowRight,null,tint=MaterialTheme.colorScheme.onSurfaceVariant,modifier=Modifier.size(20.dp))
    }
}
@Composable private fun DetailRowDivider() { HorizontalDivider(Modifier.padding(start=16.dp)) }

@Composable fun Detail(frame:Modifier,m:Metric,rows:List<Reading>,pinned:Boolean,dao:Records,
                      onBack:()->Unit,onEdit:(Reading?)->Unit,onPin:()->Unit,
                      healthHistoryStart:Long?=null,healthHistoryLimited:Boolean=false,
                      onRangeRequested:(Long,Long)->Unit={_,_->},healthRangeStart:Long?=null,healthRangeEnd:Long?=null,
                      healthRangeLoading:Boolean=false,quickRecorded:Boolean=false,onToggleQuick:()->Unit={},
                      preferredUnit:String?=null,onUnitChange:(String)->Unit={},
                      showSystemHealth:Boolean=false,systemMetric:Boolean=false,onManageHealth:()->Unit={}) {
    val scope=rememberCoroutineScope()
    val context=LocalContext.current
    var pending by rememberSaveable { mutableStateOf<String?>(null) }
    var failed by remember { mutableStateOf(false) }
    var page by rememberSaveable(m.id) { mutableStateOf("detail") }
    var showUnits by rememberSaveable(m.id) { mutableStateOf(false) }
    val selectedUnit=metricPreferredUnit(m,preferredUnit)
    val validUnits=m.factors.filterValues{it.isFinite()&&it>0.0}.keys.sortedWith(compareBy<String>{it!=m.unit}.thenBy{it})
    val delete=t("删除","刪除","Delete")
    val providerVisible=showSystemHealth && systemMetric
    BackHandler(page!="detail"){page="detail"}
    LazyColumn(frame,contentPadding=PaddingValues(vertical=8.dp),verticalArrangement=Arrangement.spacedBy(12.dp)) {
        item {
            Row(verticalAlignment=Alignment.CenterVertically,modifier=Modifier.fillMaxWidth()) {
                IconButton(onClick={if(page!="detail")page="detail" else onBack()}) {
                    Icon(Icons.Default.ArrowBack,t("返回","返回","Back"),tint=MaterialTheme.colorScheme.onSurface)
                }
                Text(when(page){"history"->t("历史记录","歷史記錄","History");"sources"->t("数据源与访问","資料來源與存取","Data Sources & Access");else->m.title},Modifier.weight(1f),style=MaterialTheme.typography.titleLarge,fontWeight=FontWeight.SemiBold,textAlign=androidx.compose.ui.text.style.TextAlign.Center)
                if(page!="sources") IconButton(onClick={onEdit(null)}) {
                    Icon(Icons.Default.Add,t("添加数据","加入資料","Add data"),tint=MaterialTheme.colorScheme.onSurface)
                }
                else Spacer(Modifier.width(48.dp))
            }
        }
        if(page=="detail") {
            item { Trend(rows,m,healthHistoryStart,healthHistoryLimited,onRangeRequested,healthRangeStart,healthRangeEnd,healthRangeLoading,selectedUnit) }
            item {
                rows.firstOrNull()?.let { latest ->
                    Row(verticalAlignment=Alignment.CenterVertically,modifier=Modifier.fillMaxWidth()) {
                        Text(t("最新","最新","Latest"),Modifier.weight(1f),fontWeight=FontWeight.Medium)
                        Text(m.readingText(metricConvertedValue(latest.value,m,selectedUnit),latest.secondary,selectedUnit)+" "+displayUnit(selectedUnit,m),color=MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }
            item {
                val about=metricAbout(m)
                Column(Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surfaceVariant).padding(14.dp),
                       verticalArrangement=Arrangement.spacedBy(18.dp)) {
                    if(!about.isNullOrBlank()) Column(verticalArrangement=Arrangement.spacedBy(9.dp)) {
                        DetailPanelTitle(t("关于{metric}","關於{metric}","About {metric}").replace("{metric}",m.title))
                        Card(colors=surfaceColor(),shape=androidx.compose.foundation.shape.RoundedCornerShape(24.dp)) {
                            Text(about,Modifier.fillMaxWidth().padding(16.dp),style=MaterialTheme.typography.bodyLarge,
                                color=MaterialTheme.colorScheme.onSurface)
                        }
                    }
                    Column(verticalArrangement=Arrangement.spacedBy(9.dp)) {
                        DetailPanelTitle(t("选项","選項","Options"))
                        Card(colors=surfaceColor(),shape=androidx.compose.foundation.shape.RoundedCornerShape(24.dp)) {
                            Column {
                                DetailOptionRow(if(quickRecorded)t("从快速记录移除","從快速記錄移除","Remove from Quick Record") else t("添加到快速记录","加入快速記錄","Add to Quick Record"),
                                    selected=quickRecorded,onClick=onToggleQuick)
                                DetailRowDivider()
                                DetailOptionRow(if(pinned)t("取消置顶","取消置頂","Unpin") else t("置顶","置頂","Pin"),
                                    selected=pinned,onClick=onPin)
                            }
                        }
                        Text(t("主题将在“摘要”顶部显示。","主題將在「摘要」頂部顯示。","Pinned topics appear at the top of Summary."),Modifier.padding(horizontal=16.dp),
                            style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Card(colors=surfaceColor(),shape=androidx.compose.foundation.shape.RoundedCornerShape(24.dp)) {
                        Column {
                            DetailOptionRow(t("显示所有数据","顯示所有資料","Show All Data"),disclosure=true,onClick={page="history"})
                            DetailRowDivider()
                            DetailOptionRow(t("数据源与访问","資料來源與存取","Data Sources & Access"),disclosure=true,onClick={page="sources"})
                            if(displayUnit(selectedUnit,m).isNotBlank()) {
                                DetailRowDivider()
                                DetailOptionRow(t("单位","單位","Unit"),accessory=displayUnit(selectedUnit,m),
                                    disclosure=validUnits.size>1,onClick=if(validUnits.size>1)({showUnits=true}) else null)
                            }
                        }
                    }
                }
            }
        } else if(page=="sources") {
            item {
                header(t("数据源","資料來源","Data sources"))
                Card(colors=surfaceColor()) {
                    Column {
                        ListItem(leadingContent={Icon(Icons.Default.Info,null)},
                            headlineContent={Text(t("本地记录","本機記錄","Local records"))},
                            trailingContent={Text(rows.count{!it.isHealthReading()}.toString())})
                        if(providerVisible) {
                            HorizontalDivider()
                            ListItem(leadingContent={Icon(Icons.Default.FavoriteBorder,null)},
                                headlineContent={Text("Health Connect")},
                                trailingContent={Text(rows.count{it.isHealthReading()}.toString())})
                            Text(t("以上为当前已读取的记录，系统健康数据只读。","以上為目前已讀取的記錄，系統健康資料唯讀。","Counts reflect records currently loaded. System health records are read-only."),
                                Modifier.padding(15.dp),style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                }
            }
            if(providerVisible) item {
                header(t("访问","存取","Access"))
                Card(colors=surfaceColor()) {
                    Column {
                        ListItem(modifier=Modifier.clickable(onClick=onManageHealth),
                            headlineContent={Text(t("检查健康访问权限","檢查健康存取權限","Review health access"),color=healthAccentText())})
                        Text(t("可在 Health Connect 的权限页面管理此应用的数据访问。","可在 Health Connect 的權限頁面管理此 App 的資料存取。","Manage this app's access in Health Connect permissions."),
                            Modifier.padding(15.dp),style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }
        } else {
            if(rows.isEmpty()) item {Text(t("暂无记录","暫無記錄","No records"))}
            items(rows,key={it.id}) { r ->
                ListItem(headlineContent={Text(m.readingText(metricConvertedValue(r.value,m,selectedUnit),r.secondary,selectedUnit)+" "+displayUnit(selectedUnit,m),fontWeight=FontWeight.Bold)},
                    supportingContent={Column{
                        if(r.unit!=selectedUnit)Text(t("原始数值","原始數值","Original measurement")+": "+metricDisplayValue(r.raw,m,r.unit)+" "+displayUnit(r.unit,m))
                        mealContextText(context,r)?.let{Text(it)}
                        Text(timestamp(r.time)+if(r.note.isEmpty()) "" else "\n"+r.note)
                    }},
                    trailingContent={if(!r.isHealthReading()) Row {
                        action(Icons.Default.Edit,t("编辑记录","編輯記錄","Edit record")){onEdit(r)}
                        action(Icons.Default.Delete,delete){pending=r.id}
                    }})
            }
        }
        if(failed) item {Text(t("删除失败","刪除失敗","Delete failed"))}
    }
    if(showUnits && validUnits.size>1) AlertDialog(
        onDismissRequest={showUnits=false},
        title={Text(t("单位","單位","Unit"))},
        text={Column{
            validUnits.forEach { unit ->
                Row(Modifier.fillMaxWidth().clickable {
                    onUnitChange(unit);showUnits=false
                }.padding(vertical=7.dp),verticalAlignment=Alignment.CenterVertically) {
                    RadioButton(selected=selectedUnit==unit,onClick={onUnitChange(unit);showUnits=false})
                    Text(displayUnit(unit,m))
                }
            }
        }},
        confirmButton={HealthTextButton(onClick={showUnits=false}){Text(t("取消","取消","Cancel"))}})
    rows.find { it.id==pending }?.let { row ->
        AlertDialog(onDismissRequest={pending=null},title={Text(t("删除这条记录？","刪除此記錄？","Delete this record?"))},
            text={Text(m.readingText(row.raw,row.secondary,row.unit)+" "+displayUnit(row.unit,m)+" · "+timestamp(row.time))},
            confirmButton={HealthTextButton(onClick={
                pending=null
                scope.launch { try {dao.remove(row)} catch(e:android.database.SQLException) {failed=true} }
            }) {Text(delete,color=MaterialTheme.colorScheme.error)}},
            dismissButton={HealthTextButton(onClick={pending=null}) { Text(t("取消","取消","Cancel")) }})
    }
}
