package com.cyl.webview

import org.json.JSONArray
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.io.ByteArrayOutputStream
import java.net.ServerSocket
import java.net.Socket
import java.net.URI
import java.util.Base64
import java.util.Collections
import kotlin.concurrent.thread

/**
 * [EN] The native `ajax` module against a local HTTP server: what the Ajax hook sends (`open`, `setRequestHeader`,
 *      `send`, `abort`) and what the page gets back (`window._CYLJSBridgeXHR.setProperties`). The cases are those of
 *      the iOS end-to-end tests (docs/AjaxHook.md).
 * [CN] 用本地 HTTP 服务测试原生 `ajax` 模块：Ajax hook 发来的消息（`open`、`setRequestHeader`、`send`、`abort`）以及页面
 *      收到的内容（`window._CYLJSBridgeXHR.setProperties`）。场景与 iOS 端到端测试相同（docs/AjaxHook.md）。
 */
class CYLJSBridgeAjaxModuleTest {
    private val scripts = Collections.synchronizedList(ArrayList<String>())
    private val cookies = FakeCookieStore()
    // [EN] Events the dispatcher handed to its `eventExecutor` (the main thread in the app). [CN] 分发器交给 `eventExecutor`（App 中为主线程）的事件数。
    @Volatile
    private var handedOver = 0
    private val module = CYLJSBridgeModuleXMLHttpRequestDispatcher({ scripts.add(it) }, cookies, { Base64.getDecoder().decode(it) },
        eventExecutor = { handedOver++; it.run() })
    private lateinit var server: LocalServer
    private var nextId = 100

    private class FakeCookieStore : CYLJSBridgeAjaxCookieStore {
        val saved = Collections.synchronizedList(ArrayList<String>())
        override fun cookieHeader(url: String): String? =
            synchronized(saved) { saved.map { it.substringAfter("|").substringBefore(";") } }.takeIf { it.isNotEmpty() }?.joinToString("; ")

        override fun setCookie(url: String, setCookieHeader: String) {
            saved.add(URI(url).path + "|" + setCookieHeader)
        }
    }

    /** [EN] HTTP/1.1 on 127.0.0.1, one request per connection. [CN] 127.0.0.1 上的 HTTP/1.1 服务，每个连接处理一个请求。 */
    private class LocalServer {
        private val socket = ServerSocket(0)
        val port: Int get() = socket.localPort
        val requests = Collections.synchronizedList(ArrayList<String>())
        val headersSeen: MutableList<Map<String, String>> = Collections.synchronizedList(ArrayList<Map<String, String>>())

        // [EN] For `/stall-body` and `/drip-body`: whether the client closed the connection before the body was over.
        // [CN] 用于 `/stall-body` 与 `/drip-body`：客户端是否在 body 结束前关闭了连接。
        val hungUp = java.util.concurrent.LinkedBlockingQueue<Boolean>()

        init {
            thread(isDaemon = true) {
                while (!socket.isClosed) {
                    val client = try { socket.accept() } catch (e: Exception) { break }
                    thread(isDaemon = true) { try { serve(client) } catch (e: Exception) { } finally { client.close() } }
                }
            }
        }

        fun stop() = socket.close()

        private fun serve(client: Socket) {
            val input = client.getInputStream()
            val head = ByteArrayOutputStream()
            while (!head.toString("ISO-8859-1").endsWith("\r\n\r\n")) {
                val byte = input.read()
                if (byte < 0) return
                head.write(byte)
            }
            val lines = head.toString("ISO-8859-1").trim().split("\r\n")
            val (method, target) = lines[0].split(" ")
            val headers = lines.drop(1).associate { it.substringBefore(":").lowercase() to it.substringAfter(":").trim() }
            val body = ByteArray(headers["content-length"]?.toInt() ?: 0)
            var read = 0
            while (read < body.size) {
                val count = input.read(body, read, body.size - read)
                if (count < 0) break
                read += count
            }
            val text = String(body, Charsets.UTF_8)
            val path = target.substringBefore("?")
            requests.add("$method $path|$text")
            headersSeen.add(headers)
            val described = "$method:$text|ct=${headers["content-type"] ?: ""}|cookie=${headers["cookie"] ?: ""}|x=${headers["x-test"] ?: ""}|ua=${headers["user-agent"] ?: ""}|referer=${headers["referer"] ?: ""}"

            if (path == "/stall-body" || path == "/drip-body") {
                Thread.sleep(if (path == "/stall-body") 1000 else 0)
                val out = client.getOutputStream()
                out.write("HTTP/1.1 200 OK\r\nContent-Length: 1000\r\nConnection: close\r\n\r\n".toByteArray())
                out.flush()
                if (path == "/stall-body") {
                    client.soTimeout = 4000
                    hungUp.add(runCatching { input.read() < 0 }.getOrElse {
                        if (it !is java.io.IOException) throw it
                        it !is java.net.SocketTimeoutException
                    })
                } else {
                    hungUp.add(runCatching {
                        repeat(40) { Thread.sleep(100); out.write(1); out.flush() }
                        false
                    }.getOrElse { if (it is java.io.IOException) true else throw it })
                }
                return
            }

            var status = "200 OK"
            var extra = ""
            var contentType = "text/plain; charset=utf-8"
            var response = ByteArray(0)
            when (path) {
                "/echo" -> response = "echo:$described".toByteArray()
                "/landing" -> response = "landing:$described".toByteArray()
                "/json" -> { contentType = "application/json"; extra = "X-CYL-Trace: json-1\r\n"; response = "{\"a\":[1,2]}".toByteArray() }
                "/slow" -> { Thread.sleep(3000); response = "slow".toByteArray() }
                "/slow-kept" -> { Thread.sleep(1000); extra = "Set-Cookie: kept=1; Path=/\r\n"; response = "kept".toByteArray() }
                "/r302" -> { status = "302 Found"; extra = "Location: /landing\r\nSet-Cookie: hop=1; Path=/\r\n" }
                "/r307" -> { status = "307 Temporary Redirect"; extra = "Location: /echo\r\n" }
                "/cookies" -> { extra = "Set-Cookie: a=1; Path=/\r\nSet-Cookie: b=2; Path=/; HttpOnly\r\n"; response = "set".toByteArray() }
                "/gbk" -> { contentType = "text/html"; response = "中文".toByteArray(charset("GBK")) }
                "/cors" -> { extra = "Access-Control-Allow-Origin: *\r\n"; response = "cors:$described".toByteArray() }
                "/auth" -> { extra = "Access-Control-Allow-Origin: *\r\n"; response = "auth=${headers["authorization"] ?: ""}".toByteArray() }
                "/crafted" -> { status = "302 Found"; extra = "Location: http://bank.test~.evil.test/x\r\n" }
                "/loop" -> { status = "302 Found"; extra = "Location: /loop\r\n" }
                "/to-other" -> { status = "307 Temporary Redirect"; extra = "Location: http://localhost:$port/pfno\r\n" }
                "/back" -> { status = "302 Found"; extra = "Location: http://127.0.0.1:$port/cors\r\n" }
                "/rauth" -> { status = "302 Found"; extra = "Location: http://localhost:$port/auth\r\n" }
                "/pf" -> {
                    extra = if (method == "OPTIONS") "Access-Control-Allow-Origin: *\r\nAccess-Control-Allow-Methods: PUT, DELETE\r\nAccess-Control-Allow-Headers: X-Test, Content-Type\r\n"
                        else "Access-Control-Allow-Origin: *\r\n"
                    if (method != "OPTIONS") response = "pf:$described".toByteArray()
                }
                "/pfno" -> { extra = "Access-Control-Allow-Origin: *\r\n"; if (method != "OPTIONS") response = "reached".toByteArray() }
                "/to-hop" -> { status = "302 Found"; extra = "Location: http://localhost:$port/hop?m=zz-marker\r\n" }
                "/hop" -> { status = "302 Found"; extra = "Location: /landing\r\n" }
                "/to-final" -> { status = "302 Found"; extra = "Location: http://localhost:$port/landing?m=zz-marker\r\n" }
                "/to-preflight" -> { status = "307 Temporary Redirect"; extra = "Location: http://localhost:$port/landing?m=zz-marker\r\n" }
                "/to-unknown" -> { status = "302 Found"; extra = "Location: http://zz-marker.invalid/x\r\n" }
                "/nullorigin" -> {
                    extra = "Access-Control-Allow-Origin: null\r\nAccess-Control-Allow-Credentials: true\r\nAccess-Control-Allow-Methods: PUT\r\n"
                    if (method != "OPTIONS") response = "opaque".toByteArray()
                }
                "/pf307" -> {
                    extra = "Access-Control-Allow-Origin: *\r\nAccess-Control-Allow-Methods: PUT\r\n"
                    if (method != "OPTIONS") { status = "307 Temporary Redirect"; extra += "Location: /pf\r\n" }
                }
                "/see" -> {
                    extra = "Access-Control-Allow-Origin: *\r\nAccess-Control-Allow-Headers: Content-Encoding, Content-Language, Content-Location\r\n"
                    if (method != "OPTIONS") { status = "303 See Other"; extra += "Location: /cors\r\n" }
                }
                "/bin" -> { contentType = "application/octet-stream"; response = ByteArray(256) { it.toByte() } }
                else -> { status = "404 Not Found"; response = "nope".toByteArray() }
            }
            val out = client.getOutputStream()
            out.write("HTTP/1.1 $status\r\nContent-Type: $contentType\r\nContent-Length: ${response.size}\r\nConnection: close\r\n$extra\r\n".toByteArray(Charsets.ISO_8859_1))
            if (method != "HEAD") out.write(response)
            out.flush()
        }
    }

    @Before
    fun setUp() {
        server = LocalServer()
    }

    @After
    fun tearDown() {
        server.stop()
    }

    private val href: String get() = "http://127.0.0.1:${server.port}/dir/page.html"

    // [EN] What the web view reports for the calling frame. [CN] WebView 报告的调用 frame。
    private val viewOrigin: String get() = "http://127.0.0.1:${server.port}"

    private fun call(method: String, params: JSONObject, caller: String? = viewOrigin, callback: CYLJSBridgeResponseCallback? = null) =
        module.from(caller, method, params, callback)

    private fun CYLJSBridgeModule.from(caller: String?, method: String, params: JSONObject, callback: CYLJSBridgeResponseCallback? = null) {
        val target = methods.getValue(method)
        if (target is CYLJSBridgeCallerMethod) target.invoke(params, callback, caller, false, null) else target.invoke(params, callback)
    }

    // [EN] A `send` that came by `window.prompt`: the caller waits for the answer. [CN] 经 `window.prompt` 到达的 `send`：调用方等待应答。
    private fun prompted(params: JSONObject, callback: CYLJSBridgeResponseCallback) =
        (module.methods.getValue("send") as CYLJSBridgeCallerMethod).invoke(params, callback, viewOrigin, true, null)

    private fun open(method: String, url: String, async: Boolean = true, withCredentials: Boolean = false): Int {
        val id = nextId++
        call("open", JSONObject().put("id", id).put("method", method).put("url", url).put("href", href)
            .put("useragent", "TestAgent/1").put("referer", JSONObject.NULL).put("async", async).put("withCredentials", withCredentials))
        return id
    }

    private fun send(id: Int, bodyType: String = "String", value: Any? = null, timeout: Int = 0, enctype: String? = null, responseType: String? = null) {
        val body = JSONObject().put("id", id).put("bodyType", bodyType).put("value", value ?: JSONObject.NULL).put("timeout", timeout)
        if (responseType != null) body.put("responseType", responseType)
        if (enctype != null) body.put("formEnctype", enctype)
        call("send", body)
    }

    // [EN] The states the page got for one request, in order. [CN] 页面收到的某个请求的状态，按顺序排列。
    private fun states(id: Int): List<JSONObject> {
        val prefix = "window._CYLJSBridgeXHR&&window._CYLJSBridgeXHR.setProperties("
        return synchronized(scripts) { scripts.toList() }.filter { it.startsWith(prefix) }.map {
            JSONObject(JSONObject("{\"v\":" + it.substring(prefix.length, it.length - 1) + "}").getString("v"))
        }.filter { it.getInt("id") == id }
    }

    private fun done(id: Int, timeoutMs: Long = 8000): JSONObject {
        val end = System.currentTimeMillis() + timeoutMs
        while (System.currentTimeMillis() < end) {
            states(id).firstOrNull { it.getInt("readyState") == 4 }?.let { return it }
            Thread.sleep(10)
        }
        throw AssertionError("request $id did not finish: " + states(id))
    }

