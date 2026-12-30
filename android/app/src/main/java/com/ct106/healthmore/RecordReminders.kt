package com.ct106.healthmore

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import java.time.*
import java.time.temporal.ChronoUnit
import java.time.temporal.TemporalAdjusters
import java.util.UUID
import org.json.JSONArray
import org.json.JSONObject

internal enum class ReminderRepeat { ONCE, DAILY, WEEKLY, MONTHLY }
internal data class RecordReminder(
    val id:String=UUID.randomUUID().toString(),
    val metricId:String,
    val systemOnly:Boolean,
    val date:LocalDate,
    val time:LocalTime,
    val repeat:ReminderRepeat=ReminderRepeat.ONCE,
    val interval:Int=1,
    val weekdays:Set<Int> = setOf(date.dayOfWeek.value),
    val monthDay:Int=date.dayOfMonth,
    val end:LocalDateTime?=null,
    val message:String="",
    val enabled:Boolean=true,
    val scheduledAt:Long?=null,
    val metricLabel:String="",
    val scheduledExactly:Boolean?=null,
    val lastFiredLocal:LocalDateTime?=null
) {
    // Wall-clock schedules follow the current device zone. DST gaps advance
    // to the next legal wall-clock time; overlaps use the earlier occurrence.
    // Monthly dates that do not exist are skipped, including Feb 29 in a non-leap year.
    fun next(after:Instant,zone:ZoneId):Instant? {
        if(!enabled || interval !in 1..365 || monthDay !in 1..31 || weekdays.any{it !in 1..7})return null
        // A clock rollback or time-zone change must not fire the same local
        // scheduled date/time twice. Continue strictly after the last delivery.
        val effectiveAfter=maxOf(after,lastFiredLocal?.atZone(zone)?.toInstant()?:after)
        val local=effectiveAfter.atZone(zone).toLocalDate()
        fun candidate(d:LocalDate):Instant? {
            if(d<date)return null
            val at=d.atTime(time)
            if(end!=null && at>end)return null
            return at.atZone(zone).toInstant().takeIf{it>effectiveAfter}
        }
        return when(repeat){
            ReminderRepeat.ONCE->candidate(date)
            ReminderRepeat.DAILY->{
                val n=(ChronoUnit.DAYS.between(date,local).coerceAtLeast(0)/interval)*interval
                candidate(date.plusDays(n))?:candidate(date.plusDays(n+interval))
            }
            ReminderRepeat.WEEKLY->{
                if(weekdays.isEmpty())return null
                val anchor=date.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))
                val current=local.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))
                val offset=(ChronoUnit.WEEKS.between(anchor,current).coerceAtLeast(0)/interval)*interval
                (0L..1L).flatMap{cycle->
                    val monday=anchor.plusWeeks(offset+cycle*interval)
                    weekdays.sorted().mapNotNull{candidate(monday.plusDays((it-1).toLong()))}
                }.minOrNull()
            }
            ReminderRepeat.MONTHLY->{
                val anchor=YearMonth.from(date)
                val offset=(ChronoUnit.MONTHS.between(anchor,YearMonth.from(local)).coerceAtLeast(0)/interval)*interval
                // Gregorian pattern repeats every 400 years (4,800 months).
                // Stop after a full cycle if the chosen interval can never
                // reach a month containing the requested day.
                var result:Instant?=null
                for(cycle in 0L..4800L){
                    val month=anchor.plusMonths(offset+cycle*interval)
                    if(end!=null && month>YearMonth.from(end))break
                    if(monthDay<=month.lengthOfMonth()){
                        result=candidate(month.atDay(monthDay))
                        if(result!=null)break
                    }
                }
                result
            }
        }
    }
    fun json()=JSONObject().put("id",id).put("metricId",metricId).put("systemOnly",systemOnly)
        .put("date",date.toString()).put("time",time.toString()).put("repeat",repeat.name)
        .put("interval",interval).put("weekdays",JSONArray(weekdays.sorted())).put("monthDay",monthDay)
        .put("end",end?.toString()?:JSONObject.NULL).put("message",message).put("enabled",enabled)
        .put("scheduledAt",scheduledAt?:JSONObject.NULL).put("metricLabel",metricLabel).put("scheduledExactly",scheduledExactly?:JSONObject.NULL).put("lastFiredLocal",lastFiredLocal?.toString()?:JSONObject.NULL)
    companion object {
        fun read(j:JSONObject):RecordReminder=RecordReminder(
            j.getString("id"),j.getString("metricId"),j.getBoolean("systemOnly"),LocalDate.parse(j.getString("date")),
            LocalTime.parse(j.getString("time")),ReminderRepeat.valueOf(j.getString("repeat")),j.getInt("interval"),
            j.getJSONArray("weekdays").let{a->(0 until a.length()).map{a.getInt(it)}.toSet()},j.getInt("monthDay"),
            if(j.isNull("end"))null else LocalDateTime.parse(j.getString("end")),j.optString("message"),j.getBoolean("enabled"),
            if(j.isNull("scheduledAt"))null else j.getLong("scheduledAt"),j.optString("metricLabel"),if(j.isNull("scheduledExactly"))null else j.getBoolean("scheduledExactly"),if(j.isNull("lastFiredLocal"))null else LocalDateTime.parse(j.getString("lastFiredLocal")))
    }
}

