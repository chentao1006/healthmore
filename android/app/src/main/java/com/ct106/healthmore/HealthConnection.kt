@file:OptIn(androidx.health.connect.client.feature.ExperimentalMindfulnessSessionApi::class)

package com.ct106.healthmore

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
import androidx.health.connect.client.aggregate.AggregateMetric
import androidx.health.connect.client.aggregate.AggregationResult
import androidx.health.connect.client.records.*
import androidx.health.connect.client.request.AggregateGroupByPeriodRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import java.time.*
import kotlin.reflect.KClass
import kotlinx.coroutines.CancellationException

private val originalTypes = setOf<KClass<out Record>>(
    HeightRecord::class, WeightRecord::class, BodyFatRecord::class, LeanBodyMassRecord::class,
    HeartRateRecord::class, RestingHeartRateRecord::class, BloodPressureRecord::class,
    BodyTemperatureRecord::class, OxygenSaturationRecord::class, RespiratoryRateRecord::class,
    BloodGlucoseRecord::class, SleepSessionRecord::class, ExerciseSessionRecord::class,
    DistanceRecord::class, StepsRecord::class, ActiveCaloriesBurnedRecord::class
)
private val expandedTypes=setOf<KClass<out Record>>(
    BasalBodyTemperatureRecord::class, BasalMetabolicRateRecord::class,
    BodyWaterMassRecord::class, BoneMassRecord::class,
    CyclingPedalingCadenceRecord::class, ElevationGainedRecord::class,
    FloorsClimbedRecord::class, HeartRateVariabilityRmssdRecord::class,
    HydrationRecord::class, NutritionRecord::class, PowerRecord::class,
    SpeedRecord::class, StepsCadenceRecord::class, TotalCaloriesBurnedRecord::class,
    Vo2MaxRecord::class, WheelchairPushesRecord::class
)
internal fun supportedTypes(client:HealthConnectClient):Set<KClass<out Record>> {
    fun available(feature:Int)=runCatching {
        client.features.getFeatureStatus(feature)==HealthConnectFeatures.FEATURE_STATUS_AVAILABLE
    }.getOrDefault(false)
    return originalTypes+expandedTypes+
        (if(available(HealthConnectFeatures.FEATURE_SKIN_TEMPERATURE))setOf(SkinTemperatureRecord::class) else emptySet())+
        (if(available(HealthConnectFeatures.FEATURE_MINDFULNESS_SESSION))setOf(MindfulnessSessionRecord::class) else emptySet())
}
private val originalPermissions=originalTypes.map(HealthPermission::getReadPermission).toSet()
internal fun expansionPermissions(supported:Set<String>,granted:Set<String>)=supported-originalPermissions-granted

internal enum class InitialHealthMode { ON, OFF, ASK, VERIFY_LEGACY }
internal fun initialHealthMode(saved:Boolean?,promptSeen:Boolean,legacyPromptSeen:Boolean,previousGrantObserved:Boolean):InitialHealthMode =
    when {
        saved!=null -> if(saved)InitialHealthMode.ON else InitialHealthMode.OFF
        promptSeen -> InitialHealthMode.OFF
        previousGrantObserved -> InitialHealthMode.ON
        legacyPromptSeen -> InitialHealthMode.VERIFY_LEGACY
        else -> InitialHealthMode.ASK
    }
internal suspend fun legacyHealthGrant(context:Context):Boolean {
    if(!healthAccess(context))return false
    return try {
        val client=HealthConnectClient.getOrCreate(context)
        val permissions=supportedTypes(client).map(HealthPermission::getReadPermission).toSet()
        client.permissionController.getGrantedPermissions().any{it in permissions}
    }catch(e:CancellationException){throw e}catch(_:Exception){false}
}

fun healthAccess(context:Context) = HealthConnectClient.getSdkStatus(context) == HealthConnectClient.SDK_AVAILABLE
fun healthPermissions(context:Context):Set<String> {
    if (!healthAccess(context)) return emptySet()
    val client=HealthConnectClient.getOrCreate(context)
    return supportedTypes(client).map(HealthPermission::getReadPermission).toSet() + if(client.features.getFeatureStatus(HealthConnectFeatures.FEATURE_READ_HEALTH_DATA_HISTORY)==HealthConnectFeatures.FEATURE_STATUS_AVAILABLE)
        setOf(HealthPermission.PERMISSION_READ_HEALTH_DATA_HISTORY) else emptySet()
}
fun openHealthSettings(context:Context) {
    if(healthAccess(context)) try { context.startActivity(Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS)) } catch(_:Exception) {}
}

