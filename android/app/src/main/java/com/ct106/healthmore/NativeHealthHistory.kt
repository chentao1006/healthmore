@file:OptIn(androidx.health.connect.client.feature.ExperimentalMindfulnessSessionApi::class)
package com.ct106.healthmore

import android.content.Context
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.*
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import java.time.*
import kotlin.reflect.KClass

/** Raw provider records are transient and separate from the daily aggregate chart. */
internal data class NativeHistoryItem(val reading:Reading,val sourcePackage:String,val start:Long?=null,val end:Long?=null)
internal data class NativeHistoryCursor(val start:Instant,val end:Instant,val token:String?,val limited:Boolean)
internal data class NativeHistoryPage(val items:List<NativeHistoryItem>,val next:NativeHistoryCursor?,val limited:Boolean,val start:Long?,val available:Boolean=true)

internal fun rawNativeType(metric:String):KClass<out Record>?{
    // Basal energy is a derived aggregate of a rate; no corresponding raw energy quantity.
    if(metric=="basalEnergy")return null
    return directMetricIds.entries.firstOrNull{metric in it.value}?.key ?:
        aggregateBindings().entries.firstOrNull{(_,bindings)->bindings.any{it.id==metric}}?.key
}

private fun nutrientValue(r:NutritionRecord,id:String):Double?=when(id){
    "dietaryEnergy"->r.energy?.inKilocalories
    "dietaryEnergyFromFat"->r.energyFromFat?.inKilocalories
    "dietaryCarbs"->r.totalCarbohydrate?.inGrams
    "dietaryProtein"->r.protein?.inGrams
    "dietaryFat"->r.totalFat?.inGrams
    "dietaryFiber"->r.dietaryFiber?.inGrams
    "dietarySugar"->r.sugar?.inGrams
    "dietarySaturatedFat"->r.saturatedFat?.inGrams
    "dietaryMonoFat"->r.monounsaturatedFat?.inGrams
    "dietaryPolyFat"->r.polyunsaturatedFat?.inGrams
    "dietaryTransFat"->r.transFat?.inGrams
    "dietaryUnsaturatedFat"->r.unsaturatedFat?.inGrams
    "dietaryCholesterol"->r.cholesterol?.inMilligrams
    "dietaryCaffeine"->r.caffeine?.inMilligrams
    "dietaryCalcium"->r.calcium?.inMilligrams
    "dietaryChloride"->r.chloride?.inMilligrams
    "dietaryCopper"->r.copper?.inMilligrams
    "dietaryIron"->r.iron?.inMilligrams
    "dietaryMagnesium"->r.magnesium?.inMilligrams
    "dietaryManganese"->r.manganese?.inMilligrams
    "dietaryPhosphorus"->r.phosphorus?.inMilligrams
    "dietaryPotassium"->r.potassium?.inMilligrams
    "dietarySodium"->r.sodium?.inMilligrams
    "dietaryZinc"->r.zinc?.inMilligrams
    "dietaryBiotin"->r.biotin?.inMicrograms
    "dietaryChromium"->r.chromium?.inMicrograms
    "dietaryFolate"->r.folate?.inMicrograms
    "dietaryFolicAcid"->r.folicAcid?.inMicrograms
    "dietaryIodine"->r.iodine?.inMicrograms
    "dietaryMolybdenum"->r.molybdenum?.inMicrograms
    "dietarySelenium"->r.selenium?.inMicrograms
    "dietaryVitaminA"->r.vitaminA?.inMicrograms
    "dietaryVitaminB12"->r.vitaminB12?.inMicrograms
    "dietaryVitaminD"->r.vitaminD?.inMicrograms
    "dietaryVitaminK"->r.vitaminK?.inMicrograms
    "dietaryNiacin"->r.niacin?.inMilligrams
    "dietaryPantothenicAcid"->r.pantothenicAcid?.inMilligrams
    "dietaryRiboflavin"->r.riboflavin?.inMilligrams
    "dietaryThiamin"->r.thiamin?.inMilligrams
    "dietaryVitaminB6"->r.vitaminB6?.inMilligrams
    "dietaryVitaminC"->r.vitaminC?.inMilligrams
    "dietaryVitaminE"->r.vitaminE?.inMilligrams
    else->null
}