internal enum class ReminderDelivery { EXACT, APPROXIMATE, BLOCKED, PAUSED, EXPIRED, COMPLETED, ERROR }
internal object RecordReminders {
    const val CHANNEL="record-reminders"
    private const val ALARM="com.ct106.healthmore.RECORD_REMINDER"
    private const val KEY="reminders"
    private fun prefs(context:Context)=context.getSharedPreferences("record_reminders",Context.MODE_PRIVATE)
    @Synchronized fun all(context:Context):List<RecordReminder> =
        runCatching{JSONArray(prefs(context).getString(KEY,"[]")).let{a->(0 until a.length()).mapNotNull{runCatching{RecordReminder.read(a.getJSONObject(it))}.getOrNull()}}}.getOrDefault(emptyList())
    private fun persist(context:Context,items:List<RecordReminder>) {
        check(prefs(context).edit().putString(KEY,JSONArray(items.map{it.json()}).toString()).commit())
    }
    private fun manager(context:Context)=context.getSystemService(NotificationManager::class.java)
    private fun alarm(context:Context)=context.getSystemService(AlarmManager::class.java)
    fun channel(context:Context) {
        manager(context).createNotificationChannel(NotificationChannel(CHANNEL,context.getString(R.string.reminder_channel),NotificationManager.IMPORTANCE_DEFAULT).apply{
            lockscreenVisibility=Notification.VISIBILITY_PRIVATE
        })
    }
    fun notificationsAllowed(context:Context):Boolean {
        channel(context)
        return (Build.VERSION.SDK_INT<33 || context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)==PackageManager.PERMISSION_GRANTED) &&
            manager(context).areNotificationsEnabled() && manager(context).getNotificationChannel(CHANNEL)?.importance!=NotificationManager.IMPORTANCE_NONE
    }
    fun exactAllowed(context:Context)=Build.VERSION.SDK_INT<31 || alarm(context).canScheduleExactAlarms()
    fun visible(context:Context,r:RecordReminder)=(!(r.systemOnly || displayMetricId(r.metricId) in nativeMetricIds()) || context.getSharedPreferences("settings",Context.MODE_PRIVATE).getBoolean("show_system_health",false))
    fun status(context:Context,r:RecordReminder,now:Instant=Instant.now(),zone:ZoneId=ZoneId.systemDefault()):ReminderDelivery=when {
        r.lastFiredLocal!=null && r.scheduledAt==null && r.copy(enabled=true).next(now,zone)==null->ReminderDelivery.COMPLETED
        !r.enabled || !visible(context,r)->ReminderDelivery.PAUSED
        r.next(now,zone)==null && r.scheduledAt==null->ReminderDelivery.EXPIRED
        !notificationsAllowed(context)->ReminderDelivery.BLOCKED
        r.scheduledAt==null->ReminderDelivery.ERROR
        r.scheduledExactly==true && exactAllowed(context)->ReminderDelivery.EXACT
        else->ReminderDelivery.APPROXIMATE
    }
    private fun alarmIntent(context:Context,id:String,at:Long?=null):Intent=Intent(context,RecordReminderReceiver::class.java)
        .setAction(ALARM).setData(Uri.parse("healthmore-reminder:///alarm/"+Uri.encode(id))).apply{if(at!=null)putExtra("at",at)}
    private fun pending(context:Context,id:String,at:Long?=null,flags:Int=PendingIntent.FLAG_UPDATE_CURRENT)=
        PendingIntent.getBroadcast(context,0,alarmIntent(context,id,at),flags or PendingIntent.FLAG_IMMUTABLE)
    private fun cancel(context:Context,id:String,clearNotification:Boolean=true){
        pending(context,id,flags=PendingIntent.FLAG_NO_CREATE)?.let{alarm(context).cancel(it);it.cancel()}
        if(clearNotification)manager(context).cancel(id,0)
    }
    // All operations share one lock, including receiver callbacks and UI edits.
    // Cancel obsolete pending intents before replacing; stale broadcasts compare timestamp.
    private fun schedule(context:Context,r:RecordReminder,now:Instant=Instant.now(),clearNotification:Boolean=true):RecordReminder {
        cancel(context,r.id,clearNotification)
        if(!r.enabled || !visible(context,r) || !notificationsAllowed(context))return r.copy(scheduledAt=null,scheduledExactly=null)
        val next=r.next(now,ZoneId.systemDefault())?.toEpochMilli()?:return r.copy(scheduledAt=null,scheduledExactly=null)
        val pi=pending(context,r.id,next)?:return r.copy(scheduledAt=null,scheduledExactly=null)
        var precise=exactAllowed(context)
        try {
            if(precise)alarm(context).setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,next,pi)
            else alarm(context).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,next,pi)
        }catch(_:SecurityException){
            precise=false
            try{alarm(context).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,next,pi)}catch(_:Exception){return r.copy(scheduledAt=null,scheduledExactly=null)}
        }catch(_:Exception){return r.copy(scheduledAt=null,scheduledExactly=null)}
        return r.copy(scheduledAt=next,scheduledExactly=precise)
    }
    @Synchronized fun save(context:Context,r:RecordReminder):List<RecordReminder>{
        val list=all(context).filterNot{it.id==r.id}+schedule(context,r)
        persist(context,list);return list
    }
    @Synchronized fun delete(context:Context,id:String):List<RecordReminder>{
        cancel(context,id)
        val list=all(context).filterNot{it.id==id};persist(context,list);return list
    }
    @Synchronized fun reconcile(context:Context,force:Boolean=false):List<RecordReminder>{
        val now=Instant.now()
        val exact=exactAllowed(context)
        val previous=prefs(context).getBoolean("exact",!exact)
        val allowed=notificationsAllowed(context)
        val list=all(context).map{r->
            if(!force && previous==exact && allowed && visible(context,r) && r.enabled && r.scheduledAt!=null && pending(context,r.id,flags=PendingIntent.FLAG_NO_CREATE)!=null)r
            else schedule(context,r,now,clearNotification=!allowed || !visible(context,r) || (!r.enabled && r.lastFiredLocal==null))
        }
        persist(context,list)
        prefs(context).edit().putBoolean("exact",exact).apply()
        return list
    }
    @Synchronized fun deliver(context:Context,id:String,at:Long,now:Instant=Instant.now()):Boolean {
        val items=all(context)
        val r=items.firstOrNull{it.id==id}?:return false
        if(!r.enabled || r.scheduledAt!=at || now.toEpochMilli()<at)return false
        if(!visible(context,r) || !notificationsAllowed(context)){
            persist(context,items.map{if(it.id==id)it.copy(scheduledAt=null,scheduledExactly=null)else it})
            return false
        }
        val launch=desktopIntent(context,r.metricId,true).setData(Uri.parse("healthmore-reminder:///open/"+Uri.encode(id)))
        val open=PendingIntent.getActivity(context,0,launch,PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val publicVersion=Notification.Builder(context,CHANNEL).setSmallIcon(R.drawable.ic_reminder)
            .setContentTitle(context.getString(R.string.app_name)).setContentText(context.getString(R.string.reminder_notification_generic)).build()
        val label=runCatching{catalog(context).firstOrNull{it.id==r.metricId}?.title}.getOrNull()?:r.metricLabel
        val content=r.message.ifBlank{if(label.isBlank())context.getString(R.string.reminder_notification_generic) else context.getString(R.string.reminder_notification_metric,label)}
        val notification=Notification.Builder(context,CHANNEL).setSmallIcon(R.drawable.ic_reminder)
            .setContentTitle(context.getString(R.string.reminder_notification_title))
            .setContentText(content)
            .setStyle(Notification.BigTextStyle().bigText(content))
            .setPublicVersion(publicVersion).setVisibility(Notification.VISIBILITY_PRIVATE).setAutoCancel(true).setContentIntent(open).build()
        // Persist next occurrence before notification delivery, including once-only disabling.
        val delivered=r.copy(lastFiredLocal=Instant.ofEpochMilli(at).atZone(ZoneId.systemDefault()).toLocalDateTime())
        val updated=if(r.repeat==ReminderRepeat.ONCE)delivered.copy(enabled=false,scheduledAt=null,scheduledExactly=null)
            else schedule(context,delivered,now,clearNotification=false).let { next ->
                if(next.next(now,ZoneId.systemDefault())==null)next.copy(enabled=false) else next
            }
        persist(context,items.map{if(it.id==id)updated else it})
        return try{manager(context).notify(id,0,notification);true}catch(_:SecurityException){false}
    }
    fun notificationSettings(context:Context)=Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE,context.packageName)
    fun exactSettings(context:Context)=Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,Uri.parse("package:"+context.packageName))
    fun isAlarm(intent:Intent)=intent.action==ALARM
}
class RecordReminderReceiver:BroadcastReceiver(){
    override fun onReceive(context:Context,intent:Intent){
        if(RecordReminders.isAlarm(intent)){
            val id=intent.data?.lastPathSegment?:return
            RecordReminders.deliver(context,id,intent.getLongExtra("at",-1L))
        }else{
            RecordReminders.reconcile(context,force=true)
        }
    }
}
