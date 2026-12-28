package cc.ct106.healthset

import android.content.Context
import android.content.SharedPreferences
import kotlinx.coroutines.*
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.time.Duration
import java.time.Instant
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatterBuilder
import java.util.UUID

internal const val USAGE_ENABLED="usage_analytics_enabled"
internal const val USAGE_DEFAULT=true
private const val STARTUP_EVENT="app_started"
private const val HEARTBEAT_EVENT="daily_heartbeat"
private const val LAST_DAY="last_day"
private const val PENDING_DAY="pending_day"
private const val PENDING_SESSION="pending_session"
private const val PENDING_TIME="pending_time"

internal data class UsageEvent(val name:String,val session:String,val timestamp:Instant) {
    init { require(name==STARTUP_EVENT || name==HEARTBEAT_EVENT) }
    fun payload(version:String,build:String,debug:Boolean):JSONObject=JSONObject()
        .put("eventName",name).put("sessionId",session)
        .put("timestamp",DateTimeFormatterBuilder().appendInstant(3).toFormatter().format(timestamp))
        .put("systemProps",JSONObject()
            .put("osName","Android")
            .put("appVersion",version)
            .put("appBuildNumber",build)
            .put("isDebug",debug)
            .put("sdkVersion","healthset-native@1"))
        .put("props",JSONObject())
}
internal fun eventTime(now:Instant):Instant {
    // Server deduplicates fractional-second timestamps; stable payload on each retry.
    val millis=now.toEpochMilli()
    return Instant.ofEpochMilli(if(millis%1000L==0L) millis+1L else millis)
}
internal fun usageDelay(now:ZonedDateTime):Long {
    val midnight=now.toLocalDate().plusDays(1).atStartOfDay(now.zone)
    return Duration.between(now,midnight).toMillis().coerceIn(100,60_000)
}

internal class DayHeartbeat(private val prefs:SharedPreferences) {
    fun pending(now:ZonedDateTime,session:String):UsageEvent? {
        val day=now.toLocalDate().toString()
        if(prefs.getString(LAST_DAY,null)==day) return null
        val storedSession=prefs.getString(PENDING_SESSION,null)
        val storedTime=prefs.getString(PENDING_TIME,null)
        if(prefs.getString(PENDING_DAY,null)==day && storedSession!=null && storedTime!=null) {
            return try { UsageEvent(HEARTBEAT_EVENT,storedSession,Instant.parse(storedTime)) }catch(_:Exception){create(day,now,session)}
        }
        return create(day,now,session)
    }
    private fun create(day:String,now:ZonedDateTime,session:String):UsageEvent {
        val event=UsageEvent(HEARTBEAT_EVENT,session,eventTime(now.toInstant()))
        prefs.edit().putString(PENDING_DAY,day).putString(PENDING_SESSION,session)
            .putString(PENDING_TIME,event.timestamp.toString()).commit()
        return event
    }
    fun finish(day:String) {
        prefs.edit().putString(LAST_DAY,day).remove(PENDING_DAY).remove(PENDING_SESSION).remove(PENDING_TIME).commit()
    }
    fun clearPending() {
        prefs.edit().remove(PENDING_DAY).remove(PENDING_SESSION).remove(PENDING_TIME).apply()
    }
}

internal object UsageAnalytics {
    private val session=UUID.randomUUID().toString()
    private var startup:UsageEvent?=null
    private var startupFinished=false
    private val lock=kotlinx.coroutines.sync.Mutex()
    private val activeConnection=java.util.concurrent.atomic.AtomicReference<HttpURLConnection?>()

    fun disable(context:Context) {
        // No cached events should survive opt-out, and disconnect an in-flight request if possible.
        DayHeartbeat(context.getSharedPreferences("usage_analytics",Context.MODE_PRIVATE)).clearPending()
        activeConnection.getAndSet(null)?.disconnect()
        startup=null
    }
    suspend fun run(context:Context,settings:SharedPreferences) {
        // Physical Debug runs use a separate server build mode. Emulators and test
        // harnesses never report, including release tests and screenshot fixtures.
        if(BuildConfig.APPSTATS_KEY.isBlank() || android.app.ActivityManager.isRunningInUserTestHarness()
            || android.os.Build.FINGERPRINT.contains("generic",ignoreCase=true)
            || android.os.Build.HARDWARE in setOf("ranchu","goldfish")
            || android.os.Build.MODEL.contains("sdk_gphone",ignoreCase=true)) return
        lock.lock()
        try {
            val gate=DayHeartbeat(context.getSharedPreferences("usage_analytics",Context.MODE_PRIVATE))
            while(currentCoroutineContext().isActive && settings.getBoolean(USAGE_ENABLED,USAGE_DEFAULT)) {
                val now=ZonedDateTime.now()
                if(!startupFinished) {
                    val event=startup?:UsageEvent(STARTUP_EVENT,session,eventTime(now.toInstant())).also { startup=it }
                    if(send(event,settings)) { startupFinished=true; startup=null }
                }
                if(!settings.getBoolean(USAGE_ENABLED,USAGE_DEFAULT)) break
                val day=now.toLocalDate().toString()
                gate.pending(now,session)?.let { event ->
                    if(send(event,settings) && settings.getBoolean(USAGE_ENABLED,USAGE_DEFAULT)) gate.finish(day)
                }
                delay(usageDelay(ZonedDateTime.now()))
            }
        } finally { lock.unlock() }
    }

    private suspend fun send(event:UsageEvent,settings:SharedPreferences):Boolean=withContext(Dispatchers.IO) {
        if(!settings.getBoolean(USAGE_ENABLED,USAGE_DEFAULT)) return@withContext false
        val connection=try { URL("https://appstats.ct106.cc/api/v0/event").openConnection() as HttpURLConnection }catch(_:Exception){return@withContext false}
        activeConnection.set(connection)
        try {
            connection.requestMethod="POST"
            connection.instanceFollowRedirects=false
            connection.connectTimeout=5_000
            connection.readTimeout=5_000
            connection.doOutput=true
            connection.setRequestProperty("App-Key",BuildConfig.APPSTATS_KEY)
            connection.setRequestProperty("Content-Type","application/json")
            // Avoid the runtime's default user agent, which can contain the device model.
            connection.setRequestProperty("User-Agent","HealthSet-native/1 (Android)")
            if(!settings.getBoolean(USAGE_ENABLED,USAGE_DEFAULT)) return@withContext false
            val data=event.payload(BuildConfig.VERSION_NAME,BuildConfig.VERSION_CODE.toString(),BuildConfig.DEBUG).toString().toByteArray(Charsets.UTF_8)
            connection.setFixedLengthStreamingMode(data.size)
            connection.outputStream.use{ it.write(data) }
            connection.responseCode in 200..299
        } catch(e:CancellationException){throw e}catch(_:Exception){false}
        finally { activeConnection.compareAndSet(connection,null); connection.disconnect() }
    }
}
