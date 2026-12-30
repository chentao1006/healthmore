@file:OptIn(androidx.health.connect.client.feature.ExperimentalMindfulnessSessionApi::class)
package com.ct106.healthmore

import android.content.Context
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.HealthConnectFeatures
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.*
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import java.time.*
import kotlin.reflect.KClass

/** These native records are not scalar chart readings. Keep their recorded
 * fields intact in provider-backed transient detail views; never create Room
 * copies or pretend a coded event is a numeric measurement. */
internal enum class StructuredKind(val title:Int,val recordType:KClass<out Record>,val feature:Int?=null){
    SLEEP(R.string.structured_sleep,SleepSessionRecord::class),
    MEALS(R.string.structured_meals,NutritionRecord::class),
    EXERCISE(R.string.structured_exercise,ExerciseSessionRecord::class),
    MINDFULNESS(R.string.structured_mindfulness,MindfulnessSessionRecord::class,HealthConnectFeatures.FEATURE_MINDFULNESS_SESSION),
    PLANNED(R.string.structured_planned,PlannedExerciseSessionRecord::class,HealthConnectFeatures.FEATURE_PLANNED_EXERCISE),
    PERIOD(R.string.structured_period,MenstruationPeriodRecord::class),
    FLOW(R.string.structured_flow,MenstruationFlowRecord::class),
    MUCUS(R.string.structured_mucus,CervicalMucusRecord::class),
    BLEEDING(R.string.structured_bleeding,IntermenstrualBleedingRecord::class),
    OVULATION(R.string.structured_ovulation,OvulationTestRecord::class),
    SEXUAL_ACTIVITY(R.string.structured_sexual,SexualActivityRecord::class);
    val permission get()=HealthPermission.getReadPermission(recordType)
}
internal data class StructuredField(val label:String,val value:String)
internal data class StructuredEntry(val id:String,val start:Instant,val end:Instant?,val sourcePackage:String,val title:String?,val fields:List<StructuredField>)
internal data class StructuredCursor(val start:Instant,val end:Instant,val token:String?,val limited:Boolean)
internal data class StructuredPage(val entries:List<StructuredEntry>,val next:StructuredCursor?,val cutoff:Long?,val available:Boolean=true)

