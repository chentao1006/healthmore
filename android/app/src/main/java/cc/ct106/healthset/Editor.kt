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

import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import android.app.DatePickerDialog
import android.app.TimePickerDialog
import androidx.compose.ui.platform.LocalFocusManager

@Composable fun Editor(m:Metric?,existing:Reading?,dao:Records,prefs:android.content.SharedPreferences,close:()->Unit) {
    val decimal=java.text.DecimalFormatSymbols.getInstance().decimalSeparator
    var input by rememberSaveable { mutableStateOf(existing?.raw?.toString()?.replace('.',decimal) ?: "") }
    var unit by rememberSaveable { mutableStateOf(existing?.unit ?: m?.let {
        prefs.getString("unit."+it.id,it.unit)?.takeIf { u -> u in it.factors } ?: it.unit
    } ?: "") }
    var note by rememberSaveable { mutableStateOf(existing?.note ?: "") }
    var time by rememberSaveable { mutableLongStateOf(existing?.time ?: System.currentTimeMillis()) }
    var busy by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    val focus=remember { FocusRequester() }
    val scope=rememberCoroutineScope()
    val context=LocalContext.current
    val focusManager=LocalFocusManager.current
    val raw=input.trim().replace(decimal,'.').toDoubleOrNull()
    val value=raw?.let { it*(m?.factors?.get(unit) ?: 1.0) }
    val valid=input.isNotBlank() && (m==null || value?.isFinite()==true)
    AlertDialog(onDismissRequest={if(!busy) close()},containerColor=MaterialTheme.colorScheme.surface,title={
        Text(when {
            m==null -> t("创建指标","建立指標","New metric")
            existing!=null -> t("编辑记录","編輯記錄","Edit record")
            else -> t("添加数据","加入資料","Add data")
        })
    },text={
        Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(input,{input=it},singleLine=true,modifier=Modifier.focusRequester(focus),
                keyboardOptions=KeyboardOptions(keyboardType=if(m==null) KeyboardType.Text else KeyboardType.Decimal),
                isError=input.isNotEmpty() && !valid,label={Text(m?.title ?: t("名称","名稱","Name"))})
            if(input.isNotEmpty() && !valid) Text(t("请检查输入","請檢查輸入","Check input"),color=MaterialTheme.colorScheme.error)
            if(m==null) OutlinedTextField(unit,{unit=it},singleLine=true,label={Text(t("单位（选填）","單位（選填）","Unit (optional)"))})
            else {
                if(m.factors.size>1) Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(8.dp)) {
                    m.factors.keys.forEach { u -> FilterChip(selected=unit==u,onClick={unit=u},label={Text(u)}) }
                } else if(unit.isNotBlank()) Text(unit)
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
                OutlinedTextField(note,{note=it},maxLines=4,label={Text(t("备注（选填）","備註（選填）","Notes (optional)"))})
            }
            if(failed) Text(t("保存失败，请重试","儲存失敗，請重試","Could not save. Try again."))
        }
        LaunchedEffect(Unit){focus.requestFocus()}
    },dismissButton={HealthTextButton(enabled=!busy,onClick=close) { Text(t("取消","取消","Cancel")) }},
        confirmButton={Button(enabled=!busy && valid,onClick={
            busy=true
            scope.launch {
                try {
                    if(m==null) dao.create(Custom(UUID.randomUUID().toString(),input.trim(),unit.trim()))
                    else {
                        val row=Reading(existing?.id ?: UUID.randomUUID().toString(),m.id,requireNotNull(raw),unit,requireNotNull(value),m.unit,time,note)
                        if(existing==null) dao.add(row) else dao.update(row)
                        prefs.edit().putString("unit."+m.id,unit).apply()
                    }
                    close()
                } catch(e:kotlinx.coroutines.CancellationException) { throw e }
                  catch(e:Exception) { failed=true; busy=false }
            }
        }) { Text(t("保存","儲存","Save")) }})
}