    @Test
    fun aPostReachesTheServerAndThePageGetsEveryState() {
        val id = open("post", "/echo")
        call("setRequestHeader", JSONObject().put("id", id).put("headerName", "content-type").put("headerValue", "application/x-www-form-urlencoded"))
        call("setRequestHeader", JSONObject().put("id", id).put("headerName", "x-test").put("headerValue", 7))
        send(id, value = "a=1")
        val result = done(id)
        assertEquals(200, result.getInt("status"))
        assertEquals("OK", result.getString("statusText"))
        assertEquals("echo:POST:a=1|ct=application/x-www-form-urlencoded|cookie=|x=7|ua=TestAgent/1|referer=$viewOrigin/", result.getString("responseText"))
        assertFalse(result.has("errorType"))
        val all = states(id)
        assertEquals(listOf(1, 2, 3, 4), all.map { it.getInt("readyState") })
        assertTrue(all[3].optString("responseURL").startsWith("http"))
        assertEquals(List(3) { all[3].optString("responseURL") }, all.drop(1).map { it.optString("responseURL") })
        assertTrue(all.all { it.getInt("ajaxType") == 1 })
        assertEquals(200, all[1].getInt("status"))
        assertTrue(all[1].getJSONObject("headers").toString(), all[1].getJSONObject("headers").keys().asSequence().any { it.equals("Content-Type", ignoreCase = true) })
        assertEquals(listOf("POST /echo|a=1"), server.requests.toList())
        // [EN] The page is told to forget the request. [CN] 通知页面删除该请求。
        val deadline = System.currentTimeMillis() + 2000
        while (scripts.none { it.contains("deleteObject(\"$id\")") } && System.currentTimeMillis() < deadline) Thread.sleep(10)
        assertTrue(scripts.any { it.contains("deleteObject(\"$id\")") })
    }

    @Test
    fun aRelativeUrlIsResolvedAgainstThePage() {
        assertEquals("http://h:8/dir/x?y=1", CYLJSBridgeModuleXMLHttpRequestDispatcher.absoluteUrl("x?y=1", "http://h:8/dir/page.html"))
        assertEquals("http://h:8/x", CYLJSBridgeModuleXMLHttpRequestDispatcher.absoluteUrl("/x", "http://h:8/dir/page.html"))
        assertEquals("http://h:8/x", CYLJSBridgeModuleXMLHttpRequestDispatcher.absoluteUrl("../x", "http://h:8/dir/page.html"))
        assertEquals("http://other/x", CYLJSBridgeModuleXMLHttpRequestDispatcher.absoluteUrl("//other/x", "http://h:8/dir/page.html"))
        assertEquals("https://other/x", CYLJSBridgeModuleXMLHttpRequestDispatcher.absoluteUrl("https://other/x", "http://h:8/dir/page.html"))
        val id = open("GET", "../json")
        send(id)
        assertEquals("{\"a\":[1,2]}", done(id).getString("responseText"))
        assertEquals(listOf("GET /json|"), server.requests.toList())
    }

    @Test
    fun aTypedArrayAndABlobAreSentAsBytes() {
        val encoded = Base64.getEncoder().encodeToString("a=1&b=2".toByteArray())
        val first = open("POST", "/echo")
        send(first, bodyType = "ArrayBuffer", value = encoded.trimEnd('='))
        assertTrue(done(first).getString("responseText").startsWith("echo:POST:a=1&b=2|"))
        val second = open("POST", "/echo")
        send(second, bodyType = "Blob", value = "data:application/octet-stream;base64,$encoded")
        assertTrue(done(second).getString("responseText").startsWith("echo:POST:a=1&b=2|"))
    }

    @Test
    fun formDataIsSentAsMultipartWithItsFiles() {
        val file = JSONObject().put("name", "f.txt").put("type", "text/plain").put("size", 5)
            .put("data", "data:text/plain;base64," + Base64.getEncoder().encodeToString("hello".toByteArray()))
        val value = JSONObject().put("fileKeys", JSONArray().put("f"))
            .put("formData", JSONArray().put(JSONArray().put("a").put("1")).put(JSONArray().put("f").put(file)))
        val id = open("POST", "/echo")
        call("setRequestHeader", JSONObject().put("id", id).put("headerName", "content-type").put("headerValue", "multipart/form-data"))
        send(id, bodyType = "FormData", value = value, enctype = "multipart/form-data")
        val text = done(id).getString("responseText")
        assertTrue(text, text.contains("Content-Disposition: form-data; name=\"a\"\r\n\r\n1\r\n"))
        assertTrue(text, text.contains("Content-Disposition: form-data; name=\"f\"; filename=\"f.txt\"\r\nContent-Type: text/plain\r\n\r\nhello\r\n"))
        val boundary = Regex("ct=multipart/form-data; boundary=([^|]+)").find(text)?.groupValues?.get(1)
        assertTrue(text, boundary != null && text.contains("--$boundary--\r\n"))
    }

    @Test
    fun formDataIsSentUrlEncodedWithoutMultipart() {
        val value = JSONObject().put("fileKeys", JSONArray())
            .put("formData", JSONArray().put(JSONArray().put("a b").put("1&2")).put(JSONArray().put("c").put("中")))
        val id = open("POST", "/echo")
        send(id, bodyType = "FormData", value = value, enctype = "application/x-www-form-urlencoded")
        assertTrue(done(id).getString("responseText").startsWith("echo:POST:a%20b=1%262&c=%E4%B8%AD|ct=application/x-www-form-urlencoded|"))
    }

    @Test
    fun aGetHasNoBodyAndStaysAGet() {
        val id = open("GET", "/echo")
        send(id, value = "ignored")
        assertTrue(done(id).getString("responseText").startsWith("echo:GET:|"))
    }

    // [EN] A page's switch is told to the app; only a page call the page rules allow counts. [CN] 页面的开关会告知 App；只有页面规则允许的页面调用有效。
    private fun switched(caller: String?, enable: Any, sync: Boolean = false): String? {
        var answer: String? = null
        val method = module.methods["setAjaxHookEnabled"] as CYLJSBridgeCallerMethod
        method.invoke(JSONObject().put("enable", enable), { answer = it?.opt("enabled")?.toString() }, caller, sync, null)
        return answer
    }

    @Test
    fun aPageSwitchIsReportedToTheApp() = events { events ->
        assertEquals("false", switched(viewOrigin, 0))
        assertEquals("pageSwitchedHook" to mapOf<String, Any>("enabled" to false, "url" to ""), events.next())
        assertEquals("true", switched(viewOrigin, 1))
        assertEquals("pageSwitchedHook" to mapOf<String, Any>("enabled" to true, "url" to ""), events.next())
    }

    @Test
    fun aSwitchThatIsNotAPagesOrNotAllowedIsNotReported() = events { events ->
        assertEquals("false", switched(null, 1))
        assertEquals(null, switched(viewOrigin, 1, sync = true))
        // [EN] Excluded when the page started. [CN] 页面开始时即被排除。
        exclude(setOf(viewOrigin))
        module.cancelForNewPage()
        try { assertEquals("false", switched(viewOrigin, 1)) } finally { exclude(emptySet()) }
        assertEquals(0, events.size)
    }

    // [EN] What the app's handler is told while [block] runs. [CN] [block] 运行期间 App 处理器收到的事件。
    private fun events(block: (java.util.concurrent.LinkedBlockingQueue<Pair<String, Map<String, Any>>>) -> Unit) {
        val events = java.util.concurrent.LinkedBlockingQueue<Pair<String, Map<String, Any>>>()
        CYLJSBridgeConfig.ajaxHookEventHandler = { event, info -> events.add(event to info) }
        try { block(events) } finally { CYLJSBridgeConfig.ajaxHookEventHandler = null }
    }

    private fun java.util.concurrent.LinkedBlockingQueue<Pair<String, Map<String, Any>>>.next() =
        poll(8, java.util.concurrent.TimeUnit.SECONDS)!!

    @Test
    fun aFinishedRequestIsReportedWithItsFinalAddressAndWithoutHeadersOrBodies() = events { events ->
        val id = open("post", "http://user:secret@127.0.0.1:${server.port}/r307?a=1#part")
        send(id, value = "hi")
        val answer = done(id)
        val (event, info) = events.next()
        assertEquals("requestFinished", event)
        assertEquals(setOf("method", "url", "status", "size", "time"), info.keys)
        assertEquals("POST", info["method"])
        assertEquals("http://127.0.0.1:${server.port}/echo", info["url"])
        assertEquals(200, info["status"])
        assertEquals(answer.getString("responseText").toByteArray().size.toLong(), info["size"])
        assertTrue((info["time"] as Long) >= 0)
        assertTrue(handedOver > 0)
        assertTrue(events.isEmpty())
    }

    @Test
    fun aStatusOf400OrMoreIsAFinishedRequest() = events { events ->
        val id = open("GET", "http://127.0.0.1:${server.port}/no-such-path")
        send(id)
        val status = done(id).getInt("status")
        assertTrue(status >= 400)
        assertEquals("requestFinished" to status, events.next().let { it.first to it.second["status"] })
    }

    // [EN] The hook's `xhr.timeout` timer ends a request with `abort` and `timedOut`: a failure for the app, as on iOS. [CN] hook 的 `xhr.timeout` 计时器以带 `timedOut` 的 `abort` 结束请求：对 App 而言是失败（同 iOS）。
    @Test
    fun aPageTimeoutIsOneFailedRequest() = events { events ->
        val id = open("GET", "http://127.0.0.1:${server.port}/slow")
        send(id, timeout = 2000)
        call("abort", JSONObject().put("id", id).put("timedOut", true))
        val (event, info) = events.next()
        assertEquals("requestFailed" to "The request timed out.", event to info["error"])
        assertEquals("http://127.0.0.1:${server.port}/slow", info["url"])
        assertEquals(null, events.poll(1, java.util.concurrent.TimeUnit.SECONDS))
    }

    // [EN] The page's timer can run out while it still reads a large body: `send` never comes. [CN] 页面读取大请求体时计时器可能已到期：`send` 不会到来。
    @Test
    fun aPageTimeoutBeforeSendIsOneFailedRequestAndNothingIsSent() = events { events ->
        val id = open("POST", "http://127.0.0.1:${server.port}/upload")
        call("abort", JSONObject().put("id", id).put("timedOut", true))
        send(id)
        val (event, info) = events.next()
        assertEquals("requestFailed" to "The request timed out.", event to info["error"])
        assertEquals("http://127.0.0.1:${server.port}/upload", info["url"])
        assertEquals(null, events.poll(1, java.util.concurrent.TimeUnit.SECONDS))
    }

    @Test
    fun nativeCodeThatGivesUpFirstReportsTheSameText() = events { events ->
        val id = open("GET", "http://127.0.0.1:${server.port}/slow")
        send(id, timeout = 1000)
        assertEquals("timeout", done(id).getString("errorType"))
        val (event, info) = events.next()
        assertEquals("requestFailed" to "The request timed out.", event to info["error"])
        assertTrue(events.isEmpty())
    }

    @Test
    fun aFailedRequestIsReportedOnceAndAHandlerThatThrowsDoesNotStopTheAnswer() {
        val events = java.util.concurrent.LinkedBlockingQueue<Pair<String, Map<String, Any>>>()
        CYLJSBridgeConfig.ajaxHookEventHandler = { event, info -> events.add(event to info); error("the app's handler") }
        try {
            val id = open("GET", "http://127.0.0.1:1/nothing")
            send(id)
            assertEquals("error", done(id).getString("errorType"))
            val (event, info) = events.next()
            assertEquals("requestFailed", event)
            assertEquals(setOf("url", "error"), info.keys)
            assertEquals("http://127.0.0.1:1/nothing", info["url"])
            assertTrue((info["error"] as String).isNotEmpty())
            val refused = open("TRACE", "http://user:secret@127.0.0.1:1/method")
            assertEquals(405, done(refused).getInt("status"))
            assertEquals("requestFailed" to "http://127.0.0.1:1/method", events.next().let { it.first to it.second["url"] })
            assertTrue(events.isEmpty())
        } finally {
            CYLJSBridgeConfig.ajaxHookEventHandler = null
        }
    }

    @Test
    fun aKeepaliveRequestOfALeftPageIsStillReported() = events { events ->
        val id = nextId++
        call("open", JSONObject().put("id", id).put("method", "GET").put("url", "/slow-kept").put("href", href).put("async", true).put("keepalive", true))
        send(id)
        Thread.sleep(300)
        module.cancelForNewPage()
        val (event, info) = events.next()
        assertEquals("requestFinished", event)
        assertEquals(200, info["status"])
        assertEquals(0L, info["size"])
    }

