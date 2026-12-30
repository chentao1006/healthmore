package com.ct106.healthmore

import android.os.Build
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.records.*
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import kotlinx.coroutines.runBlocking
import java.time.Instant
import java.util.UUID

@RunWith(AndroidJUnit4::class)
class NativeHealthWriteTest {
    private val inst=InstrumentationRegistry.getInstrumentation()
    private val context=inst.targetContext
    @Test fun nativePairsAndGlucoseContext() {
        val time=System.currentTimeMillis()
        val bp=Reading(metric="BP",raw=123.0,value=123.0,unit="mmHg",base="mmHg",time=time,note="",secondary=78.0)
        val record=nativeRecordForMeasurement(bp,nativeInsertMetadata("synthetic")) as BloodPressureRecord
        assertEquals(123.0,record.systolic.inMillimetersOfMercury,0.0)
        assertEquals(78.0,record.diastolic.inMillimetersOfMercury,0.0)
        assertEquals(Instant.ofEpochMilli(time),record.time)
        assertEquals(NATIVE_ENTRY_PREFIX+"synthetic",record.metadata.clientRecordId)
        val glucose=Reading(metric="GLU",raw=90.0,value=90.0*0.0555000555000555,unit="mg/dL",base="mmol/L",time=time,note="",mealContext="before_meal")
        val native=nativeRecordForMeasurement(glucose,nativeInsertMetadata("synthetic-glucose")) as BloodGlucoseRecord
        assertEquals(glucose.value,native.level.inMillimolesPerLiter,1e-8)
        assertEquals(BloodGlucoseRecord.RELATION_TO_MEAL_BEFORE_MEAL,native.relationToMeal)
        val definitions=catalog(context).associateBy{it.id}
        assertEquals(16,nativeInstantWriteTypes.size)
        assertTrue(nativeInstantWriteTypes.keys.all{definitions.getValue(it).canCreateReading()})
        assertTrue(definitions.getValue("UA").canCreateReading())
        for(id in listOf("sleep","exercise","basalEnergy")){
            assertFalse(definitions.getValue(id).canCreateReading())
            assertTrue(nativeWritePermissions(id).isEmpty())
        }
    }

    @Test fun everyIntervalAdapterRequiresRealEndpointsAndPreservesRawValues(){
        val metrics=catalog(context).associateBy{it.id}
        val start=System.currentTimeMillis()-180000L;val interval=NativeInterval(start,start+60000)
        assertEquals(14,nativeNumericIntervalTypes.size)
        assertEquals(42,nativeNutritionWriteTypes.size)
        val declared=context.packageManager.getPackageInfo(context.packageName,android.content.pm.PackageManager.GET_PERMISSIONS).requestedPermissions.orEmpty().toSet()
        for(id in nativeWriteTypes.keys)assertTrue("Missing manifest permission: "+id+" "+(nativeWritePermissions(id)-declared),declared.containsAll(nativeWritePermissions(id)))
        for(id in nativeIntervalWriteTypes.keys){
            val metric=metrics.getValue(id)
            val v=when(id){"HR"->75.0;"skinTempDelta"->0.2;"activitySpeed"->1.5;"activityPower"->95.0;"cyclingCadence","stepsCadence"->70.0;else->1.0}
            val row=Reading(metric=id,raw=v,value=v,unit=metric.unit,base=metric.unit,time=interval.endMillis,note="")
            assertTrue(id,metric.canCreateReading())
            assertTrue(id,runCatching{nativeRecordForMeasurement(row,nativeInsertMetadata(id))}.isFailure)
            val record=nativeRecordForMeasurement(row,nativeInsertMetadata(id),interval)
            val projected=nativeRawItems(record,metric).single()
            assertEquals(id,v,projected.reading.value,1e-6)
            assertEquals(id,interval.startMillis,projected.start)
            assertEquals(id,interval.endMillis,projected.end)
            if(record is NutritionRecord){
                assertEquals("Only selected nutrient is populated: "+id,1,nativeNutritionWriteTypes.keys.count{nativeRawItems(record,metrics.getValue(it)).isNotEmpty()})
            }
        }
        assertTrue(runCatching{NativeInterval(start,start)}.isFailure)
    }

