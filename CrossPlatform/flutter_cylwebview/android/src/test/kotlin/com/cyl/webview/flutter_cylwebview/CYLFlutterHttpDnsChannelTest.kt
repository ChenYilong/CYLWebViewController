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
        CYLWebViewHttpDns.connectTimeoutMillis = null
    }

    @Test
    fun connectTimeoutReachesTheNativeValueAndNullIsTheDefault() {
        assertEquals(null, call("setConnectTimeoutMillis", mapOf("connectTimeoutMillis" to 3000)))
        assertEquals(3000, CYLWebViewHttpDns.connectTimeoutMillis)
        assertEquals(null, call("setConnectTimeoutMillis", mapOf("connectTimeoutMillis" to null)))
        assertEquals(null, CYLWebViewHttpDns.connectTimeoutMillis)
    }

    @Test
    fun aMissingOrWrongConnectTimeoutIsAnErrorAndChangesNothing() {
        CYLWebViewHttpDns.connectTimeoutMillis = 4000
        assertEquals("error bad_args", call("setConnectTimeoutMillis", emptyMap<String, Any>()))
        assertEquals("error bad_args", call("setConnectTimeoutMillis", mapOf("connectTimeoutMillis" to "3000")))
        for (value in listOf<Any>(0, -1, 2147483648L, 1.5)) {
            assertEquals("error bad_args", call("setConnectTimeoutMillis", mapOf("connectTimeoutMillis" to value)))
        }
        assertEquals(4000, CYLWebViewHttpDns.connectTimeoutMillis)
    }

    // [EN] No proxy runs here: the call is accepted and has no effect, as in the core. [CN] 这里没有运行代理：调用被接受且无效果，与核心一致。
    @Test
    fun hostAddressesAreAccepted() {
        assertEquals(null, call("setHostAddresses", mapOf("hostAddresses" to mapOf("example.com" to listOf("1.2.3.4")))))
    }

    @Test
    fun hostAddressesKeepTheOrderAndOnlyStrings() {
        val raw = mapOf("a.example" to listOf("5.6.7.8", 1, "1.2.3.4"), "b.example" to "1.2.3.4", 2 to listOf("1.2.3.4"))
        assertEquals(mapOf("a.example" to listOf("5.6.7.8", "1.2.3.4")), CYLFlutterWebViewPlugin.hostAddresses(raw))
        assertEquals(emptyMap<String, List<String>>(), CYLFlutterWebViewPlugin.hostAddresses(null))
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
