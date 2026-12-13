package com.cyl.webview

import android.view.View
import android.webkit.WebView
import androidx.test.platform.app.InstrumentationRegistry
import java.io.ByteArrayOutputStream
import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread
import org.junit.Assert.assertTrue

/** [EN] One request the test server got; header names are lower case. [CN] 测试服务收到的一个请求；请求头名称为小写。 */
internal class CYLTestRequest(val method: String, val path: String, val query: String, val headers: Map<String, String>, val body: String)

/** [EN] The answer of the test server; [headers] are whole lines ("Name: value"). [CN] 测试服务的应答；[headers] 为完整的行（"Name: value"）。 */
internal class CYLTestResponse(
    val body: String = "",
    val status: String = "200 OK",
    val headers: List<String> = emptyList(),
    val contentType: String = "text/html; charset=utf-8",
)

/**
 * [EN] HTTP/1.1 on every local address (so `127.0.0.1` and `localhost` reach it as two hosts), one request per
 *      connection. Every request is kept in [requests].
 * [CN] 监听所有本地地址的 HTTP/1.1 服务（因此 `127.0.0.1` 与 `localhost` 可作为两个主机访问），每个连接处理一个请求。
 *      所有请求保存在 [requests] 中。
 */
internal class CYLTestServer(port: Int = 0, private val handler: (CYLTestRequest) -> CYLTestResponse) {
    private val socket = ServerSocket(port)
    val port: Int get() = socket.localPort
    val requests = CopyOnWriteArrayList<CYLTestRequest>()

    /** [EN] "http://<host>:<port>". [CN] "http://<host>:<port>"。 */
    fun origin(host: String = "127.0.0.1") = "http://$host:$port"

    init {
        thread(isDaemon = true) {
            while (!socket.isClosed) {
                val client = runCatching { socket.accept() }.getOrNull() ?: break
                thread(isDaemon = true) { runCatching { client.use { serve(it) } } }
            }
        }
    }

    fun close() = socket.close()

    private fun serve(client: Socket) {
        val input = client.getInputStream()
        val head = ByteArrayOutputStream()
        var tail = 0
        while (tail != 0x0d0a0d0a) {
            val byte = input.read()
            if (byte < 0) return
            head.write(byte)
            tail = (tail shl 8) or byte
        }
        val lines = head.toString("ISO-8859-1").trim().split("\r\n")
        val parts = lines[0].split(" ")
        val headers = lines.drop(1).associate { it.substringBefore(":").lowercase() to it.substringAfter(":").trim() }
        val bytes = ByteArray(headers["content-length"]?.toIntOrNull() ?: 0)
        var read = 0
        while (read < bytes.size) {
            val count = input.read(bytes, read, bytes.size - read)
            if (count < 0) break
            read += count
        }
        val target = parts.getOrElse(1) { "/" }
        val request = CYLTestRequest(parts[0], target.substringBefore("?"), target.substringAfter("?", ""), headers, String(bytes, Charsets.UTF_8))
        requests.add(request)
        val response = handler(request)
        val body = response.body.toByteArray()
        val extra = response.headers.joinToString("") { "$it\r\n" }
        val cache = if (response.headers.any { it.startsWith("Cache-Control", ignoreCase = true) }) "" else "Cache-Control: no-store\r\n"
        client.getOutputStream().apply {
            write(("HTTP/1.1 ${response.status}\r\nContent-Type: ${response.contentType}\r\nContent-Length: ${body.size}\r\n" +
                "${cache}Connection: close\r\n$extra\r\n").toByteArray(Charsets.ISO_8859_1))
            if (request.method != "HEAD") write(body)
            flush()
        }
    }
}

/** [EN] What the tests on a real WebView share. [CN] 真实 WebView 上各测试共用的辅助方法。 */
internal object CYLWebViewTestSupport {
    private val instrumentation get() = InstrumentationRegistry.getInstrumentation()

    fun <T> onMain(block: () -> T): T {
        var value: T? = null
        instrumentation.runOnMainSync { value = block() }
        @Suppress("UNCHECKED_CAST")
        return value as T
    }

    /** [EN] Gives a view a size without a window. [CN] 在没有 window 的情况下给视图一个尺寸。 */
    fun show(view: View) {
        view.measure(View.MeasureSpec.makeMeasureSpec(1080, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(1920, View.MeasureSpec.EXACTLY))
        view.layout(0, 0, 1080, 1920)
    }

    /** [EN] Runs [script] in the page; the result as text. [CN] 在页面中执行 [script]，返回文本结果。 */
    fun js(webView: WebView, script: String): String {
        val done = CountDownLatch(1)
        var value = ""
        instrumentation.runOnMainSync {
            webView.evaluateJavascript("String($script)") { result ->
                value = result.orEmpty().removeSurrounding("\"").replace("\\\"", "\"").replace("\\\\", "\\")
                done.countDown()
            }
        }
        assertTrue("no answer for $script", done.await(20, TimeUnit.SECONDS))
        return value
    }

    fun waitUntil(seconds: Int = 30, condition: () -> Boolean): Boolean {
        val deadline = System.currentTimeMillis() + seconds * 1000
        while (System.currentTimeMillis() < deadline) {
            if (condition()) return true
            Thread.sleep(50)
        }
        return condition()
    }

    /** [EN] Loads [url] and waits until the page set `window.cylReady` or, without it, until its body is there. [CN] 加载 [url] 并等待页面就绪。 */
    fun load(webView: WebView, url: String) {
        val token = "t" + System.nanoTime()
        onMain { webView.loadUrl(url + (if (url.contains("?")) "&" else "?") + "cylToken=" + token) }
        assertTrue("$url did not load: '${js(webView, "location.href")}'", waitUntil {
            js(webView, "location.href.indexOf('$token') >= 0 && document.readyState === 'complete' && !!window.CYLJSBridge") == "true"
        })
    }

    /** [EN] Waits until the page's script put a text into `window[name]`. [CN] 等待页面脚本把文本写入 `window[name]`。 */
    fun result(webView: WebView, name: String, seconds: Int = 30): String {
        var text = ""
        waitUntil(seconds) {
            text = js(webView, "window.$name === undefined ? '' : window.$name")
            text.isNotEmpty()
        }
        return text
    }
}
