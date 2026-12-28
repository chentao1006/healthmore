package cc.ct106.healthset

import androidx.health.connect.client.records.*
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.units.*
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import java.time.Instant
import java.time.ZoneOffset

@RunWith(AndroidJUnit4::class)
class HealthProjectionTest {
    private val metrics=catalog(InstrumentationRegistry.getInstrumentation().targetContext)
    private val instant=Instant.parse("2026-12-27T12:00:00Z")
    @Test fun realSdkRecordsProjectWithoutWrites() {
        val records=listOf<Record>(
            WeightRecord(instant,ZoneOffset.UTC,Mass.pounds(138.0),Metadata.manualEntryWithId("weight")),
            HeightRecord(instant,ZoneOffset.UTC,Length.meters(1.72),Metadata.manualEntryWithId("height")),
            BloodPressureRecord(instant,ZoneOffset.UTC,Metadata.manualEntryWithId("pressure"),Pressure.millimetersOfMercury(120.0),Pressure.millimetersOfMercury(80.0)),
            BloodGlucoseRecord(instant,ZoneOffset.UTC,Metadata.manualEntryWithId("fasting"),BloodGlucose.millimolesPerLiter(5.5),relationToMeal=BloodGlucoseRecord.RELATION_TO_MEAL_FASTING),
            BloodGlucoseRecord(instant,ZoneOffset.UTC,Metadata.manualEntryWithId("after"),BloodGlucose.millimolesPerLiter(7.2),relationToMeal=BloodGlucoseRecord.RELATION_TO_MEAL_AFTER_MEAL),
            OxygenSaturationRecord(instant,ZoneOffset.UTC,Percentage(97.0),Metadata.manualEntryWithId("oxygen"))
        )
        val samples=records.flatMap(::recordSamples)
        val source="Health Connect · Read-only"
        val rows=projectHealthSamples(samples+samples.first(),metrics,source,"Daily total")
        assertEquals(7,rows.size)
        assertTrue(rows.all{it.isHealthReading() && it.note==source && it.time==instant.toEpochMilli()})
        fun item(id:String)=rows.single{it.metric==id}
        assertEquals(62.59574706,item("weight").value,0.00001)
        assertEquals("kg",item("weight").unit)
        assertEquals(172.0,item("height").value,0.00001)
        assertEquals("cm",item("height").unit)
        assertEquals(120.0,item("SBP").value,0.0)
        assertEquals(80.0,item("DBP").value,0.0)
        assertEquals(5.5,item("FPG").value,0.0)
        assertEquals(7.2,item("PPG").value,0.0)
        assertEquals(97.0,item("SpO2").value,0.0)
    }
    @Test fun summaryAndDailyTotalsPreserveManualAndEmptySemantics() {
        val manual=Reading("manual","weight",138.0,"lb",62.59574706,"kg",instant.minusSeconds(60).toEpochMilli(),"manual")
        val samples=listOf(
            Sample("weight",instant,63.0,"sys"),
            Sample("steps",instant,4300.0,"day:2026-12-27:steps"),
            Sample("HR",instant,Double.NaN,"invalid"),
            Sample("nonexistent",instant,42.0,"unknown")
        )
        val system=projectHealthSamples(samples,metrics,"Health Connect","Daily total")
        assertEquals(2,system.size)
        assertEquals("Health Connect · Daily total",system.single{it.metric=="steps"}.note)
        val merged=mergeHealthReadings(listOf(manual),system)
        assertEquals("manual",merged.last().id)
        assertEquals(138.0,merged.last().raw,0.0)
        assertEquals(setOf("weight","steps"),summaryPins(emptySet(),emptySet(),merged))
        assertEquals(setOf("steps","UA"),summaryPins(setOf("UA"),setOf("weight"),merged))
        assertEquals(emptySet<String>(),summaryPins(emptySet(),emptySet(),emptyList()))
    }
}
