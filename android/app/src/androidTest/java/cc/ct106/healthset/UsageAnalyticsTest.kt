package cc.ct106.healthset

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Test
import org.junit.Assert.*
import org.junit.runner.RunWith
import java.time.*
import java.util.UUID

@RunWith(AndroidJUnit4::class)
class UsageAnalyticsTest {
    @Test fun payloadOnlyContainsAllowlistedUsageFields() {
        val session=UUID.randomUUID().toString()
        val now=Instant.parse("2026-12-28T16:00:00Z")
        val event=UsageEvent("app_started",session,eventTime(now))
        val payload=event.payload("0.1","1",true)
        assertEquals(setOf("eventName","sessionId","timestamp","systemProps","props"),payload.keys().asSequence().toSet())
        assertEquals("2026-12-28T16:00:00.001Z",payload.getString("timestamp"))
        assertEquals(session,payload.getString("sessionId"))
        assertEquals(0,payload.getJSONObject("props").length())
        val props=payload.getJSONObject("systemProps")
        assertEquals(setOf("osName","appVersion","appBuildNumber","isDebug","sdkVersion"),props.keys().asSequence().toSet())
        assertTrue(props.getBoolean("isDebug"))
        assertEquals("Android",props.getString("osName"))
        assertEquals("healthset-native@1",props.getString("sdkVersion"))
        assertFalse(event.payload("0.1","1",false).getJSONObject("systemProps").getBoolean("isDebug"))
        assertTrue(runCatching{UsageEvent("health_data",session,now)}.isFailure)
    }
    @Test fun dailyLocalBoundaryRetriesAndOptOutDiscardPending() {
        val context=InstrumentationRegistry.getInstrumentation().targetContext
        val file="usage_test_"+UUID.randomUUID()
        val prefs=context.getSharedPreferences(file,0)
        try {
            val gate=DayHeartbeat(prefs)
            val zone=ZoneId.of("Asia/Shanghai")
            val before=ZonedDateTime.of(2026,12,28,23,59,59,0,zone)
            val after=before.plusSeconds(1)
            val id=UUID.randomUUID().toString()
            val first=gate.pending(before,id)!!
            assertEquals("daily_heartbeat",first.name)
            assertEquals(1000L,usageDelay(before))
            assertEquals(60_000L,usageDelay(after))
            // Simulate no acknowledgement and process restart before acknowledgement.
            assertEquals(first,DayHeartbeat(prefs).pending(before.plusNanos(500_000_000),UUID.randomUUID().toString()))
            gate.finish("2026-12-28")
            assertNull(gate.pending(before,id))
            val next=gate.pending(after,id)!!
            assertNotEquals(first.timestamp,next.timestamp)
            assertNotEquals(first.payload("0.1","1",false).toString(),next.payload("0.1","1",false).toString())
            gate.clearPending()
            val new=gate.pending(after.plusSeconds(1),id)!!
            assertNotEquals(next.timestamp,new.timestamp)
            gate.finish("2026-12-29")
            assertNull(gate.pending(after.plusHours(1),id))
        } finally { context.deleteSharedPreferences(file) }
    }
}