private const val HEALTH_PREFIX="health-connect:"
fun Reading.isHealthReading()=id.startsWith(HEALTH_PREFIX)
data class HealthSnapshot(val rows:List<Reading> = emptyList(),val available:Boolean=false,val granted:Boolean=false,val failed:Boolean=false,val expansion:Set<String> = emptySet(),val systemMetrics:Set<String> = emptySet(),val historyStartMillis:Long?=null,val historyLimited:Boolean=false)
internal data class Sample(val metric:String,val time:Instant,val value:Double,val id:String,val mealContext:String?=null,val secondary:Double?=null)
private fun sample(metric:String,time:Instant,value:Double,id:String,mealContext:String?=null)=Sample(metric,time,value,id,mealContext)
internal fun recordSamples(r:Record):List<Sample> = when(r) {
    is HeightRecord -> listOf(sample("height",r.time,r.height.inMeters*100,r.metadata.id))
    is WeightRecord -> listOf(sample("weight",r.time,r.weight.inKilograms,r.metadata.id))
    is BodyFatRecord -> listOf(sample("fat",r.time,r.percentage.value,r.metadata.id))
    is LeanBodyMassRecord -> listOf(sample("lean",r.time,r.mass.inKilograms,r.metadata.id))
    is HeartRateRecord -> r.samples.mapIndexed { i,s -> sample("HR",s.time,s.beatsPerMinute.toDouble(),r.metadata.id+":"+i) }
    is RestingHeartRateRecord -> listOf(sample("RHR",r.time,r.beatsPerMinute.toDouble(),r.metadata.id))
    is BloodPressureRecord -> listOf(Sample("BP",r.time,r.systolic.inMillimetersOfMercury,
        r.metadata.id,secondary=r.diastolic.inMillimetersOfMercury))
    is BodyTemperatureRecord -> listOf(sample("temp",r.time,r.temperature.inCelsius,r.metadata.id))
    is OxygenSaturationRecord -> listOf(sample("SpO2",r.time,r.percentage.value,r.metadata.id))
    is RespiratoryRateRecord -> listOf(sample("RR",r.time,r.rate,r.metadata.id))
    // Health Connect's glucose record represents blood glucose regardless of
    // meal relation. Keep manual fasting/postprandial records independent.
    is BloodGlucoseRecord -> {
        val context=when(r.relationToMeal) {
            BloodGlucoseRecord.RELATION_TO_MEAL_FASTING -> "fasting"
            BloodGlucoseRecord.RELATION_TO_MEAL_BEFORE_MEAL -> "before_meal"
            BloodGlucoseRecord.RELATION_TO_MEAL_AFTER_MEAL -> "after_meal"
            else -> null
        }
        listOf(sample("GLU",r.time,r.level.inMillimolesPerLiter,r.metadata.id,context))
    }
    is BasalBodyTemperatureRecord -> listOf(sample("basalTemp",r.time,r.temperature.inCelsius,r.metadata.id))
    is BasalMetabolicRateRecord -> listOf(sample("basalMetabolicRate",r.time,r.basalMetabolicRate.inKilocaloriesPerDay,r.metadata.id))
    is BodyWaterMassRecord -> listOf(sample("bodyWaterMass",r.time,r.mass.inKilograms,r.metadata.id))
    is BoneMassRecord -> listOf(sample("boneMass",r.time,r.mass.inKilograms,r.metadata.id))
    is HeartRateVariabilityRmssdRecord -> listOf(sample("HRV_RMSSD",r.time,r.heartRateVariabilityMillis,r.metadata.id))
    is Vo2MaxRecord -> listOf(sample("VO2max",r.time,r.vo2MillilitersPerMinuteKilogram,r.metadata.id))
    is CyclingPedalingCadenceRecord -> r.samples.mapIndexed { i,v -> sample("cyclingCadence",v.time,v.revolutionsPerMinute,r.metadata.id+":"+i) }
    is StepsCadenceRecord -> r.samples.mapIndexed { i,v -> sample("stepsCadence",v.time,v.rate,r.metadata.id+":"+i) }
    is SpeedRecord -> r.samples.mapIndexed { i,v -> sample("activitySpeed",v.time,v.speed.inMetersPerSecond,r.metadata.id+":"+i) }
    is PowerRecord -> r.samples.mapIndexed { i,v -> sample("activityPower",v.time,v.power.inWatts,r.metadata.id+":"+i) }
    is SkinTemperatureRecord -> r.deltas.mapIndexed { i,v -> sample("skinTempDelta",v.time,v.delta.inCelsius,r.metadata.id+":"+i) }
    is SleepSessionRecord -> listOfNotNull(
        r.stages.filter{it.stage==SleepSessionRecord.STAGE_TYPE_DEEP}.takeIf{it.isNotEmpty()}?.let { stages ->
            sample("deep",r.endTime,stages.sumOf{Duration.between(it.startTime,it.endTime).seconds}/60.0,r.metadata.id+":deep")
        },
        r.stages.filter{it.stage==SleepSessionRecord.STAGE_TYPE_REM}.takeIf{it.isNotEmpty()}?.let { stages ->
            sample("REM",r.endTime,stages.sumOf{Duration.between(it.startTime,it.endTime).seconds}/60.0,r.metadata.id+":rem")
        },
        r.stages.filter{it.stage==SleepSessionRecord.STAGE_TYPE_LIGHT}.takeIf{it.isNotEmpty()}?.let { stages ->
            sample("coreSleep",r.endTime,stages.sumOf{Duration.between(it.startTime,it.endTime).seconds}/60.0,r.metadata.id+":light")
        },
        r.stages.filter{it.stage in setOf(SleepSessionRecord.STAGE_TYPE_AWAKE,SleepSessionRecord.STAGE_TYPE_AWAKE_IN_BED)}.takeIf{it.isNotEmpty()}?.let { stages ->
            sample("awakeSleep",r.endTime,stages.sumOf{Duration.between(it.startTime,it.endTime).seconds}/60.0,r.metadata.id+":awake")
        })
    else -> emptyList()
}
internal fun projectHealthSamples(samples:List<Sample>,metrics:List<Metric>,note:String,dailyTotal:String):List<Reading> {
    val units=metrics.associate{it.id to it.unit}
    return samples.mapNotNull { s ->
        val unit=units[s.metric]?:return@mapNotNull null
        if(!s.value.isFinite() || s.secondary?.isFinite()==false)return@mapNotNull null
        Reading(HEALTH_PREFIX+s.metric+":"+s.id,s.metric,s.value,unit,s.value,unit,s.time.toEpochMilli(),
            note+(if(s.id.startsWith("day:"))" · "+dailyTotal else ""),s.mealContext,s.secondary)
    }.distinctBy{it.id}.sortedByDescending{it.time}
}
internal fun mergeHealthReadings(manual:List<Reading>,system:List<Reading>)=(manual+system).sortedByDescending{it.time}
internal fun summaryPins(explicit:Set<String>)=explicit.toSet()
internal fun visibleHealthRows(manual:List<Reading>,system:List<Reading>,nativeIds:Set<String>,enabled:Boolean)=
    if(enabled)mergeHealthReadings(manual,system) else manual.filter{displayMetricId(it.metric) !in nativeIds && !it.isHealthReading()}.sortedByDescending{it.time}
