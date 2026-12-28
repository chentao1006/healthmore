package cc.ct106.healthset

import android.content.Context
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.HealthConnectFeatures
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.*
import androidx.health.connect.client.request.AggregateGroupByPeriodRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import java.time.*
import kotlin.reflect.KClass
import kotlinx.coroutines.CancellationException

private val readTypes = setOf(
    HeightRecord::class, WeightRecord::class, BodyFatRecord::class, LeanBodyMassRecord::class,
    HeartRateRecord::class, RestingHeartRateRecord::class, BloodPressureRecord::class,
    BodyTemperatureRecord::class, OxygenSaturationRecord::class, RespiratoryRateRecord::class,
    BloodGlucoseRecord::class, SleepSessionRecord::class, ExerciseSessionRecord::class,
    DistanceRecord::class, StepsRecord::class, ActiveCaloriesBurnedRecord::class
)
private val readPermissions = readTypes.map(HealthPermission::getReadPermission).toSet()
fun healthAccess(context:Context) = HealthConnectClient.getSdkStatus(context) == HealthConnectClient.SDK_AVAILABLE
fun healthPermissions(context:Context):Set<String> {
    if (!healthAccess(context)) return emptySet()
    val client=HealthConnectClient.getOrCreate(context)
    return readPermissions + if(client.features.getFeatureStatus(HealthConnectFeatures.FEATURE_READ_HEALTH_DATA_HISTORY)==HealthConnectFeatures.FEATURE_STATUS_AVAILABLE)
        setOf(HealthPermission.PERMISSION_READ_HEALTH_DATA_HISTORY) else emptySet()
}
fun openHealthSettings(context:Context) {
    if(healthAccess(context)) try { context.startActivity(Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS)) } catch(_:Exception) {}
}

private const val HEALTH_PREFIX="health-connect:"
fun Reading.isHealthReading()=id.startsWith(HEALTH_PREFIX)
data class HealthSnapshot(val rows:List<Reading> = emptyList(),val available:Boolean=false,val granted:Boolean=false,val failed:Boolean=false)
internal data class Sample(val metric:String,val time:Instant,val value:Double,val id:String)
private fun sample(metric:String,time:Instant,value:Double,id:String)=Sample(metric,time,value,id)
internal fun recordSamples(r:Record):List<Sample> = when(r) {
    is HeightRecord -> listOf(sample("height",r.time,r.height.inMeters*100,r.metadata.id))
    is WeightRecord -> listOf(sample("weight",r.time,r.weight.inKilograms,r.metadata.id))
    is BodyFatRecord -> listOf(sample("fat",r.time,r.percentage.value,r.metadata.id))
    is LeanBodyMassRecord -> listOf(sample("lean",r.time,r.mass.inKilograms,r.metadata.id))
    is HeartRateRecord -> r.samples.mapIndexed { i,s -> sample("HR",s.time,s.beatsPerMinute.toDouble(),r.metadata.id+":"+i) }
    is RestingHeartRateRecord -> listOf(sample("RHR",r.time,r.beatsPerMinute.toDouble(),r.metadata.id))
    is BloodPressureRecord -> listOf(sample("SBP",r.time,r.systolic.inMillimetersOfMercury,r.metadata.id+":sys"),sample("DBP",r.time,r.diastolic.inMillimetersOfMercury,r.metadata.id+":dia"))
    is BodyTemperatureRecord -> listOf(sample("temp",r.time,r.temperature.inCelsius,r.metadata.id))
    is OxygenSaturationRecord -> listOf(sample("SpO2",r.time,r.percentage.value,r.metadata.id))
    is RespiratoryRateRecord -> listOf(sample("RR",r.time,r.rate,r.metadata.id))
    is BloodGlucoseRecord -> {
        val metric=when(r.relationToMeal){
            BloodGlucoseRecord.RELATION_TO_MEAL_FASTING -> "FPG"
            BloodGlucoseRecord.RELATION_TO_MEAL_AFTER_MEAL -> "PPG"
            else -> "GLU"
        }
        listOf(sample(metric,r.time,r.level.inMillimolesPerLiter,r.metadata.id))
    }
    is SleepSessionRecord -> listOfNotNull(
        r.stages.filter{it.stage==SleepSessionRecord.STAGE_TYPE_DEEP}.takeIf{it.isNotEmpty()}?.let { stages ->
            sample("deep",r.endTime,stages.sumOf{Duration.between(it.startTime,it.endTime).seconds}/60.0,r.metadata.id+":deep")
        },
        r.stages.filter{it.stage==SleepSessionRecord.STAGE_TYPE_REM}.takeIf{it.isNotEmpty()}?.let { stages ->
            sample("REM",r.endTime,stages.sumOf{Duration.between(it.startTime,it.endTime).seconds}/60.0,r.metadata.id+":rem")
        })
    else -> emptyList()
}
internal fun projectHealthSamples(samples:List<Sample>,metrics:List<Metric>,note:String,dailyTotal:String):List<Reading> {
    val units=metrics.associate{it.id to it.unit}
    return samples.mapNotNull { s ->
        val unit=units[s.metric]?:return@mapNotNull null
        if(!s.value.isFinite())return@mapNotNull null
        Reading(HEALTH_PREFIX+s.metric+":"+s.id,s.metric,s.value,unit,s.value,unit,s.time.toEpochMilli(),
            note+if(s.id.startsWith("day:"))" · "+dailyTotal else "")
    }.distinctBy{it.id}.sortedByDescending{it.time}
}
internal fun mergeHealthReadings(manual:List<Reading>,system:List<Reading>)=(manual+system).sortedByDescending{it.time}
internal fun summaryPins(explicit:Set<String>,excluded:Set<String>,rows:List<Reading>)=explicit+(rows.map{it.metric}.toSet()-excluded)

