package com.cyl.webview

import java.net.ConnectException
import java.net.HttpURLConnection
import java.net.InetSocketAddress
import java.net.NetworkInterface
import java.net.Socket
import java.net.URL
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test

/** [EN] [CYLLocalServer] on real loopback sockets, no Android. [CN] 真实回环 socket 上的 [CYLLocalServer]，不需要 Android。 */
class CYLLocalServerTest {
    private val servers = ArrayList<CYLLocalServer>()

    private fun server(token: String? = null) = CYLLocalServer(token).also { servers += it }

    @After
    fun stopAll() = servers.forEach { it.stop() }

    private fun call(url: String, method: String = "GET", body: String? = null, headers: Map<String, String> = emptyMap()): Triple<Int, String, HttpURLConnection> {
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.requestMethod = method
        headers.forEach { connection.setRequestProperty(it.key, it.value) }
        if (body != null) { connection.doOutput = true; connection.outputStream.use { it.write(body.toByteArray()) } }
        val code = connection.responseCode
        val text = (if (code < 400) connection.inputStream else connection.errorStream).use { it.readBytes().toString(Charsets.UTF_8) }
        return Triple(code, text, connection)
    }

    @Test
    fun getAndPostEchoTheRequest() {
        val s = server()
        s.route("/echo") { CYLLocalResponse("${it.method}|${it.path}|${it.query}|${it.headers["content-type"]}|${it.bodyText}", contentType = "text/plain") }
        s.start()
        assertEquals("GET|/echo|a=1|null|", call(s.origin() + "/echo?a=1").second)
        val post = call(s.origin() + "/echo", "POST", "x=1&y=\u4e2d", mapOf("Content-Type" to "application/x-www-form-urlencoded"))
        assertEquals("POST|/echo||application/x-www-form-urlencoded|x=1&y=\u4e2d", post.second)
        assertEquals("text/plain", post.third.contentType)
        assertEquals("close", post.third.getHeaderField("Connection"))
    }

    @Test
    fun twoHostsReachTheSamePort() {
        val s = server()
        s.route("/") { CYLLocalResponse(it.host) }
        s.start()
        assertEquals("127.0.0.1:${s.port}", call(s.origin("127.0.0.1") + "/").second)
        assertEquals("localhost:${s.port}", call(s.origin("localhost") + "/").second)
        assertEquals("http://localhost:${s.port}", s.origin("localhost"))
    }

    @Test
    fun longestPrefixWinsAndUnknownPathIs404() {
        val s = server()
        s.route("/a") { CYLLocalResponse("short") }
        s.route("/a/b") { CYLLocalResponse("long") }
        s.route("/boom") { error("bad") }
        s.start()
        assertEquals("long", call(s.origin() + "/a/b/c").second)
        assertEquals("short", call(s.origin() + "/ax").second)
        assertEquals(404, call(s.origin() + "/nothing").first)
        assertEquals(500, call(s.origin() + "/boom").first)
    }

    @Test
    fun tokenIsRequired() {
        val s = server(token = "secret")
        s.route("/") { CYLLocalResponse("ok") }
        s.start()
        assertEquals(403, call(s.origin() + "/").first)
        assertEquals(403, call(s.origin() + "/?token=wrong").first)
        assertEquals(200, call(s.origin() + "/?token=secret").first)
        assertEquals(200, call(s.origin() + "/", headers = mapOf("x-cyl-token" to "secret")).first)
        assertEquals(32, CYLLocalServer.randomToken().length)
    }

    @Test
    fun repeatedSetCookieAndRedirectAreKept() {
        val s = server()
        s.route("/c") { CYLLocalResponse.redirect("/x", listOf("Set-Cookie" to "a=1", "Set-Cookie" to "b=2")) }
        s.start()
        val connection = URL(s.origin() + "/c").openConnection() as HttpURLConnection
        connection.instanceFollowRedirects = false
        assertEquals(302, connection.responseCode)
        assertEquals("/x", connection.getHeaderField("Location"))
        assertEquals(setOf("a=1", "b=2"), connection.headerFields["Set-Cookie"]!!.toSet())
    }

    @Test
    fun assetRouteServesFilesWithMimeAndRefusesParentPaths() {
        val files = mapOf("web/index.html" to "<p>hi</p>", "web/m.wasm" to "\u0000asm")
        val s = server()
        s.assetRoute("/web/", { path -> files[path]?.byteInputStream() }, root = "web")
        s.start()
        val index = call(s.origin() + "/web/")
        assertEquals("<p>hi</p>", index.second)
        assertTrue(index.third.contentType.startsWith("text/html"))
        assertEquals("application/wasm", call(s.origin() + "/web/m.wasm").third.contentType)
        assertEquals(404, call(s.origin() + "/web/none.js").first)
        assertEquals("text/javascript; charset=utf-8", CYLLocalServer.mimeOf("a.js"))
        assertEquals("application/json; charset=utf-8", CYLLocalServer.mimeOf("a.JSON"))
    }

    @Test
    fun stopFreesThePort() {
        val s = server()
        s.route("/") { CYLLocalResponse("ok") }
        val port = s.start()
        assertTrue(s.isRunning)
        s.stop()
        assertFalse(s.isRunning)
        assertEquals(0, s.port)
        // [EN] Refused at once, or within 2 s: some kernels close a listening socket a moment after close() returns. [CN] 立即被拒绝，或在 2 秒内被拒绝：部分内核在 close() 返回后稍晚才真正关闭监听套接字。
        var refused: Throwable? = null
        for (attempt in 1..20) {
            refused = runCatching { Socket().use { it.connect(InetSocketAddress("127.0.0.1", port), 1000) } }.exceptionOrNull()
            if (refused is ConnectException) break
            Thread.sleep(100)
        }
        assertTrue("port $port still open: $refused", refused is ConnectException)
        // [EN] The same server starts again, on a new port. [CN] 同一个服务可以再次启动（端口可能不同）。
        assertEquals("ok", call(s.also { it.start() }.origin() + "/").second)
    }

    @Test
    fun bindsLoopbackOnly() {
        val s = server()
        s.route("/") { CYLLocalResponse("ok") }
        s.start()
        Socket().use { it.connect(InetSocketAddress("127.0.0.1", s.port), 1000) }
        // [EN] Any other IPv4 address of this machine must refuse (or drop: timeout). Skipped on a machine with none. [CN] 本机其他 IPv4 地址必须拒绝连接；没有其他地址的机器跳过。
        val other = NetworkInterface.getNetworkInterfaces().toList().flatMap { it.inetAddresses.toList() }
            .firstOrNull { !it.isLoopbackAddress && it.address.size == 4 }
        assumeTrue("no non-loopback IPv4 address", other != null)
        val result = runCatching { Socket().use { it.connect(InetSocketAddress(other, s.port), 1000) } }.exceptionOrNull()
        assertTrue("reachable on ${other!!.hostAddress}: $result", result is ConnectException || result is java.net.SocketTimeoutException)
    }
}
