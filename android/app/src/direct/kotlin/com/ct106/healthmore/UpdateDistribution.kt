package com.ct106.healthmore

import android.content.Context
import android.os.SystemClock
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.net.SocketTimeoutException
import java.net.URL
import javax.net.ssl.HttpsURLConnection

/** The direct APK's only network entry point. Called only by an explicit Settings button click. */
internal object UpdateDistribution {
    const val direct=true
    suspend fun check(current:Long):UpdateResult=withContext(Dispatchers.IO){
        var connection:HttpsURLConnection?=null
        try {
            val deadline=SystemClock.elapsedRealtime()+15000L
            fun checkDeadline(){if(SystemClock.elapsedRealtime()>=deadline)throw SocketTimeoutException()}
            val conn=(URL(UPDATE_MANIFEST_URL).openConnection() as HttpsURLConnection).also{connection=it}
            conn.instanceFollowRedirects=false
            conn.requestMethod="GET"
            conn.connectTimeout=5000;conn.readTimeout=5000
            conn.useCaches=false;conn.doOutput=false
            conn.setRequestProperty("Accept","application/json")
            conn.setRequestProperty("Accept-Encoding","identity")
            conn.setRequestProperty("User-Agent","HealthMore-Android-Update")
            val status=conn.responseCode
            updateResponseFailure(status)?.let{return@withContext it}
            // Check the final URL as well, even though redirects are disabled.
            if(conn.url.toExternalForm()!=UPDATE_MANIFEST_URL)return@withContext UpdateResult.Error(UpdateFailure.REDIRECT)
            val type=conn.contentType?.substringBefore(';')?.trim()?.lowercase()
            if(type!="application/json" && type?.endsWith("+json")!=true)return@withContext UpdateResult.Error(UpdateFailure.INVALID)
            val body=conn.inputStream.use{stream->readUpdateBody(stream,conn.contentLengthLong){
                checkDeadline()
                conn.readTimeout=minOf(5000L,(deadline-SystemClock.elapsedRealtime()).coerceAtLeast(1L)).toInt()
            }}
            checkDeadline()
            val info=try{parseUpdateDescriptor(body)}catch(_:Exception){return@withContext UpdateResult.Error(UpdateFailure.INVALID)}
            evaluateUpdateInfo(info,current)
        }catch(e:CancellationException){throw e}
        catch(_:SocketTimeoutException){UpdateResult.Error(UpdateFailure.TIMEOUT)}
        catch(_:IllegalArgumentException){UpdateResult.Error(UpdateFailure.INVALID)}
        catch(_:java.nio.charset.CharacterCodingException){UpdateResult.Error(UpdateFailure.INVALID)}
        catch(_:Exception){UpdateResult.Error(UpdateFailure.NETWORK)}
        finally{connection?.disconnect()}
    }
    fun openStore(context:Context):Boolean=false
    fun openDownload(context:Context,info:UpdateInfo,current:Long):Boolean=approvedDownloadUri(info,current)?.let{openExternalBrowser(context,it)}?:false
}