    @Test
    fun aRequestRefusedByThePageRulesIsAFailedRequest() = events { events ->
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = setOf(viewOrigin)
        try {
            module.cancelForNewPage()
            val id = nextId++
            call("open", JSONObject().put("id", id).put("method", "GET").put("url", "/echo").put("href", href).put("async", true))
            val (event, info) = events.next()
            assertEquals("requestFailed", event)
            assertEquals("http://127.0.0.1:${server.port}/echo", info["url"])
            assertTrue(events.isEmpty())
        } finally {
            CYLJSBridgeConfig.ajaxHookExcludedPageRules = emptySet()
        }
    }

    @Test
    fun aRequestThePageAbortsReportsNothing() = events { events ->
        val id = open("GET", "http://127.0.0.1:${server.port}/slow")
        send(id)
        Thread.sleep(300)
        call("abort", JSONObject().put("id", id))
        assertNull(events.poll(5, java.util.concurrent.TimeUnit.SECONDS))
    }

    @Test
    fun aStatusOf404IsAResultNotAnError() {
        val id = open("GET", "/missing")
        send(id)
        val result = done(id)
        assertEquals(404, result.getInt("status"))
        assertEquals("nope", result.getString("responseText"))
        assertFalse(result.has("errorType"))
    }

    @Test
    fun aNetworkErrorIsReportedAsError() {
        val closed = ServerSocket(0).use { it.localPort }
        val id = open("GET", "http://127.0.0.1:$closed/refused")
        send(id)
        val result = done(id)
        assertEquals("error", result.getString("errorType"))
        assertEquals(0, result.getInt("status"))
        assertEquals(1, result.getInt("ajaxType"))
    }

    @Test
    fun aTimeoutIsReportedAsTimeout() {
        val start = System.currentTimeMillis()
        val id = open("GET", "/slow")
        send(id, timeout = 1000)
        assertEquals("timeout", done(id).getString("errorType"))
        assertTrue(System.currentTimeMillis() - start < 2800)
    }

    @Test
    fun abortEndsTheRequest() {
        val start = System.currentTimeMillis()
        val id = open("GET", "/slow")
        send(id)
        Thread.sleep(300)
        call("abort", JSONObject().put("id", id))
        assertEquals("abort", done(id).getString("errorType"))
        assertTrue(System.currentTimeMillis() - start < 2800)
    }

    @Test
    fun aNewPageCancelsItsRequestsWithoutAMessage() {
        val id = open("GET", "/slow")
        send(id)
        Thread.sleep(300)
        val before = states(id).size
        module.cancelAll()
        // [EN] The new page may use the same id: no late `abort` of the old request may reach it (PR 4 review).
        // [CN] 新页面可能使用相同 id：旧请求迟到的 `abort` 不能到达新页面（PR 4 评审）。
        Thread.sleep(3500)
        assertEquals(before, states(id).size)
        assertTrue(states(id).none { it.getInt("readyState") == 4 })
        // [EN] The id belongs to the new page now. [CN] 该 id 现在属于新页面。
        call("abort", JSONObject().put("id", id))
    }

    // [EN] `fetch(…, {keepalive: true})`: the answer is still taken (its cookie is saved), and no state reaches the new page.
    // [CN] `fetch(…, {keepalive: true})`：应答仍会接收（其 Cookie 被保存），且没有任何状态到达新页面。
    @Test
    fun aNewPageKeepsASentKeepaliveRequestWithoutAMessage() {
        val id = nextId++
        call("open", JSONObject().put("id", id).put("method", "GET").put("url", "/slow-kept").put("href", href).put("async", true).put("keepalive", true))
        send(id)
        Thread.sleep(300)
        val before = states(id).size
        module.cancelForNewPage()
        val end = System.currentTimeMillis() + 5000
        while (cookies.saved.none { it.startsWith("/slow-kept|") } && System.currentTimeMillis() < end) Thread.sleep(10)
        assertTrue(cookies.saved.toString(), cookies.saved.any { it.startsWith("/slow-kept|") })
        Thread.sleep(500)
        assertEquals(before, states(id).size)
    }

    // [EN] Without `keepalive` the left page's request is aborted: its answer is never read. [CN] 没有 `keepalive` 时离开页面的请求被中止：应答不会被读取。
    @Test
    fun aNewPageAbortsASentRequestWithoutKeepalive() {
        val id = open("GET", "/slow-kept")
        send(id)
        Thread.sleep(300)
        module.cancelForNewPage()
        Thread.sleep(2000)
        assertTrue(cookies.saved.toString(), cookies.saved.none { it.startsWith("/slow-kept|") })
    }

    private fun leaveDuring(path: String) {
        val id = nextId++
        call("open", JSONObject().put("id", id).put("method", "GET").put("url", path).put("href", href).put("async", true).put("keepalive", true))
        send(id)
        Thread.sleep(300)
        module.cancelForNewPage()
        assertEquals(true, server.hungUp.poll(6, java.util.concurrent.TimeUnit.SECONDS))
    }

    // [EN] A kept request reads no body for nobody: not after the headers, and not further while it arrives.
    // [CN] 保留的请求不为无人接收而读取 body：响应头之后不读，接收途中也不再继续。
    @Test
    fun aKeptRequestAnsweredAfterTheLeaveReadsNoBody() = leaveDuring("/stall-body")

    @Test
    fun aKeptRequestStopsReadingTheBodyWhenThePageIsLeft() = leaveDuring("/drip-body")

    @Test
    fun anotherOriginGetsNoCookiesWithoutWithCredentials() {
        cookies.setCookie("http://127.0.0.1/", "sid=9; Path=/")
        val plain = open("GET", "http://localhost:${server.port}/cors")
        send(plain)
        assertTrue(done(plain).getString("responseText").contains("|cookie=|"))
        val credentialed = open("GET", "http://localhost:${server.port}/cors", withCredentials = true)
        send(credentialed)
        // [EN] `*` does not allow a credentialed request, as in a browser. [CN] 与浏览器一致：`*` 不允许携带凭据的请求。
        assertEquals("error", done(credentialed).getString("errorType"))
        assertEquals(2, server.requests.size)
    }

    @Test
    fun anAnswerOfAnotherOriginNeedsCors() {
        val id = open("GET", "http://localhost:${server.port}/echo")
        send(id)
        val result = done(id)
        assertEquals("error", result.getString("errorType"))
        assertFalse(result.has("responseText"))
    }

    @Test
    fun authorizationIsDroppedOnARedirectToAnotherOrigin() {
        val same = open("GET", "/auth")
        call("setRequestHeader", JSONObject().put("id", same).put("headerName", "Authorization").put("headerValue", "Bearer t"))
        send(same)
        assertEquals("auth=Bearer t", done(same).getString("responseText"))
        val redirected = open("GET", "/rauth")
        call("setRequestHeader", JSONObject().put("id", redirected).put("headerName", "Authorization").put("headerValue", "Bearer t"))
        send(redirected)
        assertEquals("auth=", done(redirected).getString("responseText"))
    }

    @Test
    fun aNonSimpleRequestToAnotherOriginIsPreflighted() {
        val id = open("PUT", "http://localhost:${server.port}/pf")
        call("setRequestHeader", JSONObject().put("id", id).put("headerName", "X-Test").put("headerValue", "1"))
        call("setRequestHeader", JSONObject().put("id", id).put("headerName", "Content-Type").put("headerValue", "application/json"))
        send(id, value = "{}")
        assertTrue(done(id).getString("responseText").startsWith("pf:PUT:{}"))
        assertEquals(listOf("OPTIONS /pf|", "PUT /pf|{}"), server.requests.toList())
    }

    @Test
    fun aRedirectOnAnotherOriginIsPreflightedAgain() {
        val id = open("PUT", "http://localhost:${server.port}/pf307")
        send(id, value = "a")
        assertTrue(done(id).getString("responseText").startsWith("pf:PUT:a"))
        assertEquals(listOf("OPTIONS /pf307|", "PUT /pf307|a", "OPTIONS /pf|", "PUT /pf|a"), server.requests.toList())
    }

    // [EN] A request of a page whose calling frame is `caller`, finished. [CN] 调用 frame 为 `caller` 的页面发出的请求，直到结束。
    private fun from(caller: String, method: String, url: String, withCredentials: Boolean): JSONObject {
        val id = nextId++
        call("open", JSONObject().put("id", id).put("method", method).put("url", url).put("href", caller)
            .put("useragent", "TestAgent/1").put("referer", JSONObject.NULL).put("async", true).put("withCredentials", withCredentials), caller)
        call("send", JSONObject().put("id", id).put("bodyType", "String").put("value", JSONObject.NULL).put("timeout", 0), caller)
        return done(id)
    }

    @Test
    fun aPageWithoutAnOriginIsAllowedByAllowOriginNull() {
        val url = "http://localhost:${server.port}/nullorigin"
        for (withCredentials in listOf(false, true)) {
            assertEquals("withCredentials $withCredentials", "opaque", from("null", "GET", url, withCredentials).optString("responseText"))
        }
        // [EN] The request and its preflight say "null". [CN] 请求及其预检都声明 "null"。
        assertEquals(listOf("OPTIONS" to "null", "PUT" to "null"), headersSet("null", "PUT", "http://h.test/x").map { it.first to it.second["Origin"] })
        // [EN] The preflight too. [CN] 预检同样适用。
        assertEquals("opaque", from("null", "PUT", url, true).optString("responseText"))
        // [EN] A page with an origin is not "null". [CN] 有源的页面不是 "null"。
        assertEquals("error", from(viewOrigin, "GET", url, true).optString("errorType"))
    }

    @Test
    fun aRedirectThatTurnsAPostIntoAGetDropsTheHeadersOfTheBody() {
        val id = open("POST", "http://localhost:${server.port}/see")
        for (name in listOf("Content-Encoding", "content-language", "CONTENT-LOCATION")) {
            call("setRequestHeader", JSONObject().put("id", id).put("headerName", name).put("headerValue", "gzip"))
        }
        send(id, value = "a")
        assertTrue(done(id).toString(), done(id).optString("responseText").startsWith("cors:GET:"))
        assertEquals(listOf("OPTIONS /see|", "POST /see|a", "GET /cors|"), server.requests.toList())
    }

    @Test
    fun anEmptyRefererFromThePageSendsNone() {
        for (target in listOf("https://a.test/x", "https://b.test/x")) {
            assertEquals(null, CYLJSBridgeXMLHttpRequest.refererFor("", "https://a.test", target))
        }
    }

    @Test
    fun `the answer names no default port`() {
        for ((location, named) in listOf("https://app.example:443/login" to "https://app.example/login",
            "https://app.example:0443/login" to "https://app.example/login",
            "https://app.example:8443/login" to "https://app.example:8443/login")) {
            val (_, last) = chain("GET", "https://app.example/go") { _, address ->
                if (address.endsWith("/go")) 302 to mapOf("Location" to location) else 200 to mapOf("Access-Control-Allow-Origin" to "*")
            }
            assertEquals(location, named, last.optString("responseURL"))
        }
        val (_, plain) = chain("GET", "http://app.example:80/x") { _, _ -> 200 to mapOf("Access-Control-Allow-Origin" to "*") }
        assertEquals("http://app.example/x", plain.optString("responseURL"))
    }

    @Test
    fun theAnswerNamesTheAddressAfterTheRedirectsWithoutAFragment() {
        val redirected = open("GET", "/r302#part")
        send(redirected)
        assertEquals("$viewOrigin/landing", done(redirected).optString("responseURL"))
        val direct = open("GET", "/echo?a=1#part")
        send(direct)
        assertEquals("$viewOrigin/echo?a=1", done(direct).optString("responseURL"))
        // [EN] A refused answer names no address. [CN] 被拒绝的应答不带地址。
        val refused = open("GET", "http://localhost:${server.port}/echo")
        send(refused)
        assertFalse(done(refused).has("responseURL"))
    }

    @Test
    fun theHeadersOfAnotherOriginAreOnlyTheSafeAndTheExposedOnes() {
        fun names(url: String, expose: String?, withCredentials: Boolean): Set<String> {
            val headers = mutableMapOf("Content-Type" to "text/plain", "Cache-Control" to "no-store", "X-Shown" to "1", "X-Hidden" to "2",
                "Set-Cookie" to "s=1", "Access-Control-Allow-Origin" to "https://app.example", "Access-Control-Allow-Credentials" to "true")
            if (expose != null) headers["Access-Control-Expose-Headers"] = expose
            val result = chain("GET", url, withCredentials) { _, _ -> 200 to headers }.second
            return result.getJSONObject("headers").keys().asSequence().map { it.lowercase() }.toSet()
        }
        val other = "https://other.example/x"
        assertEquals(setOf("content-type", "cache-control"), names(other, null, false))
        assertEquals(setOf("content-type", "cache-control", "x-shown"), names(other, " x-SHOWN , set-cookie", false))
        val all = names(other, "*", false)
        assertTrue("$all", all.containsAll(setOf("x-shown", "x-hidden")) && "set-cookie" !in all)
        assertEquals(setOf("content-type", "cache-control"), names(other, "*", true))
        assertTrue("x-hidden" in names("https://app.example/x", null, false))
    }

