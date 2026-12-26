package com.cyl.webview

import java.io.ByteArrayOutputStream
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket
import java.net.URL
import java.net.HttpURLConnection
import java.util.Base64
import java.util.Collections
import kotlin.concurrent.thread
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test

/**
 * [EN] `CYLWebViewHttpDns.proxiesAjax`: the hooked requests of the `ajax` module go through the running local proxy, so they get its
 *      mapping and fallback. `api.cyl.test` is a name no DNS knows: only the proxy reaches it.
 * [CN] `CYLWebViewHttpDns.proxiesAjax`：`ajax` 模块的 hook 请求经由正在运行的本地代理，从而使用它的映射与回退。`api.cyl.test` 是任何
 *      DNS 都不认识的域名：只有经代理才能访问。
 */
class CYLAjaxLocalProxyTest {
    /** [EN] HTTP/1.1 on every interface; a connection serves any number of requests. [CN] 监听所有网卡的 HTTP/1.1 服务；一个连接可处理多个请求。 */
    private class Origin {
        private val socket = ServerSocket(0)
        val port: Int get() = socket.localPort
        val hosts: MutableList<String> = Collections.synchronizedList(ArrayList<String>())
        val targets: MutableList<String> = Collections.synchronizedList(ArrayList<String>())

        init {
            thread(isDaemon = true) {
                while (!socket.isClosed) {
                    val client = try { socket.accept() } catch (e: Exception) { break }
                    thread(isDaemon = true) { runCatching { client.use { while (serve(it)) Unit } } }
                }
            }
        }

        fun stop() = socket.close()

        private fun serve(client: Socket): Boolean {
            val input = client.getInputStream()
            val head = ByteArrayOutputStream()
            while (!head.toString("ISO-8859-1").endsWith("\r\n\r\n")) {
                val byte = input.read()
                if (byte < 0) return false
                head.write(byte)
            }
            val lines = head.toString("ISO-8859-1").trim().split("\r\n")
            val path = lines[0].split(" ")[1]
            targets.add(path)
            val headers = lines.drop(1).associate { it.substringBefore(":").lowercase() to it.substringAfter(":").trim() }
            val body = ByteArray(headers["content-length"]?.toInt() ?: 0)
            var read = 0
            while (read < body.size) read += input.read(body, read, body.size - read).also { if (it < 0) return false }
            hosts.add(headers["host"].orEmpty())
            var status = "200 OK"
            var extra = ""
            val answer = "cookie=${headers["cookie"].orEmpty()}|body=${body.size}"
            if (path == "/redirect") {
                status = "302 Found"
                extra = "Location: /landing\r\nSet-Cookie: hop=1; Path=/\r\n"
            }
            val bytes = if (status.startsWith("200")) answer.toByteArray() else ByteArray(0)
            if (headers["connection"].equals("close", ignoreCase = true)) extra += "Connection: close\r\n"
            client.getOutputStream().write("HTTP/1.1 $status\r\n${extra}Content-Length: ${bytes.size}\r\n\r\n".toByteArray() + bytes)
            client.getOutputStream().flush()
            // [EN] As a real server: a request that asks for it ends its connection. [CN] 与真实服务器一致：请求要求时关闭连接。
            return !headers["connection"].equals("close", ignoreCase = true)
        }
    }

    private class Cookies : CYLJSBridgeAjaxCookieStore {
        val saved: MutableList<String> = Collections.synchronizedList(ArrayList<String>())
        override fun cookieHeader(url: String): String? = synchronized(saved) { saved.joinToString("; ") { it.substringBefore(";") } }.ifEmpty { null }
        override fun setCookie(url: String, setCookieHeader: String) { saved.add(setCookieHeader) }
    }

    private val origin = Origin()
    private val scripts: MutableList<String> = Collections.synchronizedList(ArrayList<String>())
    private val cookies = Cookies()
    private var nextId = 1

