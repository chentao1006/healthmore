package com.ct106.healthmore

import androidx.room.Room
import androidx.sqlite.db.SupportSQLiteDatabase
import androidx.sqlite.db.SupportSQLiteOpenHelper
import androidx.sqlite.db.framework.FrameworkSQLiteOpenHelperFactory
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import java.util.UUID

@RunWith(AndroidJUnit4::class)
class GlucoseExchangeTest {
    private val context=InstrumentationRegistry.getInstrumentation().targetContext
    private val legacy=Reading("cfccba02-af2a-4862-b174-048bed65c294","FPG",5.2,"mmol/L",5.2,"mmol/L",1730622600123L,"original")
    private val contextual=Reading("ea421288-a6c7-494f-b4cb-a8578acc4d04","GLU",7.1,"mmol/L",7.1,"mmol/L",1730622600222L,"note","after_meal")
    @Test fun oldAndNewExchangeFormatsPreserveMealContextAndRawIDs() {
        val metrics=catalog(context)
        val old=Archive(emptyList(),listOf(legacy))
        val mixed=Archive(emptyList(),listOf(legacy,contextual))
        assertFalse(old.encode(FileKind.CSV).decodeToString().lineSequence().first().contains("mealContext"))
        assertTrue(mixed.encode(FileKind.CSV).decodeToString().lineSequence().first().contains("mealContext"))
        for(kind in listOf(FileKind.JSON,FileKind.CSV,FileKind.BACKUP)) {
            val password="Context-fixture"
            val round=Archive.decode(mixed.encode(kind,password),password)
            assertEquals(mixed,round)
            val empty=Archive(emptyList(),emptyList())
            assertEquals(2,round.plan(empty,metrics).records.size)
            assertEquals(2,round.plan(mixed,metrics).skipped)
            assertEquals(1,round.copy(records=listOf(contextual.copy(mealContext="before_meal"))).plan(mixed,metrics).conflicts)
        }
        assertEquals(old,Archive.decode(old.encode(FileKind.CSV)))
        assertTrue(runCatching{mixed.copy(records=listOf(contextual.copy(mealContext="invented"))).plan(old,metrics)}.isFailure)
        val wrong=legacy.copy(metric="weight",unit="kg",base="kg",mealContext="fasting")
        assertTrue(runCatching{mixed.copy(records=listOf(wrong)).plan(Archive(emptyList(),emptyList()),metrics)}.isFailure)
    }

    @Test fun roomVersionOneToTwoPreservesExistingUUIDValueNoteAndImplicitContext()=runBlocking {
        val file="migration_fixture_"+UUID.randomUUID()+".db"
        val callback=object:SupportSQLiteOpenHelper.Callback(1) {
            override fun onCreate(db:SupportSQLiteDatabase) {
                db.execSQL("CREATE TABLE Reading (id TEXT NOT NULL, metric TEXT NOT NULL, raw REAL NOT NULL, unit TEXT NOT NULL, value REAL NOT NULL, base TEXT NOT NULL, time INTEGER NOT NULL, note TEXT NOT NULL, PRIMARY KEY(id))")
                db.execSQL("CREATE INDEX index_Reading_metric_time ON Reading(metric,time)")
                db.execSQL("CREATE TABLE Custom (id TEXT NOT NULL, title TEXT NOT NULL, unit TEXT NOT NULL, PRIMARY KEY(id))")
                db.execSQL("INSERT INTO Custom(id,title,unit) VALUES(?,?,?)",arrayOf("legacy","Legacy iconless","count"))
                db.execSQL("INSERT INTO Reading(id,metric,raw,unit,value,base,time,note) VALUES(?,?,?,?,?,?,?,?)",
                    arrayOf<Any>(legacy.id,legacy.metric,legacy.raw,legacy.unit,legacy.value,legacy.base,legacy.time,legacy.note))
            }
            override fun onUpgrade(db:SupportSQLiteDatabase,oldVersion:Int,newVersion:Int) = error("Fixture only")
        }
        val helper=FrameworkSQLiteOpenHelperFactory().create(SupportSQLiteOpenHelper.Configuration.builder(context).name(file).callback(callback).build())
        helper.writableDatabase
        helper.close()
        val migrated=Room.databaseBuilder(context,Store::class.java,file).addMigrations(STORE_MIGRATION_1_2,STORE_MIGRATION_2_3,STORE_MIGRATION_3_4).build()
        try {
            assertEquals(listOf(legacy),migrated.records().allRows())
            assertEquals(Custom("legacy","Legacy iconless","count"),migrated.records().allCustom().single())
            migrated.records().setCustomIcon("legacy","heart");assertEquals("heart",migrated.records().allCustom().single().icon)
            assertEquals("fasting",readingMealContext(migrated.records().allRows().single()))
            migrated.records().update(legacy.copy(mealContext="before_meal"))
            assertEquals(legacy.copy(mealContext="before_meal"),migrated.records().allRows().single())
        } finally {migrated.close();context.deleteDatabase(file)}
    }
}