    @Test
    fun aRefusedPreflightStopsTheRequest() {
        val id = open("DELETE", "http://localhost:${server.port}/pfno")
        send(id)
        assertEquals("error", done(id).getString("errorType"))
        // [EN] The request itself never left. [CN] 请求本身从未发出。
        assertEquals(listOf("OPTIONS /pfno|"), server.requests.toList())
    }

    @Test
    fun simpleOrSameOriginRequestsHaveNoPreflight() {
        val cross = open("POST", "http://localhost:${server.port}/cors")
        call("setRequestHeader", JSONObject().put("id", cross).put("headerName", "Content-Type").put("headerValue", "text/plain;charset=UTF-8"))
        send(cross, value = "a")
        done(cross)
        val same = open("PUT", "/echo")
        call("setRequestHeader", JSONObject().put("id", same).put("headerName", "X-Test").put("headerValue", "1"))
        send(same, value = "b")
        done(same)
        assertEquals(listOf("POST /cors|a", "PUT /echo|b"), server.requests.toList())
    }

    @Test
    fun thePreflightRulesFollowTheFetchStandard() {
        val names = CYLJSBridgeXMLHttpRequest.unsafeHeaderNames(mapOf("User-Agent" to "u", "Accept" to "*/*", "X-B" to "1", "Authorization" to "t"), "application/json")
        assertEquals(listOf("authorization", "content-type", "x-b"), names)
        assertTrue(CYLJSBridgeXMLHttpRequest.unsafeHeaderNames(emptyMap(), "multipart/form-data; boundary=x").isEmpty())
        val star = mapOf<String?, List<String>>("Access-Control-Allow-Origin" to listOf("*"), "Access-Control-Allow-Methods" to listOf("*"), "Access-Control-Allow-Headers" to listOf("*"))
        assertTrue(CYLJSBridgeXMLHttpRequest.preflightAllows(star, "http://a:80", false, "PATCH", listOf("x-b")))
        // [EN] `*` never covers `Authorization`. [CN] `*` 不包括 `Authorization`。
        assertFalse(CYLJSBridgeXMLHttpRequest.preflightAllows(star, "http://a:80", false, "GET", listOf("authorization")))
        assertEquals("http://127.0.0.1:8080", CYLJSBridgeXMLHttpRequest.originHeaderOf("http://127.0.0.1:8080/p?q"))
        assertEquals("https://a.b", CYLJSBridgeXMLHttpRequest.originHeaderOf("https://A.b:443/"))
    }

    @Test
    fun aBinaryAnswerStaysBytes() {
        val id = open("GET", "/bin")
        send(id, responseType = "arraybuffer")
        val result = done(id)
        assertEquals("", result.getString("responseText"))
        assertTrue(Base64.getDecoder().decode(result.getString("responseBase64")).contentEquals(ByteArray(256) { it.toByte() }))
        for (size in 0..5) {
            val bytes = ByteArray(size) { (it * 37).toByte() }
            assertEquals(Base64.getEncoder().encodeToString(bytes), CYLJSBridgeXMLHttpRequest.encodeBase64(bytes))
        }
    }

    @Test
    fun synchronousRequestsRunOffTheCallingThread() {
        val register = CYLJSBridgeModuleRegister().apply { registerModule(module) }
        val dispatcher = CYLJSBridgeMessageDispatcher(register, { it.run() }) { }
        assertTrue(dispatcher.syncCallExecutor("""{"module":"ajax","method":"send","data":{}}""") != null)
        assertNull(dispatcher.syncCallExecutor("""{"module":"none","method":"send","data":{}}"""))
    }

    @Test
    fun aRedirect302TurnsAPostIntoAGetAndKeepsItsCookie() {
        val id = open("POST", "/r302")
        call("setRequestHeader", JSONObject().put("id", id).put("headerName", "Content-Type").put("headerValue", "text/plain"))
        send(id, value = "a=1")
        val result = done(id)
        assertEquals(200, result.getInt("status"))
        assertTrue(result.getString("responseText"), result.getString("responseText").startsWith("landing:GET:|ct=|cookie=hop=1|"))
        assertEquals(listOf("POST /r302|a=1", "GET /landing|"), server.requests.toList())
        // [EN] Only the final answer reaches the page. [CN] 只有最终的应答到达页面。
        assertEquals(listOf(1, 2, 3, 4), states(id).map { it.getInt("readyState") })
    }

    @Test
    fun aRedirect307KeepsTheMethodAndTheBody() {
        val id = open("POST", "/r307")
        send(id, value = "a=1")
        assertTrue(done(id).getString("responseText").startsWith("echo:POST:a=1|"))
        assertEquals(listOf("POST /r307|a=1", "POST /echo|a=1"), server.requests.toList())
    }

    @Test
    fun cookiesAreSentFromTheStoreAndSavedToIt() {
        cookies.setCookie("http://127.0.0.1/", "sid=9; Path=/")
        val id = open("GET", "/cookies")
        call("setRequestHeader", JSONObject().put("id", id).put("headerName", "Cookie").put("headerValue", "page=1"))
        send(id)
        val result = done(id)
        // [EN] A set: the order of two `Set-Cookie` headers is the HTTP stack's (the JVM gives them reversed).
        // [CN] 用集合比较：两条 `Set-Cookie` 的顺序由 HTTP 栈决定（JVM 返回的是倒序）。
        assertEquals(setOf("/|sid=9; Path=/", "/cookies|a=1; Path=/", "/cookies|b=2; Path=/; HttpOnly"), cookies.saved.toSet())
        val headers = result.getJSONObject("headers")
        assertFalse(headers.toString(), headers.keys().asSequence().any { it.lowercase().startsWith("set-cookie") })

        val next = open("GET", "/echo")
        send(next)
        val sent = done(next).getString("responseText").substringAfter("|cookie=").substringBefore("|").split("; ").toSet()
        assertEquals(setOf("sid=9", "a=1", "b=2"), sent)
    }

    @Test
    fun overrideMimeTypeDecidesTheCharset() {
        val plain = open("GET", "/gbk")
        send(plain)
        assertFalse(done(plain).getString("responseText") == "中文")
        val id = open("GET", "/gbk")
        call("overrideMimeType", JSONObject().put("id", id).put("mimetype", "text/html;charset=gbk"))
        send(id)
        assertEquals("中文", done(id).getString("responseText"))
    }

    @Test
    fun aSynchronousRequestAnswersThroughItsCallback() {
        val id = open("POST", "/echo", async = false)
        var answer: JSONObject? = null
        prompted(JSONObject().put("id", id).put("bodyType", "String").put("value", "s=1").put("timeout", 0)) { answer = it }
        assertEquals(4, answer?.getInt("readyState"))
        assertEquals(200, answer?.getInt("status"))
        assertTrue(answer?.getString("responseText")?.startsWith("echo:POST:s=1|") == true)
        assertEquals(emptyList<JSONObject>(), states(id))
    }

    @Test
    fun aSynchronousFailureAnswersThroughItsCallback() {
        val closed = ServerSocket(0).use { it.localPort }
        val id = open("GET", "http://127.0.0.1:$closed/refused", async = false)
        var answer: JSONObject? = null
        prompted(JSONObject().put("id", id).put("bodyType", "String").put("value", JSONObject.NULL)) { answer = it }
        assertEquals("error", answer?.getString("errorType"))
    }

    // [EN] The page that is shown keeps the script it got, and a new iframe has the new one: every rule set in force since the page
    //      started counts. [CN] 当前页面保留它得到的脚本，新的 iframe 拿到新脚本：页面开始以来生效过的每一套规则都算数。
    private fun sends(expected: Boolean) {
        val id = open("GET", "/echo")
        send(id)
        val result = done(id)
        assertEquals(result.toString(), expected, result.getInt("status") == 200)
    }

    private fun exclude(rules: Set<String>) {
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = rules
        module.pageRulesChanged()
    }

    @Test
    fun rulesNarrowedAfterThePageStartedDoNotCutItsRequests() {
        try {
            exclude(setOf(viewOrigin))
            sends(true)
            module.cancelForNewPage()
            sends(false)
        } finally {
            CYLJSBridgeConfig.ajaxHookExcludedPageRules = emptySet()
        }
    }

    @Test
    fun aFrameThatOnlyTheNewRulesAllowGoesThrough() {
        try {
            CYLJSBridgeConfig.ajaxHookExcludedPageRules = setOf(viewOrigin)
            module.cancelForNewPage()
            sends(false)
            exclude(emptySet())
            sends(true)
            // [EN] A rule set that was only in force between two requests still counts. [CN] 仅在两次请求之间生效过的规则同样算数。
            exclude(setOf(viewOrigin))
            sends(true)
            module.cancelAll()
            sends(false)
        } finally {
            CYLJSBridgeConfig.ajaxHookExcludedPageRules = emptySet()
        }
    }

    // [EN] The page rules are decided from the calling frame's address: what the script does is not asked. [CN] 页面规则按调用 frame 的地址决定，不以脚本行为为准。
    @Test
    fun aFrameOutsideThePageRulesIsRefused() {
        try {
            CYLJSBridgeConfig.ajaxHookExcludedPageRules = setOf(viewOrigin)
            module.cancelForNewPage() // [EN] the page started under these rules [CN] 页面在这些规则下开始
            val id = open("GET", "/echo")
            send(id)
            val result = done(id)
            assertEquals("error", result.getString("errorType"))
            assertEquals(0, result.getInt("status"))
            assertTrue(result.getString("statusText"), result.getString("statusText").startsWith("blocked"))
            assertTrue(server.requests.isEmpty())
        } finally {
            CYLJSBridgeConfig.ajaxHookExcludedPageRules = emptySet()
        }
    }

    @Test
    fun aRefusedSynchronousSendIsAnswered() {
        try {
            CYLJSBridgeConfig.ajaxHookIncludedPageRules = emptySet()
            module.cancelForNewPage()
            val id = open("GET", "/echo", async = false)
            var answer: JSONObject? = null
            prompted(JSONObject().put("id", id).put("bodyType", "String").put("value", JSONObject.NULL)) { answer = it }
            assertEquals("error", answer?.getString("errorType"))
            assertTrue(server.requests.isEmpty())
        } finally {
            CYLJSBridgeConfig.ajaxHookIncludedPageRules = setOf("*")
        }
    }

    @Test
    fun theAppsOwnCallsIgnoreThePageRules() {
        try {
            CYLJSBridgeConfig.ajaxHookIncludedPageRules = emptySet()
            bridge.dispatchCall("ajax", "open", openData(952, null), null)
            bridge.dispatchCall("ajax", "send", sendData(952), null)
            assertEquals(200, done(952).getInt("status"))
        } finally {
            CYLJSBridgeConfig.ajaxHookIncludedPageRules = setOf("*")
        }
    }

    @Test
    fun anUnknownMethodEndsWith405() {
        val id = open("BREW", "/echo")
        val result = done(id)
        assertEquals(405, result.getInt("status"))
        assertEquals("error", result.getString("errorType"))
        assertTrue(server.requests.isEmpty())
    }

    @Test
    fun aMessageWithoutARequestIsIgnored() {
        call("send", JSONObject().put("id", 1))
        call("abort", JSONObject().put("id", 2))
        call("setRequestHeader", JSONObject().put("id", 3).put("headerName", "a").put("headerValue", "b"))
        call("open", JSONObject().put("method", "GET").put("url", "/echo"))
        assertNull(scripts.firstOrNull())
    }