internal fun visibleHealthPins(explicit:Set<String>,nativeIds:Set<String>,enabled:Boolean)=
    if(enabled)normalizedDisplayIds(explicit.toList()).toSet() else normalizedDisplayIds(explicit.toList()).toSet()-nativeIds

internal class AggregateBinding<T:Any>(val id:String,val metric:AggregateMetric<T>,private val convert:(T)->Double) {
    fun value(result:AggregationResult):Double?=result[metric]?.let(convert)
}
internal fun aggregateBindings():Map<KClass<out Record>,List<AggregateBinding<*>>> = linkedMapOf(
    StepsRecord::class to listOf(AggregateBinding("steps",StepsRecord.COUNT_TOTAL){it.toDouble()}),
    DistanceRecord::class to listOf(AggregateBinding("distance",DistanceRecord.DISTANCE_TOTAL){it.inKilometers}),
    ActiveCaloriesBurnedRecord::class to listOf(AggregateBinding("energy",ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL){it.inKilocalories}),
    ExerciseSessionRecord::class to listOf(AggregateBinding("exercise",ExerciseSessionRecord.EXERCISE_DURATION_TOTAL){it.seconds/60.0}),
    SleepSessionRecord::class to listOf(AggregateBinding("sleep",SleepSessionRecord.SLEEP_DURATION_TOTAL){it.seconds/3600.0}),
    BasalMetabolicRateRecord::class to listOf(AggregateBinding("basalEnergy",BasalMetabolicRateRecord.BASAL_CALORIES_TOTAL){it.inKilocalories}),
    TotalCaloriesBurnedRecord::class to listOf(AggregateBinding("totalEnergy",TotalCaloriesBurnedRecord.ENERGY_TOTAL){it.inKilocalories}),
    ElevationGainedRecord::class to listOf(AggregateBinding("elevationGain",ElevationGainedRecord.ELEVATION_GAINED_TOTAL){it.inMeters}),
    FloorsClimbedRecord::class to listOf(AggregateBinding("floors",FloorsClimbedRecord.FLOORS_CLIMBED_TOTAL){it}),
    WheelchairPushesRecord::class to listOf(AggregateBinding("wheelchairPushes",WheelchairPushesRecord.COUNT_TOTAL){it.toDouble()}),
    HydrationRecord::class to listOf(AggregateBinding("dietaryWater",HydrationRecord.VOLUME_TOTAL){it.inMilliliters}),
    MindfulnessSessionRecord::class to listOf(AggregateBinding("mindfulness",MindfulnessSessionRecord.MINDFULNESS_DURATION_TOTAL){it.seconds/60.0}),
    NutritionRecord::class to listOf(
        AggregateBinding("dietaryEnergy",NutritionRecord.ENERGY_TOTAL){it.inKilocalories},
        AggregateBinding("dietaryEnergyFromFat",NutritionRecord.ENERGY_FROM_FAT_TOTAL){it.inKilocalories},
        AggregateBinding("dietaryCarbs",NutritionRecord.TOTAL_CARBOHYDRATE_TOTAL){it.inGrams},
        AggregateBinding("dietaryProtein",NutritionRecord.PROTEIN_TOTAL){it.inGrams},
        AggregateBinding("dietaryFat",NutritionRecord.TOTAL_FAT_TOTAL){it.inGrams},
        AggregateBinding("dietaryFiber",NutritionRecord.DIETARY_FIBER_TOTAL){it.inGrams},
        AggregateBinding("dietarySugar",NutritionRecord.SUGAR_TOTAL){it.inGrams},
        AggregateBinding("dietarySaturatedFat",NutritionRecord.SATURATED_FAT_TOTAL){it.inGrams},
        AggregateBinding("dietaryMonoFat",NutritionRecord.MONOUNSATURATED_FAT_TOTAL){it.inGrams},
        AggregateBinding("dietaryPolyFat",NutritionRecord.POLYUNSATURATED_FAT_TOTAL){it.inGrams},
        AggregateBinding("dietaryTransFat",NutritionRecord.TRANS_FAT_TOTAL){it.inGrams},
        AggregateBinding("dietaryUnsaturatedFat",NutritionRecord.UNSATURATED_FAT_TOTAL){it.inGrams},
        AggregateBinding("dietaryCholesterol",NutritionRecord.CHOLESTEROL_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryCaffeine",NutritionRecord.CAFFEINE_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryCalcium",NutritionRecord.CALCIUM_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryChloride",NutritionRecord.CHLORIDE_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryCopper",NutritionRecord.COPPER_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryIron",NutritionRecord.IRON_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryMagnesium",NutritionRecord.MAGNESIUM_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryManganese",NutritionRecord.MANGANESE_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryPhosphorus",NutritionRecord.PHOSPHORUS_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryPotassium",NutritionRecord.POTASSIUM_TOTAL){it.inMilligrams},
        AggregateBinding("dietarySodium",NutritionRecord.SODIUM_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryZinc",NutritionRecord.ZINC_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryBiotin",NutritionRecord.BIOTIN_TOTAL){it.inMicrograms},
        AggregateBinding("dietaryChromium",NutritionRecord.CHROMIUM_TOTAL){it.inMicrograms},
        AggregateBinding("dietaryFolate",NutritionRecord.FOLATE_TOTAL){it.inMicrograms},
        AggregateBinding("dietaryFolicAcid",NutritionRecord.FOLIC_ACID_TOTAL){it.inMicrograms},
        AggregateBinding("dietaryIodine",NutritionRecord.IODINE_TOTAL){it.inMicrograms},
        AggregateBinding("dietaryMolybdenum",NutritionRecord.MOLYBDENUM_TOTAL){it.inMicrograms},
        AggregateBinding("dietarySelenium",NutritionRecord.SELENIUM_TOTAL){it.inMicrograms},
        AggregateBinding("dietaryVitaminA",NutritionRecord.VITAMIN_A_TOTAL){it.inMicrograms},
        AggregateBinding("dietaryVitaminB12",NutritionRecord.VITAMIN_B12_TOTAL){it.inMicrograms},
        AggregateBinding("dietaryVitaminD",NutritionRecord.VITAMIN_D_TOTAL){it.inMicrograms},
        AggregateBinding("dietaryVitaminK",NutritionRecord.VITAMIN_K_TOTAL){it.inMicrograms},
        AggregateBinding("dietaryNiacin",NutritionRecord.NIACIN_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryPantothenicAcid",NutritionRecord.PANTOTHENIC_ACID_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryRiboflavin",NutritionRecord.RIBOFLAVIN_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryThiamin",NutritionRecord.THIAMIN_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryVitaminB6",NutritionRecord.VITAMIN_B6_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryVitaminC",NutritionRecord.VITAMIN_C_TOTAL){it.inMilligrams},
        AggregateBinding("dietaryVitaminE",NutritionRecord.VITAMIN_E_TOTAL){it.inMilligrams},
    )
)
internal fun aggregateSamples(bindings:List<AggregateBinding<*>>,result:AggregationResult,time:Instant,id:String)=bindings.mapNotNull{ binding ->
    binding.value(result)?.let{sample(binding.id,time,it,id+":"+binding.id)}
}

internal val directMetricIds:Map<KClass<out Record>,Set<String>> = mapOf(
    HeightRecord::class to setOf("height"), WeightRecord::class to setOf("weight"),
    BodyFatRecord::class to setOf("fat"), LeanBodyMassRecord::class to setOf("lean"),
    HeartRateRecord::class to setOf("HR"), RestingHeartRateRecord::class to setOf("RHR"),
    BloodPressureRecord::class to setOf("BP"), BodyTemperatureRecord::class to setOf("temp"),
    OxygenSaturationRecord::class to setOf("SpO2"), RespiratoryRateRecord::class to setOf("RR"),
    BloodGlucoseRecord::class to setOf("GLU"),
    SleepSessionRecord::class to setOf("deep","REM","coreSleep","awakeSleep"),
    BasalBodyTemperatureRecord::class to setOf("basalTemp"), BasalMetabolicRateRecord::class to setOf("basalMetabolicRate"),
    BodyWaterMassRecord::class to setOf("bodyWaterMass"), BoneMassRecord::class to setOf("boneMass"),
    HeartRateVariabilityRmssdRecord::class to setOf("HRV_RMSSD"), Vo2MaxRecord::class to setOf("VO2max"),
    CyclingPedalingCadenceRecord::class to setOf("cyclingCadence"), StepsCadenceRecord::class to setOf("stepsCadence"),
    SpeedRecord::class to setOf("activitySpeed"), PowerRecord::class to setOf("activityPower"),
    SkinTemperatureRecord::class to setOf("skinTempDelta")
)
internal fun supportedMetricIds(types:Set<KClass<out Record>>):Set<String> {
    val aggregates=aggregateBindings()
    return types.flatMap { type -> directMetricIds[type].orEmpty() + aggregates[type].orEmpty().map{it.id} }.toSet()
}
fun systemMetricIds(context:Context):Set<String> =
    if(!healthAccess(context)) emptySet() else runCatching { supportedMetricIds(supportedTypes(HealthConnectClient.getOrCreate(context))) }.getOrDefault(emptySet())
/** Health Connect official record category table (not an API for a user's
 * health app layout). Map by record type; preserve original catalog IDs. */
internal enum class HealthConnectCategory(val key:String,val labelRes:Int,val english:String) {
    ACTIVITY("Activity",R.string.hc_category_activity,"Activity"),
    BODY("Body",R.string.hc_category_body,"Body Measurement"),
    CYCLE("Cycle Tracking",R.string.hc_category_cycle,"Cycle Tracking"),
    NUTRITION("Dietary intake",R.string.hc_category_nutrition,"Nutrition"),
    SLEEP("Sleep",R.string.hc_category_sleep,"Sleep"),
    VITALS("Vitals",R.string.hc_category_vitals,"Vitals"),
    WELLNESS("Wellbeing",R.string.hc_category_wellness,"Wellness")
}
private val nativeTaxonomy:Map<String,HealthConnectCategory> by lazy {
    val byCategory=mapOf(
        HealthConnectCategory.ACTIVITY to setOf<KClass<out Record>>(ActiveCaloriesBurnedRecord::class,ExerciseSessionRecord::class,DistanceRecord::class,StepsRecord::class,
            CyclingPedalingCadenceRecord::class,ElevationGainedRecord::class,FloorsClimbedRecord::class,PowerRecord::class,SpeedRecord::class,
            StepsCadenceRecord::class,TotalCaloriesBurnedRecord::class,Vo2MaxRecord::class,WheelchairPushesRecord::class),
        HealthConnectCategory.BODY to setOf(HeightRecord::class,WeightRecord::class,BodyFatRecord::class,LeanBodyMassRecord::class,
            BasalMetabolicRateRecord::class,BodyWaterMassRecord::class,BoneMassRecord::class),
        HealthConnectCategory.CYCLE to setOf(BasalBodyTemperatureRecord::class),
        HealthConnectCategory.NUTRITION to setOf(HydrationRecord::class,NutritionRecord::class),
        HealthConnectCategory.SLEEP to setOf(SleepSessionRecord::class),
        HealthConnectCategory.VITALS to setOf(HeartRateRecord::class,RestingHeartRateRecord::class,BloodPressureRecord::class,BodyTemperatureRecord::class,
            OxygenSaturationRecord::class,RespiratoryRateRecord::class,BloodGlucoseRecord::class,HeartRateVariabilityRmssdRecord::class,SkinTemperatureRecord::class),
        HealthConnectCategory.WELLNESS to setOf(MindfulnessSessionRecord::class)
    )
    byCategory.flatMap{(category,types)->supportedMetricIds(types).map{it to category}}.toMap()
}
internal fun nativeCategory(metricId:String):HealthConnectCategory?=nativeTaxonomy[metricId]
internal fun nativeCategoryLabels(context:Context):Map<HealthConnectCategory,String> =
    HealthConnectCategory.entries.associateWith{context.getString(it.labelRes)}

private val knownNativeIds: Set<String> by lazy {
    supportedMetricIds(originalTypes+expandedTypes+setOf(SkinTemperatureRecord::class,MindfulnessSessionRecord::class))
}
internal fun nativeMetricIds():Set<String> = knownNativeIds

internal fun browseMetrics(metrics:List<Metric>,segment:Int,systemIds:Set<String>,query:String,
                           connected:Boolean=true,nativeIds:Set<String> = systemIds,localRecordIds:Set<String> = emptySet(),
                           categoryLabels:Map<HealthConnectCategory,String> = emptyMap()):List<Metric> =
    metrics.filter { metric ->
        if(!metric.isCustom && metric.id in legacyGlucoseIds)return@filter false
        val system=!metric.isCustom && metric.id in systemIds
        // Actual system definitions stay hidden until connection is confirmed.
        // A local historical record remains discoverable even if it used a native
        // metric definition before connection or that type isn't device-supported.
        val allowed=metric.availableLocally || (connected && system) || metric.id in localRecordIds
        val chosen=if(!connected && segment==1)0 else segment
        val category=if(connected && system)nativeCategory(metric.id) else null
        val search=metric.search+" "+(category?.english.orEmpty())+" "+(categoryLabels[category].orEmpty())
        allowed && (when(chosen){1->system;2->metric.supplemental && !metric.isCustom;3->metric.isCustom;else->true}) &&
        search.contains(query.trim(),true)
    }

internal fun normalizedMetricName(name:String):String =
    java.text.Normalizer.normalize(name,java.text.Normalizer.Form.NFKC).trim().lowercase(java.util.Locale.ROOT)
        .replace(Regex("""\s+""")," ")
internal fun nativeMetricNames(metrics:List<Metric>,nativeIds:Set<String>):Set<String> =
    metrics.filter{it.id in nativeIds || it.id in legacyGlucoseIds}.flatMap{it.aliases+it.title+it.id}.map(::normalizedMetricName).toSet()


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
internal fun healthHistoryStart(date:LocalDate,firstObserved:LocalDate,historyGranted:Boolean):LocalDate {
    val yearStart=date.minusYears(1)
    if(historyGranted) return yearStart
    // The default read window begins 30 days before the first permission grant,
    // not 30 days before every query. We cannot access that grant timestamp, so
    // first observed grant is a conservative bound (with timezone/DST margin).
    val safeStart=minOf(date,firstObserved).minusDays(28)
    return maxOf(yearStart,safeStart)
}

suspend fun loadHealth(context:Context,metrics:List<Metric>):HealthSnapshot {
    if(!healthAccess(context)) return HealthSnapshot()
    val client=try{HealthConnectClient.getOrCreate(context)}catch(_:Exception){return HealthSnapshot(available=true,failed=true)}
    val types=supportedTypes(client)
    val systemIds=supportedMetricIds(types)
    val granted=try{client.permissionController.getGrantedPermissions()}catch(e:CancellationException){throw e}catch(_:Exception){return HealthSnapshot(available=true,failed=true,systemMetrics=systemIds)}
    val readPermissions=types.map(HealthPermission::getReadPermission).toSet()
    val any=granted.any{it in readPermissions}
    val accessPrefs=context.getSharedPreferences("health_access",Context.MODE_PRIVATE)
    if(!any) {
        accessPrefs.edit().remove("first_observed_grant").apply()
        return HealthSnapshot(available=true,systemMetrics=systemIds)
    }
    val end=Instant.now()
    val zone=ZoneId.systemDefault()
    val history=HealthPermission.PERMISSION_READ_HEALTH_DATA_HISTORY in granted
    val date=end.atZone(zone).toLocalDate()
    val observed=accessPrefs.getString("first_observed_grant",null)?.let {
        runCatching {LocalDate.parse(it)}.getOrNull()
    } ?: date.also { accessPrefs.edit().putString("first_observed_grant",it.toString()).apply() }
    val startDate=healthHistoryStart(date,observed,history)
    val start=startDate.atStartOfDay(zone).toInstant()
    val limited=startDate>date.minusYears(1)
    val result=queryHealthSamples(client,types,granted,start,end)
    return HealthSnapshot(projectHealthSamples(result.samples,metrics,context.getString(R.string.hc_source),
        context.getString(R.string.hc_daily_total)),true,any,result.failed,expansionPermissions(readPermissions,granted),systemIds,start.toEpochMilli(),limited)
}

internal suspend fun canReadWidgetMetric(context:Context,id:String):Boolean {
    if(!healthAccess(context))return false
    return try {
        val client=HealthConnectClient.getOrCreate(context)
        val granted=client.permissionController.getGrantedPermissions()
        supportedTypes(client).any{id in supportedMetricIds(setOf(it)) && HealthPermission.getReadPermission(it) in granted}
    }catch(e:CancellationException){throw e}catch(_:Exception){false}
}

private data class HealthQueryResult(val samples:List<Sample>,val failed:Boolean)
private suspend fun queryHealthSamples(client:HealthConnectClient,types:Set<KClass<out Record>>,granted:Set<String>,
                                       start:Instant,end:Instant,target:String?=null):HealthQueryResult {
    val zone=ZoneId.systemDefault()
    val range=TimeRangeFilter.between(start,end)
    val samples=mutableListOf<Sample>()
    var failed=false
    suspend fun read(type:KClass<out Record>, operation:suspend ()->List<Sample>) {
        if(type in types && HealthPermission.getReadPermission(type) in granted && (target==null || target in directMetricIds[type].orEmpty())) {
            try { samples.addAll(operation().filter{target==null || (it.metric==target && it.time>=start && it.time<end)}) }catch(e:CancellationException){throw e}catch(_:Exception){failed=true}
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
    read(BasalBodyTemperatureRecord::class){client.readAll<BasalBodyTemperatureRecord>(range,::recordSamples)}
    read(BasalMetabolicRateRecord::class){client.readAll<BasalMetabolicRateRecord>(range,::recordSamples)}
    read(BodyWaterMassRecord::class){client.readAll<BodyWaterMassRecord>(range,::recordSamples)}
    read(BoneMassRecord::class){client.readAll<BoneMassRecord>(range,::recordSamples)}
    read(HeartRateVariabilityRmssdRecord::class){client.readAll<HeartRateVariabilityRmssdRecord>(range,::recordSamples)}
    read(Vo2MaxRecord::class){client.readAll<Vo2MaxRecord>(range,::recordSamples)}
    read(CyclingPedalingCadenceRecord::class){client.readAll<CyclingPedalingCadenceRecord>(range,::recordSamples)}
    read(StepsCadenceRecord::class){client.readAll<StepsCadenceRecord>(range,::recordSamples)}
    read(SpeedRecord::class){client.readAll<SpeedRecord>(range,::recordSamples)}
    read(PowerRecord::class){client.readAll<PowerRecord>(range,::recordSamples)}
    read(SkinTemperatureRecord::class){client.readAll<SkinTemperatureRecord>(range,::recordSamples)}
    // Use Health Connect's priority-aware aggregation for activity and sleep totals.
    val aggregateRange=TimeRangeFilter.between(LocalDateTime.ofInstant(start,zone),LocalDateTime.ofInstant(end,zone))
    // Query groups independently so an unsupported nutrient or provider bug cannot
    // wipe all other metrics from the display.
    for ((type,allBindings) in aggregateBindings()) {
        val bindings=if(target==null)allBindings else allBindings.filter{it.id==target}
        if(bindings.isEmpty() || type !in types || HealthPermission.getReadPermission(type) !in granted) continue
        try {
            val requested=bindings.map{it.metric}.toSet()
            client.aggregateGroupByPeriod(AggregateGroupByPeriodRequest(requested,aggregateRange,Period.ofDays(1))).forEach{ bucket ->
                val t=bucket.endTime.atZone(zone).toInstant().minusMillis(1)
                val id="day:"+bucket.startTime.toString()
                samples.addAll(aggregateSamples(bindings,bucket.result,t,id))
            }
        }catch(e:CancellationException){throw e}catch(_:Exception){failed=true}
    }
    return HealthQueryResult(samples,failed)
}

internal data class HealthRangeResult(val rows:List<Reading> = emptyList(),val coveredStart:Long?=null,val coveredEnd:Long?=null,val complete:Boolean=false)
internal fun missingHealthRange(requestStart:Long,requestEnd:Long,snapshotStart:Long,allowedStart:Long?,now:Long):Pair<Long,Long>? {
    val start=maxOf(requestStart,allowedStart?:requestStart)
    val end=minOf(requestEnd,snapshotStart,now)
    return if(end>start)start to end else null
}

/** Historical detail viewport only: fetch the uncovered portion for the selected
 * metric and keep it in memory. Never invent coverage on failure/revocation. */
internal suspend fun loadHealthRange(context:Context,metric:Metric,requestedStart:Long,requestedEnd:Long,snapshotStart:Long):HealthRangeResult {
    if(!healthAccess(context) || metric.isCustom) return HealthRangeResult()
    val client=try{HealthConnectClient.getOrCreate(context)}catch(_:Exception){return HealthRangeResult()}
    val types=supportedTypes(client)
    val granted=try{client.permissionController.getGrantedPermissions()}catch(e:CancellationException){throw e}catch(_:Exception){return HealthRangeResult()}
    val typed=types.filter{metric.id in supportedMetricIds(setOf(it)) && HealthPermission.getReadPermission(it) in granted}.toSet()
    if(typed.isEmpty())return HealthRangeResult()
    val now=Instant.now()
    val zone=ZoneId.systemDefault()
    val fullHistory=HealthPermission.PERMISSION_READ_HEALTH_DATA_HISTORY in granted
    val date=now.atZone(zone).toLocalDate()
    val observed=context.getSharedPreferences("health_access",Context.MODE_PRIVATE).getString("first_observed_grant",null)?.let{
        runCatching{LocalDate.parse(it)}.getOrNull()
    } ?: date
    val allowedStart=if(fullHistory)null else minOf(observed,date).minusDays(28).atStartOfDay(zone).toInstant().toEpochMilli()
    val (startMillis,endMillis)=missingHealthRange(requestedStart,requestedEnd,snapshotStart,allowedStart,now.toEpochMilli())
        ?: return HealthRangeResult()
    val result=queryHealthSamples(client,typed,granted,Instant.ofEpochMilli(startMillis),Instant.ofEpochMilli(endMillis),metric.id)
    return HealthRangeResult(projectHealthSamples(result.samples,listOf(metric),context.getString(R.string.hc_source),
        context.getString(R.string.hc_daily_total)),if(result.failed)null else startMillis,if(result.failed)null else endMillis,!result.failed)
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
