package com.ct106.healthmore

import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.compose.foundation.Image
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.graphics.drawable.toBitmap
import androidx.health.connect.client.PermissionController
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Separate source-native structured browser; system data remain read-only and
 * are loaded only after the user opens a record category and grants its scope. */
@Composable internal fun StructuredRecordsPanel(frame:Modifier,metrics:List<Metric>,onBack:()->Unit){
    val ctx=LocalContext.current
    val scope=rememberCoroutineScope()
    var kinds by remember{mutableStateOf<List<StructuredKind>>(emptyList())}
    var grants by remember{mutableStateOf<Set<String>>(emptySet())}
    var selectedKind by rememberSaveable{mutableStateOf<StructuredKind?>(null)}
    var selectedEntry by remember{mutableStateOf<StructuredEntry?>(null)}
    var entries by remember{mutableStateOf<List<StructuredEntry>>(emptyList())}
    var page by remember{mutableStateOf<StructuredPage?>(null)}
    var busy by remember{mutableStateOf(false)}
    var failed by remember{mutableStateOf(false)}
    var denied by remember{mutableStateOf(false)}
    var revision by remember{mutableIntStateOf(0)}
    val permission=rememberLauncherForActivityResult(PermissionController.createRequestPermissionResultContract()){granted->
        denied=selectedKind?.permission !in granted
        revision++
    }
    LaunchedEffect(revision){
        kinds=withContext(Dispatchers.IO){availableStructuredKinds(ctx)}
        grants=withContext(Dispatchers.IO){runCatching{structuredPermissions(ctx)}.getOrDefault(emptySet())}
        if(selectedKind !in kinds)selectedKind=null
    }
    suspend fun read(reset:Boolean){
        val kind=selectedKind?:return
        if(busy || kind.permission !in grants)return
        busy=true;failed=false
        try{
            val current=withContext(Dispatchers.IO){loadStructuredPage(ctx,kind,metrics,if(reset)null else page?.next)}
            if(kind==selectedKind){
                entries=((if(reset)emptyList()else entries)+current.entries).distinctBy{it.id}.sortedByDescending{it.start}
                if(!current.available)entries=emptyList()
                page=current
            }
        }catch(e:kotlinx.coroutines.CancellationException){throw e}catch(_:Exception){failed=true}
        finally{busy=false}
    }
    LaunchedEffect(selectedKind,grants){
        entries=emptyList();page=null;failed=false;busy=false
        if(selectedKind?.permission in grants)read(true)
    }
    fun back(){
        when{
            selectedEntry!=null->selectedEntry=null
            selectedKind!=null->{selectedKind=null;denied=false}
            else->onBack()
        }
    }
    BackHandler{back()}
    val description=stringResource(R.string.structured_read_only)
    LazyColumn(frame,verticalArrangement=Arrangement.spacedBy(8.dp),contentPadding=PaddingValues(vertical=12.dp)){
        item{
            Row(verticalAlignment=Alignment.CenterVertically){
                IconButton(onClick={back()}){Icon(Icons.Default.ArrowBack,stringResource(R.string.structured_back))}
                Text(selectedEntry?.title?.takeIf{it.isNotBlank()}?:selectedKind?.let{stringResource(it.title)}?:stringResource(R.string.structured_records),
                    Modifier.weight(1f),style=MaterialTheme.typography.titleLarge,fontWeight=FontWeight.SemiBold)
            }
        }
        val entry=selectedEntry
        val kind=selectedKind
        if(entry!=null){
            item{StructuredOrigin(entry.sourcePackage)}
            item{
                Text(timestamp(entry.start.toEpochMilli()),style=MaterialTheme.typography.titleMedium)
                entry.end?.let{Text(timestamp(it.toEpochMilli()))}
                Text(description,style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant)
            }
            items(entry.fields){field->
                ListItem(headlineContent={Text(field.label)},supportingContent={Text(field.value)},colors=ListItemDefaults.colors(containerColor=MaterialTheme.colorScheme.surface))
                HorizontalDivider()
            }
        }else if(kind==null){
            item{Text(description,style=MaterialTheme.typography.bodyMedium,color=MaterialTheme.colorScheme.onSurfaceVariant)}
            items(kinds,key={it.name}){type->
                ListItem(modifier=Modifier.clickable{selectedKind=type;denied=false},headlineContent={Text(stringResource(type.title))},
                    supportingContent={Text(stringResource(if(type.permission in grants)R.string.structured_authorized else R.string.structured_not_authorized))},
                    leadingContent={MetricSourceMark(MetricSource.SYSTEM,size=18.dp,describe=false)},
                    trailingContent={Icon(Icons.Default.KeyboardArrowRight,null)})
                HorizontalDivider()
            }
            if(kinds.isEmpty())item{Text(stringResource(R.string.structured_unavailable))}
        }else if(kind.permission !in grants){
            item{
                Text(stringResource(R.string.structured_permission_explanation),style=MaterialTheme.typography.bodyMedium)
                if(denied)Text(stringResource(R.string.structured_not_authorized),color=MaterialTheme.colorScheme.error)
                Button(onClick={permission.launch(setOf(kind.permission))}){Text(stringResource(R.string.structured_allow))}
            }
        }else{
            item{
                Text(description,style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant)
                page?.cutoff?.let{Text(stringResource(R.string.native_history_since)+": "+quickRecordDate(it))}
                if(kind==StructuredKind.PLANNED)Text(stringResource(R.string.structured_planned_range),style=MaterialTheme.typography.bodySmall)
            }
            if(page?.available==false)item{Text(stringResource(R.string.structured_unavailable))}
            if(failed)item{Text(stringResource(R.string.native_history_error));HealthTextButton(onClick={scope.launch{read(entries.isEmpty())}}){Text(stringResource(R.string.native_history_retry))}}
            items(entries,key={it.id}){record->
                ListItem(modifier=Modifier.clickable{selectedEntry=record},headlineContent={Text(record.title?.takeIf{it.isNotBlank()}?:stringResource(kind.title))},
                    supportingContent={Column{Text(timestamp(record.start.toEpochMilli()));record.end?.let{Text(timestamp(it.toEpochMilli()))}}},
                    leadingContent={StructuredOrigin(record.sourcePackage,iconOnly=true)},trailingContent={Icon(Icons.Default.KeyboardArrowRight,null)})
                HorizontalDivider()
            }
            if(entries.isEmpty()&&!busy&&!failed)item{Text(stringResource(R.string.structured_no_records))}
            if(busy)item{CircularProgressIndicator(Modifier.size(28.dp))}
            else if(page?.next!=null)item{HealthTextButton(onClick={scope.launch{read(false)}}){Text(stringResource(R.string.native_history_more))}}
        }
    }
}

@Composable private fun StructuredOrigin(origin:String,iconOnly:Boolean=false){
    val context=LocalContext.current
    val pair=remember(origin){
        runCatching{
            val pkg=context.packageManager.getApplicationInfo(origin,0)
            context.packageManager.getApplicationLabel(pkg).toString() to context.packageManager.getApplicationIcon(pkg).toBitmap(64,64).asImageBitmap()
        }.getOrElse{origin.ifBlank{"Health Connect"} to null}
    }
    Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(8.dp)){
        val image=pair.second
        if(image!=null)Image(image,pair.first,Modifier.size(28.dp))
        else Icon(Icons.Default.Info,pair.first,modifier=Modifier.size(28.dp))
        if(!iconOnly)Text(pair.first)
    }
}