    // [EN] The entry point for an app's own name lookup (HTTPDNS): the factory opens every hop, here to the address the
    //      "app resolved" for a host name no DNS knows. The page's URL stays the one cookies are saved under.
    // [CN] App 自有域名解析（HTTPDNS）的接入点：每一跳都由工厂打开连接，这里连接到“App 解析出”的地址，而该主机名任何 DNS 都不认识。
    //      Cookie 仍按页面请求的 URL 保存。
    @Test
    fun theConnectionFactoryOpensEveryHopAndCookiesKeepThePageUrl() {
        val opened = Collections.synchronizedList(ArrayList<String>())
        val savedUnder = Collections.synchronizedList(ArrayList<String>())
        val store = object : CYLJSBridgeAjaxCookieStore {
            override fun cookieHeader(url: String): String? = null
            override fun setCookie(url: String, setCookieHeader: String) { savedUnder.add(url + "|" + setCookieHeader) }
        }
        val resolving = CYLJSBridgeAjaxConnectionFactory { url ->
            opened.add(url)
            val uri = URI(url)
            val address = if (uri.host == "service.invalid") "127.0.0.1" else uri.host
            (URI(uri.scheme, null, address, uri.port, uri.rawPath, uri.rawQuery, null).toURL().openConnection() as java.net.HttpURLConnection)
        }
        val own = CYLJSBridgeModuleXMLHttpRequestDispatcher({ scripts.add(it) }, store, { Base64.getDecoder().decode(it) }, connectionFactory = resolving)
        val id = nextId++
        own.from("http://service.invalid:${server.port}", "open", JSONObject().put("id", id).put("method", "GET").put("url", "http://service.invalid:${server.port}/r302")
            .put("href", "http://service.invalid:${server.port}/page.html").put("async", true))
        own.from("http://service.invalid:${server.port}", "send", JSONObject().put("id", id).put("bodyType", "String").put("value", JSONObject.NULL))
        val result = done(id)
        assertEquals(result.toString(), 200, result.getInt("status"))
        assertTrue(result.getString("responseText"), result.getString("responseText").startsWith("landing:GET"))
        assertEquals(listOf("http://service.invalid:${server.port}/r302", "http://service.invalid:${server.port}/landing"), opened.toList())
        assertEquals(listOf("http://service.invalid:${server.port}/r302|hop=1; Path=/"), savedUnder.toList())
        assertEquals(listOf("GET /r302|", "GET /landing|"), server.requests.toList())
    }

    // [EN] Without a factory the name is looked up by the system, and this one does not exist.
    // [CN] 不设置工厂时由系统解析域名，而该域名并不存在。
    @Test
    fun withoutAConnectionFactoryAnUnknownHostFails() {
        val id = open("GET", "http://service.invalid:${server.port}/echo")
        send(id)
        assertEquals("error", done(id).getString("errorType"))
        assertTrue(server.requests.isEmpty())
    }

    // [EN] Review of PR 73 (android-1): a preflight that cannot connect ends the request with an error. [CN] PR 73 评审（android-1）：预检连接失败时请求以错误结束。
    @Test
    fun aPreflightThatCannotConnectEndsWithAnError() {
        val closed = ServerSocket(0).let { socket -> socket.localPort.also { socket.close() } }
        val id = open("POST", "http://localhost:$closed/pf")
        call("setRequestHeader", JSONObject().put("id", id).put("headerName", "Content-Type").put("headerValue", "application/json"))
        send(id, value = "{}")
        val result = done(id)
        assertEquals(0, result.getInt("status"))
        assertEquals("error", result.getString("errorType"))
    }

    // [EN] android-7: the preflight goes through the app's connection factory, as the request does. [CN] android-7：预检与请求一样经由 App 的连接工厂。
    @Test
    fun thePreflightUsesTheConnectionFactory() {
        val opened = Collections.synchronizedList(ArrayList<String>())
        val own = CYLJSBridgeModuleXMLHttpRequestDispatcher({ scripts.add(it) }, cookies, { Base64.getDecoder().decode(it) },
            connectionFactory = CYLJSBridgeAjaxConnectionFactory { url -> opened.add(url); CYLJSBridgeAjaxConnectionFactory.Default.open(url) })
        val url = "http://localhost:${server.port}/pf"
        own.from(viewOrigin, "open", JSONObject().put("id", 900).put("method", "PUT").put("url", url).put("href", href))
        own.from(viewOrigin, "send", JSONObject().put("id", 900).put("bodyType", "String").put("value", "a"))
        done(900)
        assertEquals(listOf(url, url), opened.toList())
    }

    // [EN] android-3: a page whose address has `|` is still its own origin, not "no page". [CN] android-3：地址含 `|` 的页面仍有自己的源，而不是“无页面”。
    @Test
    fun aPageAddressWithAPipeKeepsTheCrossOriginRules() {
        cookies.setCookie("http://localhost/x", "secret=1")
        val id = nextId++
        call("open", JSONObject().put("id", id).put("method", "GET").put("url", "http://localhost:${server.port}/echo")
            .put("href", "http://127.0.0.1:${server.port}/page?tab=a|b"))
        send(id)
        val result = done(id)
        assertEquals(0, result.getInt("status"))
        assertTrue(result.getString("statusText"), result.getString("statusText").startsWith("blocked by CORS"))
        assertFalse(result.has("responseText"))
    }

    // [EN] android-2: `|` and braces in a same-origin URL keep it same-origin and absolute. [CN] android-2：同源 URL 中的 `|` 与花括号仍是同源且能转为绝对地址。
    @Test
    fun aSameOriginUrlWithPipesAndBracesKeepsItsCookies() {
        assertEquals("https://a.test/api?ids=1|2", CYLJSBridgeModuleXMLHttpRequestDispatcher.absoluteUrl("/api?ids=1|2", "https://a.test/p"))
        assertEquals("https://a.test/dir/p.html?x=1", CYLJSBridgeModuleXMLHttpRequestDispatcher.absoluteUrl("?x=1", "https://a.test/dir/p.html?y=2#f"))
        cookies.setCookie(href, "s=1")
        for (target in listOf("/echo?ids=1|2", "http://127.0.0.1:${server.port}/echo?q={}", "../echo?ids=1|2")) {
            val id = open("GET", target)
            send(id)
            val result = done(id)
            assertEquals(target, 200, result.getInt("status"))
            assertTrue(result.getString("responseText"), result.getString("responseText").contains("cookie=s=1"))
        }
    }

    // [EN] Review of PR 73 round 2: a `blob:` page has the origin of the address inside it. [CN] PR 73 第二轮评审：`blob:` 页面的源是其内部地址的源。
    @Test
    fun aBlobPageKeepsTheCrossOriginRules() {
        cookies.setCookie("http://localhost/x", "secret=1")
        for (page in listOf("blob:http://127.0.0.1:${server.port}/u-u", "BLOB:null/u-u")) {
            val id = nextId++
            call("open", JSONObject().put("id", id).put("method", "GET").put("url", "http://localhost:${server.port}/echo").put("href", page), caller = page)
            call("send", JSONObject().put("id", id).put("bodyType", "String").put("value", JSONObject.NULL), caller = page)
            val result = done(id)
            assertEquals(page, 0, result.getInt("status"))
            assertTrue(result.getString("statusText"), result.getString("statusText").startsWith("blocked by CORS"))
        }
        assertFalse(server.requests.any { it.contains("secret") })
    }

    // [EN] A redirect to another origin is preflighted again. [CN] 重定向到其他源时重新预检。
    @Test
    fun aRedirectToAnotherOriginIsPreflighted() {
        val id = open("POST", "/to-other")
        call("setRequestHeader", JSONObject().put("id", id).put("headerName", "X-Test").put("headerValue", "1"))
        send(id, value = "a")
        val result = done(id)
        assertEquals(0, result.getInt("status"))
        assertTrue(result.getString("statusText"), result.getString("statusText").startsWith("blocked by CORS preflight"))
        assertEquals(listOf("POST /to-other|a", "OPTIONS /pfno|"), server.requests.toList())
    }

    // [EN] A cross-origin redirect answer needs CORS too. [CN] 跨源的重定向应答同样需要 CORS。
    @Test
    fun aCrossOriginRedirectWithoutCorsIsRefused() {
        val id = open("GET", "http://localhost:${server.port}/back")
        send(id)
        val result = done(id)
        assertEquals(0, result.getInt("status"))
        assertEquals(listOf("GET /back|"), server.requests.toList())
    }

    // [EN] The error text the page gets carries no address. [CN] 页面收到的错误文本不含地址。
    private fun assertErrorText(expected: String, path: String, header: Boolean = false) {
        val id = open("GET", path)
        if (header) call("setRequestHeader", JSONObject().put("id", id).put("headerName", "X-Test").put("headerValue", "1"))
        send(id)
        val result = done(id)
        assertEquals(0, result.getInt("status"))
        assertEquals(expected, result.getString("statusText"))
        assertFalse(scripts.toString(), synchronized(scripts) { scripts.any { it.contains("zz-marker") || it.contains("localhost") } })
    }

    @Test
    fun theCorsTextOfARedirectAnswerHasNoAddress() = assertErrorText("blocked by CORS", "/to-hop")

    @Test
    fun theCorsTextOfAFinalAnswerHasNoAddress() = assertErrorText("blocked by CORS", "/to-final")

    @Test
    fun theCorsTextOfAPreflightHasNoAddress() = assertErrorText("blocked by CORS preflight", "/to-preflight", header = true)

    @Test
    fun theTextOfANetworkErrorHasNoAddress() = assertErrorText("UnknownHostException", "/to-unknown")

    @Test
    fun tooManyRedirectsIsAnError() {
        val id = open("GET", "/loop")
        send(id)
        val result = done(id)
        assertEquals(0, result.getInt("status"))
        assertEquals("too many redirects", result.getString("statusText"))
    }

    @Test
    fun originsOfUnusualAddresses() {
        assertEquals("https://any.test:443", CYLJSBridgeXMLHttpRequest.originOf("https://user@Any.test/page?tab=a|b"))
        assertEquals("http://a_b.test:8", CYLJSBridgeXMLHttpRequest.originOf("http://a_b.test:8/{x}"))
        assertEquals("https://a.test:443", CYLJSBridgeXMLHttpRequest.originOf("https://a.test\\@evil.test/"))
        assertEquals("http://[::1]:80", CYLJSBridgeXMLHttpRequest.originOf("http://[::1]/"))
        assertNull(CYLJSBridgeXMLHttpRequest.originOf("file:///android_asset/web/index.html"))
        assertNull(CYLJSBridgeXMLHttpRequest.originOf("https://a b/"))
        assertEquals("https://a.test:8443", CYLJSBridgeXMLHttpRequest.originHeaderOf("https://a.test:8443/p|q"))
    }

    // [EN] A message as a page posts it, with what the web view reports for its frame. [CN] 页面发出的消息，及 WebView 报告的 frame。
    private val bridge by lazy {
        CYLJSBridgeMessageDispatcher(CYLJSBridgeModuleRegister().apply { registerModule(module) }, { it.run() }) { }
    }

    private fun message(method: String, data: JSONObject) = JSONObject().put("module", "ajax").put("method", method).put("data", data).toString()

    private fun openData(id: Int, pageAddress: String?, async: Boolean = true) = JSONObject().put("id", id).put("method", "GET")
        .put("url", "http://127.0.0.1:${server.port}/echo").put("async", async).apply { if (pageAddress != null) put("href", pageAddress) }

    private fun sendData(id: Int) = JSONObject().put("id", id).put("bodyType", "String").put("value", JSONObject.NULL).put("timeout", 0)

    private fun get(id: Int, caller: String, pageAddress: String?): JSONObject {
        bridge.dispatchMessageFromJS(message("open", openData(id, pageAddress)), caller)
        bridge.dispatchMessageFromJS(message("send", sendData(id)), caller)
        return done(id)
    }

    private fun assertBlocked(label: String, result: JSONObject) {
        assertEquals(label, 0, result.getInt("status"))
        assertTrue(label + " " + result, result.getString("statusText").startsWith("blocked by CORS"))
        assertFalse(label, result.has("responseText"))
        assertFalse(label, server.requests.any { it.contains("secret") })
    }

    // [EN] The origin of a request is the one of the calling frame; the message only helps to resolve relative addresses.
    // [CN] 请求的源取自调用 frame；消息内容只用于解析相对地址。
    @Test
    fun theOriginComesFromTheWebViewNotTheMessage() {
        cookies.setCookie(href, "secret=1")
        val other = "http://localhost:${server.port}"
        assertBlocked("the message names the server's page", get(801, other, href))
        assertBlocked("the message names no page", get(802, other, null))
        for ((id, caller) in listOf(803 to "null", 804 to "about:blank", 805 to "data:text/html,a")) {
            assertBlocked("caller $caller", get(id, caller, href))
        }
    }

    @Test
    fun theOriginOfTheCallingFrameKeepsItsOwnRequests() {
        cookies.setCookie(href, "secret=1")
        for ((id, caller) in listOf(811 to viewOrigin, 812 to "file:///android_asset/web/index.html", 813 to "file://")) {
            val result = get(id, caller, null)
            assertEquals("$caller $result", 200, result.getInt("status"))
            assertTrue(result.getString("responseText"), result.getString("responseText").contains("cookie=secret=1"))
        }
    }

    @Test
    fun synchronousCallsUseTheOriginOfTheCallingFrame() {
        cookies.setCookie(href, "secret=1")
        bridge.dispatchMessageFromJS(message("open", openData(821, href, async = false)), "http://localhost:${server.port}")
        val answer = bridge.handleSyncCall(message("send", sendData(821)), "http://localhost:${server.port}")!!
        assertTrue(answer, answer.contains("blocked by CORS"))
        assertFalse(server.requests.any { it.contains("secret") })
    }

