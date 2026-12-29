package com.ct106.healthmore

import android.Manifest
import android.content.pm.PackageManager
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class OfflinePrivacyTest {
    @Test fun installedAppCannotUseNetwork() {
        val context=InstrumentationRegistry.getInstrumentation().targetContext
        val pm=context.packageManager
        val pkg=pm.getPackageInfo(context.packageName,PackageManager.GET_PERMISSIONS)
        assertEquals("com.ct106.healthmore",context.packageName)
        val requested=pkg.requestedPermissions.orEmpty().toSet()
        for(permission in listOf(Manifest.permission.ACCESS_NETWORK_STATE,Manifest.permission.REQUEST_INSTALL_PACKAGES,Manifest.permission.INSTALL_PACKAGES)) {
            assertFalse(permission in requested)
            assertEquals(PackageManager.PERMISSION_DENIED,pm.checkPermission(permission,context.packageName))
        }
        assertEquals(UpdateDistribution.direct,Manifest.permission.INTERNET in requested)
        assertEquals(if(UpdateDistribution.direct)PackageManager.PERMISSION_GRANTED else PackageManager.PERMISSION_DENIED,pm.checkPermission(Manifest.permission.INTERNET,context.packageName))
        // Platform health remains available without a network-state permission.
        assertTrue("android.permission.health.READ_WEIGHT" in requested)
        assertTrue(Manifest.permission.USE_BIOMETRIC in requested)
    }
}
