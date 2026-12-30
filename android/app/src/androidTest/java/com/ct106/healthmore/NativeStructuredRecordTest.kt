@file:OptIn(androidx.health.connect.client.feature.ExperimentalMindfulnessSessionApi::class)
package com.ct106.healthmore

import android.os.Build
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.records.*
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.units.*
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import java.time.Duration
import java.time.Instant
import java.time.ZoneOffset
import java.util.UUID

@RunWith(AndroidJUnit4::class)
class NativeStructuredRecordTest {
    private val ctx=InstrumentationRegistry.getInstrumentation().targetContext
    private val metrics=catalog(ctx)
    private val start=Instant.parse("2026-12-26T10:00:00Z")
    private val end=start.plusSeconds(1800)
    private val z=ZoneOffset.UTC
    @Test fun allElevenNativeStructuredTypesPreserveActualRecordFields(){
        fun metadata(label:String)=Metadata.manualEntryWithId(label)
        val plannedStep=PlannedExerciseStep(ExerciseSegment.EXERCISE_SEGMENT_TYPE_WALKING,PlannedExerciseStep.EXERCISE_PHASE_ACTIVE,ExerciseCompletionGoal.DurationGoal(Duration.ofMinutes(5)),listOf(ExercisePerformanceTarget.HeartRateTarget(100.0,120.0)))
        val plannedBlock=PlannedExerciseBlock(2,listOf(plannedStep))
        val records=listOf(
            SleepSessionRecord(start,z,end,z,metadata("sleep"),title="Test sleep",notes="Synthetic",stages=listOf(SleepSessionRecord.Stage(start,start.plusSeconds(300),SleepSessionRecord.STAGE_TYPE_AWAKE),SleepSessionRecord.Stage(start.plusSeconds(300),end,SleepSessionRecord.STAGE_TYPE_DEEP))),
            NutritionRecord(start,z,end,z,metadata("meal"),name="Test meal",mealType=MealType.MEAL_TYPE_LUNCH,protein=Mass.grams(12.0),energy=Energy.kilocalories(180.0)),
            ExerciseSessionRecord(start,z,end,z,metadata("exercise"),ExerciseSessionRecord.EXERCISE_TYPE_WALKING,title="Test walk",segments=listOf(ExerciseSegment(start,end,ExerciseSegment.EXERCISE_SEGMENT_TYPE_WALKING)),laps=listOf(ExerciseLap(start,end,Length.meters(900.0)))),
            MindfulnessSessionRecord(start,z,end,z,metadata("mind"),MindfulnessSessionRecord.MINDFULNESS_SESSION_TYPE_BREATHING,title="Test breathing"),
            MenstruationPeriodRecord(start,z,end,z,metadata("period")),
            MenstruationFlowRecord(start,z,metadata("flow"),MenstruationFlowRecord.FLOW_MEDIUM),
            CervicalMucusRecord(start,z,metadata("mucus"),CervicalMucusRecord.APPEARANCE_CREAMY,CervicalMucusRecord.SENSATION_MEDIUM),
            IntermenstrualBleedingRecord(start,z,metadata("bleeding")),
            OvulationTestRecord(start,z,OvulationTestRecord.RESULT_POSITIVE,metadata("ovulation")),
            SexualActivityRecord(start,z,metadata("sexual"),SexualActivityRecord.PROTECTION_USED_PROTECTED),
            PlannedExerciseSessionRecord(start,z,end,z,metadata("planned"),exerciseType=ExerciseSessionRecord.EXERCISE_TYPE_WALKING,title="Test plan",blocks=listOf(plannedBlock))
        )
        val entries=records.map{requireNotNull(projectStructuredRecord(ctx,it,metrics))}
        assertEquals(11,entries.size)
        assertTrue(entries.all{it.start==start})
        val byId=entries.associateBy{it.id}
        assertEquals(2,byId.getValue("sleep").fields.count{it.label==ctx.getString(R.string.structured_awake)||it.label==ctx.getString(R.string.structured_deep)})
        assertEquals(end,byId.getValue("sleep").end)
        assertEquals(3,byId.getValue("meal").fields.size)
        assertTrue(byId.getValue("meal").fields.any{it.value.contains("12")})
        assertTrue(byId.getValue("exercise").fields.any{it.value.contains("900")})
        assertTrue(byId.getValue("planned").fields.any{it.value.contains("300 s") && it.value.contains("120")})
        assertEquals(ctx.getString(R.string.structured_positive),byId.getValue("ovulation").fields.single().value)
        assertEquals(ctx.getString(R.string.structured_protected),byId.getValue("sexual").fields.single().value)
        assertEquals(2,byId.getValue("mucus").fields.size)
    }

    @Test fun separateStructuredScopesNeverRequestedOnNormalConnect(){
        val declared=ctx.packageManager.getPackageInfo(ctx.packageName,android.content.pm.PackageManager.GET_PERMISSIONS).requestedPermissions.orEmpty().toSet()
        assertTrue(declared.containsAll(StructuredKind.entries.map{it.permission}))
        val newKinds=StructuredKind.entries.filter{it>=StructuredKind.PLANNED}.map{it.permission}.toSet()
        assertTrue(healthPermissions(ctx).intersect(newKinds).isEmpty())
    }

    @Test fun realMealAndExerciseStructuredReadWithNoLocalCopy()=runBlocking<Unit>{
        if(InstrumentationRegistry.getArguments().getString("structuredNative")!="yes")return@runBlocking
        require(Build.HARDWARE=="ranchu")
        val db=HealthDatabase.get(ctx).records();check(db.allRows().isEmpty())
        val client=HealthConnectClient.getOrCreate(ctx)
        val key1="synthetic-structured-meal:"+UUID.randomUUID();val key2="synthetic-structured-exercise:"+UUID.randomUUID()
        val a=Instant.now().minusSeconds(3600);val b=a.plusSeconds(300)
        try{
            val meal=NutritionRecord(a,z,b,z,Metadata.manualEntry(key1),name="Synthetic meal",mealType=MealType.MEAL_TYPE_LUNCH,protein=Mass.grams(14.0),energy=Energy.kilocalories(200.0))
            val walk=ExerciseSessionRecord(a,z,b,z,Metadata.manualEntry(key2),ExerciseSessionRecord.EXERCISE_TYPE_WALKING,title="Synthetic walk",laps=listOf(ExerciseLap(a,b,Length.meters(400.0))))
            val ids=client.insertRecords(listOf<Record>(meal,walk)).recordIdsList
            val nativeMeal=loadStructuredPage(ctx,StructuredKind.MEALS,metrics).entries.single{it.id==ids[0]}
            val nativeWalk=loadStructuredPage(ctx,StructuredKind.EXERCISE,metrics).entries.single{it.id==ids[1]}
            assertEquals("Synthetic meal",nativeMeal.title);assertEquals("Synthetic walk",nativeWalk.title)
            assertEquals(ctx.packageName,nativeMeal.sourcePackage);assertEquals(ctx.packageName,nativeWalk.sourcePackage)
            assertTrue(nativeMeal.fields.any{it.value.contains("14")});assertTrue(nativeWalk.fields.any{it.value.contains("400")})
            assertTrue(db.allRows().isEmpty())
        }finally{
            client.deleteRecords(NutritionRecord::class,emptyList(),listOf(key1))
            client.deleteRecords(ExerciseSessionRecord::class,emptyList(),listOf(key2))
        }
    }
}