    @Test
    fun aRequestIsOnlyContinuedByTheOriginThatOpenedIt() {
        bridge.dispatchMessageFromJS(message("open", openData(831, href)), viewOrigin)
        bridge.dispatchMessageFromJS(message("send", sendData(831)), "http://localhost:${server.port}")
        Thread.sleep(300)
        assertTrue(server.requests.isEmpty())
        bridge.dispatchMessageFromJS(message("send", sendData(831)), viewOrigin)
        assertEquals(200, done(831).getInt("status"))
    }

    @Test
    fun theReportedOriginOfAFrameIsUsedRatherThanTheTopPage() {
        val top = "file:///android_asset/web/index.html"
        assertEquals("https://other.test", cylCallerAddress("https://other.test", false, "https://a.test/p"))
        assertEquals("https://other.test", cylCallerAddress("https://other.test", true, top))
        assertEquals("null", cylCallerAddress("null", false, top))
        assertEquals("null", cylCallerAddress("null", true, "https://a.test/p"))
        assertEquals("null", cylCallerAddress(null, true, "about:blank"))
        assertEquals(top, cylCallerAddress("null", true, top))
    }

    private fun pageRequest(id: Int, url: String, referer: String?, headers: Map<String, String> = emptyMap(), caller: String = viewOrigin): Map<String, String> {
        val data = JSONObject().put("id", id).put("method", "GET").put("url", url).put("async", true).put("referer", referer ?: JSONObject.NULL)
        bridge.dispatchMessageFromJS(message("open", data), caller)
        headers.forEach { (name, value) ->
            bridge.dispatchMessageFromJS(message("setRequestHeader", JSONObject().put("id", id).put("headerName", name).put("headerValue", value)), caller)
        }
        bridge.dispatchMessageFromJS(message("send", sendData(id)), caller)
        done(id)
        return server.headersSeen.last()
    }

    // [EN] The headers a browser does not let a script set are not taken from the page. [CN] 浏览器不允许脚本设置的请求头不接受页面的值。
    @Test
    fun headersAScriptMayNotSetAreNotTakenFromThePage() {
        cookies.setCookie(href, "real=1")
        val forged = mapOf("Cookie" to "forged=1", "origin" to "https://bank.test", "Host" to "bank.test", "Referer" to "https://bank.test/a",
            "Sec-Fetch-Site" to "same-origin", "Proxy-Authorization" to "x", "Via" to "x", "Date" to "x", "X-HTTP-Method-Override" to "TRACE", "X-Test" to "kept")
        val seen = pageRequest(901, "http://127.0.0.1:${server.port}/echo", "https://bank.test/page", forged)
        assertEquals("real=1", seen["cookie"])
        assertNull(headersSet(viewOrigin, "GET", "http://127.0.0.1:${server.port}/echo", forged).single().second["origin"])
        assertEquals("127.0.0.1:${server.port}", seen["host"])
        assertEquals("$viewOrigin/", seen["referer"])
        for (name in listOf("sec-fetch-site", "proxy-authorization", "via", "date", "x-http-method-override")) assertNull(name, seen[name])
        assertEquals("kept", seen["x-test"])
    }

    @Test
    fun theRefererOfThePageCountsOnlyForItsOwnOrigin() {
        assertEquals("$viewOrigin/before?q=1", pageRequest(911, "http://127.0.0.1:${server.port}/echo", "$viewOrigin/before?q=1#f")["referer"])
        assertEquals("$viewOrigin/", pageRequest(912, "http://127.0.0.1:${server.port}/echo", null)["referer"])
        assertEquals("$viewOrigin/", pageRequest(913, "http://localhost:${server.port}/cors", "$viewOrigin/before?q=1")["referer"])
        assertNull(pageRequest(914, "http://localhost:${server.port}/cors", "https://a.test/before", caller = "https://a.test")["referer"])
        assertNull(pageRequest(915, "http://localhost:${server.port}/cors", "https://a.test/before", caller = "null")["referer"])
    }

    // [EN] Every answer names the origin of the frame it is for; the script passes it on only to that origin.
    // [CN] 每个应答都带有目标 frame 的源；脚本只把它转给该源。
    @Test
    fun answersNameTheOriginOfTheCallingFrame() {
        for ((id, pair) in listOf(921 to ("https://A.test:443" to "https://a.test"), 922 to ("http://a.test:8/x" to "http://a.test:8"),
            923 to ("null" to "null"), 924 to ("file:///x/i.html" to "null"))) {
            get(id, pair.first, null)
            assertEquals(pair.first, setOf(pair.second), states(id).map { it.optString("frameOrigin") }.toSet())
        }
        val answers = Collections.synchronizedList(ArrayList<String>())
        val echo = object : CYLJSBridgeModule {
            override val moduleName = "demo"
            override val methods = mapOf("echo" to CYLJSBridgeMethod { _, callback -> callback?.invoke(JSONObject()) })
        }
        val dispatcher = CYLJSBridgeMessageDispatcher(CYLJSBridgeModuleRegister().apply { registerModule(echo) }, { it.run() }) { answers.add(it) }
        dispatcher.dispatchMessageFromJS("""{"module":"demo","method":"echo","callbackId":"a","data":{}}""", "https://a.test")
        dispatcher.dispatchMessageFromJS("""{"module":"demo","method":"none","callbackId":"b","data":{}}""", "null")
        assertTrue(answers[0], answers[0].replace("\\", "").contains("\"frameOrigin\":\"https://a.test\""))
        assertTrue(answers[1], answers[1].replace("\\", "").contains("\"frameOrigin\":\"null\""))
    }

    // [EN] A synchronous XMLHttpRequest opens by message and sends by prompt, which can report another address for the same
    //      frame. [CN] 同步 XMLHttpRequest 以消息打开、以 prompt 发送，后者对同一 frame 报告的地址可能不同。
    @Test
    fun aSynchronousSendFindsTheRequestItsFrameOpened() {
        for ((id, sender) in listOf(941 to "about:srcdoc", 942 to "data:text/html,a", 943 to "about:blank")) {
            val data = openData(id, null, async = false).put("url", "http://127.0.0.1:${server.port}/cors")
            bridge.dispatchMessageFromJS(message("open", data), "https://a.example")
            val answer = bridge.handleSyncCall(message("send", sendData(id)), sender)
            assertTrue("$sender $answer", answer != null && answer.contains("cors:GET"))
            assertEquals("https://a.example", JSONObject(answer!!).getString("frameOrigin"))
        }
    }

    // [EN] Calls of the app itself are not from a page: same-origin, as before. [CN] App 自身的调用并非来自页面：与之前一样按同源处理。
    @Test
    fun callsOfTheAppKeepSameOriginAccess() {
        cookies.setCookie(href, "secret=1")
        bridge.dispatchCall("ajax", "open", openData(951, null), null)
        bridge.dispatchCall("ajax", "send", sendData(951), null)
        val result = done(951)
        assertEquals(result.toString(), 200, result.getInt("status"))
        assertTrue(result.getString("responseText"), result.getString("responseText").contains("cookie=secret=1"))
        assertFalse(result.has("frameOrigin"))
    }

    // [EN] A frame that can be answered directly gets every state there, the top page nothing, also for equal ids.
    // [CN] 可直接应答的 frame 在原处收到全部状态，顶层页面什么也收不到，id 相同时也一样。
    @Test
    fun aFrameThatCanBeAnsweredDirectlyGetsItsStatesThere() {
        val top = Collections.synchronizedList(ArrayList<JSONObject>())
        val frame = Collections.synchronizedList(ArrayList<JSONObject>())
        val other = "http://localhost:${server.port}"
        for ((caller, into) in listOf(viewOrigin to top, other to frame)) {
            val data = openData(961, null).put("url", "http://127.0.0.1:${server.port}/cors")
            // [EN] One sender per frame document, as the engine keeps it. [CN] 与引擎一样，每个 frame 文档一个发送器。
            val sender: (String) -> Unit = { into.add(JSONObject(it)) }
            bridge.dispatchMessageFromJS(message("open", data), caller, sender)
            bridge.dispatchMessageFromJS(message("send", sendData(961)), caller, sender)
        }
        val end = System.currentTimeMillis() + 8000
        while (listOf(top, frame).any { list -> synchronized(list) { list.none { it.optInt("readyState") == 4 } } } && System.currentTimeMillis() < end) Thread.sleep(10)
        for (list in listOf(top, frame)) {
            assertEquals(listOf(1, 2, 3, 4), synchronized(list) { list.map { it.getInt("readyState") } })
            assertTrue(list.none { it.has("frameOrigin") })
        }
        Thread.sleep(100)
        assertTrue(scripts.toString(), scripts.isEmpty())
    }

    @Test
    fun aCallbackGoesToTheFrameThatCanBeAnsweredDirectly() {
        val echo = object : CYLJSBridgeModule {
            override val moduleName = "demo"
            override val methods = mapOf("echo" to CYLJSBridgeMethod { _, callback -> callback?.invoke(JSONObject().put("n", 1)) })
        }
        val evaluated = ArrayList<String>()
        val answers = ArrayList<String>()
        val dispatcher = CYLJSBridgeMessageDispatcher(CYLJSBridgeModuleRegister().apply { registerModule(echo) }, { it.run() }) { evaluated.add(it) }
        dispatcher.dispatchMessageFromJS("""{"module":"demo","method":"echo","callbackId":"a","data":{}}""", "https://a.test") { answers.add(it) }
        assertTrue(evaluated.isEmpty())
        assertEquals("a", JSONObject(answers.single()).getString("callbackId"))
        assertFalse(JSONObject(answers.single()).has("frameOrigin"))
    }

    private fun syncData(id: Int, query: String) = openData(id, null, async = false).put("url", "http://127.0.0.1:${server.port}/cors?n=$query")

    // [EN] The prompt only sends: what the page sends was opened by a message. [CN] prompt 只用于发送：发送的请求由消息打开。
    @Test
    fun thePromptOnlySends() {
        assertNull(bridge.handleSyncCall(message("open", syncData(971, "a")), viewOrigin))
        assertNull(bridge.handleSyncCall(message("send", sendData(971)), viewOrigin))
        assertTrue(server.requests.isEmpty())
    }

    @Test
    fun aSynchronousSendTakesTheNewestRequestOnce() {
        bridge.dispatchMessageFromJS(message("open", syncData(972, "old")), "http://a.example")
        bridge.dispatchMessageFromJS(message("open", syncData(972, "new")), "http://b.example")
        bridge.handleSyncCall(message("send", sendData(972)), "https://c.example")
        assertEquals(listOf("GET /cors|"), server.requests.toList())
        assertEquals("http://b.example/", server.headersSeen.single()["referer"])
        bridge.handleSyncCall(message("send", sendData(972)), "https://c.example")
        assertEquals("http://a.example/", server.headersSeen.last()["referer"])
        assertNull(bridge.handleSyncCall(message("send", sendData(972)), "https://c.example"))
    }

    // [EN] Two frames without an origin and with the same id stay apart by the object that answers them.
    // [CN] 两个没有源且 id 相同的 frame 按各自的应答对象区分。
    @Test
    fun framesAreToldApartByTheObjectThatAnswersThem() {
        val first = Collections.synchronizedList(ArrayList<String>())
        val second = Collections.synchronizedList(ArrayList<String>())
        val a: (String) -> Unit = { first.add(it) }
        val b: (String) -> Unit = { second.add(it) }
        bridge.dispatchMessageFromJS(message("open", openData(973, null).put("url", "http://127.0.0.1:${server.port}/cors")), "null", a)
        bridge.dispatchMessageFromJS(message("open", openData(973, null).put("url", "http://127.0.0.1:${server.port}/missing")), "null", b)
        bridge.dispatchMessageFromJS(message("send", sendData(973)), "null", a)
        val end = System.currentTimeMillis() + 8000
        while (synchronized(first) { first.none { it.contains("\"readyState\":4") } } && System.currentTimeMillis() < end) Thread.sleep(10)
        assertTrue(first.toString(), first.any { it.contains("cors:GET") })
        assertEquals(second.toString(), 1, second.size)
        assertEquals(listOf("GET /cors|"), server.requests.toList())
    }

