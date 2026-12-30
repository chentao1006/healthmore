package com.ct106.healthmore

import androidx.health.connect.client.records.*
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.units.*
import java.time.Instant
import java.time.ZoneId
import kotlin.math.roundToLong

/** No synthetic interval: both endpoints are supplied by the user. A series
 * contains one actual sample at the explicitly labeled start/sample time. */
internal fun nativeIntervalRecord(row:Reading,metadata:Metadata,interval:NativeInterval):Record {
    val start=Instant.ofEpochMilli(interval.startMillis);val end=Instant.ofEpochMilli(interval.endMillis)
    val zone=ZoneId.systemDefault();val a=zone.rules.getOffset(start);val b=zone.rules.getOffset(end)
    val value=row.value;require(value.isFinite())
    fun integer():Long {val n=value.roundToLong();require(n.toDouble()==value);return n}
    return when(row.metric){
        "steps"->StepsRecord(start,a,end,b,integer(),metadata)
        "distance"->DistanceRecord(start,a,end,b,Length.kilometers(value),metadata)
        "energy"->ActiveCaloriesBurnedRecord(start,a,end,b,Energy.kilocalories(value),metadata)
        "totalEnergy"->TotalCaloriesBurnedRecord(start,a,end,b,Energy.kilocalories(value),metadata)
        "elevationGain"->ElevationGainedRecord(start,a,end,b,Length.meters(value),metadata)
        "floors"->FloorsClimbedRecord(start,a,end,b,value,metadata)
        "wheelchairPushes"->WheelchairPushesRecord(start,a,end,b,integer(),metadata)
        "dietaryWater"->HydrationRecord(start,a,end,b,Volume.milliliters(value),metadata)
        "HR"->HeartRateRecord(start,a,end,b,listOf(HeartRateRecord.Sample(start,integer())),metadata)
        "cyclingCadence"->CyclingPedalingCadenceRecord(start,a,end,b,listOf(CyclingPedalingCadenceRecord.Sample(start,value)),metadata)
        "stepsCadence"->StepsCadenceRecord(start,a,end,b,listOf(StepsCadenceRecord.Sample(start,value)),metadata)
        "activitySpeed"->SpeedRecord(start,a,end,b,listOf(SpeedRecord.Sample(start,Velocity.metersPerSecond(value))),metadata)
        "activityPower"->PowerRecord(start,a,end,b,listOf(PowerRecord.Sample(start,Power.watts(value))),metadata)
        "skinTempDelta"->SkinTemperatureRecord(start,a,end,b,metadata,listOf(SkinTemperatureRecord.Delta(start,TemperatureDelta.celsius(value))))
        else->nativeNutritionRecord(row,metadata,interval)
    }
}

internal fun nativeNutritionRecord(row:Reading,metadata:Metadata,interval:NativeInterval):NutritionRecord{
    require(row.metric in nativeNutritionWriteTypes)
    val v=row.value;require(v.isFinite() && v>=0.0)
    val start=Instant.ofEpochMilli(interval.startMillis);val end=Instant.ofEpochMilli(interval.endMillis)
    val zone=ZoneId.systemDefault()
    return NutritionRecord(startTime=start,startZoneOffset=zone.rules.getOffset(start),endTime=end,endZoneOffset=zone.rules.getOffset(end),metadata=metadata,
        energy=if(row.metric=="dietaryEnergy")Energy.kilocalories(v)else null,
        energyFromFat=if(row.metric=="dietaryEnergyFromFat")Energy.kilocalories(v)else null,
        totalCarbohydrate=if(row.metric=="dietaryCarbs")Mass.grams(v)else null,
        protein=if(row.metric=="dietaryProtein")Mass.grams(v)else null,
        totalFat=if(row.metric=="dietaryFat")Mass.grams(v)else null,
        dietaryFiber=if(row.metric=="dietaryFiber")Mass.grams(v)else null,
        sugar=if(row.metric=="dietarySugar")Mass.grams(v)else null,
        saturatedFat=if(row.metric=="dietarySaturatedFat")Mass.grams(v)else null,
        monounsaturatedFat=if(row.metric=="dietaryMonoFat")Mass.grams(v)else null,
        polyunsaturatedFat=if(row.metric=="dietaryPolyFat")Mass.grams(v)else null,
        transFat=if(row.metric=="dietaryTransFat")Mass.grams(v)else null,
        unsaturatedFat=if(row.metric=="dietaryUnsaturatedFat")Mass.grams(v)else null,
        cholesterol=if(row.metric=="dietaryCholesterol")Mass.milligrams(v)else null,
        caffeine=if(row.metric=="dietaryCaffeine")Mass.milligrams(v)else null,
        calcium=if(row.metric=="dietaryCalcium")Mass.milligrams(v)else null,
        chloride=if(row.metric=="dietaryChloride")Mass.milligrams(v)else null,
        copper=if(row.metric=="dietaryCopper")Mass.milligrams(v)else null,
        iron=if(row.metric=="dietaryIron")Mass.milligrams(v)else null,
        magnesium=if(row.metric=="dietaryMagnesium")Mass.milligrams(v)else null,
        manganese=if(row.metric=="dietaryManganese")Mass.milligrams(v)else null,
        phosphorus=if(row.metric=="dietaryPhosphorus")Mass.milligrams(v)else null,
        potassium=if(row.metric=="dietaryPotassium")Mass.milligrams(v)else null,
        sodium=if(row.metric=="dietarySodium")Mass.milligrams(v)else null,
        zinc=if(row.metric=="dietaryZinc")Mass.milligrams(v)else null,
        biotin=if(row.metric=="dietaryBiotin")Mass.micrograms(v)else null,
        chromium=if(row.metric=="dietaryChromium")Mass.micrograms(v)else null,
        folate=if(row.metric=="dietaryFolate")Mass.micrograms(v)else null,
        folicAcid=if(row.metric=="dietaryFolicAcid")Mass.micrograms(v)else null,
        iodine=if(row.metric=="dietaryIodine")Mass.micrograms(v)else null,
        molybdenum=if(row.metric=="dietaryMolybdenum")Mass.micrograms(v)else null,
        selenium=if(row.metric=="dietarySelenium")Mass.micrograms(v)else null,
        vitaminA=if(row.metric=="dietaryVitaminA")Mass.micrograms(v)else null,
        vitaminB12=if(row.metric=="dietaryVitaminB12")Mass.micrograms(v)else null,
        vitaminD=if(row.metric=="dietaryVitaminD")Mass.micrograms(v)else null,
        vitaminK=if(row.metric=="dietaryVitaminK")Mass.micrograms(v)else null,
        niacin=if(row.metric=="dietaryNiacin")Mass.milligrams(v)else null,
        pantothenicAcid=if(row.metric=="dietaryPantothenicAcid")Mass.milligrams(v)else null,
        riboflavin=if(row.metric=="dietaryRiboflavin")Mass.milligrams(v)else null,
        thiamin=if(row.metric=="dietaryThiamin")Mass.milligrams(v)else null,
        vitaminB6=if(row.metric=="dietaryVitaminB6")Mass.milligrams(v)else null,
        vitaminC=if(row.metric=="dietaryVitaminC")Mass.milligrams(v)else null,
        vitaminE=if(row.metric=="dietaryVitaminE")Mass.milligrams(v)else null
    )
}
