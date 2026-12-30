package com.ct106.healthmore

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.text
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.sp
import androidx.compose.ui.text.style.TextOverflow

internal data class BrowseCategory(val key:String,val title:String,val metrics:List<Metric>)
internal fun browseCategories(metrics:List<Metric>,systemIds:Set<String> = emptySet(),
                              labels:Map<HealthConnectCategory,String> = emptyMap()):List<BrowseCategory> {
    fun category(m:Metric)=if(!m.isCustom && m.id in systemIds)nativeCategory(m.id) else null
    return metrics.groupBy{category(it)?.key ?: it.groupKey}.map{(key,values)->
        // Combine equivalent existing groups in All rather than producing two
        // cards with the same name. Supplemental-only retains original groups.
        val native=values.firstNotNullOfOrNull(::category)
        BrowseCategory(key,native?.let{labels[it]?:it.english} ?: values.first().group,values)
    }
}

internal data class BrowseSourceSection(val source:MetricSource,val categories:List<BrowseCategory>){
    fun route(category:BrowseCategory)=source.name+":"+category.key
}
/** A source section owns its own category keys. The same underlying category
 * may occur in two sections without merging different definitions. */
internal fun browseSourceSections(
    metrics:List<Metric>,filter:Int,connected:Boolean,systemIds:Set<String>,
    labels:Map<HealthConnectCategory,String> = emptyMap()
):List<BrowseSourceSection>{
    val active=if(!connected && filter==1)0 else filter
    return MetricSource.entries.filter{source->
        (active==0 || active==source.filter) && (source!=MetricSource.SYSTEM || connected)
    }.map{source->
        val members=metrics.filter{metricSource(it)==source}
        BrowseSourceSection(source,browseCategories(members,if(source==MetricSource.SYSTEM)systemIds else emptySet(),labels))
    }
}
internal fun visibleBrowseSourceMetrics(metrics:List<Metric>,connected:Boolean):List<Metric> =
    if(connected)metrics else metrics.filter{metricSource(it)!=MetricSource.SYSTEM}

internal fun categoryColorPair(key:String):Pair<Long,Long> = when(key) {
        "Custom" -> 0xff8852bd to 0xffc9a6ff
        "Body","Hormones","Cycle Tracking" -> 0xff7352b0 to 0xffc4a8f7
        "Vitals","CBC" -> 0xffb33445 to 0xffff9aac
        "Cardiovascular" -> 0xffb03d75 to 0xffff9cd3
        "Activity","Mobility","Glucose" -> 0xffb34b00 to 0xffff9f0a
        "Sleep","Thyroid" -> 0xff4d5ab0 to 0xffa7b2ff
        "Kidney" -> 0xff2869a9 to 0xff91c4ff
        "Urinalysis","Respiratory" -> 0xff21768b to 0xff7cdbed
        "Electrolytes" -> 0xff08786b to 0xff7ce3cb
        "Liver" -> 0xff716d25 to 0xffd8d574
        "Lipids" -> 0xff876300 to 0xffeac960
        "Nutrition","Dietary intake","Wellbeing","Environment" -> 0xff277b53 to 0xff8cdda9
        "Inflammation" -> 0xffad4a35 to 0xffffab94
        "Coagulation" -> 0xff6b35a6 to 0xffc7a1f5
        "Pancreas" -> 0xffbd7200 to 0xffffc46b
        else -> 0xff54667c to 0xffb1c5e1
    }
@Composable private fun categoryColor(key:String):Color {
    val pair=categoryColorPair(key)
    return Color(if(isSystemInDarkTheme())pair.second else pair.first)
}

