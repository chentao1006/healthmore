package com.ct106.healthmore

import android.content.res.Configuration
import android.os.LocaleList
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import java.util.Locale

@RunWith(AndroidJUnit4::class)
class LocalizationTest {
    @Test fun localizedCatalogAndUi() {
        val context=InstrumentationRegistry.getInstrumentation().targetContext
        for ((language,weight,summary) in listOf(
            Triple("ja","体重","概要"),
            Triple("ko","체중","요약"),
            Triple("de","Gewicht","Zusammenfassung"),
            Triple("fr","Poids","Résumé"),
            Triple("es","Peso","Resumen"),
            Triple("it","Peso","Riepilogo")
        )) {
            val config=Configuration(context.resources.configuration)
            config.setLocales(LocaleList(Locale.forLanguageTag(language)))
            val rows=catalog(context.createConfigurationContext(config))
            assertEquals(249,rows.size)
            assertEquals(100,rows.count { it.supplemental })
            assertTrue(rows.filter { it.supplemental }.all { !metricAbout(it).isNullOrBlank() })
            assertFalse(metricAbout(rows.single { it.id == "weight" }).isNullOrBlank())
            assertEquals(weight,rows.single { it.id=="weight" }.title)
            assertEquals(summary,t("摘要","摘要","Summary"))
            assertTrue(rows.single { it.id=="weight" }.search.contains(weight))
            assertTrue(importedSummary(12,3).contains("12"))
            assertTrue(importedSummary(12,3).contains("3"))
        }
        for(language in listOf("zh-Hans","zh-Hant","en","ja","ko","de","fr","es","it")) {
            val config=Configuration(context.resources.configuration)
            config.setLocales(LocaleList(Locale.forLanguageTag(language)))
            val rows=catalog(context.createConfigurationContext(config))
            assertTrue(rows.filter { it.supplemental }.all { !metricAbout(it).isNullOrBlank() })
            assertEquals(249,rows.size)
            assertEquals(100,rows.count{it.supplemental})
            for(id in listOf("D-Dimer-FEU","D-Dimer-DDU","CPEP","TPOAb","TgAb","AMY","LIP","PT","INR")){
                val m=rows.single{it.id==id}
                assertTrue(id,m.supplemental && m.availableLocally && !metricAbout(m).isNullOrBlank())
            }
            val localized=context.createConfigurationContext(config)
            assertEquals(when(language){"zh-Hans"->"衡记";"zh-Hant"->"衡記";else->"HealthMore"},localized.getString(R.string.app_name))
        }
        catalog(context) // restore locale
    }
}
