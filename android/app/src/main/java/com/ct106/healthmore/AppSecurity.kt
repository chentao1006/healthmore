package com.ct106.healthmore

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.SharedPreferences
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import android.view.WindowManager
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp

internal const val SECURITY_ENABLED = "identityVerificationEnabled"
internal enum class SecurityAction { ENABLE, DISABLE, UNLOCK }

/** Pure state machine; successful system authentication is the only path through the gate. */
internal data class SecurityState(
    val enabled:Boolean,
    val locked:Boolean=enabled,
    val pending:SecurityAction?=null,
    val attempted:Boolean=false,
) {
    fun begin(action:SecurityAction):SecurityState? {
        if(pending!=null) return null
        if(when(action) {
            SecurityAction.ENABLE -> enabled
            SecurityAction.DISABLE -> !enabled || locked
            SecurityAction.UNLOCK -> !enabled || !locked
        }) return null
        return copy(pending=action,attempted=attempted || action==SecurityAction.UNLOCK)
    }
    fun completed(success:Boolean):SecurityState {
        if(!success || pending==null) return copy(pending=null)
        return when(pending) {
            SecurityAction.ENABLE -> copy(enabled=true,locked=false,pending=null)
            SecurityAction.DISABLE -> copy(enabled=false,locked=false,pending=null)
            SecurityAction.UNLOCK -> copy(locked=false,pending=null)
        }
    }
    /** The system credential UI may itself cause onStop. Retain its in-flight
     * request, but gate all content until an actual successful result. */
    fun background():SecurityState=copy(locked=enabled,attempted=pending!=null)
}

internal class AppSecurity(private val activity:Activity, private val prefs:SharedPreferences) {
    var state by mutableStateOf(SecurityState(prefs.getBoolean(SECURITY_ENABLED,false)))
        private set
    var error by mutableStateOf<Int?>(null)
        private set
    private var signal:CancellationSignal?=null
    private var requestId=0
    private var disposed=false

    init { protectScreen() }

    private fun protectScreen() {
        // FLAG_SECURE also prevents sensitive screenshots on Android 10-12 and
        // protects app previews while the activity/credential prompt is paused.
        if(state.enabled) activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        else activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        if(Build.VERSION.SDK_INT>=33) activity.setRecentsScreenshotEnabled(!state.enabled)
    }

    private fun finish(id:Int, success:Boolean, unavailable:Boolean=false) {
        if(disposed || id!=requestId || state.pending==null) return
        signal=null
        val old=state
        val next=old.completed(success)
        if(success && next.enabled!=old.enabled) {
            // Never show a successfully enabled/disabled state until persisted.
            if(!prefs.edit().putBoolean(SECURITY_ENABLED,next.enabled).commit()) {
                state=old.completed(false)
                error=R.string.security_failed
                return
            }
        }
        if(success && next.enabled)WidgetHealthPreview.clear(activity)
        state=next
        error=if(success) null else if(unavailable) R.string.security_unavailable else R.string.security_failed
        protectScreen()
    }