/** Original small clinical pictograms using native Compose vector strokes. */
@Composable private fun CategoryGlyph(key:String,color:Color,modifier:Modifier=Modifier) {
    Canvas(modifier.size(36.dp)) { drawCategoryGlyph(key,color) }
}
internal fun androidx.compose.ui.graphics.drawscope.DrawScope.drawCategoryGlyph(key:String,color:Color) {
        val sx=size.width/24f
        val sy=size.height/24f
        val width=1.8f*sx
        fun point(x:Float,y:Float)=Offset(x*sx,y*sy)
        fun line(x1:Float,y1:Float,x2:Float,y2:Float)=drawLine(color,point(x1,y1),point(x2,y2),width,StrokeCap.Round)
        fun circle(x:Float,y:Float,r:Float)=drawCircle(color,r*sx,point(x,y),style=Stroke(width))
        fun outline(block:Path.()->Unit) {
            val p=Path().apply(block)
            drawPath(p,color,style=Stroke(width,cap=StrokeCap.Round,join=StrokeJoin.Round))
        }
        fun Path.m(x:Float,y:Float)=moveTo(x*sx,y*sy)
        fun Path.l(x:Float,y:Float)=lineTo(x*sx,y*sy)
        fun Path.c(x1:Float,y1:Float,x2:Float,y2:Float,x:Float,y:Float)=cubicTo(x1*sx,y1*sy,x2*sx,y2*sy,x*sx,y*sy)
        fun box(x:Float,y:Float,w:Float,h:Float)=drawRoundRect(color,point(x,y),Size(w*sx,h*sy),androidx.compose.ui.geometry.CornerRadius(2f*sx),style=Stroke(width))
        when(key) {
            "Body" -> {circle(12f,5f,3f); outline{m(5f,22f);l(5f,15f);c(5f,8f,19f,8f,19f,15f);l(19f,22f)}}
            "Vitals" -> outline{m(2f,12f);l(6f,12f);l(9f,5f);l(13f,19f);l(16f,10f);l(19f,12f);l(22f,12f)}
            "Activity" -> {line(7f,12f,17f,12f);line(5f,6f,5f,18f);line(8f,8f,8f,16f);line(16f,8f,16f,16f);line(19f,6f,19f,18f)}
            "Sleep" -> outline{m(16f,3f);c(4f,1f,1f,17f,12f,21f);c(16f,23f,21f,20f,22f,16f);c(12f,19f,7f,9f,16f,3f)}
            "CBC" -> outline{m(12f,2f);c(9f,6f,5f,11f,5f,15f);c(5f,24f,19f,24f,19f,15f);c(19f,11f,15f,6f,12f,2f)}
            "Coagulation" -> {
                // Fibrin-like connected mesh with a small central platelet.
                line(4f,5f,20f,19f);line(20f,5f,4f,19f);line(4f,5f,20f,5f);line(4f,19f,20f,19f)
                circle(4f,5f,1.4f);circle(20f,5f,1.4f);circle(4f,19f,1.4f);circle(20f,19f,1.4f);circle(12f,12f,2.4f)
            }
            "Pancreas" -> {
                // Elongated lobulated gland silhouette, separate from liver/kidney pictograms.
                outline{m(2f,12f);c(2f,8f,5f,8f,7f,10f);c(9f,6f,13f,7f,15f,9f);c(18f,6f,21f,7f,22f,10f);c(23f,13f,19f,15f,16f,14f);c(14f,17f,10f,17f,8f,15f);c(5f,18f,2f,16f,2f,12f)}
                outline{m(5f,12f);c(10f,13f,13f,11f,19f,11f)}
            }
            "Glucose" -> {box(5f,2f,14f,20f);box(8f,5f,8f,7f);line(9f,8f,15f,8f);circle(12f,17f,1.4f)}
            "Lipids","Hormones" -> {circle(5f,6f,3f);circle(18f,7f,3f);circle(12f,18f,3f);line(8f,6f,15f,7f);line(7f,9f,10f,15f);line(16f,10f,13f,15f)}
            "Liver" -> outline{m(3f,8f);c(3f,3f,15f,3f,22f,8f);c(22f,13f,17f,16f,11f,17f);l(6f,20f);c(3f,18f,2f,13f,3f,8f)}
            "Kidney" -> {outline{m(10f,4f);c(3f,1f,1f,10f,4f,16f);c(7f,21f,11f,16f,8f,12f);c(4f,7f,12f,7f,10f,4f)};outline{m(14f,4f);c(21f,1f,23f,10f,20f,16f);c(17f,21f,13f,16f,16f,12f);c(20f,7f,12f,7f,14f,4f)}}
            "Urinalysis" -> {box(6f,6f,12f,15f);line(4f,3f,20f,3f);line(7f,13f,17f,13f)}
            "Electrolytes" -> outline{m(13f,2f);l(4f,13f);l(11f,13f);l(10f,22f);l(20f,10f);l(13f,10f);l(13f,2f)}
            "Cycle Tracking" -> {box(3f,5f,18f,16f);line(3f,10f,21f,10f);line(8f,3f,8f,7f);line(16f,3f,16f,7f);circle(12f,15f,2f)}
            "Thyroid" -> {outline{m(12f,9f);c(2f,1f,1f,15f,7f,19f);c(11f,20f,12f,14f,12f,9f)};outline{m(12f,9f);c(22f,1f,23f,15f,17f,19f);c(13f,20f,12f,14f,12f,9f)}}
            "Nutrition" -> {outline{m(12f,9f);c(2f,2f,1f,15f,6f,21f);c(9f,23f,10f,19f,12f,20f);c(14f,19f,15f,23f,18f,21f);c(23f,15f,22f,2f,12f,9f)};outline{m(12f,8f);c(11f,2f,16f,2f,19f,2f);c(19f,5f,16f,8f,12f,8f)}}
            "Cardiovascular" -> outline{m(12f,21f);c(7f,17f,2f,12f,2f,7f);c(2f,1f,9f,1f,12f,6f);c(15f,1f,22f,1f,22f,7f);c(22f,12f,17f,17f,12f,21f)}
            "Respiratory" -> {line(12f,2f,12f,12f);outline{m(10f,6f);c(4f,5f,1f,12f,2f,18f);c(3f,22f,10f,21f,10f,16f);l(10f,6f)};outline{m(14f,6f);c(20f,5f,23f,12f,22f,18f);c(21f,22f,14f,21f,14f,16f);l(14f,6f)}}
            "Mobility" -> {circle(13f,4f,2f);line(12f,7f,10f,14f);line(10f,14f,4f,21f);line(10f,14f,17f,21f);line(12f,8f,7f,12f);line(12f,8f,18f,13f)}
            "Environment","Wellbeing" -> {circle(12f,12f,4f);line(12f,2f,12f,5f);line(12f,19f,12f,22f);line(2f,12f,5f,12f);line(19f,12f,22f,12f);line(4f,4f,6f,6f);line(18f,18f,20f,20f);line(4f,20f,6f,18f);line(18f,6f,20f,4f)}
            "Dietary intake" -> {line(6f,2f,6f,22f);line(2f,2f,2f,9f);line(10f,2f,10f,9f);outline{m(2f,9f);c(2f,13f,10f,13f,10f,9f)};outline{m(19f,2f);c(14f,2f,14f,14f,19f,14f);l(19f,22f);l(19f,2f)}}
            "Inflammation" -> {outline{m(12f,2f);l(15f,7f);l(20f,6f);l(20f,12f);l(23f,15f);l(18f,19f);l(12f,22f);l(7f,19f);l(1f,15f);l(4f,11f);l(4f,6f);l(9f,7f);l(12f,2f)};circle(12f,13f,3f)}
            "Custom" -> {box(3f,3f,18f,18f);line(7f,12f,17f,12f);line(12f,7f,12f,17f)}
            else -> {circle(5f,12f,1.5f);circle(12f,12f,1.5f);circle(19f,12f,1.5f)}
        }
}

