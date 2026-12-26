package com.cyl.webview.flutter_cylwebview

import com.cyl.webview.CYLJSBridgeAjaxConnectionFactory
import com.cyl.webview.CYLJSBridgeConfig
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Test

// [EN] The engine settings of a widget: its creation parameters and the app's transport. Run in example/android:
//      `./gradlew :cyl_web_view_controller:testDebugUnitTest`.
// [CN] 组件的引擎设置：创建参数与 App 的传输层。在 example/android 中运行：
//      `./gradlew :cyl_web_view_controller:testDebugUnitTest`。
class CYLFlutterBridgeConfigTest {
    private val custom = CYLJSBridgeAjaxConnectionFactory { null }

    @After
    fun restore() {
        CYLFlutterWebViewPlugin.ajaxConnectionFactory = CYLJSBridgeAjaxConnectionFactory.Default
    }

    private class Recorder : MethodChannel.Result {
        var answer: Any? = "no answer"
        override fun success(result: Any?) { answer = result }
        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) { answer = "error $errorCode" }
        override fun notImplemented() { answer = "not implemented" }
    }

    private fun call(method: String, arguments: Any?): Any? = Recorder().also { CYLFlutterWebViewPlugin.onConfigCall(MethodCall(method, arguments), it) }.answer

    @Test
    fun thePageRulesReachTheCore() {
        try {
            assertEquals(null, call("setAjaxHookIncludedPageRules", mapOf("rules" to listOf("https://a.example", 1))))
            assertEquals(setOf("https://a.example"), CYLJSBridgeConfig.ajaxHookIncludedPageRules)
            assertEquals(null, call("setAjaxHookExcludedPageRules", mapOf("rules" to listOf("https://b.example"))))
            assertEquals(setOf("https://b.example"), CYLJSBridgeConfig.ajaxHookExcludedPageRules)
            assertEquals("error bad_args", call("setAjaxHookIncludedPageRules", emptyMap<String, Any>()))
            assertEquals(setOf("https://a.example"), CYLJSBridgeConfig.ajaxHookIncludedPageRules)
        } finally {
            CYLJSBridgeConfig.ajaxHookIncludedPageRules = setOf("*")
            CYLJSBridgeConfig.ajaxHookExcludedPageRules = emptySet()
        }
    }

    @Test
    fun theDefaultTransportIsTheCores() {
        assertSame(CYLJSBridgeAjaxConnectionFactory.Default, CYLFlutterWebViewPlugin.bridgeConfig(emptyMap<String, Any>()).ajaxConnectionFactory)
    }

    @Test
    fun theAppsTransportIsUsedWithAndWithoutOriginRules() {
        CYLFlutterWebViewPlugin.ajaxConnectionFactory = custom
        assertSame(custom, CYLFlutterWebViewPlugin.bridgeConfig(emptyMap<String, Any>()).ajaxConnectionFactory)
        val config = CYLFlutterWebViewPlugin.bridgeConfig(
            mapOf("allowedOriginRules" to listOf("https://example.com"), "enableAjaxHook" to true, "ajaxMaxResponseBytes" to 5,
                "ajaxSameSiteHosts" to listOf("example.com")),
        )
        assertSame(custom, config.ajaxConnectionFactory)
        assertEquals(setOf("https://example.com"), config.allowedOriginRules)
        assertEquals(true, config.enableAjaxHook)
        assertEquals(5L, config.ajaxMaxResponseBytes)
        assertEquals(setOf("example.com"), config.ajaxSameSiteHosts)
    }

    @Test
    fun theAjaxHookEventHandlerSendsToDartAndIsCleared() {
        val seen = ArrayList<String>()
        fun send(enabled: Any?): Any? = Recorder().also { recorder ->
            CYLFlutterWebViewPlugin.onConfigCall(MethodCall("setAjaxHookEventHandlerEnabled", mapOf("enabled" to enabled)), recorder) { event, info ->
                seen.add("$event ${info["url"]}")
            }
        }.answer
        try {
            assertEquals(null, send(true))
            CYLJSBridgeConfig.ajaxHookEventHandler!!("requestFinished", mapOf("url" to "u"))
            assertEquals(listOf("requestFinished u"), seen)
            assertEquals(null, send(false))
            assertEquals(null, CYLJSBridgeConfig.ajaxHookEventHandler)
            assertEquals("error bad_args", send("yes"))
        } finally {
            CYLJSBridgeConfig.ajaxHookEventHandler = null
        }
    }
}
