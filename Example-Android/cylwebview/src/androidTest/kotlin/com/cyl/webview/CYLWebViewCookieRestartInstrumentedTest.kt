package com.cyl.webview

import android.os.Process
import android.util.Log
import android.webkit.CookieManager
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.cyl.webview.CYLWebViewTestSupport.js
import com.cyl.webview.CYLWebViewTestSupport.load
import com.cyl.webview.CYLWebViewTestSupport.onMain
import com.cyl.webview.CYLWebViewTestSupport.result
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] A cookie the native `ajax` module received is on disk at once (`CookieManager.flush()` in
 *      `CYLJSBridgeWebKitCookieStore`): it is still there after the process was killed without any shutdown.
 *      Two processes are needed, so the tests run only when asked for by name
 *      (`scripts/android-cookie-restart-test.sh`: `-e cylPhase write`, then `-e cylPhase read`); in the normal test run
 *      all are skipped. The same for the preloader: `preload`, then `afterPreload` in a new process. The write phase ends by killing its own process, which the test runner reports as a crash:
 *      that is the point of it.
 * [CN] 原生 `ajax` 模块收到的 Cookie 会立即落盘（`CYLJSBridgeWebKitCookieStore` 中的 `CookieManager.flush()`）：进程在没有任何收尾的情况下
 *      被杀死后它仍然存在。需要两个进程，因此这两个测试只在按名称指定时运行（`scripts/android-cookie-restart-test.sh`：
 *      先 `-e cylPhase write`，再 `-e cylPhase read`）；常规测试中全部跳过。预加载器同理：先 `preload`，再在新进程中 `afterPreload`。写入阶段以杀死自身进程结束，测试运行器会报告为崩溃：
 *      这正是测试的目的。
 */
@RunWith(AndroidJUnit4::class)
class CYLWebViewCookieRestartInstrumentedTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val phase: String? get() = InstrumentationRegistry.getArguments().getString("cylPhase")
    private val cookies: CookieManager get() = CookieManager.getInstance()

    @Test
    fun phaseWrite_aCookieOfANativeRequestIsWrittenAndTheProcessIsKilled() {
        assumeTrue(phase == "write")
        val server = CYLTestServer { request ->
            when (request.path) {
                "/setp" -> CYLTestResponse("set", headers = listOf("Set-Cookie: cylDurable=1; Path=/; Max-Age=3600"), contentType = "text/plain")
                else -> CYLTestResponse("<html><body>page</body></html>")
            }
        }
        val removed = CountDownLatch(1)
        instrumentation.runOnMainSync { cookies.removeAllCookies { removed.countDown() } }
        assertTrue(removed.await(10, TimeUnit.SECONDS))
        cookies.flush()
        val view = onMain { CYLWebView(instrumentation.targetContext, null, CYLJSBridgeConfig(enableAjaxHook = true)) }
        load(view, server.origin() + "/page")
        js(view, "(function () { var x = new XMLHttpRequest(); x.open('GET', '/setp', true);" +
            " x.onloadend = function () { window.cylSet = x.status + ':' + x.responseText; }; x.send(); return 1; })()")
        assertEquals("200:set", result(view, "cylSet"))
        assertTrue(cookies.getCookie(ORIGIN).orEmpty().contains("cylDurable=1"))
        // [EN] The control: set after the module's flush and never flushed. [CN] 对照：在模块 flush 之后设置，且从未 flush。
        cookies.setCookie(ORIGIN, "cylNotFlushed=1; Path=/; Max-Age=3600")
        Log.i(TAG, "write phase done, killing the process: " + cookies.getCookie(ORIGIN))
        Process.killProcess(Process.myPid())
    }

    @Test
    fun phaseRead_theCookieIsThereInANewProcess() {
        assumeTrue(phase == "read")
        val stored = cookies.getCookie(ORIGIN).orEmpty()
        Log.i(TAG, "read phase, cookies of the new process: '$stored' (control cylNotFlushed present: ${stored.contains("cylNotFlushed")})")
        assertTrue("the cookie of the native request is gone after the restart: '$stored'", stored.contains("cylDurable=1"))
    }

    private fun preloadServer() = CYLTestServer(PRELOAD_PORT) { request ->
        when (request.path) {
            "/big.js" -> CYLTestResponse("window.cylBig = 1;", headers = listOf("Cache-Control: public, max-age=3600"), contentType = "application/javascript")
            "/othersite.html" -> CYLTestResponse("<html><body>other<script src=\"http://127.0.0.1:$PRELOAD_PORT/big.js\"></script></body></html>")
            else -> CYLTestResponse("<html><body>${request.path}<script src=\"/big.js\"></script></body></html>")
        }
    }

    // [EN] The preloader in one process, the real page in the next: what the real page gets can only come from the
    //      HTTP cache on disk (inside one process the renderer's memory cache could answer too).
    // [CN] 预加载器在一个进程中运行，正式页面在下一个进程中打开：正式页面拿到的内容只可能来自磁盘上的 HTTP 缓存
    //      （在同一进程内，渲染进程的内存缓存也可能应答）。
    @Test
    fun phasePreload_thePreloaderFetchesTheScript() {
        assumeTrue(phase == "preload")
        val server = preloadServer()
        val cleared = onMain { android.webkit.WebView(instrumentation.targetContext).also { it.clearCache(true) } }
        onMain { cleared.destroy() }
        val finished = CountDownLatch(1)
        onMain { CYLWebViewPreloader.preload(instrumentation.targetContext, listOf(server.origin() + "/pre.html")) { finished.countDown() } }
        assertTrue(finished.await(40, TimeUnit.SECONDS))
        assertEquals(1, server.requests.count { it.path == "/big.js" })
        // [EN] The cache writes its entry on its own thread. [CN] 缓存在自己的线程写入条目。
        Thread.sleep(3000)
        server.close()
    }

    @Test
    fun phaseAfterPreload_theRealPageGetsTheScriptFromTheCache() {
        assumeTrue(phase == "afterPreload")
        val server = preloadServer()
        val view = onMain { CYLWebView(instrumentation.targetContext) }
        // [EN] First a page of another site that uses the same script URL: the number is recorded, not asserted.
        // [CN] 先打开另一个站点中使用同一脚本 URL 的页面：结果只记录，不作断言。
        load(view, server.origin("localhost") + "/othersite.html")
        val otherSite = server.requests.count { it.path == "/big.js" }
        load(view, server.origin() + "/real.html")
        val total = server.requests.count { it.path == "/big.js" }
        Log.i(TAG, "after preload, new process: requests for /big.js by a page of another site = $otherSite, by the real page of the same site = ${total - otherSite}")
        assertEquals("1", js(view, "window.cylBig"))
        assertEquals("the real page fetched the script again", 0, total - otherSite)
        onMain { view.destroy() }
        server.close()
    }

    private companion object {
        const val TAG = "CYLCookieRestart"

        // [EN] Cookies do not depend on the port. [CN] Cookie 与端口无关。
        const val ORIGIN = "http://127.0.0.1/"

        // [EN] The same port in both processes: the port is part of a cached URL. [CN] 两个进程使用同一端口：端口是缓存 URL 的一部分。
        const val PRELOAD_PORT = 18473
    }
}