internal fun nativeRawItems(record:Record,metric:Metric):List<NativeHistoryItem>{
    val samples=when(record){
        is StepsRecord->listOf(Sample("steps",record.endTime,record.count.toDouble(),record.metadata.id))
        is DistanceRecord->listOf(Sample("distance",record.endTime,record.distance.inKilometers,record.metadata.id))
        is ActiveCaloriesBurnedRecord->listOf(Sample("energy",record.endTime,record.energy.inKilocalories,record.metadata.id))
        is TotalCaloriesBurnedRecord->listOf(Sample("totalEnergy",record.endTime,record.energy.inKilocalories,record.metadata.id))
        is ElevationGainedRecord->listOf(Sample("elevationGain",record.endTime,record.elevation.inMeters,record.metadata.id))
        is FloorsClimbedRecord->listOf(Sample("floors",record.endTime,record.floors,record.metadata.id))
        is WheelchairPushesRecord->listOf(Sample("wheelchairPushes",record.endTime,record.count.toDouble(),record.metadata.id))
        is HydrationRecord->listOf(Sample("dietaryWater",record.endTime,record.volume.inMilliliters,record.metadata.id))
        is ExerciseSessionRecord->listOf(Sample("exercise",record.endTime,Duration.between(record.startTime,record.endTime).toMillis()/60000.0,record.metadata.id))
        is MindfulnessSessionRecord->listOf(Sample("mindfulness",record.endTime,Duration.between(record.startTime,record.endTime).toMillis()/60000.0,record.metadata.id))
        is NutritionRecord->listOfNotNull(nutrientValue(record,metric.id)?.let{Sample(metric.id,record.endTime,it,record.metadata.id)})
        is SleepSessionRecord->{
            if(metric.id=="sleep")listOf(Sample("sleep",record.endTime,Duration.between(record.startTime,record.endTime).toMillis()/3600000.0,record.metadata.id))
            else record.stages.mapIndexedNotNull{index,stage->
                val id=when(stage.stage){
                    SleepSessionRecord.STAGE_TYPE_DEEP->"deep"
                    SleepSessionRecord.STAGE_TYPE_REM->"REM"
                    SleepSessionRecord.STAGE_TYPE_LIGHT->"coreSleep"
                    SleepSessionRecord.STAGE_TYPE_AWAKE,SleepSessionRecord.STAGE_TYPE_AWAKE_IN_BED->"awakeSleep"
                    else->null
                }
                if(id!=metric.id)null else Sample(id,stage.endTime,Duration.between(stage.startTime,stage.endTime).toMillis()/60000.0,record.metadata.id+":stage:"+index)
            }
        }
        else->recordSamples(record)
    }.filter{it.metric==metric.id}
    val origin=record.metadata.dataOrigin.packageName
    return projectHealthSamples(samples,listOf(metric),"","").map{reading->
        val id=reading.id.substringAfter("health-connect:"+metric.id+":")
        val stage=(record as? SleepSessionRecord)?.stages?.getOrNull(id.substringAfterLast(":stage:","").toIntOrNull()?:-1)
        // The SDK's IntervalRecord interface is internal; concrete interval types expose their timestamps.
        val interval=when(record){
            is StepsRecord->record.startTime to record.endTime
            is DistanceRecord->record.startTime to record.endTime
            is ActiveCaloriesBurnedRecord->record.startTime to record.endTime
            is TotalCaloriesBurnedRecord->record.startTime to record.endTime
            is ElevationGainedRecord->record.startTime to record.endTime
            is FloorsClimbedRecord->record.startTime to record.endTime
            is WheelchairPushesRecord->record.startTime to record.endTime
            is HydrationRecord->record.startTime to record.endTime
            is ExerciseSessionRecord->record.startTime to record.endTime
            is MindfulnessSessionRecord->record.startTime to record.endTime
            is NutritionRecord->record.startTime to record.endTime
            is SleepSessionRecord->record.startTime to record.endTime
            is HeartRateRecord->record.startTime to record.endTime
            is CyclingPedalingCadenceRecord->record.startTime to record.endTime
            is StepsCadenceRecord->record.startTime to record.endTime
            is SpeedRecord->record.startTime to record.endTime
            is PowerRecord->record.startTime to record.endTime
            is SkinTemperatureRecord->record.startTime to record.endTime
            else->null
        }
        NativeHistoryItem(reading,origin,stage?.startTime?.toEpochMilli()?:interval?.first?.toEpochMilli(),stage?.endTime?.toEpochMilli()?:interval?.second?.toEpochMilli())
    }
}

internal suspend fun loadNativeHistoryPage(context:Context,metric:Metric,cursor:NativeHistoryCursor?=null):NativeHistoryPage{
    if(!healthAccess(context))return NativeHistoryPage(emptyList(),null,false,null,false)
    val type=rawNativeType(metric.id)?:return NativeHistoryPage(emptyList(),null,false,null,false)
    val client=HealthConnectClient.getOrCreate(context)
    val granted=client.permissionController.getGrantedPermissions()
    if(type !in supportedTypes(client) || HealthPermission.getReadPermission(type) !in granted)
        return NativeHistoryPage(emptyList(),null,false,null,false)
    val now=Instant.now();val zone=ZoneId.systemDefault();val date=now.atZone(zone).toLocalDate()
    val history=HealthPermission.PERMISSION_READ_HEALTH_DATA_HISTORY in granted
    val observed=context.getSharedPreferences("health_access",Context.MODE_PRIVATE).getString("first_observed_grant",null)?.let{
        runCatching{LocalDate.parse(it)}.getOrNull()
    }?:date
    val start=if(history)Instant.EPOCH else minOf(observed,date).minusDays(28).atStartOfDay(zone).toInstant()
    // Bound each request to 100 native records. Keep the same interval across page tokens.
    // If permission is changed during pagination, discard token and restart safely.
    val current=cursor?.takeIf{it.start==start && it.limited==!history}?:NativeHistoryCursor(start,now,null,!history)
    val response=client.readRecords(ReadRecordsRequest(type,TimeRangeFilter.between(current.start,current.end),ascendingOrder=false,pageSize=100,pageToken=current.token))
    val next=response.pageToken?.takeIf{it.isNotBlank()}?.let{current.copy(token=it)}
    return NativeHistoryPage(response.records.flatMap{nativeRawItems(it,metric)}.sortedByDescending{it.reading.time},next,!history,if(history)null else start.toEpochMilli())
}
