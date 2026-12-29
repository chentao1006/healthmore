package com.ct106.healthmore

import android.content.Intent
import android.content.pm.ShortcutManager
import android.os.Build
import android.os.SystemClock
import androidx.test.platform.app.InstrumentationRegistry
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Disposable-emulator fixture for the actual system launcher. Never run on a user's phone. */
class LauncherAcceptanceTest {
    @Test fun seedSyntheticLauncherFixture() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("launcherFixture")=="yes")
        require(Build.HARDWARE=="ranchu")
        val inst=InstrumentationRegistry.getInstrumentation()
        val context=inst.targetContext
        val prefs=context.getSharedPreferences("settings",0)
        val dao=HealthDatabase.get(context).records()
        check(runBlocking{dao.allRows().isEmpty()&&dao.allCustom().isEmpty()})
        prefs.edit().putBoolean("health_mode_prompt_seen",true).putBoolean("health_prompt_seen",true)
            .putBoolean("show_system_health",false).putBoolean(DESKTOP_ENABLED,true).commit()
        saveOrderedIds(prefs,QUICK_IDS,listOf("UA","ALT"))
        val now=System.currentTimeMillis()
        runBlocking {dao.insertRows(listOf(300.0,340.0,382.0).mapIndexed {i,v ->
            Reading(metric="UA",raw=v,unit="μmol/L",value=v,base="μmol/L",time=now-(2-i)*86400000L,note="")
        })}
        inst.startActivitySync(Intent(context,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
        val service=context.getSystemService(ShortcutManager::class.java)
        val end=SystemClock.uptimeMillis()+12000
        do {
            val shortcuts=service.dynamicShortcuts
            if(shortcuts.size>=2 && shortcuts.mapNotNull{desktopRequest(it.intent)}.containsAll(listOf(DesktopRequest("UA",true),DesktopRequest("UA",false)))) return
            SystemClock.sleep(250)
        } while(SystemClock.uptimeMillis()<end)
        error("Expected system launcher shortcuts for UA, actual=${service.dynamicShortcuts.map{it.id}}")
    }
}
