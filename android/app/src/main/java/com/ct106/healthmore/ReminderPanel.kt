package com.ct106.healthmore

import android.Manifest
import android.app.DatePickerDialog
import android.app.TimePickerDialog
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.compose.ui.platform.LocalLifecycleOwner
import java.time.*
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.time.format.TextStyle
import java.util.Locale

private fun LocalDate.human()=format(DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM))
private fun LocalTime.human()=format(DateTimeFormatter.ofLocalizedTime(FormatStyle.SHORT))
private fun LocalDateTime.human()=format(DateTimeFormatter.ofLocalizedDateTime(FormatStyle.MEDIUM,FormatStyle.SHORT))
@Composable private fun repeatText(repeat:ReminderRepeat)=stringResource(when(repeat){
    ReminderRepeat.ONCE->R.string.reminder_once
    ReminderRepeat.DAILY->R.string.reminder_daily
    ReminderRepeat.WEEKLY->R.string.reminder_weekly
    ReminderRepeat.MONTHLY->R.string.reminder_monthly
})
@Composable private fun scheduleText(r:RecordReminder):String {
    val repeat=repeatText(r.repeat)
    val period=when(r.repeat){
        ReminderRepeat.ONCE->r.date.human()
        ReminderRepeat.DAILY->stringResource(R.string.reminder_every_days,r.interval)
        ReminderRepeat.WEEKLY->stringResource(R.string.reminder_every_weeks,r.interval)+" · "+r.weekdays.sorted().joinToString(", "){DayOfWeek.of(it).getDisplayName(TextStyle.SHORT,Locale.getDefault())}
        ReminderRepeat.MONTHLY->stringResource(R.string.reminder_every_months,r.interval)+" · "+stringResource(R.string.reminder_day_number,r.monthDay)
    }
    return if(r.repeat==ReminderRepeat.ONCE)"$repeat · $period · "+r.time.human() else "$period · "+r.time.human()
}
@Composable internal fun ReminderPanel(metric:Metric,systemOnly:Boolean){
    val context=LocalContext.current
    var rows by remember(metric.id){mutableStateOf(RecordReminders.all(context).filter{it.metricId==metric.id})}
    var edit by remember(metric.id){mutableStateOf<RecordReminder?>(null)}
    var deleting by remember{mutableStateOf<RecordReminder?>(null)}
    var revision by remember{mutableIntStateOf(0)}
    var failed by remember{mutableStateOf(false)}
    fun reload(){try{rows=RecordReminders.reconcile(context).filter{it.metricId==metric.id};revision++;failed=false}catch(_:Exception){failed=true}}
    val requestPermission=rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()){reload()}
    val owner=LocalLifecycleOwner.current
    DisposableEffect(owner,context){
        val observer=LifecycleEventObserver{_,event->if(event==Lifecycle.Event.ON_RESUME)reload()}
        owner.lifecycle.addObserver(observer)
        onDispose{owner.lifecycle.removeObserver(observer)}
    }
    fun save(r:RecordReminder):Boolean {
        return try {
            rows=RecordReminders.save(context,r).filter{it.metricId==metric.id};revision++;failed=false
            if(r.enabled && Build.VERSION.SDK_INT>=33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)!=android.content.pm.PackageManager.PERMISSION_GRANTED)requestPermission.launch(Manifest.permission.POST_NOTIFICATIONS)
            true
        }catch(_:Exception){failed=true;false}
    }
    val allowed=remember(revision){RecordReminders.notificationsAllowed(context)}
    val exact=remember(revision){RecordReminders.exactAllowed(context)}
    Column(Modifier.fillMaxWidth().padding(horizontal=12.dp),verticalArrangement=Arrangement.spacedBy(12.dp)){
        MetricName(metric,style=MaterialTheme.typography.titleMedium,color=MaterialTheme.colorScheme.onSurfaceVariant)
        if(!allowed){
            Text(stringResource(R.string.reminder_notifications_disabled),color=MaterialTheme.colorScheme.onSurfaceVariant)
            OutlinedButton(onClick={
                // Settings remains useful after permanent runtime permission denial.
                runCatching{context.startActivity(RecordReminders.notificationSettings(context))}.onFailure{failed=true}
            }){Text(stringResource(R.string.reminder_notification_settings))}
        }else if(!exact){
            Text(stringResource(R.string.reminder_approximate),color=MaterialTheme.colorScheme.onSurfaceVariant)
            OutlinedButton(onClick={runCatching{context.startActivity(RecordReminders.exactSettings(context))}.onFailure{failed=true}}){Text(stringResource(R.string.reminder_exact_settings))}
        }
        if(failed)Text(stringResource(R.string.reminder_failed),color=MaterialTheme.colorScheme.error)
        if(rows.isEmpty())Text(stringResource(R.string.reminder_empty),color=MaterialTheme.colorScheme.onSurfaceVariant)
        for(r in rows.sortedWith(compareBy<RecordReminder>{!it.enabled}.thenBy{it.scheduledAt?:Long.MAX_VALUE}.thenBy{it.time})){
            key(r.id){
                Card(colors=surfaceColor()){
                    Column(Modifier.padding(14.dp),verticalArrangement=Arrangement.spacedBy(7.dp)){
                        Row(verticalAlignment=Alignment.CenterVertically){
                            Column(Modifier.weight(1f).clickable{edit=r}){
                                Text(scheduleText(r),fontWeight=androidx.compose.ui.text.font.FontWeight.SemiBold)
                                val status=RecordReminders.status(context,r)
                                Text(stringResource(when(status){
                                    ReminderDelivery.EXACT->R.string.reminder_enabled
                                    ReminderDelivery.APPROXIMATE->R.string.reminder_delayed
                                    ReminderDelivery.BLOCKED->R.string.reminder_blocked
                                    ReminderDelivery.PAUSED->R.string.reminder_paused
                                    ReminderDelivery.EXPIRED->R.string.reminder_expired
                                    ReminderDelivery.COMPLETED->R.string.reminder_completed
                                    ReminderDelivery.ERROR->R.string.reminder_failed
                                }),color=MaterialTheme.colorScheme.onSurfaceVariant,style=MaterialTheme.typography.bodySmall)
                                r.scheduledAt?.let{at->Text(stringResource(R.string.reminder_next,Instant.ofEpochMilli(at).atZone(ZoneId.systemDefault()).toLocalDateTime().human()),style=MaterialTheme.typography.bodySmall)}
                                if(r.message.isNotBlank())Text(r.message,style=MaterialTheme.typography.bodySmall,maxLines=2)
                            }
                            val toggleLabel=stringResource(if(r.enabled)R.string.reminder_pause_action else R.string.reminder_enable_action)
                            Switch(checked=r.enabled,modifier=Modifier.semantics{contentDescription=toggleLabel},onCheckedChange={enabled->
                                val updated=r.copy(enabled=enabled,scheduledAt=null)
                                if(enabled && updated.next(Instant.now(),ZoneId.systemDefault())==null)edit=updated
                                else save(updated)
                            })
                        }
                        Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.End){
                            IconButton(onClick={edit=r}){Icon(Icons.Default.Edit,stringResource(R.string.reminder_edit))}
                            IconButton(onClick={deleting=r}){Icon(Icons.Default.Delete,stringResource(R.string.reminder_delete))}
                        }
                    }
                }
            }
        }
        Button(onClick={
            val next=LocalDateTime.now().plusMinutes(5).withSecond(0).withNano(0)
            edit=RecordReminder(metricId=metric.id,systemOnly=systemOnly,date=next.toLocalDate(),time=next.toLocalTime(),metricLabel=metric.title)
        },modifier=Modifier.fillMaxWidth()){Icon(Icons.Default.Add,null);Spacer(Modifier.width(8.dp));Text(stringResource(R.string.reminder_add))}
    }
    edit?.let{r->ReminderEditor(r,onDismiss={edit=null},onSave={if(save(it))edit=null})}
    deleting?.let{r->AlertDialog(onDismissRequest={deleting=null},title={Text(stringResource(R.string.reminder_delete_confirm))},
        confirmButton={TextButton(onClick={try{rows=RecordReminders.delete(context,r.id).filter{it.metricId==metric.id};revision++;failed=false}catch(_:Exception){failed=true};deleting=null}){Text(stringResource(R.string.reminder_delete),color=MaterialTheme.colorScheme.error)}},
        dismissButton={TextButton(onClick={deleting=null}){Text(stringResource(R.string.reminder_cancel))}})}
}