    // [EN] Records what the connection and the cookie store are given; every host is served by the local server.
    // [CN] 记录连接与 Cookie 存储收到的地址；所有主机都由本地服务应答。
    private fun visit(target: String): Pair<JSONObject, List<String>> {
        val seen = Collections.synchronizedList(ArrayList<String>())
        val store = object : CYLJSBridgeAjaxCookieStore {
            override fun cookieHeader(url: String): String? { seen.add("cookie $url"); return null }
            override fun crossSiteCookieHeader(url: String, pageHost: String): String? = cookieHeader(url)
            override fun setCookie(url: String, setCookieHeader: String) {}
        }
        val local = CYLJSBridgeAjaxConnectionFactory { url ->
            seen.add("open $url")
            java.net.URL("http", "127.0.0.1", server.port, "/echo").openConnection() as java.net.HttpURLConnection
        }
        val own = CYLJSBridgeModuleXMLHttpRequestDispatcher({ scripts.add(it) }, store, { Base64.getDecoder().decode(it) }, connectionFactory = local)
        val id = nextId++
        own.from(viewOrigin, "open", JSONObject().put("id", id).put("method", "GET").put("url", target).put("href", href).put("withCredentials", true))
        own.from(viewOrigin, "send", JSONObject().put("id", id).put("bodyType", "String").put("value", JSONObject.NULL))
        return done(id) to seen.toList()
    }

    private fun assertOnlyHost(target: String, address: String) =
        assertEquals(target, listOf("open $address", "cookie $address"), visit(target).second.let { s -> listOf(s.first { it.startsWith("open") }, s.first { it.startsWith("cookie") }) })

    @Test
    fun theConnectionAndTheCookieStoreGetOneParsedAddress() {
        assertOnlyHost("http://bank.test\uD835\uDC1A.evil.test/steal", "http://bank.testa.evil.test/steal")
        assertOnlyHost("http://x@evil.test:443@bank.test/transfer", "http://bank.test/transfer")
        assertOnlyHost("http://bank.test\\@evil.test/x", "http://bank.test/@evil.test/x")
        assertOnlyHost("HTTP://Ba\tnk.Test?q=\\", "http://bank.test/?q=\\")
    }

    @Test
    fun anAddressWithAnUnusualHostIsRefusedBeforeAnyConnection() {
        for (target in listOf("http://bank.test~.evil.test/", "http://bank.test!.evil.test/", "http://bank.test$.evil.test/", "http://bank.test,.evil.test/",
            "http://bank.test'.evil.test/", "http://bank%2etest/", "http://bank.test:80x/", "http://fa\u00DF.de/", "ftp://bank.test/", "http:///x")) {
            val (result, seen) = visit(target)
            assertEquals(target, 0, result.getInt("status"))
            assertEquals(target, emptyList<String>(), seen)
        }
    }

    @Test
    fun aRedirectToAnUnusualHostIsNotFollowed() {
        val opened = Collections.synchronizedList(ArrayList<String>())
        val local = CYLJSBridgeAjaxConnectionFactory { url ->
            opened.add(url)
            java.net.URL("http", "127.0.0.1", server.port, java.net.URL(url).file).openConnection() as java.net.HttpURLConnection
        }
        val own = CYLJSBridgeModuleXMLHttpRequestDispatcher({ scripts.add(it) }, cookies, { Base64.getDecoder().decode(it) }, connectionFactory = local)
        own.from(viewOrigin, "open", JSONObject().put("id", 960).put("method", "GET").put("url", "/crafted").put("href", href))
        own.from(viewOrigin, "send", JSONObject().put("id", 960).put("bodyType", "String").put("value", JSONObject.NULL))
        val result = done(960)
        assertEquals(result.toString(), 0, result.getInt("status"))
        assertEquals(listOf("$viewOrigin/crafted"), opened.toList())
    }

    @Test
    fun aHeaderNameMustBeATokenAndItsValueOneLine() {
        for ((name, value) in listOf("Cookie: sid=forged; x" to "1", "X-A\r\nHost" to "1", "X A" to "1", "" to "1", "X-A" to "a\r\nHost: b", "X-A" to "a\nb", "X-A" to "a\u0000")) {
            assertTrue("$name=$value", CYLJSBridgeXMLHttpRequest.isForbiddenHeader(name, value))
        }
        for (name in listOf("X-Test", "x!#\$%&'*+-.^_`|~9")) assertFalse(name, CYLJSBridgeXMLHttpRequest.isForbiddenHeader(name, "a b; c"))
    }

    // [EN] As a browser: space, tab, CR and LF at both ends of a value are removed first. [CN] 与浏览器一致：先去掉值两端的空格、制表符、CR 与 LF。
    @Test
    fun aHeaderValueLosesItsOuterWhitespace() {
        assertFalse(CYLJSBridgeXMLHttpRequest.isForbiddenHeader("X-A", "a\n"))
        val id = open("GET", "/echo")
        call("setRequestHeader", JSONObject().put("id", id).put("headerName", "x-test").put("headerValue", "\t 7\r\n"))
        send(id)
        assertTrue(done(id).toString(), done(id).getString("responseText").contains("|x=7|"))
    }

    @Test
    fun aRefererWithALineBreakIsDropped() {
        val id = nextId++
        call("open", JSONObject().put("id", id).put("method", "GET").put("url", "/echo").put("href", href)
            .put("referer", "$viewOrigin/p;\r\nX-Requested-With: x").put("async", true))
        send(id)
        assertTrue(done(id).toString(), done(id).getString("responseText").endsWith("|referer=$viewOrigin/"))
    }

    @Test
    fun onlyTheThreeFormTypesBecomeAContentType() {
        fun type(enctype: String) = CYLJSBridgeAjaxBodyHelper.body(JSONObject().put("bodyType", "String").put("value", "a").put("formEnctype", enctype),
            { Base64.getDecoder().decode(it) })!!.contentType
        for (good in listOf("application/x-www-form-urlencoded", "multipart/form-data", "text/plain")) assertEquals(good, type(good))
        assertEquals(null, type("text/plain;\r\nX-Requested-With: x"))
        assertEquals(null, type("application/json"))
    }

    // [EN] A host that ends in a number is an IPv4 address, read as a browser does. [CN] 以数字结尾的主机是 IPv4 地址，按浏览器方式解析。
    @Test
    fun anIpv4HostIsWrittenAsFourDecimalNumbers() {
        val canonical = { url: String -> CYLJSBridgeXMLHttpRequest.canonicalUrl(url) }
        assertEquals("http://192.168.0.8/", canonical("http://192.168.0.010/"))
        assertEquals("http://127.0.0.1/", canonical("http://0x7f.1/"))
        assertEquals("http://127.0.0.1:81/a", canonical("http://2130706433:81/a"))
        assertEquals("http://127.0.0.1/", canonical("http://127.0.0.1./"))
        assertEquals("http://10.0.0.0/", canonical("http://10.0x/"))
        assertEquals("http://1.2.example/", canonical("http://1.2.example/"))
        for (bad in listOf("09", "1.2.3.4.5", "256.0.0.1", "a.b.1", "1..2", "4294967296", "99999999999999999999")) {
            assertEquals(bad, null, canonical("http://$bad/"))
        }
    }

    // [EN] A posted `send` runs on the main thread: it must not wait for the network, even for `open(…, false)`.
    // [CN] 以消息发来的 `send` 在主线程执行：即使是 `open(…, false)` 也不得等待网络。
    @Test
    fun aPostedSendNeverWaitsForTheNetwork() {
        val held = java.util.concurrent.CountDownLatch(1)
        val slow = CYLJSBridgeAjaxConnectionFactory { url -> held.await(10, java.util.concurrent.TimeUnit.SECONDS); CYLJSBridgeAjaxConnectionFactory.Default.open(url) }
        val own = CYLJSBridgeModuleXMLHttpRequestDispatcher({ scripts.add(it) }, cookies, { Base64.getDecoder().decode(it) }, connectionFactory = slow)
        val answers = Collections.synchronizedList(ArrayList<Any?>())
        own.from(viewOrigin, "open", JSONObject().put("id", 990).put("method", "GET").put("url", "/echo").put("href", href).put("async", false))
        val posted = kotlin.concurrent.thread {
            own.from(viewOrigin, "send", JSONObject().put("id", 990).put("bodyType", "String").put("value", JSONObject.NULL), CYLJSBridgeResponseCallback { answers.add(it) })
        }
        posted.join(2000)
        val waited = posted.isAlive
        held.countDown()
        posted.join(10000)
        assertFalse("send waited for the network", waited)
        val end = System.currentTimeMillis() + 8000
        while (answers.isEmpty() && System.currentTimeMillis() < end) Thread.sleep(10)
        assertEquals(200, (answers.single() as JSONObject).getInt("status"))
    }

    // [EN] A connection that answers with the given status and body stream, with no network. [CN] 不经网络、返回给定状态与 body 流的连接。
    private fun answering(status: Int, location: String? = null, body: () -> java.io.InputStream) =
        object : java.net.HttpURLConnection(java.net.URL("http://h.test/")) {
            override fun connect() {}
            override fun disconnect() {}
            override fun usingProxy() = false
            override fun getResponseCode() = status
            override fun getResponseMessage() = "OK"
            override fun getHeaderFields(): Map<String, List<String>> = emptyMap()
            override fun getHeaderField(name: String): String? = if (name == "Location") location else null
            override fun getInputStream() = body()
        }

    private fun stream(read: () -> Int) = object : java.io.InputStream() {
        override fun read() = read()
        override fun read(b: ByteArray, off: Int, len: Int): Int = if (read() < 0) -1 else len
    }

    private fun fetch(connections: CYLJSBridgeAjaxConnectionFactory, async: Boolean = true): JSONObject {
        val own = CYLJSBridgeModuleXMLHttpRequestDispatcher({ scripts.add(it) }, cookies, { Base64.getDecoder().decode(it) }, connectionFactory = connections)
        own.from(null, "open", JSONObject().put("id", 995).put("method", "GET").put("url", "http://h.test/").put("async", async))
        val answers = Collections.synchronizedList(ArrayList<Any?>())
        own.from(null, "send", JSONObject().put("id", 995).put("bodyType", "String").put("value", JSONObject.NULL).put("responseType", "arraybuffer"),
            if (async) null else CYLJSBridgeResponseCallback { answers.add(it) })
        if (async) return done(995)
        val end = System.currentTimeMillis() + 8000
        while (answers.isEmpty() && System.currentTimeMillis() < end) Thread.sleep(10)
        return answers.single() as JSONObject
    }

    @Test
    fun anAnswerThatDoesNotFitInMemoryEndsWithAnError() {
        for (async in listOf(true, false)) {
            scripts.clear()
            val result = fetch({ _ -> answering(200) { stream { throw OutOfMemoryError("test") } } }, async)
            assertEquals("$async $result", 0, result.getInt("status"))
            assertEquals("$async", "error", result.getString("errorType"))
        }
    }

    @Test
    fun anAnswerOverTheLimitEndsWithAnError() {
        var left = Runtime.getRuntime().maxMemory() / 16 / 8192 + 2
        val result = fetch({ _ -> answering(200) { stream { if (left-- > 0) 0 else -1 } } })
        assertEquals(0, result.getInt("status"))
        assertEquals("error", result.getString("errorType"))
    }

    @Test
    fun theBodyOfARedirectIsNotRead() {
        val held = java.util.concurrent.CountDownLatch(1)
        var hop = 0
        val result = fetch({ _ ->
            if (hop++ == 0) answering(302, "http://h.test/next") { stream { held.await(30, java.util.concurrent.TimeUnit.SECONDS); -1 } }
            else answering(200) { java.io.ByteArrayInputStream("ok".toByteArray()) }
        })
        held.countDown()
        assertEquals(200, result.getInt("status"))
    }

    // [EN] The method and the headers the module sets on each connection of a `withCredentials` request of a page of [page].
    //      Read where they are set: the JVM's `HttpURLConnection` silently does not send `Origin`.
    // [CN] [page] 页面的 `withCredentials` 请求中，模块在每个连接上设置的方法与请求头。在设置处读取：JVM 的
    //      `HttpURLConnection` 会静默地不发送 `Origin`。
    private fun headersSet(page: String, method: String, url: String, headers: Map<String, String> = emptyMap()): List<Pair<String, Map<String, String>>> {
        val set = Collections.synchronizedList(ArrayList<Pair<java.net.HttpURLConnection, java.util.TreeMap<String, String>>>())
        val recording = CYLJSBridgeAjaxConnectionFactory { address ->
            val sent = java.util.TreeMap<String, String>(String.CASE_INSENSITIVE_ORDER)
            object : java.net.HttpURLConnection(java.net.URL(address)) {
                override fun connect() {}
                override fun disconnect() {}
                override fun usingProxy() = false
                override fun getResponseCode() = 200
                override fun getResponseMessage() = "OK"
                override fun getHeaderFields(): Map<String, List<String>> = mapOf("Access-Control-Allow-Origin" to listOf(page),
                    "Access-Control-Allow-Credentials" to listOf("true"), "Access-Control-Allow-Methods" to listOf("PUT"))
                override fun getInputStream() = java.io.ByteArrayInputStream(ByteArray(0))
                override fun getOutputStream() = ByteArrayOutputStream()
                override fun setRequestProperty(key: String, value: String) { sent[key] = value }
            }.also { set.add(it to sent) }
        }
        val own = CYLJSBridgeModuleXMLHttpRequestDispatcher({ scripts.add(it) }, cookies, { Base64.getDecoder().decode(it) }, connectionFactory = recording)
        scripts.clear()
        own.from(page, "open", JSONObject().put("id", 997).put("method", method).put("url", url).put("href", page).put("withCredentials", true))
        for ((name, value) in headers) own.from(page, "setRequestHeader", JSONObject().put("id", 997).put("headerName", name).put("headerValue", value))
        own.from(page, "send", JSONObject().put("id", 997).put("bodyType", "String").put("value", JSONObject.NULL))
        assertEquals(200, done(997).getInt("status"))
        return set.map { it.first.requestMethod to it.second }
    }

