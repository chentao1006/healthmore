package com.ct106.healthmore

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.JsonReader
import android.util.JsonToken
import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.io.StringReader
import java.nio.ByteBuffer
import java.nio.charset.CodingErrorAction

internal const val UPDATE_MANIFEST_URL = "https://healthmore.ct106.com/download/update_android.json"
internal const val DIRECT_APK_URL = "https://healthmore.ct106.com/download/healthmore.apk"
internal const val MAX_UPDATE_BYTES = 32 * 1024
internal const val PLAY_STORE_URL = "https://play.google.com/store/apps/details?id=com.ct106.healthmore"
internal const val PLAY_MARKET_URI = "market://details?id=com.ct106.healthmore"

internal data class UpdateInfo(val versionCode: Int,val versionName: String,val downloadUrl: String,val releaseNotes: String)
internal enum class UpdateFailure { NETWORK, TIMEOUT, HTTP, REDIRECT, INVALID, UNAVAILABLE }
internal sealed interface UpdateResult {
    data class NewVersion(val info:UpdateInfo):UpdateResult
    data object Current:UpdateResult
    data class Error(val failure:UpdateFailure,val status:Int?=null):UpdateResult
}

/** Strict, bounded, non-coercing descriptor parser; rejects duplicate and unknown fields. */
internal fun parseUpdateDescriptor(body: String): UpdateInfo {
    require(body.length <= MAX_UPDATE_BYTES)
    return JsonReader(StringReader(body)).use { reader ->
        reader.isLenient = false
        var code: Int? = null
        var name: String? = null
        var url: String? = null
        var notes: String? = null
        val seen = mutableSetOf<String>()
        fun text():String { require(reader.peek()==JsonToken.STRING); return reader.nextString() }
        reader.beginObject()
        while(reader.hasNext()) {
            val key=reader.nextName();require(seen.add(key))
            when (key) {
                "versionCode" -> {
                    require(reader.peek()==JsonToken.NUMBER)
                    val raw=reader.nextString();require(raw.matches(Regex("[1-9][0-9]{0,9}")))
                    code=raw.toIntOrNull()?.takeIf{it>0}?:throw IllegalArgumentException("Invalid version code")
                }
                "versionName" -> name=text().also{require(it.length in 1..64 && it.isNotBlank() && it==it.trim() && it.none(Char::isISOControl))}
                "downloadUrl" -> url=text().also{require(it==DIRECT_APK_URL)}
                "releaseNotes" -> notes=text().also{require(it.length<=12000 && it.none{c->c.isISOControl() && c !in "\n\r\t"})}
                else -> throw IllegalArgumentException("Unexpected update field")
            }
        }
        reader.endObject();require(reader.peek()==JsonToken.END_DOCUMENT)
        UpdateInfo(requireNotNull(code),requireNotNull(name),requireNotNull(url),requireNotNull(notes))
    }
}

internal fun evaluateUpdateInfo(info:UpdateInfo,current:Long):UpdateResult =
    if(info.versionCode.toLong()>current) UpdateResult.NewVersion(info) else UpdateResult.Current

/** Status classification is shared with tests; redirects never open a second connection. */
internal fun updateResponseFailure(status:Int):UpdateResult.Error? = when(status){
    200 -> null
    in 300..399 -> UpdateResult.Error(UpdateFailure.REDIRECT,status)
    else -> UpdateResult.Error(UpdateFailure.HTTP,status)
}

internal fun readUpdateBody(source:InputStream,claimedLength:Long,checkDeadline:()->Unit={}):String {
    require(claimedLength<=MAX_UPDATE_BYTES)
    val output=ByteArrayOutputStream()
    val buffer=ByteArray(4096)
    while(true){
        checkDeadline()
        val count=source.read(buffer)
        if(count<0)break
        require(output.size()+count<=MAX_UPDATE_BYTES)
        output.write(buffer,0,count)
    }
    return Charsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT)
        .onUnmappableCharacter(CodingErrorAction.REPORT).decode(ByteBuffer.wrap(output.toByteArray())).toString()
}

/** Never trust an arbitrary URL supplied by a descriptor. Only a newer, valid release may be opened. */
internal fun approvedDownloadUri(info:UpdateInfo,current:Long):Uri? =
    if(info.downloadUrl==DIRECT_APK_URL && info.versionCode>0 && info.versionCode.toLong()>current)
        Uri.parse("$DIRECT_APK_URL?v=${info.versionCode}") else null

internal fun installedVersion(context:Context):Pair<Long,String> = context.packageManager.getPackageInfo(context.packageName,0).let{
    it.longVersionCode to it.versionName.orEmpty()
}

internal fun openExternalBrowser(context:Context,uri:Uri):Boolean = try {
    context.startActivity(Intent(Intent.ACTION_VIEW,uri).addCategory(Intent.CATEGORY_BROWSABLE).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));true
} catch(_:Exception){false}

internal fun openGooglePlayPage(context:Context):Boolean {
    val opened=try {
        context.startActivity(Intent(Intent.ACTION_VIEW,Uri.parse(PLAY_MARKET_URI)).setPackage("com.android.vending").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));true
    }catch(_:Exception){false}
    return opened || openExternalBrowser(context,Uri.parse(PLAY_STORE_URL))
}
