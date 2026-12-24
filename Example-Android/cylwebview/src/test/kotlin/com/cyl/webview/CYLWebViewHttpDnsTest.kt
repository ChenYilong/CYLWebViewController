package com.cyl.webview

import com.chenyilong.cyllocalproxy.CYLLocalProxy
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * [EN] `CYLWebViewHttpDns` without a WebView: off by default; the proxy runs only when enabled and the WebView accepts the override.
 * [CN] 不涉及 WebView 的 `CYLWebViewHttpDns`：默认关闭；仅在启用且 WebView 接受代理覆盖时代理才运行。
 */
class CYLWebViewHttpDnsTest {
    private var applied: CYLLocalProxy? = null
    private var cleared = 0

    private fun hooks(accepts: Boolean) {
        CYLWebViewHttpDns.applyToWebViews = { applied = it; accepts }
        CYLWebViewHttpDns.clearFromWebViews = { cleared++ }
    }

    @After
    fun tearDown() {
        CYLWebViewHttpDns.disable()
        CYLWebViewHttpDns.fallbackToSystemDns = true
    }

    @Test
    fun fallbackToSystemDnsIsOnByDefault() {
        hooks(true)
        assertTrue(CYLWebViewHttpDns.fallbackToSystemDns)
        CYLWebViewHttpDns.enable()
        assertTrue(applied!!.fallbackToSystemDns)
    }

    @Test
    fun fallbackOffReachesTheRunningProxyAndALaterOne() {
        hooks(true)
        CYLWebViewHttpDns.enable()
        val running = applied!!
        CYLWebViewHttpDns.fallbackToSystemDns = false
        assertFalse(running.fallbackToSystemDns)
        CYLWebViewHttpDns.disable()
        assertFalse(CYLWebViewHttpDns.fallbackToSystemDns)
        CYLWebViewHttpDns.enable()
        assertFalse(applied!!.fallbackToSystemDns)
        assertTrue(applied !== running)
    }

    // [EN] 0 would remove the limit and a negative one fail every page: both are refused and the old value stays. [CN] 0 会取消时限，负数会让每个页面失败：两者都拒绝，原值保持不变。
    @Test
    fun aConnectLimitBelowOneMillisecondIsRefused() {
        hooks(accepts = true)
        assertTrue(CYLWebViewHttpDns.enable())
        CYLWebViewHttpDns.connectTimeoutMillis = 3000
        for (value in listOf(0, -1, Int.MIN_VALUE)) {
            org.junit.Assert.assertThrows(IllegalArgumentException::class.java) { CYLWebViewHttpDns.connectTimeoutMillis = value }
            assertEquals(3000, CYLWebViewHttpDns.connectTimeoutMillis)
            assertEquals(3000, applied!!.connectTimeoutMillis)
        }
        CYLWebViewHttpDns.connectTimeoutMillis = 1
        assertEquals(1, applied!!.connectTimeoutMillis)
    }

    // [EN] The limit counts for every address, so it is 10 s unless the app sets another. [CN] 时限作用于所有地址，因此除非 App 另设，否则为 10 秒。
    @Test
    fun theConnectLimitIsTenSecondsUnlessTheAppSetsIt() {
        hooks(accepts = true)
        assertTrue(CYLWebViewHttpDns.enable())
        assertEquals(10000, applied!!.connectTimeoutMillis)
        CYLWebViewHttpDns.fallbackToSystemDns = false
        assertEquals(10000, applied!!.connectTimeoutMillis)
        CYLWebViewHttpDns.connectTimeoutMillis = 3000
        assertEquals(3000, applied!!.connectTimeoutMillis)
        CYLWebViewHttpDns.connectTimeoutMillis = null
        assertEquals(10000, applied!!.connectTimeoutMillis)
    }

    @Test
    fun isOffUntilEnabled() {
        hooks(true)
        assertFalse(CYLWebViewHttpDns.isEnabled)
        assertNull(applied)
    }

    @Test
    fun enableStartsTheProxyAndRoutesWebViews() {
        hooks(true)
        assertTrue(CYLWebViewHttpDns.enable(mapOf("api.example.com" to "203.0.113.10")))
        assertTrue(CYLWebViewHttpDns.isEnabled)
        assertTrue(applied!!.port > 0)
    }

    @Test
    fun enableAgainKeepsTheSameProxy() {
        hooks(true)
        CYLWebViewHttpDns.enable()
        val first = applied
        applied = null
        assertTrue(CYLWebViewHttpDns.enable(mapOf("a.example.com" to "203.0.113.11")))
        assertNull(applied)
        assertTrue(first!!.isRunning)
    }

    @Test
    fun aWebViewWithoutProxyOverrideLeavesNothingRunning() {
        hooks(false)
        assertFalse(CYLWebViewHttpDns.enable())
        assertFalse(CYLWebViewHttpDns.isEnabled)
        assertFalse(applied!!.isRunning)
    }

    @Test
    fun disableClearsTheOverrideAndStopsTheProxy() {
        hooks(true)
        CYLWebViewHttpDns.enable()
        val proxy = applied!!
        CYLWebViewHttpDns.disable()
        assertEquals(1, cleared)
        assertFalse(proxy.isRunning)
        assertFalse(CYLWebViewHttpDns.isEnabled)
    }
}