    @Suppress("DEPRECATION")
    fun authenticate(action:SecurityAction) {
        if(disposed) return
        val next=state.begin(action) ?: return
        state=next
        error=null
        val id=++requestId
        val keyguard=activity.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        val authenticators=BiometricManager.Authenticators.BIOMETRIC_STRONG or BiometricManager.Authenticators.DEVICE_CREDENTIAL
        val canVerify=if(Build.VERSION.SDK_INT>=30) {
            activity.getSystemService(BiometricManager::class.java).canAuthenticate(authenticators)==BiometricManager.BIOMETRIC_SUCCESS
        } else keyguard.isDeviceSecure
        if(!canVerify) { finish(id,false,true); return }
        try {
            val builder=BiometricPrompt.Builder(activity)
                .setTitle(activity.getString(R.string.security_verify))
                .setSubtitle(activity.getString(R.string.security_prompt))
            if(Build.VERSION.SDK_INT>=30) builder.setAllowedAuthenticators(authenticators)
            else builder.setDeviceCredentialAllowed(true)
            val cancellation=CancellationSignal()
            signal=cancellation
            builder.build().authenticate(cancellation,activity.mainExecutor,
                object:BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(result:BiometricPrompt.AuthenticationResult) {
                        finish(id,true)
                    }
                    override fun onAuthenticationError(code:Int, message:CharSequence) {
                        // The OS handles incorrect biometrics and credential fallback;
                        // do not persist or log its messages or any credential information.
                        finish(id,false,code==BiometricPrompt.BIOMETRIC_ERROR_NO_DEVICE_CREDENTIAL ||
                            code==BiometricPrompt.BIOMETRIC_ERROR_NO_BIOMETRICS ||
                            code==BiometricPrompt.BIOMETRIC_ERROR_HW_NOT_PRESENT)
                    }
                })
        } catch(_:Exception) {
            finish(id,false,true)
        }
    }

    fun setEnabled(value:Boolean) { authenticate(if(value) SecurityAction.ENABLE else SecurityAction.DISABLE) }
    fun background() { state=state.background(); if(state.pending==null) error=null }
    fun foreground() {
        // No repeated authentication loop after cancellation/error, and no
        // duplicate request caused by the system credential dialog itself.
        if(state.locked && !state.attempted && state.pending==null) authenticate(SecurityAction.UNLOCK)
    }
    fun dispose() { disposed=true; requestId++; signal?.cancel(); signal=null }
}

@Composable internal fun SecurityGate(security:AppSecurity, content:@Composable ()->Unit) {
    if(security.state.locked) {
        Surface(modifier=Modifier.fillMaxSize(),color=MaterialTheme.colorScheme.background) {
            Column(Modifier.fillMaxSize().safeDrawingPadding().padding(28.dp),
                verticalArrangement=Arrangement.Center,horizontalAlignment=Alignment.CenterHorizontally) {
                Icon(Icons.Default.Lock,null,Modifier.size(64.dp),tint=MaterialTheme.colorScheme.primary)
                Spacer(Modifier.height(20.dp))
                Text(stringResource(R.string.security_locked),style=MaterialTheme.typography.headlineSmall,
                    fontWeight=FontWeight.Bold,textAlign=TextAlign.Center,modifier=Modifier.testTag("security-locked"))
                Spacer(Modifier.height(8.dp))
                Text(stringResource(R.string.security_prompt),textAlign=TextAlign.Center,
                    color=MaterialTheme.colorScheme.onSurfaceVariant)
                Spacer(Modifier.height(20.dp))
                Button(onClick={security.authenticate(SecurityAction.UNLOCK)},enabled=security.state.pending==null,
                    modifier=Modifier.testTag("security-unlock")) {Text(stringResource(R.string.security_verify))}
                security.error?.let {
                    Spacer(Modifier.height(8.dp))
                    Text(stringResource(it),style=MaterialTheme.typography.bodySmall,textAlign=TextAlign.Center,
                        modifier=Modifier.testTag("security-error"))
                }
            }
        }
    } else content()
}

@Composable internal fun SecuritySettingsSection(security:AppSecurity) {
    header(stringResource(R.string.security_title))
    Card(colors=surfaceColor()) {
        ListItem(headlineContent={Text(stringResource(R.string.security_require))},
            supportingContent={Text(stringResource(R.string.security_desc))},
            trailingContent={Switch(checked=security.state.enabled,onCheckedChange={security.setEnabled(it)},
                enabled=security.state.pending==null,modifier=Modifier.testTag("security-toggle"))})
        Text(stringResource(R.string.security_privacy),style=MaterialTheme.typography.bodySmall,
            color=MaterialTheme.colorScheme.onSurfaceVariant,modifier=Modifier.padding(horizontal=16.dp,vertical=8.dp))
        security.error?.let {
            Text(stringResource(it),style=MaterialTheme.typography.bodySmall,
                modifier=Modifier.padding(horizontal=16.dp,vertical=8.dp).testTag("security-error"))
        }
    }
}
