package com.ct106.healthmore

import android.content.Context
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.*
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.units.*
import java.time.Instant
import java.time.ZoneId
import kotlin.math.roundToLong
import kotlin.reflect.KClass

/** Instantaneous and interval records use their actual native shape. */
internal val nativeInstantWriteTypes:Map<String,KClass<out Record>> = mapOf(
    "height" to HeightRecord::class,"weight" to WeightRecord::class,
    "fat" to BodyFatRecord::class,"lean" to LeanBodyMassRecord::class,
    "RHR" to RestingHeartRateRecord::class,"BP" to BloodPressureRecord::class,
    "temp" to BodyTemperatureRecord::class,"SpO2" to OxygenSaturationRecord::class,
    "RR" to RespiratoryRateRecord::class,"GLU" to BloodGlucoseRecord::class,
    "basalTemp" to BasalBodyTemperatureRecord::class,"basalMetabolicRate" to BasalMetabolicRateRecord::class,
    "bodyWaterMass" to BodyWaterMassRecord::class,"boneMass" to BoneMassRecord::class,
    "HRV_RMSSD" to HeartRateVariabilityRmssdRecord::class,"VO2max" to Vo2MaxRecord::class
)
internal val nativeNumericIntervalTypes:Map<String,KClass<out Record>> = mapOf(
    "steps" to StepsRecord::class,"distance" to DistanceRecord::class,
    "energy" to ActiveCaloriesBurnedRecord::class,"totalEnergy" to TotalCaloriesBurnedRecord::class,
    "elevationGain" to ElevationGainedRecord::class,"floors" to FloorsClimbedRecord::class,
    "wheelchairPushes" to WheelchairPushesRecord::class,"dietaryWater" to HydrationRecord::class,
    "HR" to HeartRateRecord::class,"cyclingCadence" to CyclingPedalingCadenceRecord::class,
    "stepsCadence" to StepsCadenceRecord::class,"activitySpeed" to SpeedRecord::class,
    "activityPower" to PowerRecord::class,"skinTempDelta" to SkinTemperatureRecord::class
)
internal val nativeSeriesIds=setOf("HR","cyclingCadence","stepsCadence","activitySpeed","activityPower","skinTempDelta")
internal val nativeNutritionWriteTypes=aggregateBindings().getValue(NutritionRecord::class).associate{it.id to NutritionRecord::class}
internal val nativeIntervalWriteTypes:Map<String,KClass<out Record>> = nativeNumericIntervalTypes+nativeNutritionWriteTypes
internal val nativeWriteTypes=nativeInstantWriteTypes+nativeIntervalWriteTypes
internal data class NativeInterval(val startMillis:Long,val endMillis:Long){
    init{require(startMillis<endMillis){"An actual nonzero interval is required"}}
}
internal const val NATIVE_ENTRY_PREFIX="healthmore-manual:"
internal fun Metric.canCreateReading()=availableLocally || id in nativeWriteTypes
internal fun nativeWritePermissions(id:String):Set<String> = nativeWriteTypes[displayMetricId(id)]?.let{setOf(HealthPermission.getReadPermission(it),HealthPermission.getWritePermission(it))}.orEmpty()
internal fun nativeWritePermission(id:String):String?=nativeWriteTypes[displayMetricId(id)]?.let(HealthPermission::getWritePermission)
internal fun nativeInsertMetadata(attempt:String)=Metadata.manualEntry(NATIVE_ENTRY_PREFIX+attempt,1)
internal fun nativeRecordForMeasurement(row:Reading,metadata:Metadata,interval:NativeInterval?=null):Record {
    if(displayMetricId(row.metric) in nativeIntervalWriteTypes)return nativeIntervalRecord(row,metadata,requireNotNull(interval))
    val time=Instant.ofEpochMilli(row.time)
    val offset=ZoneId.systemDefault().rules.getOffset(time)
    val value=row.value
    require(value.isFinite())
    return when(displayMetricId(row.metric)){
        "height"->HeightRecord(time,offset,Length.meters(value/100.0),metadata)
        "weight"->WeightRecord(time,offset,Mass.kilograms(value),metadata)
        "fat"->BodyFatRecord(time,offset,Percentage(value),metadata)
        "lean"->LeanBodyMassRecord(time,offset,Mass.kilograms(value),metadata)
        "RHR"->{require(value==value.roundToLong().toDouble());RestingHeartRateRecord(time,offset,value.roundToLong(),metadata)}
        "BP"->BloodPressureRecord(time,offset,metadata,Pressure.millimetersOfMercury(value),
            Pressure.millimetersOfMercury(requireNotNull(row.secondary)))
        "temp"->BodyTemperatureRecord(time,offset,metadata,Temperature.celsius(value))
        "SpO2"->OxygenSaturationRecord(time,offset,Percentage(value),metadata)
        "RR"->RespiratoryRateRecord(time,offset,value,metadata)
        "GLU"->BloodGlucoseRecord(time,offset,metadata,BloodGlucose.millimolesPerLiter(value),relationToMeal=when(readingMealContext(row)){
            "fasting"->BloodGlucoseRecord.RELATION_TO_MEAL_FASTING
            "before_meal"->BloodGlucoseRecord.RELATION_TO_MEAL_BEFORE_MEAL
            "after_meal"->BloodGlucoseRecord.RELATION_TO_MEAL_AFTER_MEAL
            else->BloodGlucoseRecord.RELATION_TO_MEAL_UNKNOWN
        })
        "basalTemp"->BasalBodyTemperatureRecord(time,offset,metadata,Temperature.celsius(value))
        "basalMetabolicRate"->BasalMetabolicRateRecord(time,offset,Power.kilocaloriesPerDay(value),metadata)
        "bodyWaterMass"->BodyWaterMassRecord(time,offset,Mass.kilograms(value),metadata)
        "boneMass"->BoneMassRecord(time,offset,Mass.kilograms(value),metadata)
        "HRV_RMSSD"->HeartRateVariabilityRmssdRecord(time,offset,value,metadata)
        "VO2max"->Vo2MaxRecord(time,offset,metadata,value)
        else->error("Unsupported native measurement")
    }
}
internal fun nativeWriteSupported(context:Context,metricId:String):Boolean{
    if(!healthAccess(context))return false
    val type=nativeWriteTypes[displayMetricId(metricId)]?:return false
    return runCatching{type in supportedTypes(HealthConnectClient.getOrCreate(context))}.getOrDefault(false)
}
internal suspend fun nativeWriteGranted(context:Context,metricId:String):Boolean {
    val permissions=nativeWritePermissions(metricId)
    if(permissions.isEmpty())return false
    if(!healthAccess(context))return false
    val client=HealthConnectClient.getOrCreate(context)
    val type=nativeWriteTypes[displayMetricId(metricId)]?:return false
    if(type !in supportedTypes(client))return false
    return client.permissionController.getGrantedPermissions().containsAll(permissions)
}
internal suspend fun writeNativeMeasurement(context:Context,row:Reading,attempt:String,interval:NativeInterval?=null) {
    check(context.getSharedPreferences("settings",Context.MODE_PRIVATE).getBoolean("show_system_health",false))
    check(nativeWriteGranted(context,row.metric))
    val client=HealthConnectClient.getOrCreate(context)
    val record=nativeRecordForMeasurement(row,nativeInsertMetadata(attempt),interval)
    check(client.insertRecords(listOf(record)).recordIdsList.single().isNotBlank())
}
