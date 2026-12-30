package com.ct106.healthmore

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

import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import android.app.DatePickerDialog
import android.app.TimePickerDialog
import androidx.compose.ui.platform.LocalFocusManager
import androidx.health.connect.client.PermissionController
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.ui.res.stringResource
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable fun Editor(m:Metric?,existing:Reading?,dao:Records,prefs:android.content.SharedPreferences,duplicateNativeNames:Set<String> = emptySet(),close:()->Unit) {
    val decimal=java.text.DecimalFormatSymbols.getInstance().decimalSeparator
    var inputField by rememberSaveable(stateSaver=TextFieldValue.Saver) { mutableStateOf(TextFieldValue(existing?.raw?.toString()?.replace('.',decimal) ?: "")) }
    val input=inputField.text
    var iconKey by rememberSaveable{mutableStateOf<String?>(null)}
    var iconPicker by rememberSaveable{mutableStateOf(false)}
    val paired=m?.fields?.isNotEmpty()==true
    var secondField by rememberSaveable(stateSaver=TextFieldValue.Saver) {
        mutableStateOf(TextFieldValue(existing?.secondary?.toString()?.replace('.',decimal) ?: ""))
    }
    val secondary=secondField.text.trim().replace(decimal,'.').toDoubleOrNull()

    var unitField by rememberSaveable(stateSaver=TextFieldValue.Saver) { mutableStateOf(TextFieldValue(existing?.unit ?: m?.let {
        prefs.getString("unit."+it.id,it.unit)?.takeIf { u -> u in it.factors } ?: it.unit
    } ?: "")) }
    val unit=unitField.text
    val systemWrite=m!=null && metricSource(m)==MetricSource.SYSTEM && existing==null
    var noteField by rememberSaveable(stateSaver=TextFieldValue.Saver) { mutableStateOf(TextFieldValue(if(systemWrite)"" else existing?.note ?: "")) }
    val note=noteField.text
    var mealContext by rememberSaveable { mutableStateOf(existing?.let(::readingMealContext) ?: "unspecified") }
    var time by rememberSaveable { mutableLongStateOf(existing?.time ?: System.currentTimeMillis()) }
    val intervalNeeded=systemWrite && m?.id in nativeIntervalWriteTypes
    var startMillis by rememberSaveable{mutableStateOf<Long?>(null)}
    var endMillis by rememberSaveable{mutableStateOf<Long?>(null)}
    val nativeInterval=if(intervalNeeded && startMillis!=null && endMillis!=null && startMillis!!<endMillis!! && endMillis!!<=System.currentTimeMillis())NativeInterval(startMillis!!,endMillis!!) else null
    var busy by remember { mutableStateOf(false) }
    var failure by remember { mutableStateOf<Int?>(null) }
    val attemptId=rememberSaveable { UUID.randomUUID().toString() }
    var pendingRow by remember { mutableStateOf<Reading?>(null) }
    var pendingInterval by remember{mutableStateOf<NativeInterval?>(null)}
    val focus=remember { FocusRequester() }
    val scope=rememberCoroutineScope()
    val context=LocalContext.current
    val focusManager=LocalFocusManager.current
    val raw=input.trim().replace(decimal,'.').toDoubleOrNull()
    val value=raw?.let { it*(m?.factors?.get(unit) ?: 1.0) }
    val duplicate=m==null && normalizedMetricName(input) in duplicateNativeNames
    val composing=secondField.composition!=null || inputField.composition!=null || unitField.composition!=null || noteField.composition!=null
    val primaryValid=input.isNotBlank() && !duplicate && (m==null || value?.isFinite()==true)
    val valid=primaryValid && (!paired || secondary?.isFinite()==true) && (!systemWrite || m?.canCreateReading()==true) && (!intervalNeeded || nativeInterval!=null)
    suspend fun persistNative(row:Reading,interval:NativeInterval?){
        try {
            withContext(Dispatchers.IO){writeNativeMeasurement(context,row,attemptId,interval)}
            prefs.edit().putString("unit."+displayMetricId(row.metric),unit).apply()
            close()
        } catch(e:kotlinx.coroutines.CancellationException){throw e}
          catch(e:IllegalArgumentException){failure=R.string.native_invalid_value;busy=false}
          catch(e:Exception){failure=R.string.native_write_failed;busy=false}
    }
    val permissionLauncher=rememberLauncherForActivityResult(PermissionController.createRequestPermissionResultContract()){granted->
        val row=pendingRow;pendingRow=null
        val interval=pendingInterval;pendingInterval=null
        if(row==null){busy=false;return@rememberLauncherForActivityResult}
        if(!granted.containsAll(nativeWritePermissions(row.metric))){failure=R.string.native_write_denied;busy=false}
        else scope.launch{persistNative(row,interval)}
    }
    AlertDialog(onDismissRequest={if(!busy) close()},containerColor=MaterialTheme.colorScheme.surface,title={
        Text(when {
            m==null -> t("创建指标","建立指標","New metric")
            existing!=null -> t("编辑记录","編輯記錄","Edit record")
            else -> t("添加数据","加入資料","Add data")
        })
    },text={
        Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(8.dp)) {
            if(paired && m!=null)MetricName(m,style=MaterialTheme.typography.titleMedium)
            if(m?.isCustom==true)CustomIconGlyph(m.customIcon,Modifier.size(30.dp))
            OutlinedTextField(inputField,{inputField=it},singleLine=true,modifier=Modifier.focusRequester(focus),
                keyboardOptions=KeyboardOptions(keyboardType=if(m==null) KeyboardType.Text else KeyboardType.Decimal),
                isError=inputField.composition==null && input.isNotEmpty() && !primaryValid,label={
                    if(m==null)Text(t("名称","名稱","Name"))
                    else if(paired)Text(m.fieldLabels.firstOrNull()?:m.title)
                    else MetricName(m,markSize=7.dp)
                })
            if(paired && m!=null) {
                OutlinedTextField(secondField,{secondField=it},singleLine=true,
                    keyboardOptions=KeyboardOptions(keyboardType=KeyboardType.Decimal),
                    label={Text(m.fieldLabels.last())},
                    isError=secondField.composition==null && secondField.text.isNotEmpty() && secondary?.isFinite()!=true)
            }
            if(inputField.composition==null && duplicate) Text(androidx.compose.ui.res.stringResource(R.string.duplicate_native_metric),color=MaterialTheme.colorScheme.error)
            else if(inputField.composition==null && input.isNotEmpty() && !primaryValid) Text(t("请检查输入","請檢查輸入","Check input"),color=MaterialTheme.colorScheme.error)
            if(m==null) {
                OutlinedTextField(unitField,{unitField=it},singleLine=true,label={Text(t("单位（选填）","單位（選填）","Unit (optional)"))})
                OutlinedButton(onClick={iconPicker=true},modifier=Modifier.fillMaxWidth()) {
                    CustomIconGlyph(iconKey);Spacer(Modifier.width(8.dp));Text(stringResource(R.string.custom_icon_choose));Spacer(Modifier.weight(1f));Text(stringResource(customIcon(iconKey).label))
                }
            }
            else {
                if(m.factors.size>1) Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(8.dp)) {
                    m.factors.keys.forEach { u -> FilterChip(selected=unit==u,onClick={unitField=TextFieldValue(u)},label={Text(displayUnit(u,m))}) }
                } else if(unit.isNotBlank()) Text(displayUnit(unit,m))
                if(isGlucoseMetric(m.id)) {
                    var mealMenu by remember {mutableStateOf(false)}
                    Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                        Text(androidx.compose.ui.res.stringResource(R.string.meal_context),Modifier.weight(1f))
                        Box {
                            HealthTextButton(onClick={mealMenu=true}) {Text(mealContextLabel(context,mealContext).orEmpty())}
                            DropdownMenu(expanded=mealMenu,onDismissRequest={mealMenu=false}) {
                                mealContextValues.forEach{value->
                                    DropdownMenuItem(text={Text(mealContextLabel(context,value).orEmpty())},
                                        onClick={mealContext=value;mealMenu=false},trailingIcon={if(mealContext==value)Icon(Icons.Default.Check,null)})
                                }
                            }
                        }
                    }
                }
                if(intervalNeeded){
                    fun pickEndpoint(current:Long?,changed:(Long)->Unit){
                        focusManager.clearFocus()
                        val c=Calendar.getInstance().apply{timeInMillis=current?:System.currentTimeMillis();set(Calendar.SECOND,0);set(Calendar.MILLISECOND,0)}
                        DatePickerDialog(context,{_,y,month,day->
                            c.set(y,month,day)
                            TimePickerDialog(context,{_,h,minute->c.set(Calendar.HOUR_OF_DAY,h);c.set(Calendar.MINUTE,minute);changed(c.timeInMillis)},
                                c.get(Calendar.HOUR_OF_DAY),c.get(Calendar.MINUTE),android.text.format.DateFormat.is24HourFormat(context)).show()
                        },c.get(Calendar.YEAR),c.get(Calendar.MONTH),c.get(Calendar.DAY_OF_MONTH)).show()
                    }
                    Text(stringResource(if(m.id in nativeSeriesIds)R.string.native_interval_sample_start else R.string.native_interval_start))
                    OutlinedButton(onClick={pickEndpoint(startMillis){startMillis=it}},modifier=Modifier.fillMaxWidth(),enabled=!busy){Text(startMillis?.let(::timestamp)?:stringResource(R.string.native_interval_choose))}
                    Text(stringResource(R.string.native_interval_end))
                    OutlinedButton(onClick={pickEndpoint(endMillis){endMillis=it}},modifier=Modifier.fillMaxWidth(),enabled=!busy){Text(endMillis?.let(::timestamp)?:stringResource(R.string.native_interval_choose))}
                    if(nativeInterval==null) Text(stringResource(R.string.native_interval_required),style=MaterialTheme.typography.bodySmall)
                }else{
                val c=Calendar.getInstance().apply { timeInMillis=time }
                Row(Modifier.horizontalScroll(rememberScrollState())) {
                    HealthTextButton(onClick={
                        focusManager.clearFocus()
                        DatePickerDialog(context,{_,y,month,day->c.set(y,month,day);time=c.timeInMillis},
                            c.get(Calendar.YEAR),c.get(Calendar.MONTH),c.get(Calendar.DAY_OF_MONTH)).show()
                    }) { Text(DateFormat.getDateInstance(DateFormat.MEDIUM).format(c.time)) }
                    HealthTextButton(onClick={
                        focusManager.clearFocus()
                        TimePickerDialog(context,{_,h,minute->
                            c.set(Calendar.HOUR_OF_DAY,h);c.set(Calendar.MINUTE,minute);time=c.timeInMillis
                        },c.get(Calendar.HOUR_OF_DAY),c.get(Calendar.MINUTE),true).show()
                    }) { Text(DateFormat.getTimeInstance(DateFormat.SHORT).format(c.time)) }
                }
                }
                if(systemWrite) Text(stringResource(R.string.native_write_destination),style=MaterialTheme.typography.bodySmall)
                else OutlinedTextField(noteField,{noteField=it},maxLines=4,label={Text(t("备注（选填）","備註（選填）","Notes (optional)"))})
            }
            if(systemWrite && m?.canCreateReading()!=true) Text(stringResource(R.string.native_write_unsupported),color=MaterialTheme.colorScheme.error)
            failure?.let{Text(stringResource(it),color=MaterialTheme.colorScheme.error)}
        }
        LaunchedEffect(Unit){focus.requestFocus()}
    },dismissButton={HealthTextButton(enabled=!busy,onClick=close) { Text(t("取消","取消","Cancel")) }},
        confirmButton={Button(enabled=!busy && valid && !composing,onClick={
            busy=true;failure=null
            scope.launch {
                try {
                    if(m==null) dao.create(Custom(UUID.randomUUID().toString(),input.trim(),unit.trim(),normalizedCustomIcon(iconKey)))
                    else {
                        val row=Reading(existing?.id ?: UUID.randomUUID().toString(),m.id,requireNotNull(raw),unit,requireNotNull(value),m.unit,if(intervalNeeded)requireNotNull(nativeInterval).endMillis else time,note,if(isGlucoseMetric(m.id))mealContext else null,secondary)
                        if(systemWrite){
                            if(!healthAccess(context)){failure=R.string.native_write_unavailable;busy=false;return@launch}
                            if(!withContext(Dispatchers.IO){nativeWriteSupported(context,row.metric)}){failure=R.string.native_write_unsupported;busy=false;return@launch}
                            if(withContext(Dispatchers.IO){nativeWriteGranted(context,row.metric)})persistNative(row,nativeInterval)
                            else {pendingRow=row;pendingInterval=nativeInterval;permissionLauncher.launch(nativeWritePermissions(row.metric))}
                            return@launch
                        }
                        if(existing==null) dao.add(row) else dao.update(row)
                        prefs.edit().putString("unit."+displayMetricId(m.id),unit).apply()
                    }
                    close()
                } catch(e:kotlinx.coroutines.CancellationException) { throw e }
                  catch(e:Exception) { failure=R.string.native_write_failed; busy=false }
            }
        }) { Text(t("保存","儲存","Save")) }})
    if(iconPicker)CustomIconPicker(iconKey,onSelect={iconKey=it;iconPicker=false},onDismiss={iconPicker=false})
}