/**
 * [EN] The failover of an HTTPDNS answer with several A records, through the real proxy on loopback and a real server (case H of
 *      docs/Example-DNS-Pollution.md, from the HTTPDNSLib idea "the answer has several A records, use the next one when the first fails").
 *      `127.0.0.2` has no listener: on Linux and Windows the connection is refused at once; on macOS (127.0.0.2 is not on lo0 by default) it waits
 *      for the connect timeout, still inside the 20 s read timeout of [get].
 * [CN] 有多条 A 记录的 HTTPDNS 答案的失败切换，经真实的回环代理与真实服务（docs/Example-DNS-Pollution.md 的用例 H，来自 HTTPDNSLib 的思路
 *      “答案有多条 A 记录，第一条失败就用下一条”）。`127.0.0.2` 上没有监听：Linux 与 Windows 上连接立即被拒绝；macOS 默认 lo0 上没有
 *      127.0.0.2，会等到连接超时，仍在 [get] 的 20 秒读取超时之内。
 */
class CYLWebViewHttpDnsFailoverTest {
    private val server = java.net.ServerSocket(0, 5, java.net.InetAddress.getByName("127.0.0.1"))
    private var proxyPort = 0

    @org.junit.Before
    fun setUp() {
        Thread {
            while (!server.isClosed) {
                val client = try { server.accept() } catch (e: java.io.IOException) { return@Thread }
                client.getInputStream().read(ByteArray(4096))
                client.getOutputStream().write("HTTP/1.1 200 OK\r\nContent-Length: 5\r\nConnection: close\r\n\r\nhello".toByteArray())
                client.close()
            }
        }.start()
        CYLWebViewHttpDns.applyToWebViews = { proxyPort = it.port; true }
        CYLWebViewHttpDns.clearFromWebViews = {}
    }

    @After
    fun tearDown() {
        CYLWebViewHttpDns.disable()
        CYLWebViewHttpDns.fallbackToSystemDns = true
        server.close()
    }

    private fun get(host: String = "api.cyl.test"): String {
        java.net.Socket("127.0.0.1", proxyPort).use { socket ->
            socket.soTimeout = 20_000
            val url = "http://$host:${server.localPort}/"
            socket.getOutputStream().write("GET $url HTTP/1.1\r\nHost: $host:${server.localPort}\r\nConnection: close\r\n\r\n".toByteArray())
            return socket.getInputStream().readBytes().toString(Charsets.ISO_8859_1)
        }
    }

    @Test
    fun theNextAddressServesWhenTheFirstIsRefused() {
        CYLWebViewHttpDns.enable()
        CYLWebViewHttpDns.setHostAddresses(mapOf("api.cyl.test" to listOf("127.0.0.2", "127.0.0.1")))
        val response = get()
        assertTrue(response, response.startsWith("HTTP/1.1 200") && response.endsWith("hello"))
    }

    /**
     * [EN] Every mapped address is dead. The proxy then tries the system DNS (`fallbackToSystemDns` is true by default), which has no answer for
     *      `api.cyl.test`, so the proxy answers 502. For a real host the system DNS would be tried and could serve the page.
     * [CN] 所有映射地址都失效。代理随后尝试系统 DNS（`fallbackToSystemDns` 默认为 true），系统 DNS 对 `api.cyl.test` 没有答案，所以代理返回 502。
     *      真实域名则会走系统 DNS，页面可能照常打开。
     */
    @Test
    fun aDeadOnlyAnswerDoesNotServeThePage() {
        CYLWebViewHttpDns.enable()
        CYLWebViewHttpDns.setHostAddresses(mapOf("api.cyl.test" to listOf("127.0.0.2")))
        val response = get()
        assertTrue(response, response.startsWith("HTTP/1.1 502"))
    }

    /** [EN] Before `enable` the call does nothing and is not remembered. [CN] `enable` 之前调用不做任何事，也不会被记住。 */
    @Test
    fun setHostAddressesBeforeEnableIsANoOp() {
        CYLWebViewHttpDns.setHostAddresses(mapOf("api.cyl.test" to listOf("127.0.0.1")))
        assertFalse(CYLWebViewHttpDns.isEnabled)
        CYLWebViewHttpDns.enable()
        val response = get()
        assertTrue(response, response.startsWith("HTTP/1.1 502"))
    }

    /**
     * [EN] Case B of docs/Example-DNS-Pollution.md: `localhost` is mapped to a dead IP (127.0.0.2, refused at once). With the system-DNS fallback
     *      on, the proxy then resolves `localhost` itself and the page is served; with it off the polluted answer fails, as a polluted network would.
     * [CN] docs/Example-DNS-Pollution.md 的用例 B：`localhost` 映射到失效 IP（127.0.0.2，立即被拒绝）。系统 DNS 回退开启时代理会自己解析
     *      `localhost`，页面照常提供；关闭时被污染的答案直接失败，与被污染的网络一致。
     */
    @Test
    fun aDeadAnswerIsHiddenByTheFallbackAndVisibleWithoutIt() {
        // [EN] The test server is on 127.0.0.1: skipped where `localhost` resolves elsewhere first (review of #63). [CN] 测试服务在 127.0.0.1：`localhost` 首先解析到别处的环境跳过（#63 评审）。
        org.junit.Assume.assumeTrue(java.net.InetAddress.getByName("localhost").hostAddress == "127.0.0.1")
        CYLWebViewHttpDns.enable()
        CYLWebViewHttpDns.setHostMappings(mapOf("localhost" to "127.0.0.2"))
        assertTrue(get("localhost").endsWith("hello"))
        CYLWebViewHttpDns.fallbackToSystemDns = false
        assertFalse(get("localhost").endsWith("hello"))
        CYLWebViewHttpDns.fallbackToSystemDns = true
        assertTrue(get("localhost").endsWith("hello"))
    }
}
