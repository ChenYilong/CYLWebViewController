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
 *      `127.0.0.2` has no listener, so a connection to it is refused at once.
 * [CN] 有多条 A 记录的 HTTPDNS 答案的失败切换，经真实的回环代理与真实服务（docs/Example-DNS-Pollution.md 的用例 H，来自 HTTPDNSLib 的思路
 *      “答案有多条 A 记录，第一条失败就用下一条”）。`127.0.0.2` 上没有监听，连接会立即被拒绝。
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

    @Test
    fun aDeadOnlyAnswerDoesNotServeThePage() {
        CYLWebViewHttpDns.enable()
        CYLWebViewHttpDns.setHostAddresses(mapOf("api.cyl.test" to listOf("127.0.0.2")))
        val response = get()
        assertFalse(response, response.endsWith("hello"))
    }

    /**
     * [EN] Case B of docs/Example-DNS-Pollution.md: `localhost` is mapped to a dead IP (127.0.0.2, refused at once). With the system-DNS fallback
     *      on, the proxy then resolves `localhost` itself and the page is served; with it off the polluted answer fails, as a polluted network would.
     * [CN] docs/Example-DNS-Pollution.md 的用例 B：`localhost` 映射到失效 IP（127.0.0.2，立即被拒绝）。系统 DNS 回退开启时代理会自己解析
     *      `localhost`，页面照常提供；关闭时被污染的答案直接失败，与被污染的网络一致。
     */
    @Test
    fun aDeadAnswerIsHiddenByTheFallbackAndVisibleWithoutIt() {
        CYLWebViewHttpDns.enable()
        CYLWebViewHttpDns.setHostMappings(mapOf("localhost" to "127.0.0.2"))
        assertTrue(get("localhost").endsWith("hello"))
        CYLWebViewHttpDns.fallbackToSystemDns = false
        assertFalse(get("localhost").endsWith("hello"))
        CYLWebViewHttpDns.fallbackToSystemDns = true
        assertTrue(get("localhost").endsWith("hello"))
    }
}
