package com.ct106.healthmore

import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test

class MetricSourceTest {
    @Test fun catalogDefinitionSourceIsIndependentOfReadingStorage(){
        val context=InstrumentationRegistry.getInstrumentation().targetContext
        val metrics=catalog(context).associateBy{it.id}
        assertEquals(MetricSource.SYSTEM,metricSource(metrics.getValue("weight")))
        assertEquals(MetricSource.SYSTEM,metricSource(metrics.getValue("GLU")))
        assertEquals(MetricSource.SYSTEM,metricSource(metrics.getValue("BP")))
        assertEquals(MetricSource.SUPPLEMENTAL,metricSource(metrics.getValue("UA")))
        assertEquals(MetricSource.SUPPLEMENTAL,metricSource(metrics.getValue("INS")))
        assertEquals(MetricSource.CUSTOM,metricSource(Metric("fixture","Fixture","Custom","",mapOf("" to 1.0),"Fixture",isCustom=true)))
        assertTrue(metrics.values.filter{it.supplemental}.all{metricSource(it)==MetricSource.SUPPLEMENTAL})
        assertTrue(metrics.values.filter{!it.supplemental}.all{metricSource(it)==MetricSource.SYSTEM})
    }
    @Test fun androidCatalogUsesRenamedBloodMetricsAndOldSearchAliases(){
        val context=InstrumentationRegistry.getInstrumentation().targetContext
        val ids=listOf("INS","UA","Cr","ALB","TP","GLOB","K","Na","Cl","Ca","Mg","P","Zn","B12","B9","SG")
        val expected=mapOf(
            "en" to listOf("Blood insulin","Blood uric acid","Blood creatinine","Serum albumin","Serum total protein","Serum globulin","Blood potassium","Blood sodium","Blood chloride","Blood calcium","Blood magnesium","Blood phosphorus","Blood zinc","Blood vitamin B12","Blood folate","Urine specific gravity"),
            "zh-Hans" to listOf("血胰岛素","血尿酸","血肌酐","血清白蛋白","血清总蛋白","血清球蛋白","血钾","血钠","血氯","血钙","血镁","血磷","血锌","血维生素B12","血叶酸","尿比重"),
            "zh-Hant-TW" to listOf("血胰島素","血尿酸","血肌酐","血清白蛋白","血清總蛋白","血清球蛋白","血鉀","血鈉","血氯","血鈣","血鎂","血磷","血鋅","血維生素B12","血葉酸","尿比重"),
            "ja" to listOf("血中インスリン","血中尿酸","血中クレアチニン","血清アルブミン","血清総タンパク","血清グロブリン","血中カリウム","血中ナトリウム","血中クロール","血中カルシウム","血中マグネシウム","血中リン","血中亜鉛","血中ビタミンB12","血中葉酸","尿比重"),
            "ko" to listOf("혈중 인슐린","혈중 요산","혈중 크레아티닌","혈청 알부민","혈청 총단백질","혈청 글로불린","혈중 칼륨","혈중 나트륨","혈중 염화물","혈중 칼슘","혈중 마그네슘","혈중 인","혈중 아연","혈중 비타민 B12","혈중 엽산","요비중"),
            "de" to listOf("Insulin im Blut","Harnsäure im Blut","Kreatinin im Blut","Serumalbumin","Gesamteiweiß im Serum","Serumglobulin","Kalium im Blut","Natrium im Blut","Chlorid im Blut","Kalzium im Blut","Magnesium im Blut","Phosphor im Blut","Zink im Blut","Vitamin B12 im Blut","Folat im Blut","Spezifisches Uringewicht")
        )
        try{
            for((tag,names) in expected){
                val c=android.content.res.Configuration(context.resources.configuration).apply{setLocale(java.util.Locale.forLanguageTag(tag))}
                val metrics=catalog(context.createConfigurationContext(c))
                assertEquals(tag,names,ids.map{id->metrics.first{it.id==id}.title})
                assertTrue("Uric acid" in metrics.first{it.id=="UA"}.aliases)
                assertTrue(metrics.first{it.id=="UA"}.search.contains("Uric acid",ignoreCase=true))
                assertTrue("胰岛素" in metrics.first{it.id=="INS"}.aliases)
                assertTrue(metrics.first{it.id=="INS"}.search.contains("胰岛素"))
            }
        }finally{catalog(context)}
    }
    @Test fun browseSourceSectionsAreIndependentOrderedAndPermissionGated(){
        val context=InstrumentationRegistry.getInstrumentation().targetContext
        val metrics=catalog(context).associateBy{it.id}
        val sys=metrics.getValue("GLU")
        val supplement=metrics.getValue("INS")
        val custom=Metric("fixture","Fixture","Custom","",mapOf("" to 1.0),"Fixture",isCustom=true,groupKey="Custom")
        val list=listOf(sys,supplement,custom)
        val systemIds=setOf(sys.id)
        val all=browseSourceSections(list,0,true,systemIds)
        assertEquals(listOf(MetricSource.SYSTEM,MetricSource.SUPPLEMENTAL,MetricSource.CUSTOM),all.map{it.source})
        assertEquals(list.map{it.id},all.flatMap{it.categories}.flatMap{it.metrics}.map{it.id})
        assertEquals(3,all.flatMap{section->section.categories.map{section.route(it)}}.distinct().size)
        // Same raw group key in multiple sections is still two different routes.
        val same=browseSourceSections(list,0,true,emptySet())
        assertEquals("Glucose",same[0].categories.single().key)
        assertEquals("Glucose",same[1].categories.single().key)
        assertNotEquals(same[0].route(same[0].categories.single()),same[1].route(same[1].categories.single()))
        assertEquals(listOf(MetricSource.SUPPLEMENTAL,MetricSource.CUSTOM),browseSourceSections(list,0,false,systemIds).map{it.source})
        assertEquals(listOf(supplement.id,custom.id),visibleBrowseSourceMetrics(list,false).map{it.id})
        assertEquals(list,visibleBrowseSourceMetrics(list,true))
        for(source in MetricSource.entries){
            val filtered=browseSourceSections(list,source.filter,true,systemIds)
            assertEquals(source,filtered.single().source)
            assertTrue(filtered.single().categories.flatMap{it.metrics}.all{metricSource(it)==source})
        }
        assertEquals(MetricSource.CUSTOM,browseSourceSections(emptyList(),3,false,emptySet()).single().source)
        assertTrue(browseSourceSections(emptyList(),3,false,emptySet()).single().categories.isEmpty())
    }
    @Test fun sourceAccessibilityLabelsMatchLocalizedFilterLegend(){
        val context=InstrumentationRegistry.getInstrumentation().targetContext
        for(tag in listOf("en","zh-Hans","zh-Hant-TW","zh-Hant-HK","ja","ko","de")){
            val configuration=android.content.res.Configuration(context.resources.configuration).apply{setLocale(java.util.Locale.forLanguageTag(tag))}
            val localized=context.createConfigurationContext(configuration)
            val labels=MetricSource.entries.map{localized.getString(it.labelRes)}
            assertEquals(3,labels.distinct().size)
            assertTrue(labels.all{it.isNotBlank()})
            assertEquals(localized.getString(R.string.browse_system),labels[0])
            assertEquals(localized.getString(R.string.browse_extra),labels[1])
            assertEquals(localized.getString(R.string.browse_custom),labels[2])
        }
    }
}
