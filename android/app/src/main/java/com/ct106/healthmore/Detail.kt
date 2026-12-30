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
import androidx.compose.ui.graphics.asImageBitmap
import androidx.core.graphics.drawable.toBitmap
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.res.stringResource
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
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.animation.core.AnimationState
import androidx.compose.animation.core.animateDecay
import androidx.compose.animation.core.exponentialDecay
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import org.json.JSONArray

/** Card-only compact historic trend; coordinates are normalized real times and measured values. */
internal data class CardTrendPoint(val x:Float,val y:Float,val latest:Boolean,val secondaryY:Float?=null)
internal fun cardTrendPoints(rows:List<Reading>,paired:Boolean=false):List<CardTrendPoint> {
    val valid=rows.filter{it.value.isFinite() && (!paired || it.secondary?.isFinite()==true)}.sortedByDescending{it.time}.take(14)
    if(valid.isEmpty())return emptyList()
    val newest=valid.first()
    val oldest=valid.last()
    val span=newest.time.toDouble()-oldest.time.toDouble()
    val values=valid.flatMap{r->listOf(r.value)+if(paired)listOfNotNull(r.secondary) else emptyList()}
    val low=values.min();val high=values.max()
    // Scale first so even very large legitimate values stay finite. Keep headroom for dots.
    val scale=maxOf(abs(low),abs(high),1.0)
    val a=low/scale;val b=high/scale;val range=b-a
    return valid.asReversed().mapIndexed{index,r->
        val x=if(span>0) ((r.time.toDouble()-oldest.time.toDouble())/span).toFloat().coerceIn(0f,1f) else 1f
        fun y(value:Double)=if(range<=0) .5f else (.17+.66*(1-(value/scale-a)/range)).toFloat().coerceIn(.17f,.83f)
        CardTrendPoint(x,y(r.value),index==valid.lastIndex,if(paired)r.secondary?.let(::y)else null)
    }
}
/** Same vector renderer for pinned cards and the launcher widget. */
internal fun androidx.compose.ui.graphics.drawscope.DrawScope.drawCardTrend(points:List<CardTrendPoint>,color:Color,subtle:Color) {
    val history=subtle.copy(alpha=.43f)
    val line=subtle.copy(alpha=.30f)
        val positions=points.map{Offset(5.dp.toPx()+maxOf(0f,size.width-10.dp.toPx())*it.x,3.dp.toPx()+maxOf(0f,size.height-6.dp.toPx())*it.y)}
        val radius=2.5.dp.toPx();val latestRadius=3.5.dp.toPx()
        if(points.any{it.secondaryY!=null}){
            points.forEachIndexed{index,point->
                val secondary=point.secondaryY ?: return@forEachIndexed
                val primary=positions[index]
                val other=Offset(primary.x,3.dp.toPx()+maxOf(0f,size.height-6.dp.toPx())*secondary)
                val tint=if(point.latest)color else history
                val r=if(point.latest)latestRadius else radius
                val distance=(other-primary).getDistance()
                if(distance>2*r) {
                    val direction=(other-primary)/distance
                    drawLine(tint,primary+direction*r,other-direction*r,1.dp.toPx())
                }
                val stroke=androidx.compose.ui.graphics.drawscope.Stroke((if(point.latest)1.5 else 1.0).dp.toPx())
                drawCircle(tint,r,primary,style=stroke);drawCircle(tint,r,other,style=stroke)
            }
            return
        }
        positions.zipWithNext().forEachIndexed{index,(from,to)->
            val delta=to-from
            val length=delta.getDistance()
            val endRadius=if(points[index+1].latest)latestRadius else radius
            // Trim each segment before the hollow outline rather than painting over the center.
            if(length>radius+endRadius+1.dp.toPx()) {
                val direction=delta/length
                drawLine(line,from+direction*radius,to-direction*endRadius,1.dp.toPx())
            }
        }
        positions.forEachIndexed{index,p->
            val latest=points[index].latest
            drawCircle(if(latest)color else history,if(latest)latestRadius else radius,p,
                style=androidx.compose.ui.graphics.drawscope.Stroke((if(latest)1.5 else 1.0).dp.toPx()))
        }

}
@Composable fun Spark(rows:List<Reading>,modifier:Modifier,ink:Color?=null,paired:Boolean=false) {
    val points=remember(rows,paired){cardTrendPoints(rows,paired)}
    if(points.isEmpty()) return
    val color=ink?:MaterialTheme.colorScheme.primary
    val subtle=MaterialTheme.colorScheme.onSurfaceVariant
    Canvas(modifier) { drawCardTrend(points,color,subtle) }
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
internal class PreparedTrend(samples:List<TrendSample>,val period:Int,val policy:TrendPolicy,
                             private val zone:ZoneId=ZoneId.systemDefault()){
    private fun z(time:Long)=Instant.ofEpochMilli(time).atZone(zone)
    private fun millis(value:ZonedDateTime)=value.toInstant().toEpochMilli()
    val bin=if(period==1 && samples.none{it.daily})ChronoUnit.HOURS else if(period<=30)ChronoUnit.DAYS else ChronoUnit.MONTHS
    private val rows:List<TrendSample>
    private val prefix:DoubleArray
    private val buckets:List<TrendBucket>
    private fun edge(time:Long)=when(bin){
        ChronoUnit.HOURS->z(time).truncatedTo(ChronoUnit.HOURS)
        ChronoUnit.DAYS->z(time).toLocalDate().atStartOfDay(zone)
        else->z(time).toLocalDate().withDayOfMonth(1).atStartOfDay(zone)
    }
    private fun aggregate(values:List<TrendSample>):Double?=if(values.isEmpty())null else when(policy){
        TrendPolicy.MEAN->values.sumOf{it.value/values.size}
        TrendPolicy.SUM->values.sumOf{it.value}
        TrendPolicy.LATEST->values.last().value
    }
    init {
        var valid=samples.filter{it.value.isFinite()}
        if(policy==TrendPolicy.SUM){
            val covered=valid.filter{it.daily}.map{z(it.time).toLocalDate()}.toSet()
            valid=valid.filter{it.daily || z(it.time).toLocalDate() !in covered}
        }
        rows=valid.sortedBy{it.time}
        prefix=DoubleArray(rows.size+1)
        for(i in rows.indices)prefix[i+1]=prefix[i]+rows[i].value
        var series=0;var previous:ZonedDateTime?=null
        buckets=rows.groupBy{edge(it.time)}.mapNotNull{(date,values)->
            if(previous?.plus(1,bin)?.let{it!=date}==true)series++
            previous=date
            aggregate(values)?.takeIf{it.isFinite()}?.let{TrendBucket(millis(date),it,values.size,series)}
        }
    }
    private fun lowerBound(size:Int,key:Long,time:(Int)->Long):Int {
        var lo=0;var hi=size
        while(lo<hi){val mid=(lo+hi) ushr 1;if(time(mid)<key)lo=mid+1 else hi=mid}
        return lo
    }
    fun viewport(startMillis:Long,endMillis:Long):MetricTrend{
        val start=z(startMillis);val end=z(endMillis)
        val first=lowerBound(rows.size,startMillis){rows[it].time}
        val last=lowerBound(rows.size,endMillis){rows[it].time}
        val sum=if(first==last)null else when(policy){
            TrendPolicy.LATEST->rows[last-1].value
            TrendPolicy.SUM->prefix[last]-prefix[first]
            TrendPolicy.MEAN->(prefix[last]-prefix[first])/(last-first)
        }
        // Complete bins are cached; moving edges never change a plotted bucket.
        // Include the adjacent earlier bin for bars/lines clipped to the viewport.
        val bFirst=lowerBound(buckets.size,millis(edge(startMillis))){buckets[it].time}
        val bLast=lowerBound(buckets.size,endMillis){buckets[it].time}
        val visible=buckets.subList(bFirst,bLast)
        val ticks=mutableListOf<Long>()
        var d=when(period){
            1,7->start.toLocalDate().atStartOfDay(zone)
            30->start.toLocalDate().with(java.time.DayOfWeek.MONDAY).atStartOfDay(zone).let{if(it>start)it.minusWeeks(1)else it}
            else->start.toLocalDate().withDayOfMonth(1).atStartOfDay(zone)
        }
        while(d<end){
            if(d>=start)ticks.add(millis(d))
            d=when(period){1->d.plusHours(6);7->d.plusDays(1);30->d.plusDays(7);else->d.plusMonths(1)}
        }
        return MetricTrend(startMillis,endMillis,ticks,visible,sum?.takeIf{it.isFinite()},bin,policy)
    }
}
internal fun metricTrend(samples:List<TrendSample>,period:Int,policy:TrendPolicy,
                         now:Long=System.currentTimeMillis(),zone:ZoneId=ZoneId.systemDefault(),window:Pair<Long,Long>?=null):MetricTrend {
    val today=Instant.ofEpochMilli(now).atZone(zone).toLocalDate().atStartOfDay(zone)
    val month=today.withDayOfMonth(1)
    val year=today.withDayOfYear(1)
    val (start,end)=when(period){
        1->today to today.plusDays(1)
        7->today.minusDays(6) to today.plusDays(1)
        30->month to month.plusMonths(1)
        180->month.minusMonths(5) to month.plusMonths(1)
        else->year to year.plusYears(1)
    }
    return PreparedTrend(samples,period,policy,zone).viewport(window?.first?:start.toInstant().toEpochMilli(),
        window?.second?:end.toInstant().toEpochMilli())
}
// Same calendar anchoring rule as iOS. Do not manufacture dates or values.
internal fun preferredTrendAnchor(samples:List<TrendSample>,period:Int,now:Long=System.currentTimeMillis(),zone:ZoneId=ZoneId.systemDefault()):Long {
    val current=metricTrend(emptyList(),period,TrendPolicy.MEAN,now,zone)
    val valid=samples.filter{it.value.isFinite()}
    if(valid.any{it.time in current.start until current.end})return now
    return valid.filter{it.time<=now}.maxOfOrNull{it.time} ?: now
}
/** A viewport holds a precise fixed elapsed-time width, including across DST.
 * Its calendar alignment is only the initial position, never a drag snap. */
internal data class TrendViewport(val start:Long,val span:Long){
    val end:Long get()=start+span
    fun shifted(delta:Double,minimum:Long,maximum:Long):TrendViewport =
        copy(start=(start.toDouble()+delta).toLong().coerceIn(minimum,maximum))
}
internal fun trendDragDelta(pixels:Float,plotWidth:Float,span:Long):Double =
    if(plotWidth>0f) -pixels.toDouble()/plotWidth*span else 0.0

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
    if(data.isEmpty())return listOf(0.0,1.0,2.0,3.0,4.0)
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
@Composable private fun HealthPlot(trend:MetricTrend,period:Int,ink:Color,selected:Long?,other:MetricTrend?,rangeLabel:String,canMoveOlder:Boolean,canMoveNewer:Boolean,move:(Double)->Boolean,select:(Long)->Unit,gestureActive:(Boolean)->Unit,emptyText:String?) {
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
    // A fixed right axis margin keeps the drag-to-time ratio constant.
    val margin=72.dp
    val olderLabel=t("向过去滚动","向過去捲動","Scroll earlier")
    val newerLabel=t("向现在滚动","向現在捲動","Scroll later")
    val chartLabel=t("历史趋势图","歷史趨勢圖","History chart")
    val currentMove by rememberUpdatedState(move)
    val currentSelect by rememberUpdatedState(select)
    val currentGesture by rememberUpdatedState(gestureActive)
    val currentTrend by rememberUpdatedState(trend)
    var plotWidth by remember { mutableIntStateOf(1) }
    val density=androidx.compose.ui.platform.LocalDensity.current
    val usableWidth=(plotWidth-with(density){6.dp.toPx()}).coerceAtLeast(1f)
    val currentWidth by rememberUpdatedState(usableWidth)
    val gestureScope=rememberCoroutineScope()
    var flingJob by remember { mutableStateOf<kotlinx.coroutines.Job?>(null) }
    Box(Modifier.fillMaxWidth().height(244.dp)) {
    Canvas(Modifier.fillMaxSize().padding(end=margin,bottom=24.dp).onSizeChanged{plotWidth=it.width}
        .semantics {
            contentDescription=chartLabel+" · "+rangeLabel
            customActions=(if(canMoveOlder)listOf(CustomAccessibilityAction(olderLabel){currentMove(-span*.5);true})else emptyList())+
                if(canMoveNewer)listOf(CustomAccessibilityAction(newerLabel){currentMove(span*.5);true})else emptyList()
        }
        .pointerInput(Unit) {
            awaitEachGesture {
                val down=awaitFirstDown(requireUnconsumed=false)
                flingJob?.cancel()
                currentGesture(false)
                // Use recent actual movement, not a duplicate UP sample. A held
                // finger naturally expires its velocity before release.
                val motion=ArrayDeque<Pair<Long,Float>>().apply{add(down.uptimeMillis to down.position.x)}
                var horizontal=false;var cancelled=false;var total=Offset.Zero
                try {
                    while(true){
                        val event=awaitPointerEvent()
                        val change=event.changes.firstOrNull{it.id==down.id}?:break
                        if(!change.pressed){
                            if(horizontal){
                                change.consume()
                                val last=motion.last()
                                val first=motion.first()
                                val elapsed=last.first-first.first
                                val vx=if(change.uptimeMillis-last.first>110L || elapsed<=0L)0f
                                    else ((last.second-first.second)*1000f/elapsed).coerceIn(-10000f,10000f)
                                if(abs(vx)>25f){
                                    flingJob=gestureScope.launch {
                                        try {
                                            var previous=0f
                                            AnimationState(initialValue=0f,initialVelocity=vx).animateDecay(exponentialDecay(frictionMultiplier=1.5f)){
                                                val delta=value-previous;previous=value
                                                if(abs(delta)>0.001f && !currentMove(trendDragDelta(delta,currentWidth,currentTrend.end-currentTrend.start)))cancelAnimation()
                                            }
                                        }finally {
                                            if(kotlinx.coroutines.currentCoroutineContext()[kotlinx.coroutines.Job]?.isCancelled!=true)currentGesture(false)
                                        }
                                    }
                                }else currentGesture(false)
                            } else if(!cancelled && !change.isConsumed) {
                                val chart=currentTrend
                                val pad=3.dp.toPx()
                                val target=chart.start+(chart.end-chart.start)*((change.position.x-pad)/currentWidth).coerceIn(0f,1f).toDouble()
                                chart.buckets.filter{it.time in chart.start until chart.end}.minByOrNull{abs(it.time-target)}?.let{currentSelect(it.time)}
                                change.consume()
                            }
                            break
                        }
                        if(change.isConsumed){cancelled=true;break}
                        val delta=change.positionChange()
                        if(abs(delta.x)>0f){
                            motion.addLast(change.uptimeMillis to change.position.x)
                            while(motion.size>2 && motion.last().first-motion.first().first>120L)motion.removeFirst()
                        }
                        total+=delta
                        if(!horizontal){
                            if(abs(total.y)>viewConfiguration.touchSlop && abs(total.y)>abs(total.x)){cancelled=true;break}
                            if(abs(total.x)>viewConfiguration.touchSlop && abs(total.x)>abs(total.y)){
                                horizontal=true;currentGesture(true);change.consume()
                                currentMove(trendDragDelta(total.x,currentWidth,currentTrend.end-currentTrend.start))
                            }
                        }else {
                            change.consume()
                            currentMove(trendDragDelta(delta.x,currentWidth,currentTrend.end-currentTrend.start))
                        }
                    }
                }finally {if(cancelled)currentGesture(false)}
            }
        }) {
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
        clipRect(left=pad,top=0f,right=right,bottom=size.height) {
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
    if(emptyText!=null)Text(emptyText,Modifier.align(Alignment.Center),color=axis)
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
    var viewportStart by rememberSaveable(metric.id) { mutableStateOf<Long?>(null) }
    var viewportSpan by rememberSaveable(metric.id) { mutableStateOf<Long?>(null) }
    var moved by rememberSaveable(metric.id) { mutableStateOf(false) }
    var dragging by remember { mutableStateOf(false) }
    val policy=policy(metric)
    val samples=remember(rows,selectedUnit){rows.map{TrendSample(it.time,metricConvertedValue(it.value,metric,selectedUnit),it.isHealthReading() && it.id.startsWith("health-connect:"+it.metric+":day:"))}}
    val usable=samples.any{it.value.isFinite()}
    val currentWindow=remember(period,policy){metricTrend(emptyList(),period,policy)}
    val initial=remember(samples,period,policy){metricTrend(emptyList(),period,policy,preferredTrendAnchor(samples,period))}
    val span=viewportSpan?: (initial.end-initial.start)
    val maximum=currentWindow.end-span
    // Local-only and limited provider history stop at the earliest real accessible range.
    // With full provider history permission the older boundary is unknown until queried.
    val earliest=remember(samples,period,healthHistoryStart,healthHistoryLimited){
        val oldest=samples.filter{it.value.isFinite()}.minOfOrNull{it.time}
        if(healthHistoryStart!=null && !healthHistoryLimited) null
        else listOfNotNull(oldest,healthHistoryStart).minOrNull()?.let{metricTrend(emptyList(),period,policy,it).start}
    }
    val minimum=if(healthHistoryStart!=null&&!healthHistoryLimited)0L else minOf(earliest?:initial.start,maximum)
    val start=(viewportStart?:initial.start).coerceIn(minimum,maximum)
    val window=TrendViewport(start,span)
    LaunchedEffect(usable,metric.id,period) {
        if(viewportStart==null && usable){viewportStart=initial.start;viewportSpan=initial.end-initial.start}
    }
    val prepared=remember(samples,period,policy){PreparedTrend(samples,period,policy)}
    val trend=remember(prepared,window){prepared.viewport(window.start,window.end)}
    // Load provider history only once the gesture settles; don't cancel/reissue a
    // provider query for every animation frame.
    LaunchedEffect(metric.id,window,dragging) {
        if(!dragging){kotlinx.coroutines.delay(160);onRangeRequested(window.start,window.end)}
    }
    val move:(Double)->Boolean={delta->
        val from=(viewportStart?:start).coerceIn(minimum,maximum)
        val next=TrendViewport(from,span).shifted(delta,minimum,maximum)
        if(next.start!=from){viewportStart=next.start;viewportSpan=span;moved=true}
        next.start!=from
    }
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
                        if(period!=p){
                            val anchor=if(moved)(window.end-1)else preferredTrendAnchor(samples,p)
                            val target=metricTrend(emptyList(),p,policy,anchor)
                            period=p;writeDetailPeriod(prefs,p);selected=null
                            viewportStart=target.start;viewportSpan=target.end-target.start
                        }
                    },contentAlignment=Alignment.Center) {
                    Text(label,fontSize=13.sp,fontWeight=if(active) FontWeight.Bold else FontWeight.Medium)
                }
            }
        }
        val secondaryPrepared=remember(rows,period,policy,selectedUnit) {
            if(metric.fields.isEmpty()) null else PreparedTrend(rows.mapNotNull{row->
                row.secondary?.let{TrendSample(row.time,metricConvertedValue(it,metric,selectedUnit))}
            },period,policy)
        }
        val other=remember(secondaryPrepared,window){secondaryPrepared?.viewport(window.start,window.end)}
        val current=trend.buckets.firstOrNull{it.time==selected && it.time in window.start until window.end}
        val value=current?.value ?: trend.summary
        val format=DateFormat.getDateInstance(DateFormat.MEDIUM)
        val rangeLabel=if(period==1) {
            val f=DateFormat.getDateTimeInstance(DateFormat.SHORT,DateFormat.SHORT)
            f.format(Date(trend.start))+" – "+f.format(Date(trend.end))
        }else format.format(Date(trend.start))+" – "+format.format(Date(trend.end-1))
        // Keep the chart in the same place even when there are gaps or a load is pending.
        Column(Modifier.height(91.dp)) {
            Text(when(policy){TrendPolicy.SUM->t("总计","總計","Total");TrendPolicy.LATEST->t("最新","最新","Latest");else->t("平均","平均","Average")},color=muted,fontWeight=FontWeight.Medium,fontSize=15.sp)
            Row(verticalAlignment=Alignment.Bottom) {
                Text(value?.let{metric.readingText(it,other?.buckets?.firstOrNull{b->b.time==selected}?.value ?: other?.summary,selectedUnit)}?:"—",fontWeight=FontWeight.Bold,fontSize=37.sp,lineHeight=43.sp,maxLines=1)
                Text(" "+unit,Modifier.padding(bottom=5.dp),fontWeight=FontWeight.SemiBold,color=muted)
            }
            Text(current?.let{if(period==1)DateFormat.getDateTimeInstance().format(Date(it.time))else format.format(Date(it.time))} ?: rangeLabel,color=muted,fontSize=14.sp,maxLines=1)
        }
        HealthPlot(trend,period,ink,selected,other,rangeLabel,start>minimum,start<maximum,move,{selected=it},{dragging=it},
            if(healthRangeLoading&&!requestedRangeCovered)t("正在读取记录…","正在讀取記錄…","Loading records…")
            else if(value==null)t("这段时间没有记录","這段時間沒有記錄","No records in this period")else null)

        if(healthHistoryLimited && !requestedRangeCovered && healthHistoryStart!=null && trend.start<healthHistoryStart) {
            Text(t("系统健康的可读取记录从此日期开始：","系統健康的可讀取記錄從此日期開始：","System health records are available from:")+" "+DateFormat.getDateInstance(DateFormat.MEDIUM).format(Date(healthHistoryStart)),
                 color=muted,fontSize=13.sp)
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
                      showSystemHealth:Boolean=false,systemMetric:Boolean=false,onManageHealth:()->Unit={},reminderSystemOnly:Boolean=false) {
    val scope=rememberCoroutineScope()
    val context=LocalContext.current
    var pending by rememberSaveable { mutableStateOf<String?>(null) }
    var failed by remember { mutableStateOf(false) }
    var page by rememberSaveable(m.id) { mutableStateOf("detail") }
    var historyEditing by rememberSaveable(m.id){mutableStateOf(false)}
    val locale=LocalConfiguration.current.locales[0]
    val sourceIcon=remember(context){context.packageManager.getApplicationIcon(context.packageName).toBitmap(64,64).asImageBitmap()}
    var showUnits by rememberSaveable(m.id) { mutableStateOf(false) }
    var showIconPicker by rememberSaveable(m.id){mutableStateOf(false)}
    var iconError by remember(m.id){mutableStateOf(false)}
    val selectedUnit=metricPreferredUnit(m,preferredUnit)
    val validUnits=m.factors.filterValues{it.isFinite()&&it>0.0}.keys.sortedWith(compareBy<String>{it!=m.unit}.thenBy{it})
    val delete=t("删除","刪除","Delete")
    val providerVisible=showSystemHealth && systemMetric
    val localRawRows=remember(rows){rows.filterNot{it.isHealthReading()}.sortedByDescending{it.time}}
    val canShowSystemHistory=showSystemHealth && metricSource(m)==MetricSource.SYSTEM
    val hasHistoryEntry=localRawRows.isNotEmpty() || canShowSystemHistory
    var nativeHistory by remember(m.id){mutableStateOf<List<NativeHistoryItem>>(emptyList())}
    var nativeNext by remember(m.id){mutableStateOf<NativeHistoryCursor?>(null)}
    var nativeLoading by remember(m.id){mutableStateOf(false)}
    var nativePage by remember(m.id){mutableStateOf<NativeHistoryPage?>(null)}
    var nativeError by remember(m.id){mutableStateOf(false)}
    var nativeSelected by remember(m.id){mutableStateOf<NativeHistoryItem?>(null)}
    suspend fun fetchNative(reset:Boolean){
        if(nativeLoading)return
        nativeLoading=true;nativeError=false
        try{
            val result=kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO){loadNativeHistoryPage(context,m,if(reset)null else nativeNext)}
            nativeHistory=((if(reset)emptyList() else nativeHistory)+result.items).distinctBy{it.reading.id}
            nativeNext=result.next;nativePage=result
            if(!result.available){nativeHistory=emptyList();nativeNext=null}
        }catch(e:kotlinx.coroutines.CancellationException){throw e}catch(_:Exception){nativeError=true}
        finally{nativeLoading=false}
    }
    LaunchedEffect(page,canShowSystemHistory){
        if(page=="history" && canShowSystemHistory){nativeHistory=emptyList();nativeNext=null;nativePage=null;fetchNative(true)}
        else{nativeHistory=emptyList();nativeNext=null;nativePage=null}
    }
    LaunchedEffect(page,hasHistoryEntry){if(page=="history"&&!hasHistoryEntry){page="detail";historyEditing=false}}
    LaunchedEffect(localRawRows){if(localRawRows.isEmpty())historyEditing=false}
    val allRawRows=remember(localRawRows,nativeHistory){(localRawRows+nativeHistory.map{it.reading}).sortedByDescending{it.time}}
    val nativeById=remember(nativeHistory){nativeHistory.associateBy{it.reading.id}}

    BackHandler(page!="detail"){page="detail";historyEditing=false}
    LazyColumn(frame,contentPadding=PaddingValues(vertical=8.dp),verticalArrangement=Arrangement.spacedBy(12.dp)) {
        item {
            Row(verticalAlignment=Alignment.CenterVertically,modifier=Modifier.fillMaxWidth()) {
                IconButton(onClick={if(page!="detail"){page="detail";historyEditing=false} else onBack()}) {
                    Icon(Icons.Default.ArrowBack,t("返回","返回","Back"),tint=MaterialTheme.colorScheme.onSurface)
                }
                if(page=="detail" && m.isCustom)CustomIconGlyph(m.customIcon,Modifier.size(24.dp))
                if(page=="detail")MetricName(m,Modifier.weight(1f),style=MaterialTheme.typography.titleLarge,fontWeight=FontWeight.SemiBold,
                    textAlign=androidx.compose.ui.text.style.TextAlign.Center,markSize=8.dp,arrangement=Arrangement.Center)
                else Text(when(page){"history"->stringResource(R.string.native_all_data);"sources"->t("数据源与访问","資料來源與存取","Data Sources & Access");else->androidx.compose.ui.res.stringResource(R.string.reminders)},
                    Modifier.weight(1f),style=MaterialTheme.typography.titleLarge,fontWeight=FontWeight.SemiBold,textAlign=androidx.compose.ui.text.style.TextAlign.Center)
                if(page=="history" && localRawRows.isNotEmpty())HealthTextButton(onClick={historyEditing=!historyEditing}){Text(stringResource(if(historyEditing)R.string.native_history_done else R.string.native_history_edit))}
                else if(page=="history")Spacer(Modifier.width(48.dp))
                else if(page!="sources" && page!="reminders" && m.canCreateReading()) IconButton(onClick={onEdit(null)}) {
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
                                if(m.canCreateReading())DetailOptionRow(if(quickRecorded)t("从快速记录移除","從快速記錄移除","Remove from Quick Record") else t("添加到快速记录","加入快速記錄","Add to Quick Record"),
                                    selected=quickRecorded,onClick=onToggleQuick)
                                if(m.canCreateReading())DetailRowDivider()
                                DetailOptionRow(if(pinned)t("取消置顶","取消置頂","Unpin") else t("置顶","置頂","Pin"),
                                    selected=pinned,onClick=onPin)
                            }
                        }
                        Text(t("主题将在“摘要”顶部显示。","主題將在「摘要」頂部顯示。","Pinned topics appear at the top of Summary."),Modifier.padding(horizontal=16.dp),
                            style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Card(colors=surfaceColor(),shape=androidx.compose.foundation.shape.RoundedCornerShape(24.dp)) {
                        Column {
                            if(m.isCustom){
                                DetailOptionRow(stringResource(R.string.custom_icon_edit),accessory=stringResource(customIcon(m.customIcon).label),disclosure=true,onClick={showIconPicker=true;iconError=false})
                                if(iconError)Text(stringResource(R.string.native_write_failed),Modifier.padding(12.dp),color=MaterialTheme.colorScheme.error)
                                DetailRowDivider()
                            }
                            DetailOptionRow(androidx.compose.ui.res.stringResource(R.string.reminders),disclosure=true,onClick={page="reminders"})
                            if(hasHistoryEntry){
                                DetailRowDivider()
                                DetailOptionRow(stringResource(R.string.native_show_all_data),disclosure=true,onClick={page="history";historyEditing=false})
                            }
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
        } else if(page=="reminders") {
            item { ReminderPanel(m,reminderSystemOnly) }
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
                            Text(androidx.compose.ui.res.stringResource(R.string.native_source_access),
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
            item{
                Text(displayUnit(selectedUnit,m).ifBlank{stringResource(R.string.native_all_data)},style=MaterialTheme.typography.titleSmall,color=MaterialTheme.colorScheme.onSurfaceVariant,modifier=Modifier.padding(horizontal=16.dp))
            }
            nativePage?.let{result->
                if(!result.available)item{Text(stringResource(R.string.native_history_unavailable));HealthTextButton(onClick=onManageHealth){Text(stringResource(R.string.hc_manage))}}
                result.start?.let{cutoff->item{Text(stringResource(R.string.native_history_since)+": "+quickRecordDate(cutoff,locale=locale),style=MaterialTheme.typography.bodySmall)}}
            }
            if(nativeError)item{Text(stringResource(R.string.native_history_error));HealthTextButton(onClick={scope.launch{fetchNative(nativeHistory.isEmpty())}}){Text(stringResource(R.string.native_history_retry))}}
            if(allRawRows.isEmpty()&&!nativeLoading)item{Text(t("暂无记录","暫無記錄","No records"))}
            items(allRawRows,key={it.id}) { r ->
                val native=nativeById[r.id]
                val sourcePackage=native?.sourcePackage ?: context.packageName
                val source=remember(sourcePackage){
                    if(sourcePackage==context.packageName)Pair(context.getString(R.string.app_name),sourceIcon)
                    else runCatching{
                        val info=context.packageManager.getApplicationInfo(sourcePackage,0)
                        Pair(context.packageManager.getApplicationLabel(info).toString(),context.packageManager.getApplicationIcon(info).toBitmap(64,64).asImageBitmap())
                    }.getOrElse{Pair(sourcePackage.ifBlank{"Health Connect"},null)}
                }
                val editable=native==null
                Row(Modifier.fillMaxWidth().clickable(enabled=!historyEditing){if(editable)onEdit(r)else nativeSelected=native}
                    .semantics{if(!historyEditing && editable)contentDescription=t("编辑记录","編輯記錄","Edit record")}
                    .heightIn(min=48.dp).padding(horizontal=12.dp,vertical=6.dp),
                    verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(10.dp)){
                    if(historyEditing){if(editable)IconButton(onClick={pending=r.id}){Icon(Icons.Default.Delete,delete,tint=MaterialTheme.colorScheme.error)}else Spacer(Modifier.width(48.dp))}
                    if(source.second!=null)Image(source.second!!,source.first,Modifier.size(24.dp))
                    else Icon(Icons.Default.Info,source.first,Modifier.size(24.dp),tint=MaterialTheme.colorScheme.onSurfaceVariant)
                    Text(m.readingText(metricConvertedValue(r.value,m,selectedUnit),r.secondary,selectedUnit),
                        Modifier.weight(1f),style=MaterialTheme.typography.bodyLarge,fontWeight=FontWeight.SemiBold)
                    Column(horizontalAlignment=Alignment.End) {
                        Text(quickRecordDate(r.time,locale=locale),style=MaterialTheme.typography.bodySmall,maxLines=1)
                        Text(DateFormat.getTimeInstance(DateFormat.SHORT,locale).format(Date(r.time)),style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant,maxLines=1)
                    }
                    if(!historyEditing)Icon(Icons.Default.KeyboardArrowRight,null,tint=MaterialTheme.colorScheme.onSurfaceVariant,modifier=Modifier.size(16.dp))
                }
                HorizontalDivider(Modifier.padding(start=16.dp))
            }
            if(nativeLoading)item{CircularProgressIndicator(Modifier.size(24.dp))}
            else if(nativeNext!=null)item{HealthTextButton(onClick={scope.launch{fetchNative(false)}}){Text(stringResource(R.string.native_history_more))}}

        }
        if(failed) item {Text(t("删除失败","刪除失敗","Delete failed"))}
    }
    nativeSelected?.let{entry->
        val packageName=entry.sourcePackage
        val source=remember(packageName){runCatching{context.packageManager.getApplicationLabel(context.packageManager.getApplicationInfo(packageName,0)).toString()}.getOrDefault(packageName.ifBlank{"Health Connect"})}
        AlertDialog(onDismissRequest={nativeSelected=null},title={Text(m.title)},text={Column(verticalArrangement=Arrangement.spacedBy(8.dp)){
            Text(m.readingText(entry.reading.value,entry.reading.secondary,entry.reading.unit)+" "+displayUnit(entry.reading.unit,m),style=MaterialTheme.typography.titleLarge)
            Text(timestamp(entry.reading.time));entry.start?.let{Text(timestamp(it)+" – "+timestamp(entry.end?:entry.reading.time))}
            mealContextText(context,entry.reading)?.let{Text(it)}
            Text(stringResource(R.string.native_history_source)+": "+source)
            Text(stringResource(R.string.native_history_read_only),style=MaterialTheme.typography.bodySmall)
        }},confirmButton={HealthTextButton(onClick={nativeSelected=null}){Text(stringResource(R.string.native_history_done))}})
    }
    if(showIconPicker && m.isCustom)CustomIconPicker(m.customIcon,onSelect={selected->
        scope.launch{
            try{dao.setCustomIcon(m.id,normalizedCustomIcon(selected));showIconPicker=false}
            catch(e:kotlinx.coroutines.CancellationException){throw e}
            catch(_:Exception){iconError=true;showIconPicker=false}
        }
    },onDismiss={showIconPicker=false})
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
    localRawRows.find { it.id==pending }?.let { row ->
        AlertDialog(onDismissRequest={pending=null},title={Text(t("删除这条记录？","刪除此記錄？","Delete this record?"))},
            text={Text(m.readingText(row.raw,row.secondary,row.unit)+" "+displayUnit(row.unit,m)+" · "+timestamp(row.time))},
            confirmButton={HealthTextButton(onClick={
                pending=null
                scope.launch { try {dao.remove(row)} catch(e:kotlinx.coroutines.CancellationException){throw e}catch(e:Exception) {failed=true} }
            }) {Text(delete,color=MaterialTheme.colorScheme.error)}},
            dismissButton={HealthTextButton(onClick={pending=null}) { Text(t("取消","取消","Cancel")) }})
    }
}
