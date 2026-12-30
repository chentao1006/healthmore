package com.ct106.healthmore

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.selection.selectable
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp

internal data class CustomIcon(val key:String,val drawable:Int,val label:Int)
internal val customIcons=listOf(
    CustomIcon("default",R.drawable.custom_icon_default,R.string.custom_icon_default),
    CustomIcon("heart",R.drawable.custom_icon_heart,R.string.custom_icon_heart),
    CustomIcon("drop",R.drawable.custom_icon_drop,R.string.custom_icon_drop),
    CustomIcon("flask",R.drawable.custom_icon_flask,R.string.custom_icon_flask),
    CustomIcon("pills",R.drawable.custom_icon_pills,R.string.custom_icon_pills),
    CustomIcon("leaf",R.drawable.custom_icon_leaf,R.string.custom_icon_leaf),
    CustomIcon("bolt",R.drawable.custom_icon_bolt,R.string.custom_icon_bolt),
    CustomIcon("moon",R.drawable.custom_icon_moon,R.string.custom_icon_moon),
    CustomIcon("sun",R.drawable.custom_icon_sun,R.string.custom_icon_sun),
    CustomIcon("figure",R.drawable.custom_icon_figure,R.string.custom_icon_figure),
    CustomIcon("scale",R.drawable.custom_icon_scale,R.string.custom_icon_scale),
    CustomIcon("lungs",R.drawable.custom_icon_lungs,R.string.custom_icon_lungs),
    CustomIcon("brain",R.drawable.custom_icon_brain,R.string.custom_icon_brain),
    CustomIcon("fork",R.drawable.custom_icon_fork,R.string.custom_icon_fork),
    CustomIcon("water",R.drawable.custom_icon_water,R.string.custom_icon_water),
    CustomIcon("thermometer",R.drawable.custom_icon_thermometer,R.string.custom_icon_thermometer),
    CustomIcon("clock",R.drawable.custom_icon_clock,R.string.custom_icon_clock),
    CustomIcon("star",R.drawable.custom_icon_star,R.string.custom_icon_star)
)
internal fun normalizedCustomIcon(key:String?):String? = key?.takeIf{value->value!="default" && customIcons.any{it.key==value}}
internal fun customIcon(key:String?):CustomIcon=customIcons.firstOrNull{it.key==key}?:customIcons.first()

@Composable internal fun CustomIconGlyph(key:String?,modifier:Modifier=Modifier,describe:Boolean=false){
    val icon=customIcon(key)
    Icon(painterResource(icon.drawable),if(describe)stringResource(icon.label) else null,modifier.size(24.dp),
        tint=androidx.compose.ui.graphics.Color(if(androidx.compose.foundation.isSystemInDarkTheme())0xffc9a6ff else 0xff8852bd))
}

@Composable internal fun CustomIconPicker(selected:String?,onSelect:(String?)->Unit,onDismiss:()->Unit){
    AlertDialog(onDismissRequest=onDismiss,title={Text(stringResource(R.string.custom_icon_choose))},
        text={
            Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(6.dp)){
                customIcons.chunked(3).forEach{row->
                    Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.spacedBy(4.dp)){
                        row.forEach{icon->
                            val active=customIcon(selected).key==icon.key
                            Surface(Modifier.weight(1f).heightIn(min=70.dp).selectable(selected=active,role=Role.RadioButton,
                                onClick={onSelect(normalizedCustomIcon(icon.key))}),shape=MaterialTheme.shapes.medium,
                                color=if(active)MaterialTheme.colorScheme.secondaryContainer else MaterialTheme.colorScheme.surfaceVariant){
                                Column(Modifier.padding(8.dp),horizontalAlignment=Alignment.CenterHorizontally,
                                    verticalArrangement=Arrangement.Center){
                                    CustomIconGlyph(icon.key,Modifier.size(25.dp))
                                    Spacer(Modifier.height(4.dp))
                                    Text(stringResource(icon.label),style=MaterialTheme.typography.labelSmall,
                                        textAlign=androidx.compose.ui.text.style.TextAlign.Center)
                                }
                            }
                        }
                        repeat(3-row.size){Spacer(Modifier.weight(1f))}
                    }
                }
            }
        },confirmButton={TextButton(onClick=onDismiss){Text(t("取消","取消","Cancel"))}})
}