private suspend inline fun <reified T:Record> HealthConnectClient.readAll(
    range:TimeRangeFilter,crossinline transform:(T)->List<Sample>
):List<Sample> {
    val result=mutableListOf<Sample>()
    var token:String?=null
    do {
        val response=readRecords(ReadRecordsRequest<T>(range,pageToken=token))
        response.records.forEach { result.addAll(transform(it)) }
        token=response.pageToken?.takeIf{it.isNotBlank()}
    } while(token!=null)
    return result
}
suspend fun loadHealth(context:Context,metrics:List<Metric>):HealthSnapshot {
    if(!healthAccess(context)) return HealthSnapshot()
    val client=try{HealthConnectClient.getOrCreate(context)}catch(_:Exception){return HealthSnapshot(available=true,failed=true)}
    val granted=try{client.permissionController.getGrantedPermissions()}catch(e:CancellationException){throw e}catch(_:Exception){return HealthSnapshot(available=true,failed=true)}
    val any=granted.any{it in readPermissions}
    if(!any) return HealthSnapshot(available=true)
    val end=Instant.now()
    val zone=ZoneId.systemDefault()
    val history=HealthPermission.PERMISSION_READ_HEALTH_DATA_HISTORY in granted
    // Limited reads stay inside Android's default 30-day pre-grant restriction.
    val date=end.atZone(zone).toLocalDate()
    val start=(if(history)date.minusYears(1) else date.minusDays(28)).atStartOfDay(zone).toInstant()
    val range=TimeRangeFilter.between(start,end)
    val samples=mutableListOf<Sample>()
    var failed=false
    suspend fun read(type:KClass<out Record>, operation:suspend ()->List<Sample>) {
        if(HealthPermission.getReadPermission(type) in granted) {
            try { samples.addAll(operation()) }catch(e:CancellationException){throw e}catch(_:Exception){failed=true}
        }
    }
    read(HeightRecord::class){client.readAll<HeightRecord>(range,::recordSamples)}
    read(WeightRecord::class){client.readAll<WeightRecord>(range,::recordSamples)}
    read(BodyFatRecord::class){client.readAll<BodyFatRecord>(range,::recordSamples)}
    read(LeanBodyMassRecord::class){client.readAll<LeanBodyMassRecord>(range,::recordSamples)}
    read(HeartRateRecord::class){client.readAll<HeartRateRecord>(range,::recordSamples)}
    read(RestingHeartRateRecord::class){client.readAll<RestingHeartRateRecord>(range,::recordSamples)}
    read(BloodPressureRecord::class){client.readAll<BloodPressureRecord>(range,::recordSamples)}
    read(BodyTemperatureRecord::class){client.readAll<BodyTemperatureRecord>(range,::recordSamples)}
    read(OxygenSaturationRecord::class){client.readAll<OxygenSaturationRecord>(range,::recordSamples)}
    read(RespiratoryRateRecord::class){client.readAll<RespiratoryRateRecord>(range,::recordSamples)}
    read(BloodGlucoseRecord::class){client.readAll<BloodGlucoseRecord>(range,::recordSamples)}
    read(SleepSessionRecord::class){client.readAll<SleepSessionRecord>(range,::recordSamples)}
    // Use Health Connect's priority-aware aggregation for activity and sleep totals.
    val aggregateRange=TimeRangeFilter.between(LocalDateTime.ofInstant(start,zone),LocalDateTime.ofInstant(end,zone))
    val requested=linkedMapOf(
        StepsRecord::class to StepsRecord.COUNT_TOTAL,
        DistanceRecord::class to DistanceRecord.DISTANCE_TOTAL,
        ActiveCaloriesBurnedRecord::class to ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL,
        ExerciseSessionRecord::class to ExerciseSessionRecord.EXERCISE_DURATION_TOTAL,
        SleepSessionRecord::class to SleepSessionRecord.SLEEP_DURATION_TOTAL
    ).filterKeys{HealthPermission.getReadPermission(it) in granted}.values.toSet()
    if(requested.isNotEmpty()) try {
        client.aggregateGroupByPeriod(AggregateGroupByPeriodRequest(requested,aggregateRange,Period.ofDays(1))).forEach{ bucket ->
            val t=bucket.endTime.atZone(zone).toInstant().minusMillis(1)
            val id="day:"+bucket.startTime.toString()
            fun add(metric:String,v:Double?) { if(v!=null) samples.add(sample(metric,t,v,id+":"+metric)) }
            add("steps",bucket.result[StepsRecord.COUNT_TOTAL]?.toDouble())
            add("distance",bucket.result[DistanceRecord.DISTANCE_TOTAL]?.inKilometers)
            add("energy",bucket.result[ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL]?.inKilocalories)
            add("exercise",bucket.result[ExerciseSessionRecord.EXERCISE_DURATION_TOTAL]?.seconds?.div(60.0))
            add("sleep",bucket.result[SleepSessionRecord.SLEEP_DURATION_TOTAL]?.seconds?.div(3600.0))
        }
    }catch(e:CancellationException){throw e}catch(_:Exception){failed=true}
    return HealthSnapshot(projectHealthSamples(samples,metrics,context.getString(R.string.hc_source),
        context.getString(R.string.hc_daily_total)),true,any,failed)
}

class HealthPrivacyActivity:ComponentActivity() {
    override fun onCreate(savedInstanceState:Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme {
                Surface {
                    Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().verticalScroll(rememberScrollState()).padding(24.dp),verticalArrangement=Arrangement.spacedBy(16.dp)) {
                        Text(stringResource(R.string.hc_privacy_title),style=MaterialTheme.typography.headlineMedium)
                        Text(stringResource(R.string.hc_privacy))
                        Button(onClick={finish()}){Text(stringResource(android.R.string.ok))}
                    }
                }
            }
        }
    }
}
