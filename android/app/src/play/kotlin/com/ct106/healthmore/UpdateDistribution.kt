package com.ct106.healthmore

import android.content.Context

/** Debug and Play release compile this implementation, not the HTTPS client. */
internal object UpdateDistribution {
    const val direct=false
    suspend fun check(current:Long):UpdateResult=UpdateResult.Error(UpdateFailure.UNAVAILABLE)
    fun openStore(context:Context):Boolean=openGooglePlayPage(context)
    fun openDownload(context:Context,info:UpdateInfo,current:Long):Boolean=false
}
