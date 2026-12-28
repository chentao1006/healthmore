package cc.ct106.healthset

import androidx.room.*
import kotlinx.coroutines.flow.Flow
import java.util.UUID

@Entity(indices=[Index("metric","time")])
data class Reading(
    @PrimaryKey val id:String = UUID.randomUUID().toString(),
    val metric:String, val raw:Double, val unit:String, val value:Double,
    val base:String, val time:Long, val note:String
)

@Entity
data class Custom(@PrimaryKey val id:String, val title:String, val unit:String)

@Dao interface Records {
    @Query("SELECT * FROM Reading ORDER BY time DESC") fun readings():Flow<List<Reading>>
    @Query("SELECT * FROM Custom ORDER BY title") fun custom():Flow<List<Custom>>
    @Insert suspend fun add(row:Reading)
    @Insert suspend fun create(row:Custom)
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

@Database(entities=[Reading::class, Custom::class],version=1,exportSchema=false)
abstract class Store:RoomDatabase() { abstract fun records():Records }
