package com.ct106.healthmore

import android.app.DatePickerDialog
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import androidx.core.content.FileProvider
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.*
import org.json.*
import java.io.File
import java.time.LocalDate
import java.time.ZoneId
import java.time.Instant
import java.util.UUID
import java.util.Locale

internal class ReportPanelState(context:Context) {
 var config by mutableStateOf<ReportConfig?>(null)
 var editingPreset by mutableStateOf<String?>(null)
 fun openConfig(c:ReportConfig,edited:String?=null,resolved:Boolean=true){editingPreset=edited;config=(if(resolved)c.resolved()else c).copy(system=false,local=true);preview=false;message="";configScroll.dispatchRawDelta(-configScroll.value.toFloat())}
 val homeScroll=ScrollState(0)
 val configScroll=ScrollState(0)
 var result by mutableStateOf<File?>(null)
 var preview by mutableStateOf(false)
 var busy by mutableStateOf(false)
 var message by mutableStateOf("")
 var search by mutableStateOf(TextFieldValue())
 var presets by mutableStateOf<List<Pair<String,ReportConfig>>>(emptyList())
 var history by mutableStateOf<List<File>>(emptyList())
 val dir=File(context.filesDir,"reports").apply{mkdirs()}
 val cache=File(context.cacheDir,"reports").apply{mkdirs()}
 private val preferences=context.getSharedPreferences("report_presets",Context.MODE_PRIVATE)
 fun rememberFile(f:File,c:ReportConfig){preferences.edit().putString("history."+f.name,c.json().toString()).apply()}
 fun originalConfig(f:File)=runCatching{preferences.getString("history."+f.name,null)?.let{ReportConfig.decode(JSONObject(it))}}.getOrNull()
 fun removeFile(f:File){f.deleteRecursively();preferences.edit().remove("history."+f.name).apply();clean()}
 init {
 presets=runCatching{val a=JSONArray(preferences.getString("presets","[]"));(0 until a.length()).map{val o=a.getJSONObject(it);o.getString("name") to ReportConfig.decode(o.getJSONObject("config"))}}.getOrDefault(emptyList())
 clean()
 }
 fun clean(){val cutoff=System.currentTimeMillis()-7*86400000L;val list=dir.listFiles()?.filter{it.isFile || (it.isDirectory && reportOutputFiles(it).isNotEmpty())}?.sortedByDescending{it.lastModified()}.orEmpty();list.filterIndexed{i,f->i>=10 || f.lastModified()<cutoff}.forEach{it.deleteRecursively();preferences.edit().remove("history."+it.name).apply()};history=list.filter{it.exists()}.take(10);cache.listFiles()?.filter{it.lastModified()<cutoff}?.forEach{it.deleteRecursively()}}
 fun portablePresets():String?=if(presets.isEmpty())null else JSONArray(presets.map{(name,c)->JSONObject().put("name",name).put("config",c.portable())}).toString()
 fun restorePortable(encoded:String?){
 if(encoded==null)return
 val a=runCatching{JSONArray(encoded)}.getOrNull()?:return
 for(i in 0 until minOf(a.length(),20)){runCatching{val item=a.getJSONObject(i);val name=item.getString("name").trim().take(100);if(name.isNotBlank() && presets.size<20 && presets.none{it.first==name})savePreset(name,ReportConfig.fromPortable(item.getJSONObject("config")))}}
 }
 private fun persistPresets(){preferences.edit().putString("presets",JSONArray(presets.map{JSONObject().put("name",it.first).put("config",it.second.json())}).toString()).apply()}
 fun savePreset(name:String,c:ReportConfig):Boolean{
 if(name.isBlank() || presets.size>=20 || presets.any{it.first==name})return false
 presets=presets+(name to c);persistPresets();return true
 }
 fun editPreset(old:String,name:String,c:ReportConfig):Boolean{
 if(name.isBlank() || presets.none{it.first==old} || presets.any{it.first==name && it.first!=old})return false
 presets=presets.map{if(it.first==old)name to c else it};persistPresets();return true
 }
 fun removePreset(name:String){presets=presets.filter{it.first!=name};persistPresets()}
 fun duplicatePreset(name:String){
 val c=presets.firstOrNull{it.first==name}?.second?:return
 val new=generateSequence(2){it+1}.map{"$name ($it)"}.first { n->presets.none{it.first==n} }
 savePreset(new,c)
 }
 fun movePreset(name:String,delta:Int){
 val from=presets.indexOfFirst{it.first==name};val to=from+delta
 if(from<0 || to !in presets.indices)return
 val updated=presets.toMutableList();updated.add(to,updated.removeAt(from));presets=updated;persistPresets()
 }
}
private fun label(a:String,b:String,c:String)=reportUiLabel(a,b,c)
internal fun reportShareIntent(ctx:Context,file:File):Intent {
 val files=reportOutputFiles(file);require(files.isNotEmpty())
 val uris=ArrayList(files.map{FileProvider.getUriForFile(ctx,ctx.packageName+".reports",it)})
 val mime=ReportKind.entries.firstOrNull{it.ext==files.first().extension}?.mime?:"application/octet-stream"
 return Intent(if(uris.size>1)Intent.ACTION_SEND_MULTIPLE else Intent.ACTION_SEND).setType(mime).apply {
  if(uris.size>1)putParcelableArrayListExtra(Intent.EXTRA_STREAM,uris)else putExtra(Intent.EXTRA_STREAM,uris.single())
  clipData=android.content.ClipData.newUri(ctx.contentResolver,"Report",uris.first()).apply{uris.drop(1).forEach{addItem(android.content.ClipData.Item(it))}}
  addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
 }
}
internal suspend fun saveReportSet(ctx:Context,file:File,tree:android.net.Uri) = withContext(Dispatchers.IO){
 val cr=ctx.contentResolver;val doc=android.provider.DocumentsContract.buildDocumentUriUsingTree(tree,android.provider.DocumentsContract.getTreeDocumentId(tree))
 val dir=android.provider.DocumentsContract.createDocument(cr,doc,android.provider.DocumentsContract.Document.MIME_TYPE_DIR,file.nameWithoutExtension)?:throw java.io.IOException("Cannot create folder")
 try{for(part in reportOutputFiles(file)){
  val out=android.provider.DocumentsContract.createDocument(cr,dir,"image/png",part.name)?:throw java.io.IOException("Cannot create image")
  cr.openOutputStream(out,"wt")?.use{stream->part.inputStream().use{it.copyTo(stream)}}?:throw java.io.IOException("Cannot open image")
 }}catch(e:Exception){runCatching{android.provider.DocumentsContract.deleteDocument(cr,dir)};throw e}
}