@Composable private fun ReminderEditor(original:RecordReminder,onDismiss:()->Unit,onSave:(RecordReminder)->Unit){
    val context=LocalContext.current
    var date by remember(original.id){mutableStateOf(original.date)}
    var time by remember(original.id){mutableStateOf(original.time)}
    var repeating by remember(original.id){mutableStateOf(original.repeat)}
    var interval by remember(original.id){mutableStateOf(TextFieldValue(original.interval.toString()))}
    var weekdays by remember(original.id){mutableStateOf(original.weekdays)}
    var monthDay by remember(original.id){mutableStateOf(TextFieldValue(original.monthDay.toString()))}
    var end by remember(original.id){mutableStateOf(original.end)}
    var message by remember(original.id){mutableStateOf(TextFieldValue(original.message))}
    var enabled by remember(original.id){mutableStateOf(original.enabled)}
    var invalid by remember{mutableStateOf(false)}
    fun chooseDate(old:LocalDate,update:(LocalDate)->Unit){
        DatePickerDialog(context,{_,y,m,d->update(LocalDate.of(y,m+1,d))},old.year,old.monthValue-1,old.dayOfMonth).show()
    }
    fun chooseTime(old:LocalTime,update:(LocalTime)->Unit){
        TimePickerDialog(context,{_,h,m->update(LocalTime.of(h,m))},old.hour,old.minute,android.text.format.DateFormat.is24HourFormat(context)).show()
    }
    fun draft():RecordReminder? {
        val every=if(repeating==ReminderRepeat.ONCE)1 else interval.text.toIntOrNull()?.takeIf{it in 1..365}?:return null
        val day=if(repeating==ReminderRepeat.MONTHLY)monthDay.text.toIntOrNull()?.takeIf{it in 1..31}?:return null else date.dayOfMonth
        if(repeating==ReminderRepeat.WEEKLY && weekdays.isEmpty())return null
        val until=if(repeating==ReminderRepeat.ONCE)null else end
        if(until!=null && until<date.atTime(time))return null
        if(message.text.length>240)return null
        val changed=date!=original.date || time!=original.time || repeating!=original.repeat || every!=original.interval || weekdays!=original.weekdays || day!=original.monthDay
        val r=original.copy(date=date,time=time,repeat=repeating,interval=every,weekdays=weekdays,monthDay=day,end=until,message=message.text.trim(),enabled=enabled,scheduledAt=null,scheduledExactly=null,lastFiredLocal=if(changed)null else original.lastFiredLocal)
        // Even a disabled once-only reminder must not be created in the past.
        if(r.copy(enabled=true).next(Instant.now(),ZoneId.systemDefault())==null)return null
        return r
    }
    AlertDialog(onDismissRequest=onDismiss,title={Text(stringResource(R.string.reminder_edit_title))},
        text={
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(10.dp)){
                Text(stringResource(R.string.reminder_repeat))
                ReminderRepeat.entries.forEach{choice->
                    Row(Modifier.fillMaxWidth().clickable{repeating=choice},verticalAlignment=Alignment.CenterVertically){
                        RadioButton(selected=repeating==choice,onClick={repeating=choice});Text(repeatText(choice))
                    }
                }
                OutlinedButton(onClick={chooseDate(date){date=it}},modifier=Modifier.fillMaxWidth()){Text(stringResource(R.string.reminder_start,date.human()))}
                OutlinedButton(onClick={chooseTime(time){time=it}},modifier=Modifier.fillMaxWidth()){Text(stringResource(R.string.reminder_time,time.human()))}
                if(repeating!=ReminderRepeat.ONCE){
                    OutlinedTextField(value=interval,onValueChange={interval=it},singleLine=true,label={Text(stringResource(R.string.reminder_interval))},
                        keyboardOptions=androidx.compose.foundation.text.KeyboardOptions(keyboardType=androidx.compose.ui.text.input.KeyboardType.Number))
                    if(repeating==ReminderRepeat.WEEKLY){
                        Text(stringResource(R.string.reminder_weekdays))
                        for(day in DayOfWeek.values())Row(Modifier.fillMaxWidth().clickable{weekdays=if(day.value in weekdays)weekdays-day.value else weekdays+day.value},verticalAlignment=Alignment.CenterVertically){
                            Checkbox(checked=day.value in weekdays,onCheckedChange={weekdays=if(it)weekdays+day.value else weekdays-day.value})
                            Text(day.getDisplayName(TextStyle.FULL,Locale.getDefault()))
                        }
                    }
                    if(repeating==ReminderRepeat.MONTHLY){
                        OutlinedTextField(value=monthDay,onValueChange={monthDay=it},singleLine=true,label={Text(stringResource(R.string.reminder_monthday))},
                            keyboardOptions=androidx.compose.foundation.text.KeyboardOptions(keyboardType=androidx.compose.ui.text.input.KeyboardType.Number))
                        Text(stringResource(R.string.reminder_month_end),style=MaterialTheme.typography.bodySmall)
                    }
                    val endLabel=stringResource(R.string.reminder_end)
                    fun setEnd(on:Boolean){end=if(on)maxOf(LocalDateTime.now(),date.atTime(time)).plusMonths(1) else null}
                    Row(Modifier.fillMaxWidth().clickable{setEnd(end==null)},verticalAlignment=Alignment.CenterVertically){
                        Text(endLabel,Modifier.weight(1f))
                        Switch(checked=end!=null,modifier=Modifier.semantics{contentDescription=endLabel},onCheckedChange={setEnd(it)})
                    }
                    end?.let{e->
                        OutlinedButton(onClick={chooseDate(e.toLocalDate()){end=it.atTime(e.toLocalTime())}},modifier=Modifier.fillMaxWidth()){Text(e.toLocalDate().human())}
                        OutlinedButton(onClick={chooseTime(e.toLocalTime()){end=e.toLocalDate().atTime(it)}},modifier=Modifier.fillMaxWidth()){Text(e.toLocalTime().human())}
                    }
                }
                OutlinedTextField(value=message,onValueChange={message=it},label={Text(stringResource(R.string.reminder_message))},minLines=2,maxLines=4)
                Text(stringResource(R.string.reminder_privacy),style=MaterialTheme.typography.bodySmall)
                Row(verticalAlignment=Alignment.CenterVertically){Text(stringResource(R.string.reminder_enabled),Modifier.weight(1f));Switch(checked=enabled,onCheckedChange={enabled=it})}
                if(invalid)Text(stringResource(R.string.reminder_invalid),color=MaterialTheme.colorScheme.error)
            }
        },confirmButton={TextButton(onClick={val r=draft();if(r==null)invalid=true else onSave(r)}){Text(stringResource(R.string.reminder_save))}},
        dismissButton={TextButton(onClick=onDismiss){Text(stringResource(R.string.reminder_cancel))}})
}
