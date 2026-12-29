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
        assertEquals("short", call(s.origin() + "/a/x").second)
        assertEquals(404, call(s.origin() + "/ax").first)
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

    // [EN] A token that cannot be percent-decoded is a wrong token, not a server error. [CN] 无法百分号解码的令牌是错误的令牌，而不是服务器错误。
    @Test
    fun aMalformedTokenIs403() {
        val s = server(token = "secret")
        s.route("/") { CYLLocalResponse("ok") }
        s.start()
        for (bad in listOf("%zz", "%", "secret%2", "%g0")) {
            val answer = raw(s.port, "GET /?token=$bad HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n".toByteArray())
            assertTrue("$bad: $answer", answer.startsWith("HTTP/1.1 403"))
        }
        val header = raw(s.port, "GET /?token=%zz HTTP/1.1\r\nHost: localhost\r\nx-cyl-token: secret\r\nConnection: close\r\n\r\n".toByteArray())
        assertTrue(header, header.startsWith("HTTP/1.1 200"))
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

    // [EN] A prefix without its closing slash, and a doubled slash, name the same file. [CN] 不带末尾斜杠的前缀以及重复的斜杠指向同一个文件。
    @Test
    fun assetRouteAsksForAFileWithoutADoubledSlash() {
        val asked = java.util.concurrent.CopyOnWriteArrayList<String>()
        val bare = server()
        bare.assetRoute("/web", everyFile(asked), root = "web")
        bare.start()
        assertEquals("HTTP/1.1 200 OK", status(bare, "/web/index.html"))
        val slashed = server()
        slashed.assetRoute("/web/", everyFile(asked), root = "web")
        slashed.start()
        assertEquals("HTTP/1.1 200 OK", status(slashed, "/web//index.html"))
        assertEquals("HTTP/1.1 404 Not Found", status(slashed, "/web//../secret"))
        assertEquals(listOf("web/index.html", "web/index.html"), asked.toList())
    }

    // [EN] A route matches whole path parts, as on iOS. [CN] 路由按完整路径段匹配，与 iOS 一致。
    @Test
    fun aRouteMatchesWholePathPartsOnly() {
        val s = server()
        s.route("/echo") { CYLLocalResponse("echo") }
        s.route("/dir/") { CYLLocalResponse("dir") }
        s.start()
        assertEquals("echo", call(s.origin() + "/echo").second)
        assertEquals("echo", call(s.origin() + "/echo?a=1").second)
        assertEquals("echo", call(s.origin() + "/echo/").second)
        assertEquals("echo", call(s.origin() + "/echo/x").second)
        assertEquals(404, call(s.origin() + "/echoes").first)
        assertEquals(404, call(s.origin() + "/echo.json").first)
        assertEquals("dir", call(s.origin() + "/dir/").second)
        assertEquals("dir", call(s.origin() + "/dir/a").second)
        assertEquals(404, call(s.origin() + "/dir").first)
    }

    /** [EN] An asset source that has every file it is asked for, and remembers the names. [CN] 任何被请求的文件都存在的资源来源，并记录文件名。 */
    private fun everyFile(asked: MutableList<String>) = CYLLocalAssets { path -> asked += path; path.byteInputStream() }

    private fun status(s: CYLLocalServer, path: String) = raw(s.port, "GET $path HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n".toByteArray()).substringBefore("\r\n")

    // [EN] Every written form of a parent step is refused before the asset source is asked. [CN] 任何写法的上级目录步骤都在访问资源来源之前被拒绝。
    @Test
    fun assetRouteRefusesEveryFormOfAParentStep() {
        val asked = java.util.concurrent.CopyOnWriteArrayList<String>()
        val s = server()
        s.assetRoute("/web/", everyFile(asked), root = "web")
        s.start()
        for (path in listOf(
            "/web/../secret", "/web/a/../../secret", "/web/..", "/web/a/..",
            "/web/%2e%2e/secret", "/web/%2E%2E/secret", "/web/.%2e/secret", "/web/%2e%2e%2fsecret", "/web/..%2Fsecret", "/web/a%2f..%2f..%2fsecret",
            "/web/..%5csecret", "/web/%2e%2e%5csecret", "/web/a%5cb", "/web/..\\secret", "/web/a%00.html", "/web/%zz", "/web/100%",
        )) assertEquals(path, "HTTP/1.1 404 Not Found", status(s, path))
        assertEquals(emptyList<String>(), asked.toList())
    }

    // [EN] Two dots inside a name are a name; the path is percent-decoded once, so `%252e%252e` is a folder of that name. [CN] 文件名内的两个点只是文件名；路径只做一次百分号解码，因此 `%252e%252e` 是同名文件夹。
    @Test
    fun assetRouteServesDotsInNamesAndDecodesOnce() {
        val asked = java.util.concurrent.CopyOnWriteArrayList<String>()
        val s = server()
        s.assetRoute("/web/", everyFile(asked), root = "web")
        s.start()
        for (path in listOf("/web/a..b.txt", "/web/..a", "/web/a..", "/web/...", "/web/my%20file+1.txt", "/web/%E4%B8%AD.txt", "/web/%252e%252e/x", "/web/sub%2fx.js"))
            assertEquals(path, "HTTP/1.1 200 OK", status(s, path))
        assertEquals(listOf("web/a..b.txt", "web/..a", "web/a..", "web/...", "web/my file+1.txt", "web/\u4e2d.txt", "web/%2e%2e/x", "web/sub/x.js"), asked.toList())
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

    // [EN] A page of `localhost` asks `::1` first, so the server holds its port on both loopback addresses. [CN] `localhost` 的页面先访问 `::1`，因此服务在两个回环地址上都占用端口。
    @Test
    fun listensOnBothLoopbackAddresses() {
        assumeTrue("no IPv6 loopback", ipv6Holder(0)?.also { it.close() } != null)
        val s = server()
        s.route("/") { CYLLocalResponse("ok") }
        s.start()
        assertEquals(200, call("http://[::1]:${s.port}/").first)
        assertEquals(200, call(s.origin("127.0.0.1") + "/").first)
        assertEquals(null, ipv6Holder(s.port))
    }

    @Test
    fun aPortHeldOnTheIpv6LoopbackIsNotUsed() {
        val held = ipv6Holder(0)
        assumeTrue("no IPv6 loopback", held != null)
        held!!.use {
            val free = java.net.ServerSocket(0).use { socket -> socket.localPort }
            val ports = ArrayDeque(listOf(it.localPort, free))
            val s = server().apply { choosePort = { ports.removeFirst() } }
            assertEquals(free, s.start())
            val stuck = server().apply { choosePort = { it.localPort } }
            assertTrue(runCatching { stuck.start() }.isFailure)
            assertFalse(stuck.isRunning)
        }
    }

    private fun ipv6Holder(port: Int): java.net.ServerSocket? = runCatching {
        java.net.ServerSocket().apply { bind(InetSocketAddress("::1", port)) }
    }.getOrNull()

    @Test
    fun theLogKeepsOnlyTheStartOfABody() {
        val s = server()
        s.start()
        assertEquals(404, call(s.origin() + "/nowhere", "POST", "x".repeat(100_000)).first)
        call(s.origin() + "/nowhere", "POST", "short")
        assertEquals(4096, s.requests[0].body.size)
        assertTrue(s.requests[0].bodyCut)
        assertEquals("short", s.requests[1].bodyText)
        assertFalse(s.requests[1].bodyCut)
    }

    @Test
    fun aHandlerStillGetsTheWholeBody() {
        val s = server()
        s.route("/size") { CYLLocalResponse("${it.body.size}") }
        s.start()
        assertEquals("100000", call(s.origin() + "/size", "POST", "x".repeat(100_000)).second)
    }

    @Test
    fun aServerWithItsLogOffKeepsNothing() {
        val s = server().apply { logsRequests = false }
        s.start()
        call(s.origin() + "/nowhere")
        assertEquals(0, s.requests.size)
    }

    // [EN] A web page that points its own name at 127.0.0.1 is refused. [CN] 把自己的域名指向 127.0.0.1 的网页会被拒绝。
    @Test
    fun onlyTheLoopbackNamesAndTheAppsNamesAreAnswered() {
        val s = CYLLocalServer(allowedHosts = listOf("Api.cyl.test")).also { servers += it }
        s.route("/") { CYLLocalResponse("ok") }
        s.start()
        fun status(host: String?): String {
            val line = if (host == null) "" else "Host: $host\r\n"
            return raw(s.port, "GET / HTTP/1.1\r\n${line}Connection: close\r\n\r\n".toByteArray()).substringAfter(' ').take(3)
        }
        for (host in listOf("127.0.0.1", "127.0.0.1:${s.port}", "LocalHost:80", "[::1]", "[::1]:${s.port}", "api.cyl.test:9")) assertEquals(host, "200", status(host))
        for (host in listOf("other.example", "other.example:${s.port}", "api.cyl.test.other.example", "[::2]", "", null)) assertEquals("$host", "403", status(host))
    }

    @Test
    fun anEmptyTokenIsRefused() {
        assertTrue(runCatching { CYLLocalServer("") }.exceptionOrNull() is IllegalArgumentException)
    }

    @Test
    fun handlersRunAtMostMaxConnectionsAtOnce() {
        // [EN] Ktor (2026-12-18): the pool bound is kept: 6 slow requests, 2 slots, never more than 2 handlers at once, all answered.
        // [CN] Ktor（2026-12-18）：保留线程池上限：6 个慢请求、2 个槽位，同时运行的处理器不超过 2 个，且全部得到应答。
        val s = CYLLocalServer(maxConnections = 2).also { servers += it }
        val running = java.util.concurrent.atomic.AtomicInteger()
        val peak = java.util.concurrent.atomic.AtomicInteger()
        s.route("/slow") {
            peak.accumulateAndGet(running.incrementAndGet()) { a, b -> maxOf(a, b) }
            Thread.sleep(150)
            running.decrementAndGet()
            CYLLocalResponse("done")
        }
        s.start()
        // [EN] Results are checked on the test thread: an assertion inside a raw thread would be lost. [CN] 在测试线程中检查结果：原始线程中的断言失败会被吞掉。
        val bodies = java.util.concurrent.ConcurrentLinkedQueue<String>()
        val answers = (1..6).map { Thread { bodies += runCatching { call(s.origin() + "/slow").second }.getOrElse { "error: $it" } }.apply { start() } }
        answers.forEach { it.join(10_000) }
        assertTrue("threads still running", answers.none { it.isAlive })
        assertEquals(List(6) { "done" }, bodies.toList())
        assertEquals(0, running.get())
        assertEquals(6, s.requests.size)
        assertTrue("peak ${peak.get()}", peak.get() in 1..2)
    }

    @Test
    fun headHasNoBody() {
        val s = server()
        s.route("/") { CYLLocalResponse("body") }
        s.start()
        // [EN] A raw socket: HttpURLConnection never reads a body after HEAD, so it could not see one. [CN] 用原始套接字：HttpURLConnection 在 HEAD 后从不读取响应体，看不到多余的内容。
        val answer = raw(s.port, "HEAD / HTTP/1.1\r\nHost: localhost\r\n\r\n".toByteArray())
        assertTrue(answer, answer.startsWith("HTTP/1.1 200"))
        assertTrue(answer, answer.lowercase().contains("content-length: 4"))
        assertEquals(answer, "", answer.substringAfter("\r\n\r\n"))
    }

    @Test
    fun tokenIsCheckedBeforeTheBodyIsRead() {
        // [EN] 1 MB announced, 3 bytes sent: a 403 that arrives anyway proves the body was not waited for. [CN] 声明 1 MB、只发送 3 字节：仍立即收到 403，说明没有等待请求体。
        val s = server(token = "secret")
        s.route("/") { CYLLocalResponse("ok") }
        s.start()
        val answer = raw(s.port, "POST / HTTP/1.1\r\nHost: localhost\r\nContent-Length: 1000000\r\n\r\nabc".toByteArray())
        assertTrue(answer, answer.startsWith("HTTP/1.1 403"))
    }

    @Test
    fun onlyMaxConnectionsBodiesAreReadAtOnce() {
        // [EN] With one permit, a sender that announces a body and stalls holds it: the next request waits until the first connection ends. [CN] 只有一个许可时，声明请求体后停住的发送者占用它：下一个请求等到第一个连接结束。
        val s = CYLLocalServer(null, maxConnections = 1).also { servers += it }
        s.route("/") { CYLLocalResponse("ok") }
        s.start()
        val stalled = Socket("127.0.0.1", s.port)
        stalled.getOutputStream().apply { write("POST / HTTP/1.1\r\nHost: localhost\r\nContent-Length: 100\r\n\r\nabc".toByteArray()); flush() }
        Thread.sleep(300)
        val blocked = Socket("127.0.0.1", s.port).use { socket ->
            socket.soTimeout = 700
            socket.getOutputStream().apply { write("GET / HTTP/1.1\r\nHost: localhost\r\n\r\n".toByteArray()); flush() }
            runCatching { socket.getInputStream().read() }.exceptionOrNull() is java.net.SocketTimeoutException
        }
        assertTrue("the second request must wait while the first holds the permit", blocked)
        stalled.close()
        assertEquals(200, call(s.origin() + "/").first)
    }

    private fun raw(port: Int, request: ByteArray, afterSend: (java.io.OutputStream) -> Unit = {}): String =
        Socket("127.0.0.1", port).use { socket ->
            socket.soTimeout = 3000
            socket.getOutputStream().apply { write(request); flush(); afterSend(this) }
            // [EN] Read until the server closes or goes quiet; keep what arrived. [CN] 读到服务关闭或沉默为止，保留已收到的内容。
            val received = java.io.ByteArrayOutputStream()
            val buffer = ByteArray(4096)
            runCatching { while (true) { val n = socket.getInputStream().read(buffer); if (n < 0) break; received.write(buffer, 0, n) } }
            received.toString("ISO-8859-1")
        }

    @Test
    fun repeatedCookieLinesAreOneListAndOtherHeadersAreJoinedWithAComma() {
        val s = server()
        s.route("/") { CYLLocalResponse("cookie=${it.headers["cookie"]}|x=${it.headers["x-multi"]}") }
        s.start()
        val answer = raw(s.port, "GET / HTTP/1.1\r\nHost: localhost\r\nCookie: a=1\r\nCookie: b=2\r\nX-Multi: p\r\nX-Multi: q\r\nConnection: close\r\n\r\n".toByteArray())
        assertTrue(answer, answer.contains("cookie=a=1; b=2|x=p, q"))
    }

    @Test
    fun chunkedBodyOverTheLimitIs413() {
        // [EN] A chunked body has no Content-Length: the server must count it. [CN] 分块请求体没有 Content-Length：服务必须自己计数。
        val s = server()
        s.route("/") { CYLLocalResponse("ok:${it.body.size}") }
        s.start()
        val head = "POST / HTTP/1.1\r\nHost: localhost\r\nTransfer-Encoding: chunked\r\n\r\n".toByteArray()
        val chunk = ByteArray(1024 * 1024)
        val answer = raw(s.port, head) { out ->
            runCatching { repeat(9) { out.write("100000\r\n".toByteArray()); out.write(chunk); out.write("\r\n".toByteArray()) }; out.write("0\r\n\r\n".toByteArray()); out.flush() }
        }
        assertTrue(answer, answer.startsWith("HTTP/1.1 413"))
        // [EN] A chunked body under the limit still arrives whole. [CN] 未超限的分块请求体仍完整到达。
        val small = raw(s.port, head + "5\r\nhello\r\n0\r\n\r\n".toByteArray())
        assertTrue(small, small.contains("ok:5"))
    }

    @Test
    fun declaredLengthOverTheLimitIs413WithoutABody() {
        val s = server()
        s.route("/") { CYLLocalResponse("ok") }
        s.start()
        val answer = raw(s.port, "POST / HTTP/1.1\r\nHost: localhost\r\nContent-Length: 9000000\r\n\r\n".toByteArray())
        assertTrue(answer, answer.startsWith("HTTP/1.1 413"))
    }

    @Test
    fun malformedRequestLineAnswerIsPinned() {
        val s = server()
        s.route("/") { CYLLocalResponse("ok") }
        s.start()
        val answer = raw(s.port, "GARBAGE\r\n\r\n".toByteArray())
        assertTrue(answer, answer.startsWith("HTTP/1.0 400 Bad Request") && answer.contains("Failed to parse version: GARBAGE"))
        // [EN] The server still answers afterwards. [CN] 之后服务仍可应答。
        assertEquals("ok", call(s.origin() + "/").second)
    }

    @Test
    fun contentTypeHeaderOverridesAndContentLengthIsIgnored() {
        val s = server()
        s.route("/") { CYLLocalResponse("{}", contentType = "text/plain", headers = listOf("Content-Type" to "application/json", "Content-Length" to "999")) }
        s.start()
        val r = call(s.origin() + "/")
        assertEquals("application/json", r.third.contentType)
        assertEquals(2, r.third.contentLength)
        assertEquals("{}", r.second)
    }

    @Test
    fun requestLogKeepsTheLast200() {
        val s = server()
        s.route("/") { CYLLocalResponse("ok") }
        s.start()
        repeat(230) { call(s.origin() + "/?n=$it") }
        assertEquals(200, s.requests.size)
        assertEquals("229", s.requests.last().param("n"))
        assertEquals("30", s.requests.first().param("n"))
    }

    @Test
    fun startAsyncGivesThePort() {
        val s = server()
        val latch = java.util.concurrent.CountDownLatch(1)
        var result: Result<Int>? = null
        s.startAsync { result = it; latch.countDown() }
        assertTrue(latch.await(10, java.util.concurrent.TimeUnit.SECONDS))
        assertEquals(s.port, result!!.getOrThrow())
        assertTrue(s.isRunning)
    }

    @Test
    fun stopDoesNotWaitForARunningHandler() {
        val s = server()
        val running = java.util.concurrent.CountDownLatch(1)
        s.route("/sleep") { running.countDown(); Thread.sleep(5_000); CYLLocalResponse("late") }
        val port = s.start()
        kotlin.concurrent.thread(isDaemon = true) { runCatching { java.net.URL("http://127.0.0.1:$port/sleep").readText() } }
        org.junit.Assert.assertTrue(running.await(3, java.util.concurrent.TimeUnit.SECONDS))
        val before = System.nanoTime()
        s.stop()
        val millis = (System.nanoTime() - before) / 1_000_000
        org.junit.Assert.assertTrue("stop took $millis ms", millis < 600)
    }

    private fun answer(s: CYLLocalServer, path: String, cookie: String? = null): HttpURLConnection =
        (URL(s.origin() + path).openConnection() as HttpURLConnection).apply {
            instanceFollowRedirects = false
            if (cookie != null) setRequestProperty("Cookie", cookie)
            responseCode
        }

    @Test
    fun theTestCookiesLastAMinute() {
        val s = server()
        CYLLocalServerExampleRoutes.addTo(s)
        s.start()
        for ((path, cookie) in listOf("/cookie" to "cylLocal=1", "/sso/start" to "sid=chain", "/sso/hop" to "hop=chain")) {
            assertEquals("$cookie; Path=/; Max-Age=60", answer(s, path).getHeaderField("Set-Cookie"))
        }
    }

    // [EN] An app without the example pages gets the values as text, not a 404. [CN] 没有示例页面的应用得到文本形式的值，而不是 404。
    @Test
    fun theSignOnChainEndsInTextWithoutItsPage() {
        val s = server()
        CYLLocalServerExampleRoutes.addTo(s)
        s.start()
        val alone = answer(s, "/sso/final?start=a&hop=b", "sid=chain; hop=chain")
        assertEquals(200, alone.responseCode)
        assertEquals("start: a\nhop: b\nfinal: sid=chain; hop=chain", alone.inputStream.bufferedReader().readText())
        s.assetRoute("/web/", { java.io.ByteArrayInputStream(it.toByteArray()) }, root = "web")
        assertEquals(302, answer(s, "/sso/final?start=a&hop=b").responseCode)
    }
}
