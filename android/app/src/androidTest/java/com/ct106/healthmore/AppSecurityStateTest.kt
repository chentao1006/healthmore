package com.ct106.healthmore

import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class AppSecurityStateTest {
    @Test fun enableAndDisableDemandSuccessfulVerification() {
        val initial=SecurityState(false)
        assertFalse(initial.locked)
        val enabling=initial.begin(SecurityAction.ENABLE)!!
        assertNull(enabling.begin(SecurityAction.ENABLE))
        assertEquals(initial,enabling.completed(false))
        val enabled=enabling.completed(true)
        assertTrue(enabled.enabled)
        assertFalse(enabled.locked)
        val disabling=enabled.begin(SecurityAction.DISABLE)!!
        assertTrue(disabling.completed(false).enabled)
        val disabled=disabling.completed(true)
        assertFalse(disabled.enabled)
        assertFalse(disabled.background().locked)
    }

    @Test fun coldLaunchFailureRetryAndBackgroundStaySecure() {
        val cold=SecurityState(true)
        assertTrue(cold.locked)
        assertNull(cold.begin(SecurityAction.DISABLE))
        val request=cold.begin(SecurityAction.UNLOCK)!!
        assertNull(request.begin(SecurityAction.UNLOCK))
        val denied=request.completed(false)
        assertTrue(denied.locked)
        assertTrue(denied.attempted)
        val retry=denied.begin(SecurityAction.UNLOCK)!!
        val credentialActivity=retry.background()
        // Device-credential authentication may show another system activity.
        assertTrue(credentialActivity.locked)
        assertNotNull(credentialActivity.pending)
        val granted=credentialActivity.completed(true)
        assertFalse(granted.locked)
        val background=granted.background()
        assertTrue(background.locked)
        assertFalse(background.attempted)
    }
}
