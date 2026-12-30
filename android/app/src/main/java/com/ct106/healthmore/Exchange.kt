package com.ct106.healthmore

import java.util.UUID
import java.time.Instant
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.abs

enum class FileKind(val suffix:String) {
    BACKUP("healthmore"), JSON("json"), CSV("csv"), MARKDOWN("md")
}

data class Preferences(val pins:List<String>,val recent:Boolean,val units:Map<String,String>,val reportPresets:String?=null)
data class MergePlan(val custom:List<Custom>,val records:List<Reading>,val skipped:Int,val conflicts:Int,val settings:Preferences?)
class BadPassword:Exception()
class Conflict:Exception()
class TooLarge:Exception()

data class Archive(val custom:List<Custom>,val records:List<Reading>,val settings:Preferences?=null) {
    companion object {
        const val LIMIT=64*1024*1024
        private val magic="HSET1".toByteArray()
        fun encrypted(input:ByteArray)=input.size>=5 && input.copyOfRange(0,5).contentEquals(magic)
        private val header=listOf("type","id","metric","name","raw","unit","value","base","timeUTC","note")
        private val contextHeader=header+"mealContext"
        private val pairedHeader=contextHeader+"secondary"
        private val uuid=Regex("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}")
        private fun cipher(mode:Int,password:String,salt:ByteArray,nonce:ByteArray):Cipher {
            val spec=PBEKeySpec(password.toCharArray(),salt,600000,256)
            val bytes=try {SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded}
                finally {spec.clearPassword()}
            return Cipher.getInstance("AES/GCM/NoPadding").apply {
                init(mode,SecretKeySpec(bytes,"AES"),GCMParameterSpec(128,nonce))
                bytes.fill(0)
            }
        }
        private fun JSONArray.objects()=List(length()){getJSONObject(it)}
        private fun JSONObject.text(k:String)=get(k) as String
        private fun JSONObject.number(k:String)=(get(k) as Number).toDouble()
        fun decode(input:ByteArray,password:String=""):Archive {
            if(input.size>LIMIT) throw TooLarge()
            val bytes=if(encrypted(input)) {
                if(input.size<49 || password.isEmpty()) throw BadPassword()
                try {
                    cipher(Cipher.DECRYPT_MODE,password,input.copyOfRange(5,21),input.copyOfRange(21,33))
                        .doFinal(input,33,input.size-33)
                } catch(e:java.security.GeneralSecurityException){throw BadPassword()}
            } else input
            val text=bytes.decodeToString(throwOnInvalidSequence=true).removePrefix("\uFEFF")
            if(!text.trimStart().startsWith("{")) return csv(text)
            val tokens=org.json.JSONTokener(text)
            val root=tokens.nextValue() as JSONObject
            require(tokens.nextClean()=='\u0000' && root.get("version")==1)
            val defs=root.getJSONArray("custom").objects().map{ Custom(it.text("id"),it.text("title"),it.text("unit"),normalizedCustomIcon(it.optString("icon").takeIf{it.isNotEmpty()})) }
            val rows=root.getJSONArray("records").objects().map{
                Reading(it.text("id"),it.text("metric"),it.number("raw"),it.text("unit"),it.number("value"),
                    it.text("base"),it.get("time").toString().toLong(),it.text("note"),
                    if(it.has("mealContext")&&!it.isNull("mealContext"))it.text("mealContext") else null,
                    if(it.isNull("secondary"))null else it.number("secondary"))
            }
            val prefs=if(root.isNull("settings")) null else root.getJSONObject("settings").let { obj ->
                val pins=obj.getJSONArray("pins")
                val units=obj.getJSONObject("units")
                Preferences(List(pins.length()){pins.get(it) as String},obj.get("recent") as Boolean,
                    units.keys().asSequence().associateWith { units.text(it) },obj.optJSONArray("reportPresets")?.toString())
            }
            return Archive(defs,rows,prefs)
        }

        private fun csv(text:String):Archive {
            val defs=mutableListOf<Custom>()
            val rows=mutableListOf<Reading>()
            val fields=mutableListOf<String>()
            val cell=StringBuilder()
            var first=true
            var hasContext=false
            var paired=false
            var quoted=false
            var closed=false
            fun field(){
                require(fields.size<pairedHeader.size)
                fields.add(cell.toString())
                cell.clear()
                closed=false
            }
            fun row(){
                field()
                if(fields.size==1 && fields[0].isEmpty()){fields.clear();return}
                if(first) {
                    require(fields==header || fields==contextHeader || fields==pairedHeader)
                    paired=fields==pairedHeader
                    hasContext=paired || fields==contextHeader
                    first=false
                }
                else {
                    require(fields.size==if(paired)pairedHeader.size else if(hasContext)contextHeader.size else header.size)
                    for(i in listOf(3,5,7,9)) fields[i]=fields[i].removePrefix("'")
                    when(fields[0]) {
                        "metric"->defs.add(Custom(fields[1],fields[3],fields[5],normalizedCustomIcon(fields[9].takeIf{it.startsWith("healthmore-icon:")}?.removePrefix("healthmore-icon:"))))
                        "reading"->rows.add(Reading(fields[1],fields[2],fields[4].toDouble(),fields[5],
                            fields[6].toDouble(),fields[7],Instant.parse(fields[8]).toEpochMilli(),fields[9],if(hasContext)fields[10].takeIf(String::isNotEmpty) else null,
                            if(paired && fields[11].isNotEmpty())fields[11].toDouble() else null))
                        else -> error("type")
                    }
                }
                fields.clear()
            }
            for(c in text) when {
                quoted -> if(c=='"'){quoted=false;closed=true} else cell.append(c)
                c=='"' && (cell.isEmpty() || closed) -> {if(closed)cell.append(c);quoted=true;closed=false}
                c==',' -> field()
                c=='\r' || c=='\n' -> row()
                else -> {require(!closed);cell.append(c)}
            }
            require(!quoted)
            row()
            require(!first)
            return Archive(defs,rows)
        }
    }

