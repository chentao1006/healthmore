package com.ct106.healthmore

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

internal enum class MetricSource(val labelRes:Int,val sectionRes:Int,val filter:Int){
    SYSTEM(R.string.browse_system,R.string.browse_section_system,1),
    SUPPLEMENTAL(R.string.browse_extra,R.string.browse_section_supplemental,2),
    CUSTOM(R.string.browse_custom,R.string.browse_custom,3)
}

/** Classifies the metric definition, never the source of a particular reading.
 * A system metric with locally entered readings is still a system definition. */
internal fun metricSource(metric:Metric):MetricSource=when {
    metric.isCustom->MetricSource.CUSTOM
    metric.supplemental->MetricSource.SUPPLEMENTAL
    else->MetricSource.SYSTEM
}

@Composable internal fun MetricSourceMark(source:MetricSource, size:Dp=8.dp,describe:Boolean=true){
    val dark=isSystemInDarkTheme()
    val (icon,ink)=when(source){
        MetricSource.SYSTEM->Icons.Filled.Favorite to Color(if(dark)0xffff6b77 else 0xffd92d40)
        MetricSource.SUPPLEMENTAL->Icons.Filled.Add to Color(if(dark)0xffffa735 else 0xffd97700)
        MetricSource.CUSTOM->Icons.Filled.Edit to Color(if(dark)0xffc9a6ff else 0xff8852bd)
    }
    Icon(icon,if(describe)stringResource(source.labelRes) else null,Modifier.size(size),tint=ink)
}

/** Keep the tiny source mark immediately beside the name, not at the far
 * trailing edge. Text may wrap naturally at larger font sizes. Metric-category
 * glyphs and value colors remain independent. */
@Composable internal fun MetricName(
    metric:Metric,modifier:Modifier=Modifier,style:TextStyle=LocalTextStyle.current,
    color:Color=LocalContentColor.current,fontWeight:FontWeight?=null,
    textAlign:TextAlign?=null,markSize:Dp=8.dp,
    arrangement:Arrangement.Horizontal=Arrangement.Start,label:String=metric.title
){
    // Superscript: aligned to the top of the name's line box, not the row center.
    Row(modifier,verticalAlignment=Alignment.Top,
        horizontalArrangement=arrangement){
        Text(label,Modifier.weight(1f,fill=false),style=style,color=color,
            fontWeight=fontWeight,textAlign=textAlign)
        if(metricSource(metric)!=MetricSource.SYSTEM){
            Spacer(Modifier.width(2.dp))
            MetricSourceMark(metricSource(metric),markSize)
        }
    }
}
