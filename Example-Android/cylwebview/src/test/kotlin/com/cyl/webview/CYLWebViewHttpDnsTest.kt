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
