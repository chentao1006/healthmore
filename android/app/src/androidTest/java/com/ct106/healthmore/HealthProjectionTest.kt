package com.ct106.healthmore

import androidx.health.connect.client.records.*
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.units.*
import androidx.health.connect.client.aggregate.AggregationResult
import androidx.health.connect.client.permission.HealthPermission
import java.time.Duration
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
        assertEquals(6,rows.size)
        assertTrue(rows.all{it.isHealthReading() && it.note==source && it.time==instant.toEpochMilli()})
        fun item(id:String)=rows.single{it.metric==id}
        assertEquals(62.59574706,item("weight").value,0.00001)
        assertEquals("kg",item("weight").unit)
        assertEquals(172.0,item("height").value,0.00001)
        assertEquals("cm",item("height").unit)
        assertEquals(120.0,item("BP").value,0.0)
        assertEquals(80.0,requireNotNull(item("BP").secondary),0.0)
        assertEquals(setOf(5.5,7.2),rows.filter{it.metric=="GLU"}.map{it.value}.toSet())
        assertEquals(setOf("fasting","after_meal"),rows.filter{it.metric=="GLU"}.map{it.mealContext}.toSet())
        assertFalse(rows.any{it.metric in setOf("FPG","PPG")})
        assertEquals(97.0,item("SpO2").value,0.0)
    }
    @Test fun expandedSdkRecordsKeepCorrectMeasurementSemantics() {
        val before=instant.minusSeconds(3600)
        val records=listOf<Record>(
            BasalBodyTemperatureRecord(instant,ZoneOffset.UTC,Metadata.manualEntryWithId("basal"),Temperature.celsius(36.4)),
            BasalMetabolicRateRecord(instant,ZoneOffset.UTC,Power.kilocaloriesPerDay(1450.0),Metadata.manualEntryWithId("bmr")),
            BodyWaterMassRecord(instant,ZoneOffset.UTC,Mass.kilograms(42.0),Metadata.manualEntryWithId("water")),
            BoneMassRecord(instant,ZoneOffset.UTC,Mass.kilograms(3.0),Metadata.manualEntryWithId("bone")),
            HeartRateVariabilityRmssdRecord(instant,ZoneOffset.UTC,42.0,Metadata.manualEntryWithId("rmssd")),
            Vo2MaxRecord(instant,ZoneOffset.UTC,Metadata.manualEntryWithId("vo2"),37.0),
            BloodGlucoseRecord(instant,ZoneOffset.UTC,Metadata.manualEntryWithId("premeal"),BloodGlucose.millimolesPerLiter(5.2),relationToMeal=BloodGlucoseRecord.RELATION_TO_MEAL_BEFORE_MEAL),
            BloodGlucoseRecord(instant,ZoneOffset.UTC,Metadata.manualEntryWithId("unknown"),BloodGlucose.millimolesPerLiter(6.1)),
            SleepSessionRecord(before,ZoneOffset.UTC,instant,ZoneOffset.UTC,Metadata.manualEntryWithId("sleep"),
                stages=listOf(
                    SleepSessionRecord.Stage(before,before.plusSeconds(600),SleepSessionRecord.STAGE_TYPE_AWAKE_IN_BED),
                    SleepSessionRecord.Stage(before.plusSeconds(600),before.plusSeconds(1800),SleepSessionRecord.STAGE_TYPE_LIGHT),
                    SleepSessionRecord.Stage(before.plusSeconds(1800),before.plusSeconds(2700),SleepSessionRecord.STAGE_TYPE_DEEP),
                    SleepSessionRecord.Stage(before.plusSeconds(2700),instant,SleepSessionRecord.STAGE_TYPE_REM)
                ))
        )
        val projected=projectHealthSamples(records.flatMap(::recordSamples),metrics,"Read-only","Daily total")
        val rows=projected.associateBy{it.metric}
        assertEquals(12,projected.size)
        assertEquals(11,rows.size)
        fun expect(id:String,value:Double,unit:String) {
            assertEquals(value,rows.getValue(id).value,0.0001)
            assertEquals(unit,rows.getValue(id).unit)
        }
        expect("basalTemp",36.4,"°C")
        expect("basalMetabolicRate",1450.0,"kcal/day")
        expect("bodyWaterMass",42.0,"kg")
        expect("boneMass",3.0,"kg")
        expect("HRV_RMSSD",42.0,"ms")
        expect("VO2max",37.0,"mL/kg/min")
        assertEquals(setOf(5.2,6.1),projected.filter{it.metric=="GLU"}.map{it.value}.toSet())
        assertEquals("before_meal",projected.single{it.metric=="GLU" && it.value==5.2}.mealContext)
        assertNull(projected.single{it.metric=="GLU" && it.value==6.1}.mealContext)
        assertTrue(projected.filter{it.metric=="GLU"}.all{it.unit=="mmol/L"})
        expect("awakeSleep",10.0,"min")
        expect("coreSleep",20.0,"min")
        expect("deep",15.0,"min")
        expect("REM",15.0,"min")
        assertFalse(rows.containsKey("FPG"))
        assertFalse(rows.containsKey("PPG"))
        assertFalse(rows.containsKey("HRV_SDNN"))
    }
    @Test fun nutrientAggregatesNeverBecomeLabResultsAndMissingStayAbsent() {
        val result=AggregationResult(emptyMap(),mapOf(
            "Nutrition_iron_total" to 0.015,
            "Nutrition_vitaminB12_total" to 0.000002,
            "Nutrition_protein_total" to 55.0,
            "Nutrition_calories_total" to 1725.0,
            "Hydration_volume_total" to 1.25
        ),emptySet())
        val bindings=aggregateBindings()
        val samples=aggregateSamples(bindings.getValue(NutritionRecord::class),result,instant,"day:fixture")+
            aggregateSamples(bindings.getValue(HydrationRecord::class),result,instant,"day:fixture")
        val rows=projectHealthSamples(samples,metrics,"Read-only","Daily total").associateBy{it.metric}
        assertEquals(setOf("dietaryIron","dietaryVitaminB12","dietaryProtein","dietaryEnergy","dietaryWater"),rows.keys)
        assertEquals(15.0,rows.getValue("dietaryIron").value,0.0001)
        assertEquals("mg",rows.getValue("dietaryIron").unit)
        assertEquals(2.0,rows.getValue("dietaryVitaminB12").value,0.0001)
        assertEquals("μg",rows.getValue("dietaryVitaminB12").unit)
        assertEquals(1250.0,rows.getValue("dietaryWater").value,0.0001)
        assertEquals("mL",rows.getValue("dietaryWater").unit)
        assertTrue(rows.values.all{it.note.endsWith("Daily total")})
        assertFalse(rows.containsKey("Fe"))
        assertFalse(rows.containsKey("B12"))
        assertTrue(bindings.values.flatten().all { binding -> metrics.any{it.id==binding.id} })
    }
    @Test fun localUnitDisplayPreservesCanonicalTokensAndCustomUnits() {
        assertEquals("次/分",localizedUnit("bpm","zh-Hans"))
        assertEquals("毫摩尔/升",localizedUnit("mmol/L","zh-Hans"))
        assertEquals("毫摩爾/升",localizedUnit("mmol/L","zh-Hant"))
        assertEquals("回/分",localizedUnit("bpm","ja"))
        assertEquals("회/분",localizedUnit("bpm","ko"))
        assertEquals("Schritte",localizedUnit("steps","de"))
        assertEquals("mmol/L",localizedUnit("mmol/L","en"))
        assertEquals("bpm",localizedUnit("bpm","zh-Hans",custom=true))
        assertEquals("自訂",localizedUnit("自訂","zh-Hans"))
        val metric=metrics.first{it.id=="GLU"}
        assertEquals("mmol/L",metric.unit)
    }
    @Test fun glucoseAndBmiDisplayRoundingDoesNotAlterStoredValues() {
        val prior=java.util.Locale.getDefault()
        try {
            java.util.Locale.setDefault(java.util.Locale.US)
            assertEquals("5.6",metricDisplayValue(5.5555,metrics.first{it.id=="GLU"},"mmol/L"))
            assertEquals("5.0",metricDisplayValue(5.0,metrics.first{it.id=="FPG"},"mmol/L"))
            assertEquals("100",metricDisplayValue(100.3,metrics.first{it.id=="GLU"},"mg/dL"))
            assertEquals("23.5",metricDisplayValue(23.456,metrics.first{it.id=="BMI"},"kg/m²"))
            assertEquals("67",metricDisplayValue(66.8,metrics.first{it.id=="HR"},"bpm"))
            assertEquals("0.125",metricDisplayValue(0.125,metrics.first{it.id=="TSH"},"mIU/L"))
            val row=Reading("manual","GLU",5.5555,"mmol/L",5.5555,"mmol/L",instant.toEpochMilli(),"")
            assertEquals(5.5555,row.raw,0.0)
            assertEquals(5.5555,row.value,0.0)
        } finally {java.util.Locale.setDefault(prior)}
    }
    @Test fun browseSegmentUsesDeviceSupportNotGrantOrReadings() {
        val mockCustom=Metric("custom-fixture","Custom fixture","Custom","pt",mapOf("pt" to 1.0),"Custom fixture",isCustom=true)
        val all=metrics+mockCustom
        val supported=supportedMetricIds(setOf(WeightRecord::class,NutritionRecord::class))
        assertTrue("weight" in supported)
        assertTrue("dietaryIron" in supported)
        assertFalse("Fe" in supported)
        assertFalse("skinTempDelta" in supported)
        assertFalse("height" in supported)
        assertEquals(setOf("GLU"),supportedMetricIds(setOf(BloodGlucoseRecord::class)))
        assertEquals(listOf("GLU"),browseMetrics(all,1,setOf("GLU"),"Random glucose").map{it.id})
        assertEquals(listOf("GLU"),browseMetrics(all,1,setOf("GLU"),"随机血糖").map{it.id})
        assertTrue("skinTempDelta" in supportedMetricIds(setOf(SkinTemperatureRecord::class)))
        val system=browseMetrics(all,1,supported,"")
        val extras=browseMetrics(all,2,supported,"")
        assertEquals(supported,system.map{it.id}.toSet())
        val own=browseMetrics(all,3,supported,"")
        assertEquals(listOf(mockCustom),own)
        assertEquals(metrics.filter{it.supplemental || it.id in supported}.map{it.id}.toSet()+mockCustom.id,system.map{it.id}.toSet()+extras.map{it.id}.toSet()+own.map{it.id}.toSet())
        assertTrue(extras.any{it.id=="Fe"})
        assertFalse(extras.any{it.id==mockCustom.id})
        assertTrue(system.none{it.isCustom})
        assertEquals(all.filter{it.availableLocally || it.id in supported},browseMetrics(all,0,supported,""))
        assertEquals(listOf("weight"),browseMetrics(all,1,supported,"Weight").map{it.id})
        assertTrue(browseMetrics(all,1,emptySet(),"").isEmpty())
        assertEquals(metrics.filter{it.supplemental},browseMetrics(all,2,emptySet(),""))
        assertEquals(100,extras.size)
    }
    @Test fun disconnectedBrowseHidesNativeDefinitionsButPreservesLocalHistory() {
        val existingCustom=Metric("custom-legacy","Weight","Custom","pt",mapOf("pt" to 1.0),"Weight",isCustom=true)
        val all=metrics+existingCustom
        val native=nativeMetricIds()
        val supported=supportedMetricIds(setOf(WeightRecord::class,HeightRecord::class,BloodGlucoseRecord::class))
        val disconnected=browseMetrics(all,1,supported,"",false,native,setOf("weight"))
        assertTrue(disconnected.any{it.id=="weight"})
        assertFalse(disconnected.any{it.id=="FPG"})
        assertTrue(disconnected.any{it.id=="HbA1c"})
        assertTrue(disconnected.any{it.id==existingCustom.id})
        assertEquals(listOf(existingCustom),browseMetrics(all,3,supported,"",false,native,setOf("weight")))
        assertFalse(browseMetrics(all,2,supported,"",false,native,setOf("weight")).any{it.isCustom})
        assertEquals(listOf(existingCustom),browseMetrics(all,3,supported,"Weight",false,native,setOf("weight")))
        assertFalse(disconnected.any{it.id=="height"})
        assertFalse(disconnected.any{it.id=="GLU"})
        assertFalse(browseMetrics(all,0,emptySet(),"GLU",false,native,emptySet()).any{it.id=="GLU"})
        val connected=browseMetrics(all,1,supported,"",true,native,setOf("weight"))
        assertEquals(supported,connected.map{it.id}.toSet())
        assertEquals(emptySet<String>(),summaryPins(emptySet()))
        assertEquals(setOf("weight"),summaryPins(setOf("weight")))
    }
    @Test fun nativeDefinitionNamesPreventDuplicateCustomCreation() {
        val names=nativeMetricNames(metrics,nativeMetricIds())
        for(alias in listOf("GLU","血糖","血糖値","Blutzucker","혈당","Random glucose","  BLOOD   GLUCOSE ","隨機血糖","Weight","体重")) {
            assertTrue(alias,normalizedMetricName(alias) in names)
        }
        assertTrue(normalizedMetricName("Fasting glucose") in names)
        assertFalse(normalizedMetricName("My own weight score") in names)
        assertTrue(normalizedMetricName("Ｗｅｉｇｈｔ") in names)
    }
    @Test fun categoryLandingGroupsOnlyCurrentlyFilteredMetricsWithStableKeys() {
        val own=Metric("custom-fixture","Custom fixture","自定义","pt",mapOf("pt" to 1.0),"fixture",isCustom=true,groupKey="Custom")
        val all=metrics+own
        val supported=supportedMetricIds(setOf(WeightRecord::class,NutritionRecord::class,BloodGlucoseRecord::class))
        val visible=browseMetrics(all,0,supported,"",true,nativeMetricIds())
        val groups=browseCategories(visible)
        assertEquals(visible.map{it.id}.toSet(),groups.flatMap{it.metrics}.map{it.id}.toSet())
        assertEquals(groups.size,groups.map{it.key}.toSet().size)
        assertTrue(groups.all{group->group.metrics.all{it.groupKey==group.key}})
        assertEquals(listOf(own),groups.single{it.key=="Custom"}.metrics)
        assertEquals("Glucose",groups.single{it.metrics.any{m->m.id=="GLU"}}.key)
        val system=browseCategories(browseMetrics(all,1,supported,"",true,nativeMetricIds()))
        assertEquals(supported,system.flatMap{it.metrics}.map{it.id}.toSet())
        val customOnly=browseCategories(browseMetrics(all,3,supported,"",false,nativeMetricIds()))
        assertEquals(listOf("Custom"),customOnly.map{it.key})
        // Category card grouping must not alter global search across the filter.
        assertEquals(listOf("GLU"),browseMetrics(all,1,supported,"Random glucose",true,nativeMetricIds()).map{it.id})
    }
    @Test fun officialAndroidCategoriesCoverAllSupportedMappingsAndKeepManualGroups() {
        assertTrue(nativeMetricIds().all{nativeCategory(it)!=null})
        assertEquals(HealthConnectCategory.VITALS,nativeCategory("GLU"))
        assertEquals(HealthConnectCategory.VITALS,nativeCategory("HRV_RMSSD"))
        assertEquals(HealthConnectCategory.ACTIVITY,nativeCategory("VO2max"))
        assertEquals(HealthConnectCategory.BODY,nativeCategory("basalEnergy"))
        assertEquals(HealthConnectCategory.CYCLE,nativeCategory("basalTemp"))
        assertEquals(HealthConnectCategory.NUTRITION,nativeCategory("dietaryIron"))
        assertEquals(HealthConnectCategory.SLEEP,nativeCategory("deep"))
        assertEquals(HealthConnectCategory.WELLNESS,nativeCategory("mindfulness"))
        assertNull(nativeCategory("FPG"))
        assertNull(nativeCategory("Cr"))
        val supported=supportedMetricIds(setOf(BloodGlucoseRecord::class,WeightRecord::class))
        val all=browseMetrics(metrics,0,supported,"",true,nativeMetricIds())
        val native=browseCategories(all,supported)
        assertEquals("Vitals",native.single{it.metrics.any{m->m.id=="GLU"}}.key)
        assertEquals("Glucose",native.single{it.metrics.any{m->m.id=="HbA1c"}}.key)
        assertEquals("Kidney",native.single{it.metrics.any{m->m.id=="Cr"}}.key)
        assertEquals(1,native.count{it.key=="Body"})
        assertEquals(listOf("GLU"),browseMetrics(metrics,1,supported,"生命体征",true,nativeMetricIds(),categoryLabels=mapOf(HealthConnectCategory.VITALS to "生命体征")).map{it.id})
    }
    @Test fun oldGlucoseRowsKeepIDsAndImplicitContextButSingleGenericDisplay() {
        val fasting=Reading("old-f","FPG",5.2,"mmol/L",5.2,"mmol/L",1,"original")
        val post=Reading("old-p","PPG",7.1,"mmol/L",7.1,"mmol/L",2,"")
        assertEquals("fasting",readingMealContext(fasting))
        assertEquals("after_meal",readingMealContext(post))
        assertEquals("before_meal",readingMealContext(fasting.copy(mealContext="before_meal")))
        assertEquals("unspecified",readingMealContext(fasting.copy(mealContext="unspecified")))
        assertEquals(listOf("GLU"),normalizedDisplayIds(listOf("FPG","GLU","PPG")))
        assertEquals(2,listOf(fasting,post).groupBy{displayMetricId(it.metric)}.getValue("GLU").size)
        assertEquals("FPG",fasting.metric)
        assertEquals("old-f",fasting.id)
        assertEquals("original",fasting.note)
        assertTrue(visibleHealthRows(listOf(fasting,post),emptyList(),nativeMetricIds(),false).isEmpty())
    }
    @Test fun quickAndPinOrdersPersistAndReorderWithoutLosingHiddenMetrics() {
        val context=InstrumentationRegistry.getInstrumentation().targetContext
        val file="quick_fixture_"+java.util.UUID.randomUUID()
        val prefs=context.getSharedPreferences(file,0)
        try {
            assertTrue(loadOrderedIds(prefs,QUICK_IDS).isEmpty())
            val ordered=listOf("Cr","weight","UA","GLU","ALT")
            saveOrderedIds(prefs,QUICK_IDS,ordered)
            assertEquals(ordered,loadOrderedIds(prefs,QUICK_IDS))
            val visible=setOf("Cr","UA","ALT")
            val moved=moveVisibleId(ordered,"ALT",visible,-1)
            assertEquals(listOf("Cr","weight","ALT","GLU","UA"),moved)
            assertEquals(listOf("weight","GLU"),moved.filter{it !in visible})
            assertEquals(moved,moveVisibleId(moved,"Cr",visible,-1))
            assertEquals(moved,changeOrderedId(moved,"Cr",true))
            assertEquals(moved.filter{it!="UA"},changeOrderedId(moved,"UA",false))
            assertEquals(listOf("UA","Cr","ALT"),normalizedPinOrder(listOf("UA","weight"),setOf("Cr","UA","ALT"),listOf("Cr","ALT","UA")))
            saveOrderedIds(prefs,PIN_ORDER,listOf("UA","Cr"))
            assertEquals(listOf("UA","Cr"),loadOrderedIds(prefs,PIN_ORDER))
            assertEquals(ordered,loadOrderedIds(prefs,QUICK_IDS))
        } finally {context.deleteSharedPreferences(file)}
    }
    @Test fun quickRecordDateOmitsOnlyCurrentLocalYear() {
        val zone=java.util.TimeZone.getTimeZone("Asia/Shanghai")
        val locale=java.util.Locale.US
        val now=java.time.Instant.parse("2026-12-31T17:30:00Z").toEpochMilli() // locally 2027-01-01
        val current=java.time.Instant.parse("2026-12-31T17:00:00Z").toEpochMilli()
        val previous=java.time.Instant.parse("2026-12-31T15:00:00Z").toEpochMilli()
        assertFalse(quickRecordDate(current,now,locale,zone).contains("2027"))
        assertTrue(quickRecordDate(previous,now,locale,zone).contains("2026"))
        for(tag in listOf("en","zh-Hans","zh-Hant","ja","ko","de")) {
            val output=quickRecordDate(current,now,java.util.Locale.forLanguageTag(tag),zone)
            assertTrue(output.isNotBlank());assertFalse(output.contains("\n"));assertFalse(output.contains("2027"))
        }
    }

    @Test fun chosenUnitDisplayUsesCanonicalWithoutMutatingRawRecord() {
        val weight=metrics.first{it.id=="weight"}
        val raw=Reading("record","weight",138.0,"lb",62.59574706,"kg",instant.toEpochMilli(),"")
        assertEquals(138.0 to "lb",displayReading(weight,raw,null))
        val (kg,kgUnit)=displayReading(weight,raw,"kg")
        assertEquals("kg",kgUnit)
        assertEquals(62.59574706,kg,0.00001)
        val (lb,lbUnit)=displayReading(weight,raw,"lb")
        assertEquals("lb",lbUnit)
        assertEquals(138.0,lb,0.00001)
        assertEquals(138.0 to "lb",displayReading(weight,raw,"invalid"))
        assertEquals(138.0,raw.raw,0.0);assertEquals("lb",raw.unit)
    }
    @Test fun firstLaunchSystemModeRequiresExplicitOptInAndPreservesLegacyChoice() {
        assertEquals(InitialHealthMode.ASK,initialHealthMode(null,false,false,false))
        assertEquals(InitialHealthMode.OFF,initialHealthMode(false,true,true,true))
        assertEquals(InitialHealthMode.ON,initialHealthMode(true,true,true,false))
        assertEquals(InitialHealthMode.OFF,initialHealthMode(null,true,false,true))
        assertEquals(InitialHealthMode.ON,initialHealthMode(null,false,true,true))
        assertEquals(InitialHealthMode.VERIFY_LEGACY,initialHealthMode(null,false,true,false))
        val context=InstrumentationRegistry.getInstrumentation().targetContext
        val file="mode_fixture_"+java.util.UUID.randomUUID()
        val prefs=context.getSharedPreferences(file,0)
        try {
            prefs.edit().putBoolean("show_system_health",false).putBoolean("health_mode_prompt_seen",true).commit()
            assertEquals(InitialHealthMode.OFF,initialHealthMode(prefs.getBoolean("show_system_health",true),prefs.getBoolean("health_mode_prompt_seen",false),false,false))
            prefs.edit().putBoolean("show_system_health",true).commit()
            assertEquals(InitialHealthMode.ON,initialHealthMode(prefs.getBoolean("show_system_health",false),true,false,false))
        } finally { context.deleteSharedPreferences(file) }
    }
    @Test fun systemDisplayOffPreservesButHidesNativeManualAndSystemRowsAndPins() {
        val manualSystem=Reading("manual-h","weight",60.0,"kg",60.0,"kg",1,"")
        val manualSupplement=Reading("manual-lab","Cr",80.0,"μmol/L",80.0,"μmol/L",2,"")
        val system=Reading("health-connect:HR:fixture","HR",72.0,"bpm",72.0,"bpm",3,"")
        val pressure=Reading("health-connect:BP:fixture","BP",120.0,"mmHg",120.0,"mmHg",4,"",secondary=78.0)
        val glucose=Reading("health-connect:GLU:fixture","GLU",5.3,"mmol/L",5.3,"mmol/L",5,"")
        val providerRows=listOf(system,pressure,glucose)
        val manual=listOf(manualSystem,manualSupplement)
        val ids=hiddenSystemMetricIds(metrics)
        val pins=setOf("weight","Cr","HR","BP","GLU","SBP","DBP")
        assertEquals(listOf(manualSupplement),visibleHealthRows(manual,providerRows,ids,false))
        assertEquals(setOf("Cr"),visibleHealthPins(pins,ids,false))
        assertEquals(5,visibleHealthRows(manual,providerRows,ids,true).size)
        assertEquals(pins,visibleHealthPins(pins,ids,true))
        assertEquals(2,manual.size)
        assertEquals(7,pins.size)
        val visible=browseMetrics(metrics,0,emptySet(),"",false,ids,emptySet())
        assertTrue(visible.none{it.id in ids})
        assertEquals(100,visible.count{it.supplemental})
        assertEquals(100,visible.size)
        assertTrue(visible.any{it.id=="Cr"})
    }
    @Test fun clinicalNewSupplementalCatalogPreservesVariantUnitsAndNativeSeparation(){
        val byId=metrics.associateBy{it.id}
        val feu=byId.getValue("D-Dimer-FEU");val ddu=byId.getValue("D-Dimer-DDU")
        assertNotEquals(feu.id,ddu.id)
        assertEquals("Coagulation",feu.groupKey);assertEquals("Coagulation",ddu.groupKey)
        assertEquals("ng/mL(FEU)",feu.unit);assertEquals("ng/mL(DDU)",ddu.unit)
        assertTrue(feu.factors.keys.intersect(ddu.factors.keys).isEmpty())
        assertEquals(1000.0,feu.factors.getValue("mg/L(FEU)"),0.0)
        assertEquals(1000.0,ddu.factors.getValue("mg/L(DDU)"),0.0)
        assertEquals(1.0,feu.factors.getValue("μg/L(FEU)"),0.0)
        assertEquals(1.0,ddu.factors.getValue("μg/L(DDU)"),0.0)
        assertEquals(feu.unit,metricPreferredUnit(feu,ddu.unit))
        assertEquals(ddu.unit,metricPreferredUnit(ddu,feu.unit))
        for(id in listOf("TPOAb","TgAb"))assertEquals(mapOf("IU/mL" to 1.0),byId.getValue(id).factors)
        assertEquals(mapOf("ng/mL" to 1.0),byId.getValue("CPEP").factors)
        assertEquals("Pancreas",byId.getValue("AMY").groupKey);assertEquals("Pancreas",byId.getValue("LIP").groupKey)
        assertTrue(metrics.filter{it.supplemental}.none{it.id in nativeMetricIds()})
        val supplements=browseMetrics(metrics,2,emptySet(),"",false)
        assertEquals(setOf("PT","INR","aPTT","TT","FIB-Clauss","D-Dimer-FEU","D-Dimer-DDU"),supplements.filter{it.groupKey=="Coagulation"}.map{it.id}.toSet())
        assertEquals(setOf("AMY","LIP"),supplements.filter{it.groupKey=="Pancreas"}.map{it.id}.toSet())
        assertTrue(browseMetrics(metrics,2,emptySet(),"D-dimer",false).map{it.id}.containsAll(listOf(feu.id,ddu.id)))
        for(lang in listOf("zh-Hans","zh-Hant","en","ja","ko","de","fr","es","it")){
            assertTrue(localizedUnit(feu.unit,lang).contains("FEU"));assertTrue(localizedUnit(ddu.unit,lang).contains("DDU"))
        }
    }
    @Test fun pressureSearchRequiresSystemConnection() {
        fun search(q:String)=browseMetrics(metrics,0,setOf("BP"),q,true).map{it.id}.toSet()
        assertTrue(browseMetrics(metrics,0,emptySet(),"blood pressure",false).isEmpty())
        for(q in listOf("血压","血壓","blood pressure","血圧","혈압","Blutdruck"))
            assertEquals(setOf("BP"),search(q))
        assertEquals(setOf("BP"),search("高压"))
        assertEquals(setOf("BP"),search("低压"))
    }
    @Test fun oldSelectedRangeOnlyReadsUncoveredPermittedPart() {
        assertEquals(100L to 300L,missingHealthRange(100,500,300,null,900))
        assertEquals(200L to 300L,missingHealthRange(100,500,300,200,900))
        assertEquals(100L to 200L,missingHealthRange(100,200,300,null,900))
        assertNull(missingHealthRange(300,500,300,null,900))
        assertNull(missingHealthRange(10,100,300,200,900))
        assertNull(missingHealthRange(800,1000,1200,null,700))
    }
    @Test fun historyWindowExpandsFromFirstObservedGrant() {
        val now=java.time.LocalDate.parse("2026-12-28")
        assertEquals(now.minusYears(1),healthHistoryStart(now,now,true))
        assertEquals(now.minusDays(28),healthHistoryStart(now,now,false))
        val observed=now.minusMonths(4)
        assertEquals(observed.minusDays(28),healthHistoryStart(now,observed,false))
        assertEquals(now.minusYears(1),healthHistoryStart(now,now.minusYears(2),false))
        assertEquals(now.minusDays(28),healthHistoryStart(now,now.plusDays(2),false))
    }
    @Test fun expansionRequestsOnlyNewlySupportedUnreceivedScopes() {
        val weight=HealthPermission.getReadPermission(WeightRecord::class)
        val pressure=HealthPermission.getReadPermission(BloodPressureRecord::class)
        val nutrition=HealthPermission.getReadPermission(NutritionRecord::class)
        val skin=HealthPermission.getReadPermission(SkinTemperatureRecord::class)
        val supported=setOf(weight,pressure,nutrition,skin)
        assertEquals(setOf(skin),expansionPermissions(supported,setOf(weight,nutrition)))
        assertEquals(setOf(nutrition),expansionPermissions(setOf(weight,nutrition),setOf(weight)))
        assertEquals(emptySet<String>(),expansionPermissions(supported,supported))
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
        assertEquals(emptySet<String>(),summaryPins(emptySet()))
        assertEquals(setOf("UA"),summaryPins(setOf("UA")))
        assertEquals(setOf("weight","UA"),summaryPins(setOf("weight","UA")))
    }
}