internal fun availableStructuredKinds(context:Context):List<StructuredKind>{
    if(!healthAccess(context))return emptyList()
    return runCatching{
        val client=HealthConnectClient.getOrCreate(context)
        StructuredKind.entries.filter{kind->kind.feature==null || client.features.getFeatureStatus(kind.feature)==HealthConnectFeatures.FEATURE_STATUS_AVAILABLE}
    }.getOrDefault(emptyList())
}
internal suspend fun structuredPermissions(context:Context):Set<String>{
    if(!healthAccess(context))return emptySet()
    return HealthConnectClient.getOrCreate(context).permissionController.getGrantedPermissions()
}
private fun Context.word(id:Int)=getString(id)
private fun coded(map:Map<Int,String>,code:Int):String=map[code]?.replace('_',' ')?.replaceFirstChar{it.uppercase()}?:"#"+code
private val exerciseSegmentNames:Map<Int,String> by lazy {
    ExerciseSegment::class.java.fields.filter{it.name.startsWith("EXERCISE_SEGMENT_TYPE_") && it.type==Int::class.javaPrimitiveType}
        .mapNotNull{field->runCatching{field.getInt(null) to field.name.removePrefix("EXERCISE_SEGMENT_TYPE_").lowercase()}.getOrNull()}.toMap()
}
private fun Context.exerciseName(code:Int,segment:Boolean=false):String {
    return if(segment)when(code){
        ExerciseSegment.EXERCISE_SEGMENT_TYPE_WALKING->word(R.string.structured_walking)
        ExerciseSegment.EXERCISE_SEGMENT_TYPE_RUNNING->word(R.string.structured_running)
        ExerciseSegment.EXERCISE_SEGMENT_TYPE_BIKING->word(R.string.structured_cycling)
        else->coded(exerciseSegmentNames,code)
    }else when(code){
        ExerciseSessionRecord.EXERCISE_TYPE_WALKING->word(R.string.structured_walking)
        ExerciseSessionRecord.EXERCISE_TYPE_RUNNING->word(R.string.structured_running)
        ExerciseSessionRecord.EXERCISE_TYPE_BIKING->word(R.string.structured_cycling)
        else->coded(ExerciseSessionRecord.EXERCISE_TYPE_INT_TO_STRING_MAP,code)
    }
}
private fun date(time:Instant)=timestamp(time.toEpochMilli())
private fun intervalLabel(start:Instant,end:Instant)=date(start)+" – "+date(end)
private fun duration(start:Instant,end:Instant):String{
    val millis=Duration.between(start,end).toMillis()
    val hours=millis/3_600_000;val minutes=millis%3_600_000/60_000;val seconds=millis%60_000/1000.0
    return listOfNotNull(if(hours>0)"${hours} h"else null,if(minutes>0)"${minutes} min"else null,
        if(seconds>0.0 || (hours==0L && minutes==0L))"${java.text.NumberFormat.getNumberInstance().apply{maximumFractionDigits=3}.format(seconds)} s"else null).joinToString(" ")
}
private fun Context.stageLabel(code:Int)=word(when(code){
    SleepSessionRecord.STAGE_TYPE_AWAKE->R.string.structured_awake
    SleepSessionRecord.STAGE_TYPE_SLEEPING->R.string.structured_sleeping
    SleepSessionRecord.STAGE_TYPE_OUT_OF_BED->R.string.structured_out_of_bed
    SleepSessionRecord.STAGE_TYPE_LIGHT->R.string.structured_light
    SleepSessionRecord.STAGE_TYPE_DEEP->R.string.structured_deep
    SleepSessionRecord.STAGE_TYPE_REM->R.string.structured_rem
    SleepSessionRecord.STAGE_TYPE_AWAKE_IN_BED->R.string.structured_awake_in_bed
    else->R.string.structured_unknown
})
private fun Context.mealLabel(code:Int)=word(when(code){
    MealType.MEAL_TYPE_BREAKFAST->R.string.structured_breakfast
    MealType.MEAL_TYPE_LUNCH->R.string.structured_lunch
    MealType.MEAL_TYPE_DINNER->R.string.structured_dinner
    MealType.MEAL_TYPE_SNACK->R.string.structured_snack
    else->R.string.structured_unknown
})
private fun Context.mindfulnessLabel(code:Int)=word(when(code){
    MindfulnessSessionRecord.MINDFULNESS_SESSION_TYPE_MEDITATION->R.string.structured_meditation
    MindfulnessSessionRecord.MINDFULNESS_SESSION_TYPE_BREATHING->R.string.structured_breathing
    MindfulnessSessionRecord.MINDFULNESS_SESSION_TYPE_MUSIC->R.string.structured_music
    MindfulnessSessionRecord.MINDFULNESS_SESSION_TYPE_MOVEMENT->R.string.structured_movement
    MindfulnessSessionRecord.MINDFULNESS_SESSION_TYPE_UNGUIDED->R.string.structured_unguided
    else->R.string.structured_unknown
})
private fun Context.flowLabel(code:Int)=word(when(code){
    MenstruationFlowRecord.FLOW_LIGHT->R.string.structured_light
    MenstruationFlowRecord.FLOW_MEDIUM->R.string.structured_medium
    MenstruationFlowRecord.FLOW_HEAVY->R.string.structured_heavy
    else->R.string.structured_unknown
})
private fun Context.mucusLabel(code:Int)=word(when(code){
    CervicalMucusRecord.APPEARANCE_DRY->R.string.structured_dry
    CervicalMucusRecord.APPEARANCE_STICKY->R.string.structured_sticky
    CervicalMucusRecord.APPEARANCE_CREAMY->R.string.structured_creamy
    CervicalMucusRecord.APPEARANCE_WATERY->R.string.structured_watery
    CervicalMucusRecord.APPEARANCE_EGG_WHITE->R.string.structured_egg_white
    CervicalMucusRecord.APPEARANCE_UNUSUAL->R.string.structured_unusual
    else->R.string.structured_unknown
})
private fun Context.sensationLabel(code:Int)=word(when(code){
    CervicalMucusRecord.SENSATION_LIGHT->R.string.structured_light
    CervicalMucusRecord.SENSATION_MEDIUM->R.string.structured_medium
    CervicalMucusRecord.SENSATION_HEAVY->R.string.structured_heavy
    else->R.string.structured_unknown
})
private fun Context.ovulationLabel(code:Int)=word(when(code){
    OvulationTestRecord.RESULT_INCONCLUSIVE->R.string.structured_inconclusive
    OvulationTestRecord.RESULT_POSITIVE->R.string.structured_positive
    OvulationTestRecord.RESULT_HIGH->R.string.structured_high
    OvulationTestRecord.RESULT_NEGATIVE->R.string.structured_negative
    else->R.string.structured_unknown
})
private fun Context.protectionLabel(code:Int)=word(when(code){
    SexualActivityRecord.PROTECTION_USED_PROTECTED->R.string.structured_protected
    SexualActivityRecord.PROTECTION_USED_UNPROTECTED->R.string.structured_unprotected
    else->R.string.structured_unknown
})
private fun Context.phaseLabel(code:Int)=word(when(code){
    PlannedExerciseStep.EXERCISE_PHASE_WARMUP->R.string.structured_warmup
    PlannedExerciseStep.EXERCISE_PHASE_ACTIVE->R.string.structured_active
    PlannedExerciseStep.EXERCISE_PHASE_REST->R.string.structured_rest
    PlannedExerciseStep.EXERCISE_PHASE_COOLDOWN->R.string.structured_cooldown
    PlannedExerciseStep.EXERCISE_PHASE_RECOVERY->R.string.structured_recovery
    else->R.string.structured_unknown
})
private fun Context.goalLabel(goal:ExerciseCompletionGoal):String=when(goal){
    is ExerciseCompletionGoal.DistanceGoal->goal.distance.inMeters.toString()+" m"
    is ExerciseCompletionGoal.DurationGoal->goal.duration.toSeconds().toString()+" s"
    is ExerciseCompletionGoal.DistanceAndDurationGoal->goal.distance.inMeters.toString()+" m / "+goal.duration.toSeconds()+" s"
    is ExerciseCompletionGoal.StepsGoal->goal.steps.toString()+" "+word(R.string.structured_steps)
    is ExerciseCompletionGoal.RepetitionsGoal->goal.repetitions.toString()+" "+word(R.string.structured_repetitions)
    is ExerciseCompletionGoal.ActiveCaloriesBurnedGoal->goal.activeCalories.inKilocalories.toString()+" kcal"
    is ExerciseCompletionGoal.TotalCaloriesBurnedGoal->goal.totalCalories.inKilocalories.toString()+" kcal"
    is ExerciseCompletionGoal.ManualCompletion->word(R.string.structured_manual_completion)
    else->word(R.string.structured_unknown)
}
private fun Context.targetLabel(target:ExercisePerformanceTarget):String=when(target){
    is ExercisePerformanceTarget.CadenceTarget->"${target.minCadence}–${target.maxCadence} rpm"
    is ExercisePerformanceTarget.HeartRateTarget->"${target.minHeartRate}–${target.maxHeartRate} bpm"
    is ExercisePerformanceTarget.PowerTarget->"${target.minPower.inWatts}–${target.maxPower.inWatts} W"
    is ExercisePerformanceTarget.SpeedTarget->"${target.minSpeed.inMetersPerSecond}–${target.maxSpeed.inMetersPerSecond} m/s"
    is ExercisePerformanceTarget.RateOfPerceivedExertionTarget->"RPE ${target.rpe}"
    is ExercisePerformanceTarget.WeightTarget->"${target.mass.inKilograms} kg"
    is ExercisePerformanceTarget.AmrapTarget->"AMRAP"
    else->word(R.string.structured_unknown)
}
internal fun projectStructuredRecord(context:Context,record:Record,metrics:List<Metric>):StructuredEntry?{
    val fields=mutableListOf<StructuredField>()
    fun field(label:Int,value:String?) {if(!value.isNullOrBlank())fields+=StructuredField(context.word(label),value)}
    fun textField(label:String,value:String) {fields+=StructuredField(label,value)}
    val start:Instant
    val end:Instant?
    val title:String?
    when(record){
        is SleepSessionRecord->{
            start=record.startTime;end=record.endTime;title=record.title
            field(R.string.structured_duration,duration(start,end));field(R.string.structured_notes,record.notes)
            record.stages.forEach{stage->textField(context.stageLabel(stage.stage),intervalLabel(stage.startTime,stage.endTime)+" · "+duration(stage.startTime,stage.endTime))}
        }
        is NutritionRecord->{
            start=record.startTime;end=record.endTime;title=record.name
            field(R.string.structured_meal_type,context.mealLabel(record.mealType))
            metrics.filter{it.id in nativeNutritionWriteTypes}.forEach{m->nativeRawItems(record,m).singleOrNull()?.reading?.let{r->
                textField(m.title,measurementText(m,r.value,r.base))
            }}
        }
        is ExerciseSessionRecord->{
            start=record.startTime;end=record.endTime;title=record.title
            field(R.string.structured_type,context.exerciseName(record.exerciseType))
            field(R.string.structured_duration,duration(start,end));field(R.string.structured_notes,record.notes)
            record.segments.forEachIndexed{i,seg->textField(context.word(R.string.structured_segment)+" ${i+1}",intervalLabel(seg.startTime,seg.endTime)+" · "+context.exerciseName(seg.segmentType,true)+if(seg.repetitions>0)" · ${seg.repetitions} "+context.word(R.string.structured_repetitions) else "")}
            record.laps.forEachIndexed{i,lap->textField(context.word(R.string.structured_lap)+" ${i+1}",intervalLabel(lap.startTime,lap.endTime)+(lap.length?.let{" · ${it.inMeters} m"}?:""))}
            field(R.string.structured_planned_link,record.plannedExerciseSessionId)
            // Intentionally do not request or display location route data.
        }
        is MindfulnessSessionRecord->{
            start=record.startTime;end=record.endTime;title=record.title
            field(R.string.structured_type,context.mindfulnessLabel(record.mindfulnessSessionType))
            field(R.string.structured_duration,duration(start,end));field(R.string.structured_notes,record.notes)
        }
        is PlannedExerciseSessionRecord->{
            start=record.startTime;end=record.endTime;title=record.title
            field(R.string.structured_type,context.exerciseName(record.exerciseType))
            field(R.string.structured_notes,record.notes);field(R.string.structured_completed_link,record.completedExerciseSessionId)
            record.blocks.forEachIndexed{index,block->
                textField(context.word(R.string.structured_block)+" ${index+1}",listOfNotNull(block.description,"${block.repetitions} "+context.word(R.string.structured_repetitions)).joinToString(" · "))
                block.steps.forEachIndexed{i,step->
                    textField(context.word(R.string.structured_step)+" ${i+1}",listOfNotNull(step.description,context.exerciseName(step.exerciseType,true),context.phaseLabel(step.exercisePhase),context.goalLabel(step.completionGoal),step.performanceTargets.joinToString(" · "){context.targetLabel(it)}.takeIf{it.isNotBlank()}).joinToString(" · "))
                }
            }
        }
        is MenstruationPeriodRecord->{start=record.startTime;end=record.endTime;title=null}
        is MenstruationFlowRecord->{start=record.time;end=null;title=null;field(R.string.structured_flow,context.flowLabel(record.flow))}
        is CervicalMucusRecord->{start=record.time;end=null;title=null;field(R.string.structured_appearance,context.mucusLabel(record.appearance));field(R.string.structured_sensation,context.sensationLabel(record.sensation))}
        is IntermenstrualBleedingRecord->{start=record.time;end=null;title=null}
        is OvulationTestRecord->{start=record.time;end=null;title=null;field(R.string.structured_result,context.ovulationLabel(record.result))}
        is SexualActivityRecord->{start=record.time;end=null;title=null;field(R.string.structured_protection,context.protectionLabel(record.protectionUsed))}
        else->return null
    }
    return StructuredEntry(record.metadata.id,start,end,record.metadata.dataOrigin.packageName,title,fields)
}
internal suspend fun loadStructuredPage(context:Context,kind:StructuredKind,metrics:List<Metric>,cursor:StructuredCursor?=null):StructuredPage{
    if(kind !in availableStructuredKinds(context))return StructuredPage(emptyList(),null,null,false)
    val client=HealthConnectClient.getOrCreate(context)
    val granted=structuredPermissions(context)
    if(kind.permission !in granted)return StructuredPage(emptyList(),null,null,false)
    val now=Instant.now();val zone=ZoneId.systemDefault();val date=now.atZone(zone).toLocalDate()
    val history=HealthPermission.PERMISSION_READ_HEALTH_DATA_HISTORY in granted
    val prefs=context.getSharedPreferences("health_access",Context.MODE_PRIVATE)
    val observedKey="structured_grant_"+kind.name
    val observed=prefs.getString(observedKey,null)?.let{runCatching{LocalDate.parse(it)}.getOrNull()}?:date.also{prefs.edit().putString(observedKey,it.toString()).apply()}
    val start=if(history)Instant.EPOCH else minOf(date,observed).minusDays(28).atStartOfDay(zone).toInstant()
    // Planned workouts may legitimately be future events. Bound the future
    // query to the documented visible year, not a fabricated measurement.
    val end=if(kind==StructuredKind.PLANNED)date.plusYears(1).atStartOfDay(zone).toInstant()else now
    val current=cursor?.takeIf{it.start==start && it.limited==!history}?:StructuredCursor(start,end,null,!history)
    val result=client.readRecords(ReadRecordsRequest(kind.recordType,TimeRangeFilter.between(current.start,current.end),ascendingOrder=false,pageSize=100,pageToken=current.token))
    val next=result.pageToken?.takeIf{it.isNotBlank()}?.let{current.copy(token=it)}
    return StructuredPage(result.records.mapNotNull{projectStructuredRecord(context,it,metrics)}.sortedByDescending{it.start},next,if(history)null else start.toEpochMilli())
}
