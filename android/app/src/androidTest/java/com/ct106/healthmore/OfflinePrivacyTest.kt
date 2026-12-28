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
        for(permission in listOf(Manifest.permission.INTERNET,Manifest.permission.ACCESS_NETWORK_STATE)) {
            assertFalse(permission in requested)
            assertEquals(PackageManager.PERMISSION_DENIED,pm.checkPermission(permission,context.packageName))
        }
        // Platform health stays available without a network permission.
        assertTrue("android.permission.health.READ_WEIGHT" in requested)
        assertTrue(Manifest.permission.USE_BIOMETRIC in requested)
    }
}
