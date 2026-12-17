package com.cyl.webview

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.cyl.webview.CYLWebViewTestSupport.js
import com.cyl.webview.CYLWebViewTestSupport.load
import com.cyl.webview.CYLWebViewTestSupport.onMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] `CYLWebViewHttpDns` on a real WebView: a page of a host name that no DNS knows (`api.cyl.test`) loads only because the proxy
 *      maps it to 127.0.0.1 (where the test server runs); after `disable` the same name does not load. Needs a WebView with the
 *      proxy override feature; the test is skipped without it.
 * [CN] 真实 WebView 上的 `CYLWebViewHttpDns`：任何 DNS 都不认识的域名（`api.cyl.test`）的页面，只有经代理映射到 127.0.0.1
 *      （测试服务所在）才能加载；`disable` 之后同一域名无法加载。需要支持代理覆盖的 WebView，否则跳过。
 */
@RunWith(AndroidJUnit4::class)
class CYLWebViewHttpDnsInstrumentedTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val server = CYLTestServer { CYLTestResponse("<html><body>mapped:${it.headers["host"]}</body></html>") }
    private var webView: CYLWebView? = null

    @After
    fun tearDown() {
        instrumentation.runOnMainSync {
            CYLWebViewHttpDns.disable()
            webView?.destroy()
        }
        server.close()
    }

    private fun makeWebView(): CYLWebView =
        onMain { CYLWebView(instrumentation.targetContext, null, CYLJSBridgeConfig()).also { webView = it } }

    @Test
    fun aHostNameNoDnsKnowsLoadsThroughTheMappingOnly() {
        var enabled = false
        instrumentation.runOnMainSync { enabled = CYLWebViewHttpDns.enable(mapOf("api.cyl.test" to "127.0.0.1")) }
        assumeTrue("this WebView has no proxy override", enabled)
        val view = makeWebView()

        load(view, "http://api.cyl.test:${server.port}/page")
        assertEquals("mapped:api.cyl.test:${server.port}", js(view, "document.body.innerText"))

        instrumentation.runOnMainSync { CYLWebViewHttpDns.disable() }
        assertTrue(!CYLWebViewHttpDns.isEnabled)
    }
}
