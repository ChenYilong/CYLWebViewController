package com.cyl.webview.flutter_cylwebview

import com.cyl.webview.CYLWebViewHttpDns
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Test

// [EN] The HTTPDNS channel forwards the system-DNS flag to the native class (review of #64). Run in example/android:
//      `./gradlew :cyl_web_view_controller:testDebugUnitTest`.
// [CN] HTTPDNS channel 把系统 DNS 开关转给原生类（#64 评审）。在 example/android 中运行：
//      `./gradlew :cyl_web_view_controller:testDebugUnitTest`。
class CYLFlutterHttpDnsChannelTest {
    private class Recorder : MethodChannel.Result {
        var answer: Any? = "no answer"
        override fun success(result: Any?) { answer = result }
        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) { answer = "error $errorCode" }
        override fun notImplemented() { answer = "not implemented" }
    }

    private fun call(method: String, arguments: Any? = null): Any? {
        val result = Recorder()
        CYLFlutterWebViewPlugin.onHttpDnsCall(MethodCall(method, arguments), result)
        return result.answer
    }

    @After
    fun restore() {
        CYLWebViewHttpDns.fallbackToSystemDns = true
    }

    @Test
    fun setReachesTheNativeFlag() {
        CYLWebViewHttpDns.fallbackToSystemDns = true
        assertEquals(null, call("setFallbackToSystemDns", mapOf("fallbackToSystemDns" to false)))
        assertEquals(false, CYLWebViewHttpDns.fallbackToSystemDns)
    }

    @Test
    fun getAnswersTheNativeFlag() {
        CYLWebViewHttpDns.fallbackToSystemDns = false
        assertEquals(false, call("getFallbackToSystemDns"))
        CYLWebViewHttpDns.fallbackToSystemDns = true
        assertEquals(true, call("getFallbackToSystemDns"))
    }
}
