package com.cyl.webview.flutter_cylwebview

import com.cyl.webview.CYLLocalServerHost
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Test

// [EN] The local server channel of the plugin. [CN] 插件的本地服务器 channel。
class CYLFlutterLocalServerChannelTest {
    private val host = CYLLocalServerHost { null }
    private val answers = ArrayList<Any?>()
    private val result = object : MethodChannel.Result {
        override fun success(value: Any?) { answers.add(value) }
        override fun error(code: String, message: String?, details: Any?) { answers.add("error $code") }
        override fun notImplemented() { answers.add("notImplemented") }
    }

    @After
    fun stop() = host.stop()

    private fun call(method: String, arguments: Map<String, Any?>? = null) =
        CYLFlutterWebViewPlugin.onLocalServerCall(host, MethodCall(method, arguments), result)

    @Test
    fun startStopAndIsRunning() {
        call("start", mapOf("token" to null, "exampleRoutes" to true))
        val started = answers.single() as Map<*, *>
        assertEquals(32, (started["token"] as String).length)
        answers.clear()
        call("start", mapOf("token" to null, "exampleRoutes" to true))
        call("start", mapOf("token" to "t", "exampleRoutes" to true))
        call("start", mapOf("token" to 1, "exampleRoutes" to true))
        call("start", mapOf("token" to null))
        call("start", mapOf("token" to null, "exampleRoutes" to true, "allowedHosts" to listOf(1)))
        call("isRunning")
        call("stop")
        call("isRunning")
        call("restart")
        assertEquals(listOf(started, "error start_failed", "error bad_args", "error bad_args", "error bad_args", true, null, false, "notImplemented"), answers)
    }
}