internal fun metricGlyphKey(metric:Metric)=if(metric.isCustom)"Custom" else nativeCategory(metric.id)?.key ?: metric.groupKey
@Composable fun metricCategoryColor(metric:Metric):Color=categoryColor(metricGlyphKey(metric))
@Composable internal fun MetricCategoryGlyph(metric:Metric,modifier:Modifier=Modifier) {
    if(metric.isCustom) CustomIconGlyph(metric.customIcon,modifier)
    else CategoryGlyph(metricGlyphKey(metric),metricCategoryColor(metric),modifier)
}

/** Tile-only concise labels; never change the full category title or navigation key. */
internal fun compactCategoryLabel(key:String):Int?=when(key){
    "Body"->R.string.tile_body
    "Cycle Tracking"->R.string.tile_cycle
    "Kidney"->R.string.tile_kidney
    "Electrolytes"->R.string.tile_electrolytes
    "Hormones"->R.string.tile_hormones
    "Nutrition"->R.string.tile_lab_nutrients
    "Cardiovascular"->R.string.tile_cardio
    "Pancreas"->R.string.tile_pancreas
    "Inflammation"->R.string.tile_inflammation
    "Environment"->R.string.tile_environment
    else->null
}
@Composable internal fun CategoryTile(category:BrowseCategory,modifier:Modifier=Modifier,onClick:()->Unit) {
    val ink=categoryColor(category.key)
    val configuration=LocalConfiguration.current
    val largeText=configuration.fontScale>=1.25f
    val titleStyle=if(!largeText && configuration.screenWidthDp<390)MaterialTheme.typography.titleSmall else MaterialTheme.typography.titleMedium
    val short=compactCategoryLabel(category.key)?.let{stringResource(it)}?:category.title
    // 18dp padding + 26dp glyph + 6dp gap + one scaled line; 76dp at normal font size.
    // At accessibility text sizes, MainActivity already switches to one column.
    val fixedHeight=maxOf(76.dp,50.dp+with(LocalDensity.current){titleStyle.lineHeight.toDp()})
    val sizing=if(largeText)Modifier.heightIn(min=fixedHeight) else Modifier.height(fixedHeight)
    Card(onClick=onClick,modifier=modifier.then(sizing),colors=surfaceColor(),
        shape=MaterialTheme.shapes.large) {
        Column(Modifier.fillMaxWidth().padding(horizontal=12.dp,vertical=9.dp),verticalArrangement=Arrangement.spacedBy(6.dp)) {
            CategoryGlyph(category.key,ink,Modifier.size(26.dp))
            BoxWithConstraints(Modifier.fillMaxWidth()) {
                // A measured, modest type adjustment is preferable to either
                // clipping the category or adding unnecessary card height.
                val density=LocalDensity.current
                val measurer=rememberTextMeasurer()
                val label=AnnotatedString(if(largeText)category.title else short)
                val style=titleStyle.copy(fontWeight=FontWeight.SemiBold)
                val available=with(density){maxWidth.toPx()}
                var fitted=style
                if(!largeText) {
                    while(fitted.fontSize.value>12f && measurer.measure(label,style=fitted,softWrap=false,maxLines=1).size.width>available){
                        fitted=fitted.copy(fontSize=(fitted.fontSize.value-.5f).sp)
                    }
                }
                Text(label.text,
                    modifier=Modifier.clearAndSetSemantics { text=AnnotatedString(category.title) },
                    style=fitted,color=MaterialTheme.colorScheme.onSurface,
                    maxLines=if(largeText)Int.MAX_VALUE else 1,overflow=if(largeText)TextOverflow.Clip else TextOverflow.Ellipsis)
            }
        }
    }
}
