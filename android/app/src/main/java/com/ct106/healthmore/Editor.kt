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

@Composable fun Editor(m:Metric?,existing:Reading?,dao:Records,prefs:android.content.SharedPreferences,duplicateNativeNames:Set<String> = emptySet(),close:()->Unit) {
    val decimal=java.text.DecimalFormatSymbols.getInstance().decimalSeparator
    var inputField by rememberSaveable(stateSaver=TextFieldValue.Saver) { mutableStateOf(TextFieldValue(existing?.raw?.toString()?.replace('.',decimal) ?: "")) }
    val input=inputField.text
    val paired=m?.fields?.isNotEmpty()==true
    var secondField by rememberSaveable(stateSaver=TextFieldValue.Saver) {
        mutableStateOf(TextFieldValue(existing?.secondary?.toString()?.replace('.',decimal) ?: ""))
    }
    val secondary=secondField.text.trim().replace(decimal,'.').toDoubleOrNull()

    var unitField by rememberSaveable(stateSaver=TextFieldValue.Saver) { mutableStateOf(TextFieldValue(existing?.unit ?: m?.let {
        prefs.getString("unit."+it.id,it.unit)?.takeIf { u -> u in it.factors } ?: it.unit
    } ?: "")) }
    val unit=unitField.text
    var noteField by rememberSaveable(stateSaver=TextFieldValue.Saver) { mutableStateOf(TextFieldValue(existing?.note ?: "")) }
    val note=noteField.text
    var mealContext by rememberSaveable { mutableStateOf(existing?.let(::readingMealContext) ?: "unspecified") }
    var time by rememberSaveable { mutableLongStateOf(existing?.time ?: System.currentTimeMillis()) }
    var busy by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    val focus=remember { FocusRequester() }
    val scope=rememberCoroutineScope()
    val context=LocalContext.current
    val focusManager=LocalFocusManager.current
    val raw=input.trim().replace(decimal,'.').toDoubleOrNull()
    val value=raw?.let { it*(m?.factors?.get(unit) ?: 1.0) }
    val duplicate=m==null && normalizedMetricName(input) in duplicateNativeNames
    val composing=secondField.composition!=null || inputField.composition!=null || unitField.composition!=null || noteField.composition!=null
    val primaryValid=input.isNotBlank() && !duplicate && (m==null || value?.isFinite()==true)
    val valid=primaryValid && (!paired || secondary?.isFinite()==true)
    AlertDialog(onDismissRequest={if(!busy) close()},containerColor=MaterialTheme.colorScheme.surface,title={
        Text(when {
            m==null -> t("创建指标","建立指標","New metric")
            existing!=null -> t("编辑记录","編輯記錄","Edit record")
            else -> t("添加数据","加入資料","Add data")
        })
    },text={
        Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(inputField,{inputField=it},singleLine=true,modifier=Modifier.focusRequester(focus),
                keyboardOptions=KeyboardOptions(keyboardType=if(m==null) KeyboardType.Text else KeyboardType.Decimal),
                isError=inputField.composition==null && input.isNotEmpty() && !primaryValid,label={Text(if(m!=null && isGlucoseMetric(m.id))t("血糖","血糖","Blood glucose") else m?.fieldLabels?.firstOrNull() ?: m?.title ?: t("名称","名稱","Name"))})
            if(paired && m!=null) {
                OutlinedTextField(secondField,{secondField=it},singleLine=true,
                    keyboardOptions=KeyboardOptions(keyboardType=KeyboardType.Decimal),
                    label={Text(m.fieldLabels.last())},
                    isError=secondField.composition==null && secondField.text.isNotEmpty() && secondary?.isFinite()!=true)
            }
            if(inputField.composition==null && duplicate) Text(androidx.compose.ui.res.stringResource(R.string.duplicate_native_metric),color=MaterialTheme.colorScheme.error)
            else if(inputField.composition==null && input.isNotEmpty() && !primaryValid) Text(t("请检查输入","請檢查輸入","Check input"),color=MaterialTheme.colorScheme.error)
            if(m==null) OutlinedTextField(unitField,{unitField=it},singleLine=true,label={Text(t("单位（选填）","單位（選填）","Unit (optional)"))})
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
                OutlinedTextField(noteField,{noteField=it},maxLines=4,label={Text(t("备注（选填）","備註（選填）","Notes (optional)"))})
            }
            if(failed) Text(t("保存失败，请重试","儲存失敗，請重試","Could not save. Try again."))
        }
        LaunchedEffect(Unit){focus.requestFocus()}
    },dismissButton={HealthTextButton(enabled=!busy,onClick=close) { Text(t("取消","取消","Cancel")) }},
        confirmButton={Button(enabled=!busy && valid && !composing,onClick={
            busy=true
            scope.launch {
                try {
                    if(m==null) dao.create(Custom(UUID.randomUUID().toString(),input.trim(),unit.trim()))
                    else {
                        val row=Reading(existing?.id ?: UUID.randomUUID().toString(),m.id,requireNotNull(raw),unit,requireNotNull(value),m.unit,time,note,if(isGlucoseMetric(m.id))mealContext else null,secondary)
                        if(existing==null) dao.add(row) else dao.update(row)
                        prefs.edit().putString("unit."+displayMetricId(m.id),unit).apply()
                    }
                    close()
                } catch(e:kotlinx.coroutines.CancellationException) { throw e }
                  catch(e:Exception) { failed=true; busy=false }
            }
        }) { Text(t("保存","儲存","Save")) }})
}