    private fun module(factory: CYLJSBridgeAjaxConnectionFactory = CYLJSBridgeAjaxConnectionFactory.Default) =
        CYLJSBridgeModuleXMLHttpRequestDispatcher({ scripts.add(it) }, cookies, { Base64.getDecoder().decode(it) }, connectionFactory = factory)

    private fun proxy(vararg mappings: Pair<String, String>) {
        CYLWebViewHttpDns.applyToWebViews = { true }
        CYLWebViewHttpDns.clearFromWebViews = {}
        assertTrue(CYLWebViewHttpDns.enable(mappings.toMap()))
    }

    @After
    fun tearDown() {
        CYLWebViewHttpDns.proxiesAjax = false
        CYLWebViewHttpDns.disable()
        CYLWebViewHttpDns.fallbackToSystemDns = true
        CYLWebViewHttpDns.connectTimeoutMillis = null
        origin.stop()
    }

    private fun request(module: CYLJSBridgeModuleXMLHttpRequestDispatcher, host: String, path: String, body: String? = null): JSONObject {
        val id = nextId++
        val page = "http://$host:${origin.port}"
        fun call(method: String, params: JSONObject) =
            (module.methods.getValue(method) as CYLJSBridgeCallerMethod).invoke(params, null, page, false, null)
        call("open", JSONObject().put("id", id).put("method", if (body == null) "GET" else "POST").put("url", path).put("href", "$page/")
            .put("useragent", "TestAgent/1").put("referer", JSONObject.NULL).put("async", true).put("withCredentials", false))
        call("send", JSONObject().put("id", id).put("bodyType", "String").put("value", body ?: JSONObject.NULL).put("timeout", 0))
        val prefix = "window._CYLJSBridgeXHR&&window._CYLJSBridgeXHR.setProperties("
        val end = System.currentTimeMillis() + 15_000
        while (System.currentTimeMillis() < end) {
            synchronized(scripts) { scripts.toList() }.filter { it.startsWith(prefix) }
                .map { JSONObject(JSONObject("{\"v\":" + it.substring(prefix.length, it.length - 1) + "}").getString("v")) }
                .firstOrNull { it.getInt("id") == id && it.getInt("readyState") == 4 }?.let { return it }
            Thread.sleep(10)
        }
        throw AssertionError("request $id did not finish")
    }

    @Test
    fun theSwitchIsOffByDefault() {
        proxy("api.cyl.test" to "127.0.0.1")
        assertEquals(false, CYLWebViewHttpDns.proxiesAjax)
        assertNotEquals(200, request(module(), "api.cyl.test", "/a").getInt("status"))
        assertTrue(origin.hosts.isEmpty())
    }

    // [EN] Also a second mapped host on the same proxy: its request must not travel on the first one's connection. [CN] 同一代理上的第二个映射域名：它的请求不得走第一个域名的连接。
    @Test
    fun aMappedHostIsReachedThroughTheProxyWithItsOwnName() {
        proxy("api.cyl.test" to "127.0.0.1", "other.cyl.test" to "127.0.0.1")
        CYLWebViewHttpDns.proxiesAjax = true
        val module = module()
        for (host in listOf("api.cyl.test", "other.cyl.test", "api.cyl.test")) assertEquals(200, request(module, host, "/a").getInt("status"))
        assertEquals(listOf("api", "other", "api").map { "$it.cyl.test:${origin.port}" }, origin.hosts.toList())
        // [EN] As a server without a proxy gets them: the proxy rewrites only a connection's first request. [CN] 与不经代理时服务器收到的一致：代理只改写连接上的第一个请求。
        assertEquals(listOf("/a", "/a", "/a"), origin.targets.toList())
    }

    @Test
    fun aRedirectKeepsTheMappingAndItsCookie() {
        proxy("api.cyl.test" to "127.0.0.1")
        CYLWebViewHttpDns.proxiesAjax = true
        val result = request(module(), "api.cyl.test", "/redirect")
        assertEquals(200, result.getInt("status"))
        assertEquals("cookie=hop=1|body=0", result.getString("responseText"))
        assertEquals(2, origin.hosts.size)
    }

