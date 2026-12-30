package com.ct106.healthmore

import androidx.room.*
import androidx.room.migration.Migration
import androidx.sqlite.db.SupportSQLiteDatabase
import kotlinx.coroutines.flow.Flow
import java.util.UUID

@Entity(indices=[Index("metric","time")])
data class Reading(
    @PrimaryKey val id:String = UUID.randomUUID().toString(),
    val metric:String, val raw:Double, val unit:String, val value:Double,
    val base:String, val time:Long, val note:String, val mealContext:String?=null, val secondary:Double?=null
)

@Entity
data class Custom(@PrimaryKey val id:String, val title:String, val unit:String,val icon:String?=null)

@Dao interface Records {
    @Query("SELECT * FROM Reading WHERE metric IN (:ids) ORDER BY time DESC LIMIT 14")
    suspend fun desktopHistory(ids:List<String>):List<Reading>
    @Query("SELECT * FROM Reading ORDER BY time DESC") fun readings():Flow<List<Reading>>
    @Query("SELECT * FROM Custom ORDER BY title") fun custom():Flow<List<Custom>>
    @Insert suspend fun add(row:Reading)
    @Insert suspend fun create(row:Custom)
    @Query("UPDATE Custom SET icon=:icon WHERE id=:id") suspend fun setCustomIcon(id:String,icon:String?)
    @Update suspend fun update(row:Reading)
    @Delete suspend fun remove(row:Reading)
    @Query("SELECT * FROM Reading ORDER BY time,id") suspend fun allRows():List<Reading>
    @Query("SELECT * FROM Custom ORDER BY id") suspend fun allCustom():List<Custom>
    @Insert suspend fun insertRows(records:List<Reading>)
    @Insert suspend fun insertDefinitions(metrics:List<Custom>)
    @Transaction suspend fun snapshot():Archive=Archive(allCustom(),allRows())
    @Transaction suspend fun merge(expected:Archive,plan:MergePlan) {
        if(expected.custom!=allCustom() || expected.records!=allRows()) throw Conflict()
        insertDefinitions(plan.custom)
        insertRows(plan.records)
    }
}

internal val STORE_MIGRATION_1_2=object:Migration(1,2) {
    override fun migrate(db:SupportSQLiteDatabase) {
        db.execSQL("ALTER TABLE Reading ADD COLUMN mealContext TEXT")
    }
}

internal val STORE_MIGRATION_2_3=object:Migration(2,3) {
    override fun migrate(db:SupportSQLiteDatabase) {
        db.execSQL("ALTER TABLE Reading ADD COLUMN secondary REAL")
    }
}

internal val STORE_MIGRATION_3_4=object:Migration(3,4){
    override fun migrate(db:SupportSQLiteDatabase){db.execSQL("ALTER TABLE Custom ADD COLUMN icon TEXT")}
}

@Database(entities=[Reading::class, Custom::class],version=4,exportSchema=false)
abstract class Store:RoomDatabase() { abstract fun records():Records }