    @Test fun realProviderIntervalAndNutritionAreOnlyInHealthConnect()=runBlocking<Unit>{
        if(InstrumentationRegistry.getArguments().getString("nativeIntervalWrite")!="yes")return@runBlocking
        require(Build.HARDWARE=="ranchu")
        val prefs=context.getSharedPreferences("settings",0);val old=prefs.all["show_system_health"]
        prefs.edit().putBoolean("show_system_health",true).commit()
        val dao=HealthDatabase.get(context).records();check(dao.allRows().isEmpty())
        val client=HealthConnectClient.getOrCreate(context)
        val end=System.currentTimeMillis()-60000;val interval=NativeInterval(end-60000,end)
        val recordIds=listOf(UUID.randomUUID().toString(),UUID.randomUUID().toString(),UUID.randomUUID().toString())
        val metrics=catalog(context).associateBy{it.id}
        fun row(id:String,value:Double)=metrics.getValue(id).let{Reading(metric=id,raw=value,value=value,unit=it.unit,base=it.unit,time=end,note="")}
        try{
            writeNativeMeasurement(context,row("steps",20.0),recordIds[0],interval)
            writeNativeMeasurement(context,row("HR",76.0),recordIds[1],interval)
            writeNativeMeasurement(context,row("dietaryProtein",15.0),recordIds[2],interval)
            val range=TimeRangeFilter.between(Instant.ofEpochMilli(interval.startMillis-1000),Instant.ofEpochMilli(interval.endMillis+1000))
            val steps=client.readRecords(ReadRecordsRequest<StepsRecord>(range)).records.single{it.metadata.clientRecordId==NATIVE_ENTRY_PREFIX+recordIds[0]}
            val hr=client.readRecords(ReadRecordsRequest<HeartRateRecord>(range)).records.single{it.metadata.clientRecordId==NATIVE_ENTRY_PREFIX+recordIds[1]}
            val meal=client.readRecords(ReadRecordsRequest<NutritionRecord>(range)).records.single{it.metadata.clientRecordId==NATIVE_ENTRY_PREFIX+recordIds[2]}
            assertEquals(20,steps.count)
            assertEquals(Instant.ofEpochMilli(interval.startMillis),steps.startTime);assertEquals(Instant.ofEpochMilli(interval.endMillis),steps.endTime)
            assertEquals(76,hr.samples.single().beatsPerMinute)
            assertEquals(Instant.ofEpochMilli(interval.startMillis),hr.samples.single().time)
            assertEquals(15.0,meal.protein!!.inGrams,0.0);assertNull(meal.energy)
            assertTrue(dao.allRows().isEmpty())
        }finally{
            client.deleteRecords(StepsRecord::class,emptyList(),listOf(NATIVE_ENTRY_PREFIX+recordIds[0]))
            client.deleteRecords(HeartRateRecord::class,emptyList(),listOf(NATIVE_ENTRY_PREFIX+recordIds[1]))
            client.deleteRecords(NutritionRecord::class,emptyList(),listOf(NATIVE_ENTRY_PREFIX+recordIds[2]))
            val e=prefs.edit();if(old is Boolean)e.putBoolean("show_system_health",old)else e.remove("show_system_health");e.commit()
        }
    }

