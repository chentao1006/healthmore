package com.ct106.healthmore

import androidx.room.Room
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.ext.junit.runners.AndroidJUnit4
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import java.util.Calendar

@RunWith(AndroidJUnit4::class)
class StoreTest {
    private val context=InstrumentationRegistry.getInstrumentation().targetContext
    @Test fun recordLifecycle() = runBlocking {
        val db=Room.inMemoryDatabaseBuilder(context,Store::class.java).build()
        try {
            val dao=db.records()
            val original=Reading("a","weight",100.0,"lb",45.359237,"kg",2000L,"")
            val earlier=original.copy(id="b",time=1000L)
            dao.add(original)
            dao.add(earlier)
            assertEquals(listOf(original,earlier),dao.readings().first())
            val edited=original.copy(note="AM",time=500L)
            dao.update(edited)
            assertEquals(listOf(earlier,edited),dao.readings().first())
            dao.remove(edited)
            assertEquals(listOf(earlier),dao.readings().first())
        } finally { db.close() }
    }
    @Test fun duplicateDoesNotOverwrite() = runBlocking {
        val db=Room.inMemoryDatabaseBuilder(context,Store::class.java).build()
        try {
            val dao=db.records()
            val m=Custom("test","Mood","")
            dao.create(m)
            assertTrue(runCatching { dao.create(m.copy(title="Other")) }.isFailure)
            assertEquals(listOf(m),dao.custom().first())
        } finally { db.close() }
    }
    @Test fun screenshotData() = runBlocking {
        // Only enabled by explicit instrumentation argument on a disposable emulator.
        if(InstrumentationRegistry.getArguments().getString("fixtures")!="yes") return@runBlocking
        check(android.os.Build.FINGERPRINT.contains("generic") || android.os.Build.HARDWARE=="ranchu")
        val db=Room.databaseBuilder(context,Store::class.java,"healthmore.db").addMigrations(STORE_MIGRATION_1_2,STORE_MIGRATION_2_3,STORE_MIGRATION_3_4).build()
        try {
            val dao=db.records()
            check(dao.readings().first().isEmpty())
            val series=listOf(
                Triple("weight","kg",listOf(63.8,63.5,63.7,63.2,63.4,63.1,62.8,63.0,62.6)),
                Triple("HR","bpm",listOf(72.0,68.0,71.0,67.0,70.0,69.0,72.0,66.0,68.0)),
                Triple("FPG","mmol/L",listOf(5.1,5.3,5.0,5.2,5.1,4.9,5.0,5.2,5.1))
            )
            for((key,unit,values) in series) values.forEachIndexed { i,v ->
                val time=Calendar.getInstance().apply {
                    add(Calendar.DAY_OF_YEAR,(i-8)*2)
                    set(Calendar.HOUR_OF_DAY,7)
                    set(Calendar.MINUTE,when(key) { "HR"->45; "FPG"->20; else->30 })
                    set(Calendar.SECOND,0)
                }
                dao.add(Reading(metric=key,raw=v,value=v,unit=unit,base=unit,time=time.timeInMillis,note=""))
            }
            assertEquals(27,dao.readings().first().size)
            context.getSharedPreferences("settings",0).edit().putStringSet("pins",setOf("weight","HR","FPG")).commit()
        } finally {db.close()}
    }
}