    private fun json():ByteArray {
        val root=JSONObject().put("version",1)
        root.put("custom",JSONArray(custom.map { JSONObject().put("id",it.id).put("title",it.title).put("unit",it.unit).apply{normalizedCustomIcon(it.icon)?.let{key->put("icon",key)}} }))
        root.put("records",JSONArray(records.map {
            JSONObject().put("id",it.id).put("metric",it.metric).put("raw",it.raw).put("unit",it.unit)
                .put("value",it.value).put("base",it.base).put("time",it.time).put("note",it.note).apply {
                    it.secondary?.let{v->put("secondary",v)}
                    it.mealContext?.let{context->put("mealContext",context)}
                }
        }))
        settings?.let {
            root.put("settings",JSONObject().put("pins",JSONArray(it.pins)).put("recent",it.recent).put("units",JSONObject(it.units)).apply{it.reportPresets?.let{encoded->put("reportPresets",JSONArray(encoded))}})
        }
        return root.toString().toByteArray()
    }
    private fun table(markdown:Boolean,names:Map<String,String>):ByteArray {
        val text=StringBuilder(if(markdown) "# HealthMore\n\n" else "\uFEFF")
        fun write(line:List<String>){
            if(markdown) {
                text.append(line.joinToString(" | ","| "," |\n"){
                    it.replace("&","&amp;").replace("<","&lt;").replace("|","&#124;").replace("\r","").replace("\n","<br>")
                })
            } else {
                text.append(line.mapIndexed { index,v ->
                    val unsafe=v.startsWith("'") || v.trimStart().firstOrNull()?.let { it in "'=+-@" }==true
                    val prefix=if(index in listOf(3,5,7,9) && unsafe) "'" else ""
                    "\""+prefix+v.replace("\"","\"\"")+"\""
                }.joinToString(",")).append("\r\n")
            }
        }
        val paired=records.any{it.secondary!=null}
        val includeContext=paired || records.any{it.mealContext!=null}
        val columns=if(paired)pairedHeader else if(includeContext)contextHeader else header
        write(columns)
        if(markdown) text.append("| --- ".repeat(columns.size)+"|\n")
        custom.forEach{write(listOf("metric",it.id,"",it.title,"",it.unit,"","","",normalizedCustomIcon(it.icon)?.let{"healthmore-icon:"+it}.orEmpty())+List(columns.size-header.size){""})}
        records.forEach{write(listOf("reading",it.id,it.metric,names[it.metric] ?: it.metric,it.raw.toString(),it.unit,
            it.value.toString(),it.base,Instant.ofEpochMilli(it.time).toString(),it.note)+(if(includeContext)listOf(it.mealContext.orEmpty()) else emptyList())+(if(paired)listOf(it.secondary?.toString().orEmpty()) else emptyList()))}
        return text.toString().toByteArray()
    }
    fun encode(format:FileKind,password:String="",names:Map<String,String> = emptyMap()):ByteArray {
        val bytes=when(format) {
            FileKind.BACKUP -> {
                require(password.length>=8)
                val random=SecureRandom()
                val salt=ByteArray(16).also(random::nextBytes)
                val nonce=ByteArray(12).also(random::nextBytes)
                magic+salt+nonce+cipher(Cipher.ENCRYPT_MODE,password,salt,nonce).doFinal(json())
            }
            FileKind.JSON -> json()
            else -> table(format==FileKind.MARKDOWN,names)
        }
        if(bytes.size>LIMIT) throw TooLarge()
        return bytes
    }
    fun plan(local:Archive,catalog:List<Metric>):MergePlan {
        val defs=local.custom.associateBy{it.id}.toMutableMap()
        val seen=local.records.associateBy{it.id.lowercase()}.toMutableMap()
        val metrics=catalog.associateBy{it.id}
        val added=mutableListOf<Custom>()
        val inserted=mutableListOf<Reading>()
        var skipped=0
        var conflicts=0
        for(d in custom) {
            require(uuid.matches(d.id) && d.title.isNotBlank())
            val old=defs.putIfAbsent(d.id,d)
            if(old==null) added.add(d.copy(icon=normalizedCustomIcon(d.icon))) else if(old.title!=d.title || old.unit!=d.unit) throw Conflict()
        }
        fun factor(key:String,unit:String):Double? =
            if(defs[key]?.unit==unit) 1.0 else metrics[key]?.factors?.get(unit)
        for(r in records) {
            val f=requireNotNull(factor(r.metric,r.unit))
            require((metrics[r.metric]?.fields?.isNotEmpty()==true)==(r.secondary!=null) && r.secondary?.isFinite()!=false)
            require(validMealContext(r.metric,r.mealContext) && uuid.matches(r.id) && r.time in -62135596800000L..253402300799999L &&
                r.base==(defs[r.metric]?.unit ?: metrics[r.metric]?.unit) &&
                r.value.isFinite() && (r.raw*f).isFinite() &&
                abs(r.value-r.raw*f)<=maxOf(abs(r.value),abs(r.raw*f))*1e-12)
            val old=seen.putIfAbsent(r.id.lowercase(),r)
            if(old==null) inserted.add(r)
            else if(old.metric==r.metric && old.time==r.time && old.raw==r.raw && old.unit==r.unit && old.note==r.note && old.mealContext==r.mealContext && old.secondary==r.secondary) skipped++
            else conflicts++
        }
        settings?.let { s ->
            require(s.pins.distinct().size==s.pins.size && s.pins.all{it in defs || it in metrics}
                && s.units.all { (k,v)->factor(k,v)!=null })
        }
        return MergePlan(added,inserted,skipped,conflicts,settings)
    }
}