    /** Run explicitly only on a fresh synthetic emulator, with required READ/WRITE
     * permissions granted via adb by the test harness. No real user records. */
    @Test fun providerWriteReadBackIsIdempotentAndNeverLocal()=runBlocking<Unit>{
        if(InstrumentationRegistry.getArguments().getString("nativeWrite")!="yes")return@runBlocking
        require(Build.HARDWARE=="ranchu")
        val prefs=context.getSharedPreferences("settings",0)
        val old=prefs.all["show_system_health"]
        prefs.edit().putBoolean("show_system_health",true).commit()
        val dao=HealthDatabase.get(context).records()
        check(dao.allRows().isEmpty()){ "Isolated empty local store required" }
        val client=HealthConnectClient.getOrCreate(context)
        val time=System.currentTimeMillis()-60_000
        val range=TimeRangeFilter.between(Instant.ofEpochMilli(time-1000),Instant.ofEpochMilli(time+1000))
        val bpId=UUID.randomUUID().toString();val gluId=UUID.randomUUID().toString()
        val pressure=Reading(metric="BP",raw=123.0,value=123.0,unit="mmHg",base="mmHg",time=time,note="",secondary=78.0)
        val glucose=Reading(metric="GLU",raw=5.4,value=5.4,unit="mmol/L",base="mmol/L",time=time,note="",mealContext="after_meal")
        try{
            assertTrue(nativeWriteGranted(context,"BP"));assertTrue(nativeWriteGranted(context,"GLU"))
            writeNativeMeasurement(context,pressure,bpId)
            writeNativeMeasurement(context,pressure,bpId)
            writeNativeMeasurement(context,glucose,gluId)
            val bp=client.readRecords(ReadRecordsRequest<BloodPressureRecord>(range)).records.single{it.metadata.clientRecordId==NATIVE_ENTRY_PREFIX+bpId}
            val glu=client.readRecords(ReadRecordsRequest<BloodGlucoseRecord>(range)).records.single{it.metadata.clientRecordId==NATIVE_ENTRY_PREFIX+gluId}
            assertEquals(123.0,bp.systolic.inMillimetersOfMercury,0.0)
            assertEquals(78.0,bp.diastolic.inMillimetersOfMercury,0.0)
            assertEquals(context.packageName,bp.metadata.dataOrigin.packageName)
            assertEquals(5.4,glu.level.inMillimolesPerLiter,0.0)
            assertEquals(BloodGlucoseRecord.RELATION_TO_MEAL_AFTER_MEAL,glu.relationToMeal)
            assertTrue(dao.allRows().isEmpty())
            val snapshot=loadHealth(context,catalog(context))
            assertTrue(snapshot.rows.any{it.id=="health-connect:BP:"+bp.metadata.id && it.value==123.0 && it.secondary==78.0})
            assertTrue(snapshot.rows.any{it.id=="health-connect:GLU:"+glu.metadata.id && it.mealContext=="after_meal"})
        }finally{
            client.deleteRecords(BloodPressureRecord::class,emptyList(),listOf(NATIVE_ENTRY_PREFIX+bpId))
            client.deleteRecords(BloodGlucoseRecord::class,emptyList(),listOf(NATIVE_ENTRY_PREFIX+gluId))
            val e=prefs.edit();if(old is Boolean)e.putBoolean("show_system_health",old)else e.remove("show_system_health");e.commit()
        }
        assertTrue(dao.allRows().isEmpty())
    }
    @Test fun rawNativeHistoryPagesPreservePairsOriginsAndLocalStore()=runBlocking<Unit>{
        if(InstrumentationRegistry.getArguments().getString("nativeWrite")!="yes")return@runBlocking
        require(Build.HARDWARE=="ranchu")
        val client=HealthConnectClient.getOrCreate(context)
        val prefix=UUID.randomUUID().toString()
        val ids=(0..100).map{NATIVE_ENTRY_PREFIX+prefix+":"+it}
        val time=System.currentTimeMillis()-120000
        val records=(0..100).map{i->
            nativeRecordForMeasurement(Reading(metric="BP",raw=120.0+i%8,value=120.0+i%8,unit="mmHg",base="mmHg",time=time-i*1000,note="",secondary=80.0+i%4),
                androidx.health.connect.client.records.metadata.Metadata.manualEntry(ids[i],1))
        }
        val dao=HealthDatabase.get(context).records()
        check(dao.allRows().isEmpty())
        try{
            client.insertRecords(records)
            val metric=catalog(context).single{it.id=="BP"}
            val first=loadNativeHistoryPage(context,metric)
            assertEquals(100,first.items.size)
            assertNotNull(first.next)
            val second=loadNativeHistoryPage(context,metric,first.next)
            assertEquals(1,second.items.size);assertNull(second.next)
            val rows=first.items+second.items
            assertEquals(101,rows.map{it.reading.id}.toSet().size)
            assertTrue(rows.all{it.sourcePackage==context.packageName && it.reading.secondary!=null && it.reading.isHealthReading()})
            assertTrue(rows.zipWithNext().all{(a,b)->a.reading.time>=b.reading.time})
            assertTrue(dao.allRows().isEmpty())
        }finally{client.deleteRecords(BloodPressureRecord::class,emptyList(),ids)}
    }
    @Test fun deniedWriteCannotCreateLocalOrProviderData()=runBlocking<Unit>{
        if(InstrumentationRegistry.getArguments().getString("nativeDenied")!="yes")return@runBlocking
        require(Build.HARDWARE=="ranchu")
        val prefs=context.getSharedPreferences("settings",0);val old=prefs.all["show_system_health"]
        prefs.edit().putBoolean("show_system_health",true).commit()
        val dao=HealthDatabase.get(context).records()
        val time=System.currentTimeMillis()-30_000
        val row=Reading(metric="BP",raw=118.0,value=118.0,unit="mmHg",base="mmHg",time=time,note="",secondary=76.0)
        val id=UUID.randomUUID().toString()
        try{
            assertFalse(nativeWriteGranted(context,"BP"))
            assertTrue(runCatching{writeNativeMeasurement(context,row,id)}.isFailure)
            assertTrue(dao.allRows().isEmpty())
            val client=HealthConnectClient.getOrCreate(context)
            val results=client.readRecords(ReadRecordsRequest<BloodPressureRecord>(TimeRangeFilter.between(Instant.ofEpochMilli(time-1000),Instant.ofEpochMilli(time+1000)))).records
            assertTrue(results.none{it.metadata.clientRecordId==NATIVE_ENTRY_PREFIX+id})
        }finally{
            val e=prefs.edit();if(old is Boolean)e.putBoolean("show_system_health",old)else e.remove("show_system_health");e.commit()
        }
    }
}
