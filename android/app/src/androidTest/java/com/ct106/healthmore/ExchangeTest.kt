package com.ct106.healthmore

import androidx.room.Room
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.ext.junit.runners.AndroidJUnit4
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File

@RunWith(AndroidJUnit4::class)
class ExchangeTest {
    private val context=InstrumentationRegistry.getInstrumentation().targetContext
    private val password="HealthSet-测试-2026"
    private val key="F648192A-C02F-49AE-BDD7-CBC199195ADA"
    private val note="=1+1, \"体重\"\r\n第二行 🌿"
    private val source=Archive(
        listOf(Custom(key,"心情,评分","分")),
        listOf(
            Reading("cfccba02-af2a-4862-b174-048bed65c294","weight",138.0,"lb",138*0.45359237,"kg",1730622600123L,note),
            Reading("ea421288-a6c7-494f-b4cb-a8578acc4d04",key,7.5,"分",7.5,"分",1730622600222L,"'test")
        ),Preferences(listOf(key,"weight"),false,mapOf("weight" to "lb"))
    )
    @Test fun nativePairRoundTrip() = runBlocking {
        val metrics=catalog(context)
        val row=Reading(metric="BP",raw=128.0,value=128.0,unit="mmHg",base="mmHg",time=1730622600123L,note=note,secondary=85.0)
        val data=Archive(emptyList(),listOf(row))
        val empty=Archive(emptyList(),emptyList())
        for(kind in listOf(FileKind.JSON,FileKind.CSV,FileKind.BACKUP)) {
            val restored=Archive.decode(data.encode(kind,password),password)
            assertEquals(data,restored)
            assertEquals(listOf(row),restored.plan(empty,metrics).records)
            assertEquals(1,restored.plan(data.copy(records=listOf(row.copy(secondary=88.0))),metrics).conflicts)
        }
        assertTrue(runCatching { data.copy(records=listOf(row.copy(secondary=null))).plan(empty,metrics) }.isFailure)
        val db=Room.inMemoryDatabaseBuilder(context,Store::class.java).build()
        try {
            val dao=db.records()
            dao.add(row)
            assertEquals(row,dao.allRows().single())
            val edited=row.copy(secondary=81.0)
            dao.update(edited)
            assertEquals(edited,dao.allRows().single())
            dao.remove(edited)
            assertTrue(dao.allRows().isEmpty())
        } finally { db.close() }
    }
    @Test fun roundTrip()=runBlocking {
        val metrics=catalog(context)
        for(kind in listOf(FileKind.JSON,FileKind.CSV,FileKind.BACKUP)) {
            val encoded=source.encode(kind,password)
            if(kind==FileKind.BACKUP) {
                assertEquals("healthmore",kind.suffix)
                assertEquals("HSET1",encoded.copyOfRange(0,5).decodeToString())
                assertTrue(runCatching{Archive.decode(encoded,"bad")}.exceptionOrNull() is BadPassword)
                val damaged=encoded.clone()
                damaged[50]=(damaged[50].toInt() xor 1).toByte()
                assertTrue(runCatching{Archive.decode(damaged,password)}.exceptionOrNull() is BadPassword)
            }
            val archive=Archive.decode(encoded,password)
            assertEquals(if(kind==FileKind.CSV) source.copy(settings=null) else source,archive)
            val db=Room.inMemoryDatabaseBuilder(context,Store::class.java).build()
            try {
                val dao=db.records()
                val local=dao.snapshot()
                dao.merge(local,archive.plan(local,metrics))
                assertEquals(source.copy(settings=null),dao.snapshot())
                assertEquals(2,archive.plan(dao.snapshot(),metrics).skipped)
                val changed=archive.copy(records=listOf(archive.records.first().copy(note="changed")))
                assertEquals(1,changed.plan(dao.snapshot(),metrics).conflicts)
                val bad=archive.copy(records=listOf(archive.records.first().copy(unit="other")))
                assertTrue(runCatching{bad.plan(local,metrics)}.isFailure)
                val old=dao.snapshot()
                val collision=MergePlan(listOf(Custom("temp","test","")),archive.records,0,0,null)
                assertTrue(runCatching{dao.merge(old,collision)}.isFailure)
                assertEquals(old,dao.snapshot())
            } finally {db.close()}
            File(context.filesDir,"android."+kind.suffix).writeBytes(encoded)
        }
        Unit
    }
    @Test fun fromIOS()=runBlocking {
        if(InstrumentationRegistry.getArguments().getString("cross")!="yes") return@runBlocking
        for(kind in listOf(FileKind.JSON,FileKind.CSV,FileKind.BACKUP)) {
            val file=File(context.filesDir,"ios."+kind.suffix)
            val body=(if(kind==FileKind.BACKUP && !file.exists())File(context.filesDir,"ios.healthset") else file).readBytes()
            val archive=Archive.decode(body,password)
            val db=Room.inMemoryDatabaseBuilder(context,Store::class.java).build()
            try {
                val dao=db.records()
                val empty=dao.snapshot()
                val plan=archive.plan(empty,catalog(context))
                dao.merge(empty,plan)
                assertEquals(source.copy(settings=null),dao.snapshot())
                if(kind!=FileKind.CSV) assertEquals(source.settings,plan.settings)
                assertEquals(2,archive.plan(dao.snapshot(),catalog(context)).skipped)
            } finally {db.close()}
        }
        Unit
    }
}