private fun formatIcon(kind:ReportKind):Pair<ImageVector,Color> = when(kind){
 ReportKind.PDF->Icons.Default.List to Color(0xffc23838)
 ReportKind.MARKDOWN->Icons.Default.Edit to Color(0xff8153b6)
 ReportKind.CSV->Icons.Default.List to Color(0xff278052)
 ReportKind.XLSX->Icons.Default.List to Color(0xff19694c)
 ReportKind.JSON->Icons.Default.Info to Color(0xff2376be)
 ReportKind.PNG->Icons.Default.Share to Color(0xff595acb)
}
@Composable private fun ReportListRow(title:String,subtitle:String,icon:Pair<ImageVector,Color>,modifier:Modifier=Modifier,disclosure:Boolean=true){
 val colors=MaterialTheme.colorScheme
 ListItem(modifier=modifier,headlineContent={Text(title,color=colors.onSurface)},supportingContent={Text(subtitle,color=colors.onSurfaceVariant)},
  leadingContent={val tint=if(isSystemInDarkTheme())androidx.compose.ui.graphics.lerp(icon.second,Color.White,.22f)else icon.second
   Box(Modifier.size(40.dp).background(tint.copy(alpha=.12f),MaterialTheme.shapes.medium),contentAlignment=androidx.compose.ui.Alignment.Center){Icon(icon.first,null,tint=tint,modifier=Modifier.size(23.dp))}},
  trailingContent=if(disclosure){{Icon(Icons.Default.KeyboardArrowRight,null,tint=colors.onSurfaceVariant)}}else null,
  colors=ListItemDefaults.colors(containerColor=colors.surface,headlineColor=colors.onSurface,supportingColor=colors.onSurfaceVariant))
}
@Composable internal fun ReportPanel(state:ReportPanelState,frame:Modifier,dao:Records,all:List<Metric>,catalog:List<Metric>,manual:List<Reading>,health:HealthSnapshot,connected:Boolean,pins:Set<String>,prefs:SharedPreferences,units:Map<String,String>,scope:CoroutineScope,showSystemHealth:Boolean) {
 val ctx=LocalContext.current
 val cfg=state.config
 val visibleDefinitions=all.filter{showSystemHealth || it.availableLocally}
 val permittedIds=visibleDefinitions.map{it.id}.toSet()
  var confirmSystem by remember {mutableStateOf(false)}
 var deletePreset by remember {mutableStateOf<String?>(null)}
 var presetDialog by remember {mutableStateOf(false)}
 var presetName by remember {mutableStateOf(TextFieldValue())}
 var renameFile by remember {mutableStateOf<File?>(null)}
 var renameText by remember {mutableStateOf(TextFieldValue())}
 var transfer by remember {mutableStateOf<File?>(null)}
 val save=rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/octet-stream")){uri->val file=transfer;transfer=null;if(uri!=null && file!=null)scope.launch{try{withContext(Dispatchers.IO){ctx.contentResolver.openOutputStream(uri,"wt")!!.use{out->file.inputStream().use{it.copyTo(out)}}};state.message=label("已保存","已儲存","Saved")}catch(_:Exception){state.message=label("保存文件失败，请检查存储空间和目标文件夹权限。","儲存檔案失敗，請檢查儲存空間和目標資料夾權限。","Could not save the file. Check storage and destination permissions.")}}}
 val saveSet=rememberLauncherForActivityResult(ActivityResultContracts.OpenDocumentTree()){uri->val file=transfer;transfer=null;if(uri!=null && file!=null)scope.launch{try{saveReportSet(ctx,file,uri);state.message=label("已保存","已儲存","Saved")}catch(_:Exception){state.message=label("保存文件失败，请检查存储空间和目标文件夹权限。","儲存檔案失敗，請檢查儲存空間和目標資料夾權限。","Could not save the file. Check storage and destination permissions.")}}}
 fun saveFile(file:File){transfer=file;if(file.isDirectory)saveSet.launch(null) else save.launch(file.name)}
 fun share(file:File){ctx.startActivity(Intent.createChooser(reportShareIntent(ctx,file),null))}
 fun printPdf(file:File){
 val manager=ctx.getSystemService(Context.PRINT_SERVICE) as android.print.PrintManager
 manager.print(file.name,object:android.print.PrintDocumentAdapter(){
 override fun onLayout(old:android.print.PrintAttributes?,new:android.print.PrintAttributes?,cancel:android.os.CancellationSignal,callback:LayoutResultCallback,extras:android.os.Bundle?){
 if(cancel.isCanceled){callback.onLayoutCancelled();return}
 callback.onLayoutFinished(android.print.PrintDocumentInfo.Builder(file.name).setContentType(android.print.PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).build(),true)
 }
 override fun onWrite(pages:Array<out android.print.PageRange>,destination:ParcelFileDescriptor,cancel:android.os.CancellationSignal,callback:WriteResultCallback){
 if(cancel.isCanceled){callback.onWriteCancelled();return}
 try{ParcelFileDescriptor.AutoCloseOutputStream(destination).use{out->file.inputStream().use{it.copyTo(out)}};callback.onWriteFinished(arrayOf(android.print.PageRange.ALL_PAGES))}catch(_:Exception){callback.onWriteFailed("Unable to read document")}
 }
 },null)
 }
 fun generate(c:ReportConfig){if(state.busy)return;state.busy=true;state.message="";state.result=null;state.preview=false
 scope.launch{try{
 val snapshot=withContext(Dispatchers.IO){
 val local=if(c.local)dao.snapshot().records.filter{displayMetricId(it.metric) in permittedIds} else emptyList()
 val systemSnapshot=if(c.system && connected)loadHealth(ctx,catalog) else HealthSnapshot()
 val current=systemSnapshot.rows
 val zone=ZoneId.systemDefault()
 val a=c.from.atStartOfDay(zone).toInstant().toEpochMilli();val b=c.to.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli()
 val older=mutableListOf<Reading>();var coverage=""
 if(c.system && connected){
 val base=systemSnapshot.historyStartMillis?:System.currentTimeMillis()
 if(systemSnapshot.failed || systemSnapshot.historyLimited || !systemSnapshot.granted)coverage="System health: permission/provider coverage may be partial."
 if(a<base){
 all.filter{it.id in systemSnapshot.systemMetrics && (c.ids.isEmpty()||it.id in c.ids)}.forEach{m->
 val range=loadHealthRange(ctx,m,a,b,base);older+=range.rows
 if(!range.complete || (range.coveredStart?:Long.MAX_VALUE)>a)coverage="System health: permission/provider coverage may be partial."
 }
 }
 }
 val locale=selectedReportLocale(ctx,c)
 reportSnapshot(local+current+older,localizedReportMetrics(ctx,visibleDefinitions,locale),c,zone,locale,coverage).copy(preferredUnits=units)
 }
 if(snapshot.rows.isEmpty()){state.message=label("所选范围内没有记录","所選範圍內沒有記錄","No records in selected range");return@launch}
 val target=withContext(Dispatchers.IO){val d=if(c.retain)state.dir else state.cache;val f=File(d,"${reportAppName(snapshot)}-${LocalDate.now()}-${UUID.randomUUID().toString().take(8)}.${c.kind.ext}");try{generateReport(snapshot,f);f}catch(e:Exception){f.delete();throw e}}
 state.result=target;if(c.retain)state.rememberFile(target,c);state.clean();state.preview=state.config==c;state.message=label("生成完成","生成完成","Generated")
 }catch(e:CancellationException){throw e}
 catch(e:ReportPngMemoryLimit){state.message=label("无法为 {count} 个指标分配足够的图片内存，请减少指标或改用 PDF。","無法為 {count} 個指標分配足夠的圖片記憶體，請減少指標或改用 PDF。","Not enough image memory for {count} metrics. Select fewer metrics or use PDF.").replace("{count}",e.actual.toString())}
 catch(e:ReportFormatLimit){state.message=label("超出 Excel 文件限制，请改用 CSV 或 JSON","超出 Excel 檔案限制，請改用 CSV 或 JSON","Excel format limit exceeded. Choose CSV or JSON.")}catch(_:java.io.IOException){state.message=label("写入文件失败，请检查可用存储空间和文件权限。","寫入檔案失敗，請檢查可用儲存空間和檔案權限。","Could not write the file. Check available storage and file permissions.")}catch(_:Exception){state.message=label("无法生成，请检查数据范围与格式设置","無法生成，請檢查資料範圍與格式設定","Cannot generate. Check the selected range and format.")}finally{state.busy=false}}
 }
 Column(frame,verticalArrangement=Arrangement.spacedBy(8.dp)){
 if(cfg!=null){
 Row(Modifier.fillMaxWidth(),verticalAlignment=androidx.compose.ui.Alignment.CenterVertically){
 TextButton(onClick={state.config=null;state.editingPreset=null;state.preview=false}){Text(label("返回","返回","Back"))}
 Text(if(cfg.kind==ReportKind.MARKDOWN)"Markdown"else cfg.kind.name,Modifier.weight(1f),style=MaterialTheme.typography.titleLarge,fontWeight=FontWeight.Bold)
 Button(onClick={generate(cfg)},enabled=!state.busy && !cfg.to.isBefore(cfg.from) && (cfg.local || cfg.system)){Text(if(state.busy)label("生成中…","生成中…","Generating…")else label("生成","產生","Generate"))}
 }
 if(state.busy)LinearProgressIndicator(Modifier.fillMaxWidth())
 if(state.message.isNotBlank())Row(Modifier.fillMaxWidth(),verticalAlignment=androidx.compose.ui.Alignment.CenterVertically){
 Text(state.message,Modifier.weight(1f))
 if(!state.busy && state.result!=null && !state.preview)TextButton(onClick={state.preview=true}){Text(label("预览","預覽","Preview"))}
 }
 }
 Column(Modifier.weight(1f).verticalScroll(if(cfg==null)state.homeScroll else state.configScroll),verticalArrangement=Arrangement.spacedBy(12.dp)){
 Spacer(Modifier.height(8.dp))
 if(cfg==null){
 Text(label("导出","匯出","Export"),style=MaterialTheme.typography.headlineLarge,fontWeight=FontWeight.Bold,color=MaterialTheme.colorScheme.onSurface)
 Text(label("数据只在设备上处理。选择报告格式。","資料只在裝置上處理。選擇報告格式。","Data is processed on this device. Choose a report format."),color=MaterialTheme.colorScheme.onSurfaceVariant)
 header(label("常用模板","常用範本","Presets"))
 val today=LocalDate.now()
 listOf(label("就医报告","就醫報告","Medical report") to ReportConfig(ReportKind.PDF,today.minusMonths(6),today,range="sixMonths"),
 label("AI 分析资料","AI 分析資料","AI analysis notes") to ReportConfig(ReportKind.MARKDOWN,today.minusYears(1),today,range="year"),
 label("年度健康记录","年度健康記錄","Annual health record") to ReportConfig(ReportKind.PDF,today.withDayOfYear(1),today,range="thisYear"),
 label("体检数据比较","體檢資料比較","Checkup comparison") to ReportConfig(ReportKind.XLSX,LocalDate.of(1900,1,1),today,wide=true,range="all")).forEachIndexed{idx,(name,c)-> val icon=when(idx){0->Icons.Default.Favorite to Color(0xffc23838);1->Icons.Default.Star to Color(0xff8153b6);2->Icons.Default.List to Color(0xff278052);else->Icons.Default.List to Color(0xff2376be)};Card(Modifier.fillMaxWidth().clickable{state.openConfig(c)},colors=surfaceColor()){ReportListRow(name,c.kind.ext.uppercase(),icon)}}
 if(state.presets.isNotEmpty()){
 header(label("我的模板","我的範本","My presets"))
 state.presets.forEachIndexed{index,(name,c)->Card(Modifier.fillMaxWidth(),colors=surfaceColor()){
 Column(Modifier.padding(10.dp)){
 ReportListRow(name,c.kind.ext.uppercase(),formatIcon(c.kind),modifier=Modifier.clickable{state.openConfig(c)})
 Row(Modifier.horizontalScroll(rememberScrollState())){
 TextButton(onClick={state.openConfig(c,name)}){Text(label("编辑","編輯","Edit"))}
 TextButton(onClick={state.duplicatePreset(name)},enabled=state.presets.size<20){Text(label("复制","複製","Duplicate"))}
 TextButton(onClick={deletePreset=name}){Text(label("删除","刪除","Delete"))}
 TextButton(onClick={state.movePreset(name,-1)},enabled=index>0){Text("↑")}
 TextButton(onClick={state.movePreset(name,1)},enabled=index<state.presets.lastIndex){Text("↓")}
 }
 }
 }}
 }
 header(label("文件格式","檔案格式","Formats"))
 ReportKind.entries.forEach{kind->
 val purpose=when(kind){
 ReportKind.PDF->label("就医、打印和阅读","就醫、列印和閱讀","Medical visits, printing and reading")
 ReportKind.MARKDOWN->label("分析、笔记和纯文本","分析、筆記和純文字","Analysis, notes and plain text")
 ReportKind.CSV->label("电子表格和数据分析","試算表和資料分析","Spreadsheets and data analysis")
 ReportKind.XLSX->label("电子表格和指标比较","試算表和指標比較","Spreadsheets and metric comparison")
 ReportKind.JSON->label("结构化数据","結構化資料","Structured data")
 ReportKind.PNG->label("可分享的健康卡片","可分享的健康卡片","Shareable health cards")
 }
 Card(Modifier.fillMaxWidth().clickable{state.openConfig(ReportConfig(kind,range="sixMonths"))},colors=surfaceColor()){ReportListRow(if(kind==ReportKind.MARKDOWN)"Markdown"else kind.name,"."+kind.ext+" · "+purpose,formatIcon(kind))}
 }
 if(state.history.isNotEmpty()){
 header(label("最近导出","最近匯出","Recent exports"))
 state.history.forEach{file->Card(Modifier.fillMaxWidth(),colors=surfaceColor()){Column(Modifier.padding(10.dp)){Text(file.name);if(file.isDirectory)Text(label("{n} 张图片","{n} 張圖片","{n} images").replace("{n}",reportOutputFiles(file).size.toString()));Row{TextButton(onClick={state.result=file;state.preview=true}){Text(label("预览","預覽","Preview"))};TextButton(onClick={share(file)}){Text(label("分享","分享","Share"))};TextButton(onClick={state.removeFile(file)}){Text(label("删除","刪除","Delete"))}}
 Row(Modifier.horizontalScroll(rememberScrollState())){TextButton(onClick={saveFile(file)}){Text(label("保存","儲存","Save"))};TextButton(onClick={renameText=TextFieldValue(file.nameWithoutExtension);renameFile=file}){Text(label("重命名","重新命名","Rename"))};state.originalConfig(file)?.let{original->TextButton(onClick={state.openConfig(original,resolved=false)}){Text(label("重新生成","重新產生","Regenerate"))}}}
 }}}
 }
 }else{
 fun update(c:ReportConfig){state.config=c}
 header(label("日期范围","日期範圍","Date range"));val now=LocalDate.now()
 val shortcuts=listOf(label("今天","今天","Today") to "today",label("近7天","近7天","Last 7 days") to "week",label("近30天","近30天","Last 30 days") to "month",label("近3个月","近3個月","Last 3 months") to "threeMonths",label("近6个月","近6個月","Last 6 months") to "sixMonths",label("近12个月","近12個月","Last 12 months") to "year",label("本月","本月","This month") to "thisMonth",label("今年","今年","This year") to "thisYear",label("全部","全部","All time") to "all")
 shortcuts.chunked(3).forEach{chunk->Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(4.dp)){chunk.forEach{(name,range)->FilterChip(cfg.range==range,{update(cfg.copy(range=range).resolved(now))},{Text(name)})}}}

 @Composable fun date(value:LocalDate,onDate:(LocalDate)->Unit){TextButton(onClick={DatePickerDialog(ctx,{_,y,m,d->onDate(LocalDate.of(y,m+1,d))},value.year,value.monthValue-1,value.dayOfMonth).show()}){Text(value.toString())}}
 Row{date(cfg.from){update(cfg.copy(from=it,range="custom"))};Text("–");date(cfg.to){update(cfg.copy(to=it,range="custom"))}}
 header(label("指标","指標","Metrics"))
 Row{TextButton(onClick={update(cfg.copy(ids=emptySet()))}){Text(label("全部","全部","All"))};TextButton(onClick={if(pins.isNotEmpty())update(cfg.copy(ids=pins))}){Text(label("置顶","置頂","Pinned"))}}
 OutlinedTextField(state.search,{state.search=it},label={Text(label("搜索指标","搜尋指標","Search metrics"))},modifier=Modifier.fillMaxWidth(),singleLine=true)
 val localIDs by produceState(emptySet<String>(),manual){value=withContext(Dispatchers.Default){manual.mapTo(mutableSetOf()){displayMetricId(it.metric)}}}
 val eligible=visibleDefinitions.filter{it.id !in legacyGlucoseIds && (it.availableLocally || (connected && it.id in health.systemMetrics) || it.id in localIDs)}
 val visible=eligible.filter{it.search.contains(state.search.text,true)}
 TextButton(onClick={scope.launch{val ids=withContext(Dispatchers.Default){reportSnapshot(manual.filter{displayMetricId(it.metric) in permittedIds}+(if(connected)health.rows else emptyList()),visibleDefinitions,cfg.copy(ids=emptySet())).metrics.map{it.id}.toSet()};if(ids.isNotEmpty()&&state.config==cfg)update(cfg.copy(ids=ids))}},enabled=!cfg.to.isBefore(cfg.from)){Text(label("当前有数据的指标","目前有資料的指標","Metrics with available data"))}
 visible.groupBy{it.group}.forEach{(group,ms)->var open by remember(group){mutableStateOf(false)};TextButton(onClick={open=!open},colors=ButtonDefaults.textButtonColors(contentColor=MaterialTheme.colorScheme.onSurface)){Text("$group (${ms.size})")};if(open || state.search.text.isNotBlank()){ms.forEach{m->Row{Checkbox(cfg.ids.isEmpty()||m.id in cfg.ids,{on->val current=if(cfg.ids.isEmpty())eligible.map{it.id}.toSet()else cfg.ids;val next=if(on)current+m.id else current-m.id;if(next.isNotEmpty())update(cfg.copy(ids=next))});MetricName(m,Modifier.padding(top=12.dp))}}}}
 header(label("数据来源","資料來源","Data sources"))
 ReportToggle(label("本地记录","本機記錄","Local records"),cfg.local){update(cfg.copy(local=it))}
 if(connected)ReportToggle(label("系统健康数据","系統健康資料","System health data"),cfg.system){if(it)confirmSystem=true else update(cfg.copy(system=false))}
 header(label("选项","選項","Options"))
 Row(Modifier.horizontalScroll(rememberScrollState())){listOf("" to label("跟随应用","跟隨應用","App language"),"zh-Hans" to "简体中文","zh-Hant" to "繁體中文","en" to "English","ja" to "日本語","ko" to "한국어","de" to "Deutsch","fr" to "Français","es" to "Español","it" to "Italiano").forEach{(locale,title)->FilterChip(cfg.locale==locale,{update(cfg.copy(locale=locale))},{Text(title)})}}
 ReportToggle(label("包含备注","包含備註","Include notes"),cfg.notes){update(cfg.copy(notes=it))}
 ReportToggle(label("保留最近文件","保留最近檔案","Keep recent files"),cfg.retain){update(cfg.copy(retain=it))}
 if(cfg.kind==ReportKind.PDF || cfg.kind==ReportKind.PNG){ReportToggle(label("趋势","趨勢","Trends"),cfg.trend){update(cfg.copy(trend=it))}}
 if(cfg.kind==ReportKind.CSV)ReportToggle(label("宽表","寬表","Wide table"),cfg.wide){update(cfg.copy(wide=it))}
 if((cfg.kind==ReportKind.CSV && cfg.wide)||cfg.kind==ReportKind.XLSX){Row(Modifier.horizontalScroll(rememberScrollState())){listOf("exact" to label("精确时间","精確時間","Exact time"),"day" to label("按日","按日","Daily"),"week" to label("按周","按週","Weekly"),"month" to label("按月","按月","Monthly")).forEach{(interval,title)->FilterChip(cfg.wideInterval==interval,{update(cfg.copy(wideInterval=interval))},{Text(title)})}}}
 if(cfg.kind==ReportKind.PDF)Row{listOf("A4","Letter").forEach{paper->FilterChip(cfg.paper==paper,{update(cfg.copy(paper=paper))},{Text(paper)})}}
 if(cfg.kind in listOf(ReportKind.PDF,ReportKind.MARKDOWN,ReportKind.PNG)){Row(Modifier.horizontalScroll(rememberScrollState())){listOf("raw" to label("原始单位","原始單位","Original"),"display" to label("显示单位","顯示單位","Display"),"standard" to label("标准单位","標準單位","Standard")).forEach{(mode,title)->FilterChip(selected=cfg.unitMode==mode,onClick={update(cfg.copy(unitMode=mode))},label={Text(title)})}}}
 if(cfg.kind==ReportKind.PDF)ReportToggle(label("高频数据摘要","高頻資料摘要","High-frequency summaries"),cfg.compact){update(cfg.copy(compact=it))}
 if(cfg.kind==ReportKind.PDF){ReportToggle(label("统计","統計","Statistics"),cfg.statistics){update(cfg.copy(statistics=it))}}
 if(cfg.kind==ReportKind.PNG){Text(label("仅总览和趋势","僅總覽與趨勢","Overview & trends only"),style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant);ReportToggle(label("深色","深色","Dark"),cfg.dark){update(cfg.copy(dark=it))};ReportToggle(label("正方形","正方形","Square"),cfg.square){update(cfg.copy(square=it))}}
 if(cfg.kind==ReportKind.MARKDOWN){var pf by remember{mutableStateOf(TextFieldValue(cfg.prompt))};OutlinedTextField(pf,{pf=it;update(cfg.copy(prompt=it.text))},label={Text(label("可选分析提示","可選分析提示","Optional analysis prompt"))})}
 val estimate by produceState<Pair<Int,Int>?>(null,cfg,manual,health.rows,connected){value=null;value=withContext(Dispatchers.Default){
 if(cfg.to.isBefore(cfg.from))null else {
  val zone=ZoneId.systemDefault();val start=cfg.from.atStartOfDay(zone).toInstant().toEpochMilli();val end=cfg.to.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli()
  val ids=all.mapTo(mutableSetOf()){it.id};val seen=mutableSetOf<String>();var count=0
  sequenceOf(if(cfg.local)manual else emptyList(),if(cfg.system&&connected)health.rows else emptyList()).flatten().forEach{r->
   val id=displayMetricId(r.metric);if(r.time in start until end && id in ids && (cfg.ids.isEmpty()||id in cfg.ids)){seen.add(id);count++}
  };seen.size to count
 }
 }}
 Text((estimate?.let{"${it.first} · ${it.second} "}?:"… ")+label("条记录（当前可用）","筆記錄（目前可用）","records currently available"))
 TextButton(onClick={presetName=TextFieldValue(state.editingPreset.orEmpty());presetDialog=true}){Text(label("保存为模板","儲存為範本","Save preset"))}
 }
 if(cfg==null && state.busy)LinearProgressIndicator(Modifier.fillMaxWidth())
 if(cfg==null && state.message.isNotBlank())Row{Text(state.message,Modifier.weight(1f));if(!state.busy && state.result!=null && !state.preview)TextButton(onClick={state.preview=true}){Text(label("预览","預覽","Preview"))}}
 Spacer(Modifier.height(24.dp))
 }
 }
 renameFile?.let{file->AlertDialog(onDismissRequest={renameFile=null},title={Text(label("重命名","重新命名","Rename"))},text={OutlinedTextField(renameText,{renameText=it},singleLine=true)},confirmButton={TextButton(onClick={
 val base=renameText.text.trim().map{if(it=='/' || it=='\\' || it.isISOControl())'_' else it}.joinToString("").take(100);if(base.isNotBlank() && base!="." && base!=".."){
 val new=File(file.parentFile,base+"."+file.extension)
 if(!new.exists() && file.renameTo(new)){state.originalConfig(file)?.let{state.rememberFile(new,it)};state.removeFile(file)}
 };renameFile=null
 },enabled=renameText.text.isNotBlank()){Text(label("保存","儲存","Save"))}},dismissButton={TextButton(onClick={renameFile=null}){Text(label("取消","取消","Cancel"))}})}
 deletePreset?.let{name->AlertDialog(onDismissRequest={deletePreset=null},title={Text(label("删除模板","刪除範本","Delete preset"))},text={Text(name)},confirmButton={TextButton(onClick={state.removePreset(name);deletePreset=null}){Text(label("删除","刪除","Delete"))}},dismissButton={TextButton(onClick={deletePreset=null}){Text(label("取消","取消","Cancel"))}})}
 if(confirmSystem && cfg!=null)AlertDialog(onDismissRequest={confirmSystem=false},title={Text(label("包含系统健康数据？","包含系統健康資料？","Include system health data?"))},text={Text(label("导出文件可能包含敏感健康记录。仅为本次导出启用；分享前请核对。","匯出檔案可能包含敏感健康記錄。僅為本次匯出啟用；分享前請核對。","The export may contain sensitive health records. Enable for this export only; review before sharing."))},confirmButton={TextButton(onClick={state.config=cfg.copy(system=true);confirmSystem=false}){Text(label("包含","包含","Include"))}},dismissButton={TextButton(onClick={confirmSystem=false}){Text(label("取消","取消","Cancel"))}})
 if(presetDialog && cfg!=null)AlertDialog(onDismissRequest={presetDialog=false},title={Text(label("保存模板","儲存範本","Save preset"))},text={OutlinedTextField(presetName,{presetName=it},singleLine=true)},confirmButton={TextButton(onClick={val name=presetName.text.trim();val editing=state.editingPreset;val success=if(editing==null)state.savePreset(name,cfg.copy(system=false))else state.editPreset(editing,name,cfg.copy(system=false));if(success){state.editingPreset=name;presetName=TextFieldValue();presetDialog=false}},enabled=presetName.text.isNotBlank() && state.presets.none{it.first==presetName.text.trim() && it.first!=state.editingPreset} && (state.editingPreset!=null || state.presets.size<20)){Text(label("保存","儲存","Save"))}},dismissButton={TextButton(onClick={presetDialog=false}){Text(label("取消","取消","Cancel"))}})
 if(state.preview && state.result!=null){val file=state.result!!;AlertDialog(onDismissRequest={state.preview=false},title={Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceBetween){Text(file.name,Modifier.weight(1f));TextButton(onClick={state.preview=false}){Text(label("关闭","關閉","Close"))}}},text={Column(Modifier.verticalScroll(rememberScrollState())){ReportGroupPreview(file);Text("${reportOutputFiles(file).sumOf{it.length()}} bytes");if(file.extension=="pdf")TextButton(onClick={printPdf(file)}){Text(label("打印","列印","Print"))}}},confirmButton={TextButton(onClick={share(file)}){Text(if(file.isDirectory)label("分享全部","分享全部","Share all")else label("分享","分享","Share"))}},dismissButton={TextButton(onClick={saveFile(file)}){Text(if(file.isDirectory)label("保存全部","儲存全部","Save all")else label("保存","儲存","Save"))}})}
}
@Composable private fun ReportToggle(label:String,value:Boolean,change:(Boolean)->Unit){ListItem(headlineContent={Text(label)},trailingContent={Switch(value,change)})}
@Composable private fun ReportGroupPreview(file:File){
 val files=remember(file){reportOutputFiles(file)}
 var page by remember(file){mutableIntStateOf(0)}
 if(files.size>1){Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceBetween){
  TextButton(onClick={page--},enabled=page>0){Text("‹")};Text("${page+1}/${files.size}",Modifier.padding(top=12.dp));TextButton(onClick={page++},enabled=page+1<files.size){Text("›")}
 }}
 files.getOrNull(page)?.let{part->key(part){ReportFilePreview(part)}}
}
@Composable private fun ReportFilePreview(file:File){
 if(file.extension=="pdf"){
 val count by produceState(0,file){value=withContext(Dispatchers.IO){runCatching{ParcelFileDescriptor.open(file,ParcelFileDescriptor.MODE_READ_ONLY).use{fd->PdfRenderer(fd).use{it.pageCount}}}.getOrDefault(0)}}
 var page by remember(file){mutableIntStateOf(0)}
 val image by produceState<Bitmap?>(null,file,page){value=null;value=withContext(Dispatchers.IO){runCatching{ParcelFileDescriptor.open(file,ParcelFileDescriptor.MODE_READ_ONLY).use{fd->PdfRenderer(fd).use{r->r.openPage(page).use{p->Bitmap.createBitmap(p.width*2,p.height*2,Bitmap.Config.ARGB_8888).also{it.eraseColor(android.graphics.Color.WHITE);p.render(it,null,null,PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)}}}}}.getOrNull()}}
 image?.let{Image(it.asImageBitmap(),null,Modifier.fillMaxWidth())}?:LinearProgressIndicator(Modifier.fillMaxWidth())
 if(count>1)Row{TextButton(onClick={page--},enabled=page>0){Text("‹")};Text("${page+1}/$count",Modifier.padding(top=12.dp));TextButton(onClick={page++},enabled=page+1<count){Text("›")}}
 }else if(file.extension=="png"){
 val image by produceState<Bitmap?>(null,file){value=withContext(Dispatchers.IO){android.graphics.BitmapFactory.decodeFile(file.path,android.graphics.BitmapFactory.Options().apply{inSampleSize=2})}}
 image?.let{Image(it.asImageBitmap(),null,Modifier.fillMaxWidth())}?:LinearProgressIndicator(Modifier.fillMaxWidth())
 }else if(file.extension=="xlsx"){
 val summary by produceState("",file){value=withContext(Dispatchers.IO){runCatching{java.util.zip.ZipFile(file).use{z->z.getInputStream(z.getEntry("xl/worksheets/sheet1.xml")).use{input->
 val parser=android.util.Xml.newPullParser();parser.setInput(input,"UTF-8");val lines=mutableListOf<String>();val cells=mutableListOf<String>()
 while(parser.eventType!=org.xmlpull.v1.XmlPullParser.END_DOCUMENT && lines.size<16){
 if(parser.eventType==org.xmlpull.v1.XmlPullParser.START_TAG && parser.name in listOf("t","v"))cells.add(parser.nextText())
 if(parser.eventType==org.xmlpull.v1.XmlPullParser.END_TAG && parser.name=="row"){lines.add(cells.joinToString(" · "));cells.clear()};parser.next()
 };lines.joinToString("\n")
 }}}.getOrDefault("")}}
 Text(summary)
 }else {val excerpt by produceState("",file){value=withContext(Dispatchers.IO){file.inputStream().bufferedReader().use{val b=CharArray(6000);val n=it.read(b);if(n<0)"" else String(b,0,n)}}};Text(excerpt)}
}
