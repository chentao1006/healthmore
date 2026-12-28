package cc.ct106.healthset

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
            Triple("de","Gewicht","Zusammenfassung")
        )) {
            val config=Configuration(context.resources.configuration)
            config.setLocales(LocaleList(Locale.forLanguageTag(language)))
            val rows=catalog(context.createConfigurationContext(config))
            assertEquals(101,rows.size)
            assertEquals(weight,rows.single { it.id=="weight" }.title)
            assertEquals(summary,t("摘要","摘要","Summary"))
            assertTrue(rows.single { it.id=="weight" }.search.contains(weight))
            assertTrue(importedSummary(12,3).contains("12"))
            assertTrue(importedSummary(12,3).contains("3"))
        }
        catalog(context) // restore locale
    }
}
