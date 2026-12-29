package com.ct106.healthmore

import android.os.LocaleList
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import java.io.ByteArrayInputStream
import java.util.Locale

class UpdateProtocolTest {
    private fun descriptor(code:String="2",name:String="1.1",url:String=DIRECT_APK_URL,notes:String="Fixes") =
        """{"versionCode":$code,"versionName":"$name","downloadUrl":"$url","releaseNotes":"$notes"}"""
    @Test fun newerEqualAndOlderVersions() {
        val info=parseUpdateDescriptor(descriptor())
        assertEquals(2,info.versionCode);assertEquals("1.1",info.versionName);assertEquals("Fixes",info.releaseNotes)
        assertEquals(UpdateResult.NewVersion(info),evaluateUpdateInfo(info,1))
        assertEquals(UpdateResult.Current,evaluateUpdateInfo(info,2))
        assertEquals(UpdateResult.Current,evaluateUpdateInfo(info,3))
        assertEquals("$DIRECT_APK_URL?v=2",approvedDownloadUri(info,1).toString())
        assertNull(approvedDownloadUri(info,2));assertNull(approvedDownloadUri(info,3))
        assertEquals("",parseUpdateDescriptor(descriptor(notes="")).releaseNotes)
    }
    @Test fun rejectMalformedOrCoercedDescriptors() {
        for(body in listOf(descriptor(code="0"),descriptor(code="-1"),descriptor(code="2.0"),descriptor(code="2e1"),descriptor(code="\"2\""),descriptor(code="2147483648"),descriptor(code="true"),descriptor(name=""),descriptor(name=" "),descriptor(name="a".repeat(65)),descriptor(notes="a".repeat(12001)),descriptor().dropLast(1),descriptor()+"{}",descriptor().replace("\"releaseNotes\":\"Fixes\"","\"releaseNotes\":null"),descriptor().replace("\"releaseNotes\":\"Fixes\"","\"releaseNotes\":\"Fixes\",\"versionCode\":3"),descriptor().replace("\"releaseNotes\":\"Fixes\"","\"unexpected\":\"Fixes\""),"[]")){
            assertTrue("Descriptor should be refused",runCatching{parseUpdateDescriptor(body)}.isFailure)
        }
    }
    @Test fun onlyOfficialExactHttpsApkAndCanonicalQuery() {
        val bad=listOf("http://healthmore.ct106.com/download/healthmore.apk","https://evil.test/download/healthmore.apk","https://healthmore.ct106.com.evil.test/download/healthmore.apk","https://healthmore.ct106.com@evil.test/download/healthmore.apk","https://healthmore.ct106.com:443/download/healthmore.apk","https://healthmore.ct106.com/download/../healthmore.apk","https://healthmore.ct106.com/download/healthmore.apk?url=evil","https://healthmore.ct106.com/download/healthmore.apk#x","https://healthmore.ct106.com/download/other.apk","file:///tmp/healthmore.apk")
        for(url in bad){assertTrue(runCatching{parseUpdateDescriptor(descriptor(url=url))}.isFailure);assertNull(approvedDownloadUri(UpdateInfo(2,"1.1",url,""),1))}
        assertEquals("https://healthmore.ct106.com/download/update_android.json",UPDATE_MANIFEST_URL)
        assertEquals("https://play.google.com/store/apps/details?id=com.ct106.healthmore",PLAY_STORE_URL)
    }
    @Test fun statusCodeAndBodyBoundaries() {
        assertNull(updateResponseFailure(200))
        for(code in listOf(301,302,303,307,308))assertEquals(UpdateFailure.REDIRECT,updateResponseFailure(code)?.failure)
        for(code in listOf(204,400,404,429,500,503))assertEquals(UpdateFailure.HTTP,updateResponseFailure(code)?.failure)
        val body=descriptor(notes="示例").toByteArray(Charsets.UTF_8)
        assertEquals(descriptor(notes="示例"),readUpdateBody(ByteArrayInputStream(body),body.size.toLong()))
        assertTrue(runCatching{readUpdateBody(ByteArrayInputStream(byteArrayOf(0)),MAX_UPDATE_BYTES.toLong()+1)}.isFailure)
        assertTrue(runCatching{readUpdateBody(ByteArrayInputStream(ByteArray(MAX_UPDATE_BYTES+1)),-1)}.isFailure)
        assertTrue(runCatching{readUpdateBody(ByteArrayInputStream(byteArrayOf(0xc3.toByte(),0x28)),-1)}.isFailure)
        assertTrue(runCatching{readUpdateBody(ByteArrayInputStream(body),-1){throw java.net.SocketTimeoutException()}}.exceptionOrNull() is java.net.SocketTimeoutException)
    }
    @Test fun localizedUpdateAndPrivacyStrings() {
        val ctx=InstrumentationRegistry.getInstrumentation().targetContext
        val labels=mapOf("en" to "Check for updates","zh-CN" to "检查更新","zh-TW" to "檢查更新","zh-HK" to "檢查更新","ja" to "更新を確認","ko" to "업데이트 확인","de" to "Auf Updates prüfen")
        for((tag,title) in labels){
            val cfg=android.content.res.Configuration(ctx.resources.configuration).apply{setLocales(LocaleList.forLanguageTags(tag))}
            val localized=ctx.createConfigurationContext(cfg)
            assertEquals(tag,title,localized.getString(R.string.update_check))
            assertTrue(localized.getString(R.string.update_version_comparison,"1.0","1.1").contains("1.1"))
            assertTrue(localized.getString(R.string.hc_privacy).contains("healthmore.ct106.com/download/update_android.json"))
            assertTrue(localized.getString(R.string.update_http,404).contains("404"))
        }
    }
}