    private class Sent(val method: String, val url: String, val headers: java.util.TreeMap<String, String>)

    // [EN] A request of a page of https://app.example through connections with no network; [answer] gives the status and the
    //      headers of each. The page's state of the request comes back with what was sent.
    // [CN] https://app.example 页面经无网络连接发出的请求；[answer] 给出每个连接的状态码与响应头。返回发出的内容与页面收到的结果。
    private fun chain(method: String, url: String, withCredentials: Boolean = false,
        answer: (String, String) -> Pair<Int, Map<String, String>>): Pair<List<Sent>, JSONObject> {
        val sent = Collections.synchronizedList(ArrayList<Sent>())
        val connections = CYLJSBridgeAjaxConnectionFactory { address ->
            val headers = java.util.TreeMap<String, String>(String.CASE_INSENSITIVE_ORDER)
            object : java.net.HttpURLConnection(java.net.URL(address)) {
                private val reply by lazy {
                    sent.add(Sent(requestMethod, address, headers))
                    answer(requestMethod, address)
                }
                override fun connect() {}
                override fun disconnect() {}
                override fun usingProxy() = false
                override fun getResponseCode() = reply.first
                override fun getResponseMessage() = "OK"
                override fun getHeaderFields(): Map<String, List<String>> = reply.second.mapValues { listOf(it.value) }
                override fun getHeaderField(name: String): String? = reply.second.entries.firstOrNull { it.key.equals(name, ignoreCase = true) }?.value
                override fun getInputStream() = java.io.ByteArrayInputStream("mine".toByteArray())
                override fun getOutputStream() = ByteArrayOutputStream()
                override fun setRequestProperty(key: String, value: String) { headers[key] = value }
            }
        }
        val own = CYLJSBridgeModuleXMLHttpRequestDispatcher({ scripts.add(it) }, cookies, { Base64.getDecoder().decode(it) }, connectionFactory = connections)
        val page = "https://app.example"
        scripts.clear()
        cookies.saved.clear()
        cookies.setCookie("$page/", "sid=1")
        own.from(page, "open", JSONObject().put("id", 998).put("method", method).put("url", url).put("href", "$page/p").put("withCredentials", withCredentials))
        own.from(page, "send", JSONObject().put("id", 998).put("bodyType", "String").put("value", "a=1"))
        val result = done(998)
        return sent.toList() to result
    }

    private fun allow(origin: String, credentials: Boolean = false, location: String? = null): Map<String, String> = buildMap {
        put("Access-Control-Allow-Origin", origin)
        put("Access-Control-Allow-Methods", "PUT")
        if (credentials) put("Access-Control-Allow-Credentials", "true")
        if (location != null) put("Location", location)
    }

    // [EN] A chain that goes to another origin and comes back to the page: [first] answers there, [last] on the page's origin.
    // [CN] 先到其他源再回到页面源的链条：其他源应答 [first]，页面源应答 [last]。
    private fun comeBack(first: Map<String, String>, last: Map<String, String>, withCredentials: Boolean) =
        chain("POST", "https://other.example/x", withCredentials) { _, url ->
            if (url.startsWith("https://other.example")) 307 to first + ("Location" to "https://app.example/y")
            else 200 to last + ("Set-Cookie" to "a=1")
        }

    @Test
    fun aRedirectFromAnotherOriginBackToThePageHasNoCookieSaysOriginNullAndNeedsCors() {
        val (sent, result) = comeBack(allow("*"), allow("null"), false)
        assertEquals("null", sent[1].headers["Origin"])
        assertNull(sent[1].headers["Cookie"])
        assertEquals(1, cookies.saved.size)
        assertEquals("mine", result.getString("responseText"))
        for (last in listOf(emptyMap(), allow("https://app.example"))) {
            val refused = comeBack(allow("*"), last, false).second
            assertEquals(0, refused.getInt("status"))
            assertFalse(refused.has("responseText"))
        }
    }

    @Test
    fun theSameWithCredentialsSendsAndStoresCookiesAndNeedsNullAllowed() {
        val first = allow("https://app.example", credentials = true)
        val (sent, result) = comeBack(first, allow("null", credentials = true), true)
        assertEquals("null", sent[1].headers["Origin"])
        assertEquals("sid=1", sent[1].headers["Cookie"])
        assertEquals(2, cookies.saved.size)
        assertEquals("mine", result.getString("responseText"))
        assertEquals(0, comeBack(first, allow("*", credentials = true), true).second.getInt("status"))
    }

    @Test
    fun aNonSimpleRequestThatComesBackToThePageIsPreflightedWithOriginNull() {
        val (sent, result) = chain("PUT", "https://other.example/x") { method, url ->
            val other = url.startsWith("https://other.example")
            val cors = allow(if (other) "https://app.example" else "null")
            when {
                method == "OPTIONS" -> 204 to cors
                other -> 307 to cors + ("Location" to "https://app.example/y")
                else -> 200 to cors
            }
        }
        assertEquals(listOf("OPTIONS https://other.example/x", "PUT https://other.example/x", "OPTIONS https://app.example/y",
            "PUT https://app.example/y"), sent.map { "${it.method} ${it.url}" })
        assertEquals(listOf("null", "null"), sent.drop(2).map { it.headers["Origin"] })
        assertEquals("mine", result.getString("responseText"))
    }

    @Test
    fun originStaysNullOnceAForeignOriginRedirectedToAnotherOne() {
        val hops = listOf("https://b.example/2", "https://c.example/3", "https://app.example/4", "https://c.example/5")
        var hop = 0
        val (sent, result) = chain("GET", "https://app.example/1") { _, _ ->
            if (hop < hops.size) 302 to allow("*", location = hops[hop++]) else 200 to allow("*")
        }
        assertEquals(listOf(null, "https://app.example", "null", "null", "null"), sent.map { it.headers["Origin"] })
        assertEquals("mine", result.getString("responseText"))
    }

    @Test
    fun aRedirectAnswerOnThePageOriginNeedsCorsOnceTheChainHasLeftIt() {
        val (sent, result) = chain("GET", "https://b.example/1") { _, url ->
            when (url) {
                "https://b.example/1" -> 302 to allow("*", location = "https://app.example/x")
                "https://app.example/x" -> 302 to mapOf("Location" to "/y")
                else -> 200 to allow("*")
            }
        }
        assertEquals(2, sent.size)
        assertEquals(0, result.getInt("status"))
    }

    @Test
    fun aChainThatStaysOnThePageOriginSendsNoOriginAndNeedsNoCors() {
        val (sent, result) = chain("PUT", "https://app.example/go") { _, url ->
            if (url.endsWith("/go")) 307 to mapOf("Location" to "/there") else 200 to emptyMap()
        }
        assertEquals(listOf(null, null), sent.map { it.headers["Origin"] })
        assertEquals("sid=1", sent[1].headers["Cookie"])
        assertEquals("mine", result.getString("responseText"))
    }

    // [EN] The Cookie header a `withCredentials` request of a page of [page] gets for [target]; the store cannot tell SameSite.
    // [CN] [page] 页面的 `withCredentials` 请求发往 [target] 时带的 Cookie 头；该存储无法得知 SameSite。
    private fun cookieSent(page: String, target: String): String? {
        val connection = answering(200) { java.io.ByteArrayInputStream(ByteArray(0)) }
        var sent: String? = null
        val recording = object : java.net.HttpURLConnection(connection.url) {
            override fun connect() {}
            override fun disconnect() {}
            override fun usingProxy() = false
            override fun getResponseCode() = 200
            override fun getResponseMessage() = "OK"
            override fun getHeaderFields(): Map<String, List<String>> = mapOf("Access-Control-Allow-Origin" to listOf(page), "Access-Control-Allow-Credentials" to listOf("true"))
            override fun getInputStream() = java.io.ByteArrayInputStream(ByteArray(0))
            override fun getOutputStream() = ByteArrayOutputStream()
            override fun setRequestProperty(key: String, value: String) { if (key == "Cookie") sent = value }
        }
        val store = object : CYLJSBridgeAjaxCookieStore {
            override fun cookieHeader(url: String): String = "strict=1"
            override fun setCookie(url: String, setCookieHeader: String) {}
        }
        val own = CYLJSBridgeModuleXMLHttpRequestDispatcher({ scripts.add(it) }, store, { Base64.getDecoder().decode(it) },
            connectionFactory = CYLJSBridgeAjaxConnectionFactory { recording })
        scripts.clear()
        own.from(page, "open", JSONObject().put("id", 996).put("method", "POST").put("url", target).put("href", "$page/p").put("withCredentials", true))
        own.from(page, "send", JSONObject().put("id", 996).put("bodyType", "String").put("value", "a=1"))
        assertEquals(200, done(996).getInt("status"))
        return sent
    }

    @Test
    fun aCrossSiteRequestCarriesNoCookieThatMayBeSameSiteOnly() {
        assertNull(cookieSent("https://evil.example", "https://bank.example/transfer"))
        assertNull(cookieSent("https://notbank.example", "https://bank.example/transfer"))
        assertNull(cookieSent("http://192.168.0.1", "http://2.168.0.1/"))
        for ((page, target) in listOf("https://bank.example" to "https://bank.example:8443/", "https://www.bank.example" to "https://bank.example/",
            "https://bank.example" to "https://api.bank.example/")) assertEquals(target, "strict=1", cookieSent(page, target))
    }

    @Test
    fun theUserAgentOfAPageWithALineBreakIsDropped() {
        val id = nextId++
        call("open", JSONObject().put("id", id).put("method", "GET").put("url", "/echo").put("href", href).put("useragent", "a\r\nX-Test: forged"))
        send(id)
        val text = done(id).getString("responseText")
        assertTrue(text, !text.contains("forged") && !text.contains("ua=a|"))
    }

    // [EN] A new page ends a synchronous request that is already on its way. [CN] 新页面会结束已经发出的同步请求。
    @Test
    fun aNewPageEndsASynchronousRequestThatWasSent() {
        val held = java.util.concurrent.CountDownLatch(1)
        val slow = object : java.net.HttpURLConnection(java.net.URL("http://h.test/")) {
            override fun connect() {}
            override fun disconnect() { held.countDown() }
            override fun usingProxy() = false
            override fun getResponseCode(): Int { held.await(20, java.util.concurrent.TimeUnit.SECONDS); throw java.io.IOException("closed") }
        }
        val started = java.util.concurrent.CountDownLatch(1)
        val own = CYLJSBridgeModuleXMLHttpRequestDispatcher({ scripts.add(it) }, cookies, { Base64.getDecoder().decode(it) },
            connectionFactory = CYLJSBridgeAjaxConnectionFactory { started.countDown(); slow })
        own.from(viewOrigin, "open", JSONObject().put("id", 997).put("method", "GET").put("url", "/x").put("href", href).put("async", false))
        val answers = Collections.synchronizedList(ArrayList<Any?>())
        val page = kotlin.concurrent.thread {
            (own.methods.getValue("send") as CYLJSBridgeCallerMethod).invoke(JSONObject().put("id", 997), { answers.add(it) }, viewOrigin, true, null)
        }
        assertTrue(started.await(5, java.util.concurrent.TimeUnit.SECONDS))
        Thread.sleep(100)
        own.cancelAll()
        page.join(5000)
        val waiting = page.isAlive
        held.countDown()
        assertFalse("the request was not ended", waiting)
        assertEquals(1, answers.size)
    }

    @Test
    fun theAjaxHookNeedsAWebViewThatReportsFrames() {
        assertTrue(cylAjaxHookAllowed(true, true))
        assertFalse(cylAjaxHookAllowed(true, false))
        assertFalse(cylAjaxHookAllowed(false, true))
    }
}
