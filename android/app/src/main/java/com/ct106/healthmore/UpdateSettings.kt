package com.ct106.healthmore

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.KeyboardArrowRight
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch

/** No automatic calls: this UI is the only entry point for a manual version check. */
@Composable internal fun UpdateSettingsSection(){
    val context=LocalContext.current
    val current=remember(context){installedVersion(context)}
    val scope=rememberCoroutineScope()
    var checking by remember {mutableStateOf(false)}
    var result by remember {mutableStateOf<UpdateResult?>(null)}
    var launchFailed by remember {mutableStateOf(false)}
    header(stringResource(R.string.update_section))
    Card(colors=surfaceColor(),modifier=Modifier.fillMaxWidth()){
        Column {
            ListItem(modifier=Modifier.clickable(enabled=!checking){
                launchFailed=false;result=null
                if(!UpdateDistribution.direct){launchFailed=!UpdateDistribution.openStore(context)}
                else{
                    checking=true
                    scope.launch {
                        try{result=UpdateDistribution.check(current.first)}
                        finally{checking=false}
                    }
                }
            },leadingContent={Icon(Icons.Default.Info,null)},
                headlineContent={Text(stringResource(R.string.update_check))},
                supportingContent={Text(stringResource(if(UpdateDistribution.direct)R.string.update_direct_description else R.string.update_play_description))},
                trailingContent={if(checking) CircularProgressIndicator(Modifier.size(22.dp),strokeWidth=2.dp) else Icon(Icons.Default.KeyboardArrowRight,null)})
            val message=when(val state=result){
                UpdateResult.Current->stringResource(R.string.update_current)
                is UpdateResult.Error->when(state.failure){
                    UpdateFailure.TIMEOUT->stringResource(R.string.update_timeout)
                    UpdateFailure.HTTP->stringResource(R.string.update_http,state.status?:0)
                    UpdateFailure.REDIRECT,UpdateFailure.INVALID->stringResource(R.string.update_invalid)
                    UpdateFailure.NETWORK,UpdateFailure.UNAVAILABLE->stringResource(R.string.update_network)
                }
                else->null
            }
            val status=if(launchFailed)stringResource(R.string.update_open_failed) else if(checking)stringResource(R.string.update_checking)else message
            status?.let{Text(it,Modifier.padding(start=16.dp,end=16.dp,bottom=12.dp),style=MaterialTheme.typography.bodySmall,color=if(launchFailed||result is UpdateResult.Error)MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurfaceVariant)}
        }
    }
    val available=(result as? UpdateResult.NewVersion)?.info
    if(available!=null && UpdateDistribution.direct){
        AlertDialog(onDismissRequest={result=null},title={Text(stringResource(R.string.update_available,available.versionName))},
            text={Column(Modifier.heightIn(max=340.dp).verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(8.dp)){
                Text(stringResource(R.string.update_version_comparison,current.second,available.versionName))
                if(available.releaseNotes.isNotBlank())Text(available.releaseNotes)
                Text(stringResource(R.string.update_browser_hint),style=MaterialTheme.typography.bodySmall,color=MaterialTheme.colorScheme.onSurfaceVariant)
            }},
            confirmButton={Button(onClick={launchFailed=!UpdateDistribution.openDownload(context,available,current.first);result=null}){Text(stringResource(R.string.update_download))}},
            dismissButton={HealthTextButton(onClick={result=null}){Text(stringResource(R.string.update_cancel))}})
    }
}
