package com.ct106.healthmore

import android.app.DatePickerDialog
import android.content.SharedPreferences
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.ui.unit.dp
import java.io.ByteArrayOutputStream
import java.time.LocalDate
import java.time.ZoneId
import kotlinx.coroutines.*

private data class Preview(val local:Archive,val plan:MergePlan)
private fun Uri.readArchive(context:android.content.Context):ByteArray {
    val output=ByteArrayOutputStream()
    requireNotNull(context.contentResolver.openInputStream(this)).use { stream ->
        val buffer=ByteArray(65536)
        while(true) {
            val n=stream.read(buffer)
            if(n<0) break
            if(output.size()+n>Archive.LIMIT) throw TooLarge()
            output.write(buffer,0,n)
        }
    }
    return output.toByteArray()
}

@Composable fun TransferPanel(dao:Records,catalog:List<Metric>,all:List<Metric>,rows:List<Reading>,
    prefs:SharedPreferences,pins:Set<String>,recent:Boolean,selectableMetrics:List<Metric> = all,reportPresets:String?=null,applySettings:(Preferences)->Unit) {
    val context=LocalContext.current
    val scope=rememberCoroutineScope()
    var format by remember { mutableStateOf(FileKind.BACKUP) }
    var showExport by remember { mutableStateOf(false) }
    var passwordField by remember { mutableStateOf(TextFieldValue()) }
    val password=passwordField.text
    var confirmField by remember { mutableStateOf(TextFieldValue()) }
    val confirm=confirmField.text
    var pending by remember { mutableStateOf<ByteArray?>(null) }
    var locked by remember { mutableStateOf<ByteArray?>(null) }
    var preview by remember { mutableStateOf<Preview?>(null) }
    var busy by remember { mutableStateOf(false) }
    var message by remember { mutableStateOf("") }
    var restore by remember { mutableStateOf(false) }
    var selected by remember { mutableStateOf<Metric?>(null) }
    var filtered by remember { mutableStateOf(false) }
    var from by remember { mutableStateOf(LocalDate.now()) }
    var to by remember { mutableStateOf(LocalDate.now()) }
    val zone=ZoneId.systemDefault()
    val start=from.atStartOfDay(zone).toInstant().toEpochMilli()
    val end=to.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli()
    fun included(r:Reading)=(selected==null || displayMetricId(r.metric)==selected?.id) && (!filtered || r.time in start until end)
    val cancel=t("取消","取消","Cancel")
    val export=t("导出数据","匯出資料","Export data")
    val open=t("选择文件导入","選擇檔案匯入","Import from file")
    val title=t("导入与导出","匯入與匯出","Import & Export")
    fun clear(){
        locked=null;preview=null;passwordField=TextFieldValue();confirmField=TextFieldValue();showExport=false;restore=false
    }
    fun task(block:suspend ()->Unit) {
        if(busy) return
        busy=true
        scope.launch {
            try { block() }
            catch(e:CancellationException){throw e}
            catch(e:Exception) {
                message=when(e) {
                    is BadPassword -> t("密码错误或文件损坏","密碼錯誤或檔案損毀","Wrong password or damaged backup")
                    is Conflict -> t("本地数据已变更或指标冲突，请重新核对。","本機資料已變更或指標衝突，請重新核對。","Local data changed or metric conflict. Review again.")
                    is TooLarge -> t("文件超过 64 MiB","檔案超過 64 MiB","File exceeds 64 MiB")
                    else -> t("操作失败，请检查文件格式、版本和访问权限。","操作失敗，請檢查檔案格式、版本和權限。","Failed. Check file format, version and access.")
                }
            } finally {busy=false}
        }
    }
    suspend fun inspect(bytes:ByteArray,key:String) {
        val checked=withContext(Dispatchers.IO) {
            val archive=Archive.decode(bytes,key)
            val local=dao.snapshot()
            Preview(local,archive.plan(local,catalog))
        }
        clear()
        restore=checked.local.custom.isEmpty() && checked.local.records.isEmpty() && checked.plan.settings!=null
        preview=checked
    }
    val picker=rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if(uri!=null) task {
            val bytes=withContext(Dispatchers.IO){uri.readArchive(context)}
            if(Archive.encrypted(bytes)) locked=bytes else inspect(bytes,"")
        }
    }
    val writer=rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/octet-stream")) { uri ->
        val data=pending
        pending=null
        if(uri!=null) task {
            withContext(Dispatchers.IO) {
                val bytes=requireNotNull(data)
                requireNotNull(context.contentResolver.openOutputStream(uri,"wt")).use {it.write(bytes)}
            }
            message=t("导出完成","匯出完成","Export complete")
        }
    }
    Card(colors=surfaceColor(),modifier=Modifier.fillMaxWidth()) {
        Column(Modifier.padding(12.dp)) {
            Text(title,style=MaterialTheme.typography.titleMedium)
            Text(t("备份、JSON 和健康益 CSV 可预览后合并。","備份、JSON 和健康益 CSV 可預覽後合併。","Preview and merge backups, JSON or HealthMore CSV."),style=MaterialTheme.typography.bodySmall)
            Row(Modifier.horizontalScroll(rememberScrollState())) {
                HealthTextButton(enabled=!busy,onClick={task{picker.launch(arrayOf("*/*"))}}){Text(open)}
                HealthTextButton(enabled=!busy,onClick={
                    format=FileKind.BACKUP;filtered=false;selected=null;showExport=true
                }){Text(export)}
            }
            if(busy) LinearProgressIndicator()
        }
    }
    if(showExport) {
        val backup=format==FileKind.BACKUP
        AlertDialog(onDismissRequest={if(!busy)clear()},title={Text(export)},text={
            Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(8.dp)) {
                FileKind.entries.forEach { kind ->
                    Row(Modifier.fillMaxWidth().clickable(enabled=!busy) {
                        format=kind;filtered=false;selected=null;passwordField=TextFieldValue();confirmField=TextFieldValue()
                    },verticalAlignment=androidx.compose.ui.Alignment.CenterVertically) {
                        RadioButton(selected=kind==format,onClick=null,modifier=Modifier.padding(9.dp))
                        Text(when(kind){
                            FileKind.BACKUP -> t("加密备份","加密備份","Encrypted backup")
                            FileKind.MARKDOWN -> "Markdown"
                            else -> kind.name
                        })
                    }
                }
                if(backup) {
                    OutlinedTextField(passwordField,{passwordField=it},singleLine=true,keyboardOptions=KeyboardOptions(keyboardType=KeyboardType.Password),visualTransformation=PasswordVisualTransformation(),label={Text(t("密码（至少 8 个字符）","密碼（至少 8 個字元）","Password (8+ characters)"))})
                    OutlinedTextField(confirmField,{confirmField=it},singleLine=true,keyboardOptions=KeyboardOptions(keyboardType=KeyboardType.Password),visualTransformation=PasswordVisualTransformation(),label={Text(t("确认密码","確認密碼","Confirm password"))})
                    Text(t("包含全部记录、自定义指标和偏好。忘记密码将无法恢复。","包含全部記錄、自訂指標和偏好。忘記密碼將無法還原。","Includes all records, custom metrics and preferences. Lost passwords cannot be recovered."))
                } else {
                    var menu by remember { mutableStateOf(false) }
                    val everything=t("全部指标","全部指標","All metrics")
                    Box {
                        HealthTextButton(onClick={menu=true}) { if(selected==null)Text(everything) else MetricName(requireNotNull(selected)) }
                        DropdownMenu(expanded=menu,onDismissRequest={menu=false}) {
                            DropdownMenuItem(text={Text(everything)},onClick={selected=null;menu=false})
                            selectableMetrics.forEach { metric -> DropdownMenuItem(text={MetricName(metric)},onClick={selected=metric;menu=false}) }
                        }
                    }
                    Row(verticalAlignment=androidx.compose.ui.Alignment.CenterVertically) {
                        Checkbox(filtered,{filtered=it})
                        Text(t("指定日期范围","指定日期範圍","Limit dates"))
                    }
                    if(filtered) listOf(from,to).forEachIndexed { index,date ->
                        HealthTextButton(onClick={
                            DatePickerDialog(context,{_,y,m,d->
                                val picked=LocalDate.of(y,m+1,d)
                                if(index==0)from=picked else to=picked
                            },date.year,date.monthValue-1,date.dayOfMonth).show()
                        }) {Text((if(index==0)t("开始","開始","From") else t("结束","結束","To"))+" "+date)}
                    }
                    Text(t("文件未加密，包含健康数据和备注，请妥善保存。","檔案未加密，包含健康資料和備註，請妥善儲存。","Unencrypted file includes health data and notes. Store it privately."),color=MaterialTheme.colorScheme.error)
                }
                Text(t("记录数","記錄數","Records")+"  "+rows.count(::included))
            }
        },confirmButton={
            Button(enabled=!busy && if(backup) passwordField.composition==null && confirmField.composition==null && password.length>=8 && password==confirm else !filtered || from<=to,onClick={
                val choice=format
                val pass=password
                val options=Preferences(pins.toList(),recent,all.mapNotNull {m->prefs.getString("unit."+m.id,null)?.let{m.id to it}}.toMap(),if(choice==FileKind.BACKUP)reportPresets else null)
                task {
                    val data=dao.snapshot()
                    val archive=Archive(data.custom.filter{selected==null || selected?.id==it.id},data.records.filter(::included),
                        if(filtered || selected!=null) null else options)
                    val names=all.associate{it.id to it.title}
                    pending=withContext(Dispatchers.Default){ archive.encode(choice,pass,names) }
                    clear()
                    writer.launch("HealthMore-"+System.currentTimeMillis()+"."+choice.suffix)
                }
            }) {Text(export)}
        },dismissButton={HealthTextButton(enabled=!busy,onClick={clear()}){Text(cancel)}})
    }
    locked?.let { bytes ->
        AlertDialog(onDismissRequest={if(!busy)clear()},title={Text(t("解锁备份","解鎖備份","Unlock backup"))},
            text={OutlinedTextField(passwordField,{passwordField=it},singleLine=true,keyboardOptions=KeyboardOptions(keyboardType=KeyboardType.Password),visualTransformation=PasswordVisualTransformation(),label={Text(t("备份密码","備份密碼","Backup password"))})},
            confirmButton={Button(enabled=!busy && passwordField.composition==null && password.isNotEmpty(),onClick={task{inspect(bytes,password)}}){Text(t("预览导入","預覽匯入","Preview import"))}},
            dismissButton={HealthTextButton(enabled=!busy,onClick={clear()}){Text(cancel)}})
    }
    preview?.let { p ->
        val plan=p.plan
        AlertDialog(onDismissRequest={if(!busy)clear()},title={Text(t("导入预览","匯入預覽","Import preview"))},text={
            Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(10.dp)) {
                Text(t("新增指标","新增指標","New metrics")+"  "+plan.custom.size)
                Text(t("新增记录","新增記錄","New records")+"  "+plan.records.size)
                Text(t("跳过重复","略過重複","Duplicates skipped")+"  "+plan.skipped)
                Text(t("冲突，保留本机","衝突，保留本機","Conflicts kept locally")+"  "+plan.conflicts)
                if(plan.settings!=null) Row(verticalAlignment=androidx.compose.ui.Alignment.CenterVertically) {
                    Checkbox(restore,{restore=it},enabled=!busy)
                    Text(t("恢复置顶、单位偏好和导出模板","還原置頂、單位偏好和匯出範本","Restore pins, units and export presets"))
                }
            }
        },confirmButton={Button(enabled=!busy && (restore || plan.records.isNotEmpty() || plan.custom.isNotEmpty()),onClick={task{
            dao.merge(p.local,plan)
            if(restore) plan.settings?.let(applySettings)
            clear()
            val n=plan.records.size
            val m=plan.custom.size
            message=importedSummary(n,m)
        }}){Text(t("确认合并","確認合併","Confirm merge"))}},
            dismissButton={HealthTextButton(enabled=!busy,onClick={clear()}){Text(cancel)}})
    }
    if(message.isNotEmpty()) AlertDialog(onDismissRequest={message=""},title={Text(title)},text={Text(message)},
        confirmButton={HealthTextButton(onClick={message=""}){Text(t("好","好","OK"))}})
}
