package com.ct106.healthmore

import org.junit.Assert.*
import org.junit.Test
import java.time.*

class ReminderTest {
    private val utc=ZoneId.of("UTC")
    private fun date(value:String)=LocalDate.parse(value)
    private fun instant(value:String)=Instant.parse(value)
    private fun reminder(repeat:ReminderRepeat=ReminderRepeat.ONCE)=RecordReminder(metricId="UA",systemOnly=false,date=date("2026-01-31"),time=LocalTime.of(10,0),repeat=repeat)
    @Test fun onceAndPastDisabled(){
        val r=reminder()
        assertEquals(instant("2026-01-31T10:00:00Z"),r.next(instant("2026-01-31T09:59:59Z"),utc))
        assertNull(r.next(instant("2026-01-31T10:00:00Z"),utc))
        assertNull(r.copy(enabled=false).next(instant("2025-01-01T00:00:00Z"),utc))
    }
    @Test fun dailyIntervalAndEnd(){
        val r=reminder(ReminderRepeat.DAILY).copy(interval=3,end=LocalDateTime.parse("2026-02-06T10:00"))
        assertEquals(instant("2026-02-03T10:00:00Z"),r.next(instant("2026-02-01T10:00:00Z"),utc))
        assertEquals(instant("2026-02-06T10:00:00Z"),r.next(instant("2026-02-03T10:00:00Z"),utc))
        assertNull(r.next(instant("2026-02-06T10:00:00Z"),utc))
    }
    @Test fun weeklyMultipleDaysAndInterval(){
        val r=reminder(ReminderRepeat.WEEKLY).copy(interval=2,weekdays=setOf(1,6))
        assertEquals(instant("2026-01-31T10:00:00Z"),r.next(instant("2026-01-20T10:00:00Z"),utc))
        assertEquals(instant("2026-02-09T10:00:00Z"),r.next(instant("2026-01-31T10:00:00Z"),utc))
        assertEquals(instant("2026-02-14T10:00:00Z"),r.next(instant("2026-02-09T10:00:00Z"),utc))
        assertNull(r.copy(weekdays=emptySet()).next(instant("2026-01-20T10:00:00Z"),utc))
    }
    @Test fun monthEndAndLeapYear(){
        val r=reminder(ReminderRepeat.MONTHLY)
        assertEquals(instant("2026-03-31T10:00:00Z"),r.next(instant("2026-01-31T10:00:00Z"),utc))
        assertEquals(instant("2026-03-31T10:00:00Z"),r.next(instant("2026-02-28T10:00:00Z"),utc))
        val leap=r.copy(date=date("2024-02-29"),monthDay=29,interval=12)
        assertEquals(instant("2028-02-29T10:00:00Z"),leap.next(instant("2024-02-29T10:00:00Z"),utc))
        assertNull(r.copy(date=date("2026-02-01"),interval=12,monthDay=31).next(instant("2026-01-01T00:00:00Z"),utc))
        assertEquals(instant("2026-03-31T10:00:00Z"),r.copy(interval=2).next(instant("2026-01-31T10:00:00Z"),utc))
    }
    @Test fun timezoneWallClockAndDST(){
        val r=reminder(ReminderRepeat.DAILY).copy(date=date("2026-03-07"),time=LocalTime.of(2,30))
        val la=ZoneId.of("America/Los_Angeles")
        assertEquals(instant("2026-03-08T10:30:00Z"),r.next(instant("2026-03-07T10:30:00Z"),la))
        assertEquals(instant("2026-03-08T02:30:00Z"),r.next(instant("2026-03-07T10:30:00Z"),utc))
        val fall=r.copy(date=date("2026-11-01"),time=LocalTime.of(1,30))
        assertEquals(instant("2026-11-01T08:30:00Z"),fall.next(instant("2026-11-01T00:00:00Z"),la))
    }
    @Test fun clockRollbackAndTravelDoNotRepeatDeliveredOccurrence(){
        val last=LocalDateTime.parse("2026-02-05T10:00")
        val r=reminder(ReminderRepeat.DAILY).copy(lastFiredLocal=last)
        assertEquals(instant("2026-02-06T10:00:00Z"),r.next(instant("2026-01-01T00:00:00Z"),utc))
        assertEquals(instant("2026-02-06T02:00:00Z"),r.next(instant("2026-02-05T00:00:00Z"),ZoneId.of("Asia/Singapore")))
    }
    @Test fun durableJSONPreservesAllFields(){
        val r=reminder(ReminderRepeat.WEEKLY).copy(interval=2,weekdays=setOf(1,3,5),message="记录尿酸",end=LocalDateTime.parse("2027-02-01T11:00"),scheduledAt=1234567,metricLabel="UA")
        assertEquals(r,RecordReminder.read(r.json()))
    }
    @Test fun allLocalizedReminderResources(){
        val c=androidx.test.platform.app.InstrumentationRegistry.getInstrumentation().targetContext
        for(lang in listOf("en","zh-Hans","zh-Hant-TW","zh-Hant-HK","ja","ko","de")){
            val config=android.content.res.Configuration(c.resources.configuration).apply{setLocale(java.util.Locale.forLanguageTag(lang))}
            val l=c.createConfigurationContext(config)
            assertTrue(l.getString(R.string.reminder_every_days,3).contains("3"))
            assertTrue(l.getString(R.string.reminder_notification_metric,"UA").contains("UA"))
        }
    }
    private val inst get()=androidx.test.platform.app.InstrumentationRegistry.getInstrumentation()
    private val ctx get()=inst.targetContext
    private fun isolated(mode:String):Boolean {
        if(androidx.test.platform.app.InstrumentationRegistry.getArguments().getString("reminderAlarm")!=mode)return false
        require(android.os.Build.HARDWARE=="ranchu")
        return true
    }
    private fun newReminder(seconds:Long=600,repeat:ReminderRepeat=ReminderRepeat.ONCE,system:Boolean=false):RecordReminder{
        val at=LocalDateTime.now().plusSeconds(seconds).withNano(0)
        return RecordReminder(metricId=if(system)"weight" else "UA",systemOnly=system,date=at.toLocalDate(),time=at.toLocalTime(),repeat=repeat,metricLabel="Synthetic")
    }
    @Test fun actualAlarmNotificationAndDuplicateSuppression(){
        if(!isolated("live"))return
        check(RecordReminders.all(ctx).isEmpty())
        assertTrue(RecordReminders.notificationsAllowed(ctx))
        assertTrue(RecordReminders.exactAllowed(ctx))
        val manager=ctx.getSystemService(android.app.NotificationManager::class.java)
        val reminder=newReminder(5)
        val settings=ctx.getSharedPreferences("settings",0)
        val old=settings.all
        settings.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true).commit()
        try {
            val saved=RecordReminders.save(ctx,reminder).single()
            assertTrue(saved.scheduledExactly==true)
            val at=assertNotNullValue(saved.scheduledAt)
            assertFalse(RecordReminders.deliver(ctx,saved.id,at-1000))
            val deadline=android.os.SystemClock.uptimeMillis()+20000
            while(manager.activeNotifications.none{it.tag==saved.id} && android.os.SystemClock.uptimeMillis()<deadline)android.os.SystemClock.sleep(250)
            val notification=manager.activeNotifications.single{it.tag==saved.id}.notification
            assertEquals(android.app.Notification.VISIBILITY_PRIVATE,notification.visibility)
            assertTrue(notification.publicVersion.extras.getCharSequence(android.app.Notification.EXTRA_TEXT).toString().contains("HealthMore"))
            assertNotNull(notification.contentIntent)
            assertFalse(RecordReminders.all(ctx).single().enabled)
            assertFalse(RecordReminders.deliver(ctx,saved.id,at))
            assertEquals(1,manager.activeNotifications.count{it.tag==saved.id})
            // Touch the actual Android notification shade item, not a simulated callback.
            val ui=inst.uiAutomation
            fun walk(n:android.view.accessibility.AccessibilityNodeInfo?):List<android.view.accessibility.AccessibilityNodeInfo> =
                if(n==null)emptyList()else listOf(n)+(0 until n.childCount).flatMap{walk(n.getChild(it))}
            assertTrue(ui.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_NOTIFICATIONS))
            var item:android.view.accessibility.AccessibilityNodeInfo?=null
            val shadeDeadline=android.os.SystemClock.uptimeMillis()+6000
            while(item==null && android.os.SystemClock.uptimeMillis()<shadeDeadline){
                ui.clearCache()
                item=walk(ui.rootInActiveWindow).firstOrNull{it.text?.toString()?.contains("Time to record",ignoreCase=true)==true}
                if(item==null)android.os.SystemClock.sleep(200)
            }
            val target=assertNotNullValue(item)
            val clickable=generateSequence(target){it.parent}.firstOrNull{it.isClickable}
            assertTrue(assertNotNullValue(clickable).performAction(android.view.accessibility.AccessibilityNodeInfo.ACTION_CLICK))
            var reached=false
            val launchDeadline=android.os.SystemClock.uptimeMillis()+8000
            while(!reached && android.os.SystemClock.uptimeMillis()<launchDeadline){
                ui.clearCache()
                val screen=walk(ui.rootInActiveWindow).mapNotNull{it.text?.toString()}
                reached=screen.any{it.contains(catalog(ctx).first{m->m.id=="UA"}.title,ignoreCase=true)} && screen.any{it=="Save"}
                if(!reached)android.os.SystemClock.sleep(250)
            }
            assertTrue("Notification click must navigate to the catalog metric entry",reached)
        } finally {
            RecordReminders.delete(ctx,reminder.id)
            val e=settings.edit()
            for(key in listOf("show_system_health","health_mode_prompt_seen","health_prompt_seen")){
                val v=old[key];if(v is Boolean)e.putBoolean(key,v)else e.remove(key)
            }
            e.commit()
        }
    }
    private fun <T:Any> assertNotNullValue(value:T?):T{assertNotNull(value);return value!!}
    @Test fun recurringRescheduleAndPrivacyCancellation(){
        if(!isolated("live"))return
        check(RecordReminders.all(ctx).isEmpty())
        val settings=ctx.getSharedPreferences("settings",0)
        val previous=settings.getBoolean("show_system_health",false)
        val local=newReminder(600,ReminderRepeat.DAILY)
        val system=newReminder(600,ReminderRepeat.DAILY,system=true)
        try {
            settings.edit().putBoolean("show_system_health",true).commit()
            val start=RecordReminders.save(ctx,local).single()
            val systemSaved=RecordReminders.save(ctx,system).first{it.id==system.id}
            val at=assertNotNullValue(start.scheduledAt)
            assertNotNull(systemSaved.scheduledAt)
            assertTrue(RecordReminders.deliver(ctx,start.id,at,Instant.ofEpochMilli(at+100)))
            val next=RecordReminders.all(ctx).first{it.id==local.id}
            assertTrue(assertNotNullValue(next.scheduledAt)>at)
            assertFalse(RecordReminders.deliver(ctx,start.id,at,Instant.ofEpochMilli(at+200)))
            settings.edit().putBoolean("show_system_health",false).commit()
            val hidden=RecordReminders.reconcile(ctx).first{it.id==system.id}
            assertNull(hidden.scheduledAt);assertTrue(hidden.enabled)
            assertFalse(RecordReminders.deliver(ctx,system.id,assertNotNullValue(systemSaved.scheduledAt),Instant.ofEpochMilli(systemSaved.scheduledAt!!+100)))
            settings.edit().putBoolean("show_system_health",true).commit()
            assertNotNull(RecordReminders.reconcile(ctx).first{it.id==system.id}.scheduledAt)
            // Reboot/time change broadcasts call the same force-reconcile path.
            val rescheduled=RecordReminders.reconcile(ctx,force=true)
            assertEquals(2,rescheduled.size);assertTrue(rescheduled.all{it.scheduledAt!=null})
            RecordReminders.save(ctx,local.copy(enabled=false))
            assertNull(RecordReminders.all(ctx).first{it.id==local.id}.scheduledAt)
        }finally{
            RecordReminders.delete(ctx,local.id);RecordReminders.delete(ctx,system.id)
            settings.edit().putBoolean("show_system_health",previous).commit()
        }
    }
    @Test fun prepareActualRebootOrPermissionChange(){
        if(!isolated("prepare"))return
        check(RecordReminders.all(ctx).isEmpty())
        val r=newReminder(3600,ReminderRepeat.DAILY)
        val saved=RecordReminders.save(ctx,r).single()
        assertNotNull(saved.scheduledAt)
        println("REMINDER_PREPARED id=${saved.id} at=${saved.scheduledAt} exact=${saved.scheduledExactly}")
    }
    @Test fun checkActualRebootOrPermissionChange(){
        val mode=androidx.test.platform.app.InstrumentationRegistry.getArguments().getString("reminderAlarm")
        if(mode !in setOf("reboot","approximate","blocked","restore"))return
        require(android.os.Build.HARDWARE=="ranchu")
        val before=RecordReminders.all(ctx).single()
        if(mode=="reboot"){
            assertTrue(before.enabled);assertNotNull(before.scheduledAt)
            // Receiver must already have re-created system alarm; shell dumpsys checks independently.
        }else{
            val after=RecordReminders.reconcile(ctx).single()
            assertTrue(after.enabled)
            when(mode){
                "approximate"->{assertFalse(RecordReminders.exactAllowed(ctx));assertEquals(false,after.scheduledExactly);assertNotNull(after.scheduledAt)}
                "blocked"->{assertFalse(RecordReminders.notificationsAllowed(ctx));assertNull(after.scheduledAt)}
                "restore"->{assertTrue(RecordReminders.notificationsAllowed(ctx));assertNotNull(after.scheduledAt)}
            }
        }
    }
    @Test fun cleanupActualAlarmFixture(){
        if(!isolated("cleanup"))return
        RecordReminders.all(ctx).forEach{RecordReminders.delete(ctx,it.id)}
        assertTrue(RecordReminders.all(ctx).isEmpty())
    }

}
