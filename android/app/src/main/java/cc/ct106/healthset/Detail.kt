package cc.ct106.healthset

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.platform.LocalContext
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
import org.json.JSONArray
import java.util.*
import java.text.DateFormat

import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.foundation.gestures.detectTapGestures
import kotlin.math.abs
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.selection.selectable
import androidx.compose.ui.draw.clip
import androidx.compose.foundation.gestures.detectHorizontalDragGestures

@Composable fun Spark(rows:List<Reading>,modifier:Modifier,selected:String?=null) {
    if(rows.isEmpty()) return
    val low=rows.minOf{it.value}
    val range=rows.maxOf{it.value}-low
    val start=rows.last().time
    val duration=rows.first().time-start
    val color=MaterialTheme.colorScheme.primary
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

private fun plotted(value:Double):String {
    if(value!=0.0 && abs(value)<0.0001) return value.toString()
    return NumberFormat.getNumberInstance().apply { maximumFractionDigits=4 }.format(value)
}

private fun dayEdge(time:Long,offset:Int):Long = Calendar.getInstance().apply {
    timeInMillis=time
    set(Calendar.HOUR_OF_DAY,0)
    set(Calendar.MINUTE,0)
    set(Calendar.SECOND,0)
    set(Calendar.MILLISECOND,0)
    add(Calendar.DAY_OF_YEAR,offset)
}.timeInMillis

private fun levels(data:List<Reading>):List<Double> {
    val low=data.minOf{it.value}
    val high=data.maxOf{it.value}
    val raw=if(high>low) (high-low)/3 else maxOf(abs(low)*0.01,0.1)
    val base=Math.pow(10.0,kotlin.math.floor(kotlin.math.log10(raw)))
    val step=(listOf(1.0,2.0,2.5,5.0,10.0).firstOrNull { it*base>=raw } ?: 10.0)*base
    val mid=kotlin.math.round((low/2+high/2)/step)
    return (-2..2).map{(mid+it)*step}
}

@Composable private fun HealthPlot(data:List<Reading>,start:Long,end:Long,ink:Color,selected:String?,select:(String)->Unit) {
    val lines=levels(data)
    val axis=MaterialTheme.colorScheme.onSurfaceVariant
    val paper=MaterialTheme.colorScheme.surface
    val span=end-start
    val days= kotlin.math.round(span/86400000.0).toInt()
    val ticks=if(days==7) 7 else 4
    val pattern=when {
        days==1 -> "HH:mm"
        days<8 -> "EE"
        days<100 -> "M/d"
        days<370 -> "MMM"
        else -> "yy/M"
    }
    val formatter=java.text.SimpleDateFormat(pattern,Locale.getDefault())
    val captions=lines.map { plotted(it) }
    val paint=android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply {
        color=axis.toArgb()
        textSize=with(androidx.compose.ui.platform.LocalDensity.current){12.sp.toPx()}
        typeface=android.graphics.Typeface.create("sans-serif-medium",0)
    }
    val margin=with(androidx.compose.ui.platform.LocalDensity.current) {
        captions.maxOf{paint.measureText(it)}.toDp().coerceAtMost(105.dp)+10.dp
    }
    Canvas(Modifier.fillMaxWidth().height(238.dp).padding(end=margin,bottom=26.dp)
        .semantics { contentDescription=data.joinToString { timestamp(it.time)+" "+plotted(it.value) } }
        .pointerInput(start,end,data) {
            fun choose(pt:Offset) {
                val ratio=((pt.x-5.dp.toPx())/(size.width-10.dp.toPx())).coerceIn(0f,1f)
                val target=start+span*ratio.toDouble()
                select(data.minBy {abs(it.time-target)}.id)
            }
            detectTapGestures { choose(it) }
        }.pointerInput(start,end,data) {
            detectHorizontalDragGestures { change,_ ->
                val ratio=((change.position.x-5.dp.toPx())/(size.width-10.dp.toPx())).coerceIn(0f,1f)
                val target=start+span*ratio.toDouble()
                select(data.minBy {abs(it.time-target)}.id)
            }
        }) {
        val pad=5.dp.toPx()
        val grid=axis.copy(alpha=.23f)
        val right=size.width-pad
        fun x(time:Long)=pad+(right-pad)*((time-start).toDouble()/span).toFloat()
        fun y(value:Double)=pad+(size.height-pad*2)*((lines.last()-value)/(lines.last()-lines.first())).toFloat()
        for(i in 0..4) {
            val height=y(lines[i])
            drawLine(grid,Offset(pad,height),Offset(right,height),.65.dp.toPx())
            drawContext.canvas.nativeCanvas.drawText(captions[i],size.width+3.dp.toPx(),height-(paint.ascent()+paint.descent())/2,paint)
        }
        for(i in 0 until ticks) {
            val instant=if(days==1) start+i*span/ticks else dayEdge(start,i*days/ticks)
            val pos=x(instant)
            drawLine(grid,Offset(pos,pad),Offset(pos,size.height-pad),.7.dp.toPx(),
                pathEffect=PathEffect.dashPathEffect(floatArrayOf(3.dp.toPx(),3.dp.toPx())))
            drawContext.canvas.nativeCanvas.drawText(formatter.format(Date(instant)),pos,size.height+16.dp.toPx(),paint)
        }
        val points=data.map{Offset(x(it.time),y(it.value))}
        points.zipWithNext().forEach { (a,b)->drawLine(ink,a,b,2.5.dp.toPx()) }
        points.forEachIndexed { i,p ->
            if(data[i].id==selected) drawLine(axis.copy(alpha=.6f),Offset(p.x,pad),Offset(p.x,size.height-pad),1.dp.toPx())
            drawCircle(ink,4.7.dp.toPx(),p)
            if(data[i].id!=selected) drawCircle(paper,2.4.dp.toPx(),p)
        }
    }
}

@Composable fun Trend(rows:List<Reading>,metric:Metric) {
    val unit=metric.unit
    val ink=when(metric.id) {
        "height","weight","BMI","fat","waist","hip","lean" -> Color(0xff9c52eb)
        "FPG","PPG","GLU","HbA1c" -> Color(0xfff28c11)
        else -> MaterialTheme.colorScheme.primary
    }
    var period by rememberSaveable { mutableIntStateOf(30) }
    var selected by rememberSaveable(rows.first().id) { mutableStateOf<String?>(null) }
    val now=System.currentTimeMillis()
    val end=dayEdge(now,1)
    val start=if(period<30) dayEdge(now,1-period) else Calendar.getInstance().apply {
        timeInMillis=end
        add(Calendar.MONTH,when(period) {30 -> -1; 180 -> -6; else -> -12})
    }.timeInMillis
    val shown=rows.filter { it.time in start until end }
    val muted=MaterialTheme.colorScheme.onSurfaceVariant
    Card(colors=surfaceColor(),modifier=Modifier.fillMaxWidth()) {
        Column(Modifier.padding(14.dp),verticalArrangement=Arrangement.spacedBy(14.dp)) {
            val items=listOf(1 to t("日","日","D"),7 to t("周","週","W"),30 to t("月","月","M"),
                180 to t("半年","半年","6M"),365 to t("年","年","Y"))
            Row(Modifier.fillMaxWidth().background(muted.copy(alpha=.11f),CircleShape).padding(2.dp)) {
                items.forEach { (p,label) ->
                    val active=period==p
                    Box(Modifier.weight(1f).heightIn(min=34.dp).clip(CircleShape)
                        .background(if(active) MaterialTheme.colorScheme.surface else Color.Transparent)
                        .selectable(active){period=p;selected=null},contentAlignment=Alignment.Center) {
                        Text(label,fontSize=13.sp,fontWeight=if(active) FontWeight.Bold else FontWeight.Medium)
                    }
                }
            }
            val latest=shown.firstOrNull()
            if(latest==null) Text(t("这段时间没有记录","這段時間沒有記錄","No records in this period"),Modifier.height(240.dp))
            else {
                val current=shown.find{it.id==selected} ?: latest
                val focus=selected!=null || shown.size==1
                val mean=shown.sumOf{it.value/shown.size}
                Column {
                    Text(if(focus)t("数值","數值","Value") else t("平均值","平均值","Average"),color=muted,fontWeight=FontWeight.Medium,fontSize=15.sp)
                    Row(verticalAlignment=Alignment.Bottom) {
                        Text(if(focus) plotted(current.value) else NumberFormat.getInstance().format(mean),fontWeight=FontWeight.Bold,fontSize=34.sp,lineHeight=41.sp)
                        Text(" "+unit,Modifier.padding(bottom=4.dp),fontWeight=FontWeight.SemiBold,color=muted)
                    }
                    val format=DateFormat.getDateInstance(DateFormat.MEDIUM)
                    Text(if(focus) timestamp(current.time) else format.format(Date(start))+" – "+format.format(Date(end-1)),color=muted,fontSize=14.sp)
                }
                HealthPlot(shown,start,end,ink,selected){ selected=it }
                HorizontalDivider()
                Row {
                    Text(t("最新","最新","Latest"),Modifier.weight(1f),fontWeight=FontWeight.Bold)
                    Text(plotted(latest.value)+" "+unit,fontWeight=FontWeight.Bold,color=ink)
                }
            }
        }
    }
}

@Composable fun Detail(frame:Modifier,m:Metric,rows:List<Reading>,pinned:Boolean,dao:Records,
                      onBack:()->Unit,onEdit:(Reading?)->Unit,onPin:()->Unit) {
    val scope=rememberCoroutineScope()
    var pending by rememberSaveable { mutableStateOf<String?>(null) }
    var failed by remember { mutableStateOf(false) }
    val delete=t("删除","刪除","Delete")
    LazyColumn(frame,contentPadding=PaddingValues(vertical=12.dp),verticalArrangement=Arrangement.spacedBy(10.dp)) {
        item {
            Row(verticalAlignment=Alignment.CenterVertically) {
                action(Icons.Default.ArrowBack,t("返回","返回","Back"),onBack)
                Spacer(Modifier.weight(1f))
                HealthTextButton(onClick={onEdit(null)}) { Icon(Icons.Default.Add,null); Text(t("添加数据","加入資料","Add data")) }
            }
            Text(m.title,style=MaterialTheme.typography.headlineLarge,fontWeight=FontWeight.Bold)
        }
        item {
            if(rows.isEmpty()) Card(colors=surfaceColor(),modifier=Modifier.fillMaxWidth()) {
                Column(Modifier.padding(28.dp)) {
                    Text(t("暂无记录","暫無記錄","No records"),style=MaterialTheme.typography.titleLarge)
                    Text(t("轻点「添加数据」开始记录。","點一下「加入資料」開始記錄。","Tap Add data to start."))
                }
            } else Trend(rows,m)
            HealthTextButton(onClick=onPin) {
                Icon(if(pinned) Icons.Default.Star else Icons.Default.Add,null)
                Text(if(pinned) t("取消置顶","取消置頂","Unpin") else t("置顶","置頂","Pin"))
            }
            if(rows.isNotEmpty()) header(t("历史记录","歷史記錄","History")+" · "+rows.size)
            if(failed) Text(t("删除失败","刪除失敗","Delete failed"))
        }
        items(rows,key={it.id}) { r ->
            Card(colors=surfaceColor()) {
                ListItem(headlineContent={Text(number(r.raw)+" "+r.unit,fontWeight=FontWeight.Bold)},
                    supportingContent={Text(timestamp(r.time)+if(r.note.isEmpty()) "" else "\n"+r.note)},
                    trailingContent={if(!r.isHealthReading()) Row {
                        action(Icons.Default.Edit,t("编辑记录","編輯記錄","Edit record")){onEdit(r)}
                        action(Icons.Default.Delete,delete){pending=r.id}
                    }})
            }
        }
    }
    rows.find { it.id==pending }?.let { row ->
        AlertDialog(onDismissRequest={pending=null},title={Text(t("删除这条记录？","刪除此記錄？","Delete this record?"))},
            text={Text(number(row.raw)+" "+row.unit+" · "+timestamp(row.time))},
            confirmButton={HealthTextButton(onClick={
                pending=null
                scope.launch { try {dao.remove(row)} catch(e:android.database.SQLException) {failed=true} }
            }) {Text(delete,color=MaterialTheme.colorScheme.error)}},
            dismissButton={HealthTextButton(onClick={pending=null}) { Text(t("取消","取消","Cancel")) }})
    }
}