    @Test
    fun anUploadedBodyArrivesWholeAndTheResponseLimitHolds() {
        proxy("api.cyl.test" to "127.0.0.1")
        CYLWebViewHttpDns.proxiesAjax = true
        val module = module()
        assertEquals("cookie=|body=1048576", request(module, "api.cyl.test", "/upload", "x".repeat(1 shl 20)).getString("responseText"))
        module.maxResponseBytes = 4
        val result = request(module, "api.cyl.test", "/a")
        assertEquals(0, result.getInt("status"))
        assertEquals("error", result.getString("errorType"))
    }

    // [EN] The machine's own name resolves with the system DNS; its mapped address does not answer. Skipped where that name does not resolve or
    //      does not reach this machine.
    // [CN] 本机名可由系统 DNS 解析；它的映射地址无应答。当该名称无法解析或无法连到本机时跳过。
    @Test
    fun theProxysSystemFallbackAlsoServesAjax() {
        val name = runCatching { InetAddress.getLocalHost().hostName.lowercase() }.getOrNull()
        assumeTrue("this machine's host name cannot be looked up", name != null)
        assumeTrue("the system DNS does not take the host name $name to this machine", reaches(name!!, origin.port))
        CYLWebViewHttpDns.connectTimeoutMillis = 2000
        CYLWebViewHttpDns.proxiesAjax = true
        proxy(name to "0.0.0.1")
        assertEquals(200, request(module(), name, "/a").getInt("status"))
        // [EN] A new proxy, so no connection kept from the request before is used again. [CN] 换一个新代理，避免复用上一个请求保持的连接。
        CYLWebViewHttpDns.disable()
        CYLWebViewHttpDns.fallbackToSystemDns = false
        proxy(name to "0.0.0.1")
        assertNotEquals(200, request(module(), name, "/a").getInt("status"))
    }

    private fun reaches(name: String, port: Int): Boolean = runCatching {
        InetAddress.getAllByName(name).any { address ->
            runCatching { Socket().use { it.connect(InetSocketAddress(address, port), 2000) } }.isSuccess
        }
    }.getOrDefault(false)

    @Test
    fun withoutARunningProxyAndForLoopbackTheRequestGoesDirect() {
        CYLWebViewHttpDns.proxiesAjax = true
        assertEquals(null, CYLWebViewHttpDns.ajaxProxy("http://api.cyl.test/"))
        assertEquals(200, request(module(), "127.0.0.1", "/a").getInt("status"))
        proxy()
        CYLWebViewHttpDns.disable()
        assertEquals(null, CYLWebViewHttpDns.ajaxProxy("http://api.cyl.test/"))
        proxy()
        for (url in listOf("http://127.0.0.1/", "http://127.9.9.9:8/a", "http://localhost/", "http://a.localhost/", "http://[::1]:8/")) {
            assertEquals(url, null, CYLWebViewHttpDns.ajaxProxy(url))
        }
        assertNotEquals(null, CYLWebViewHttpDns.ajaxProxy("https://api.cyl.test/"))
        assertNotEquals(null, CYLWebViewHttpDns.ajaxProxy("http://127.example.com/"))
    }

    @Test
    fun anAppsOwnFactoryWinsOverTheSwitch() {
        proxy("api.cyl.test" to "127.0.0.1")
        CYLWebViewHttpDns.proxiesAjax = true
        val opened = Collections.synchronizedList(ArrayList<String>())
        val own = CYLJSBridgeAjaxConnectionFactory { url ->
            opened.add(url)
            URL(url.replace("api.cyl.test", "127.0.0.1")).openConnection() as? HttpURLConnection
        }
        assertEquals(200, request(module(own), "api.cyl.test", "/a").getInt("status"))
        assertEquals(listOf("http://api.cyl.test:${origin.port}/a"), opened.toList())
    }
}
