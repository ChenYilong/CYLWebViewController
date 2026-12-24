package com.cyl.webview

import android.os.Looper
import android.webkit.CookieManager
import android.webkit.PermissionRequest
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.cyl.webview.CYLWebViewTestSupport.js
import com.cyl.webview.CYLWebViewTestSupport.load
import com.cyl.webview.CYLWebViewTestSupport.onMain
import com.cyl.webview.CYLWebViewTestSupport.result
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] The native `ajax` module driven by a page of a real Android WebView (the JVM tests drive it with messages):
 *      POST, `fetch`, a synchronous request, a redirect chain over two hosts with the cookies of each, the switch that
 *      turns the hook on and off while the app runs, the engine's switch to the main thread, and a page that asks for
 *      the microphone.
 * [CN] 由真实 Android WebView 中的页面驱动原生 `ajax` 模块（JVM 测试用消息驱动）：POST、`fetch`、同步请求、跨两个主机且各带 Cookie 的
 *      重定向链、运行期间开关 hook、引擎切换到主线程的方式，以及页面请求麦克风。
 */
@RunWith(AndroidJUnit4::class)
class CYLWebViewAjaxPageInstrumentedTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val cookies: CookieManager get() = CookieManager.getInstance()
    private lateinit var server: CYLTestServer
    private var webView: CYLWebView? = null

    // [EN] Two hosts on one server: A is 127.0.0.1, B is localhost. [CN] 同一服务上的两个主机：A 为 127.0.0.1，B 为 localhost。
    private val a: String get() = server.origin("127.0.0.1")
    private val b: String get() = server.origin("localhost")

    @Before
    fun setUp() {
        server = CYLTestServer { request ->
            val cookie = request.headers["cookie"].orEmpty()
            // [EN] Chromium sends `Accept-Language` with every request of a page; `HttpURLConnection` does not. This is
            //      how the server tells who sent a request.
            // [CN] Chromium 为页面的每个请求带上 `Accept-Language`，`HttpURLConnection` 不带：服务端据此区分请求由谁发出。
            val sender = if (request.headers.containsKey("accept-language")) "webview" else "native"
            when (request.path) {
                "/echo" -> CYLTestResponse("${request.method}|${request.body}|$sender|ct=${request.headers["content-type"].orEmpty()}", contentType = "text/plain")
                "/app/start" -> CYLTestResponse(status = "302 Found", headers = listOf("Set-Cookie: cylA=1; Path=/app", "Location: $b/b/hop"))
                // [EN] Another origin than the page's: the redirect answer needs CORS. [CN] 与页面不同源：重定向应答需要 CORS。
                "/b/hop" -> CYLTestResponse(status = "302 Found", headers = listOf("Set-Cookie: cylB=1; Path=/b", "Location: $a/app/final",
                    "Access-Control-Allow-Origin: $a", "Access-Control-Allow-Credentials: true"))
                // [EN] Back on the page's origin after another one: it needs CORS, with `Origin: null`. [CN] 经其他源后回到页面源：需要 CORS，`Origin` 为 "null"。
                "/app/final" -> CYLTestResponse("final:$cookie", contentType = "text/plain",
                    headers = listOf("Access-Control-Allow-Origin: null", "Access-Control-Allow-Credentials: true"))
                "/other/cookies" -> CYLTestResponse("other:$cookie", contentType = "text/plain")
                else -> CYLTestResponse("<html><body>page</body></html>")
            }
        }
        val removed = CountDownLatch(1)
        instrumentation.runOnMainSync { cookies.removeAllCookies { removed.countDown() } }
        assertTrue(removed.await(10, TimeUnit.SECONDS))
    }

    @After
    fun tearDown() {
        instrumentation.runOnMainSync { webView?.destroy() }
        webView = null
        server.close()
    }

    private fun makeWebView(enableAjaxHook: Boolean): CYLWebView =
        onMain { CYLWebView(instrumentation.targetContext, null, CYLJSBridgeConfig(enableAjaxHook = enableAjaxHook)).also { webView = it } }

    // [EN] An XMLHttpRequest of the page; "status:text" of its answer. [CN] 页面发出的 XMLHttpRequest；返回其应答的 "status:text"。
    private fun xhr(view: CYLWebView, method: String, url: String, body: String? = null, credentials: Boolean = false): String {
        val name = "cylR" + System.nanoTime()
        js(view, "(function () { var x = new XMLHttpRequest(); x.open('$method', '$url', true); x.withCredentials = $credentials;" +
            " x.onloadend = function () { window.$name = x.status + ':' + x.responseText; };" +
            " x.send(${if (body == null) "" else "'$body'"}); return 1; })()")
        return result(view, name)
    }

    // [EN] POST, `fetch` and a synchronous request of a page, each sent by native code with its body.
    // [CN] 页面的 POST、`fetch` 与同步请求，均由原生代码带着 body 发出。
    @Test
    fun aPagesPostFetchAndSynchronousRequestAreSentByNativeCode() {
        val view = makeWebView(enableAjaxHook = true)
        load(view, "$a/page")
        assertEquals("200:POST|a=1|native|ct=application/x-www-form-urlencoded", run {
            val name = "cylPost"
            js(view, "(function () { var x = new XMLHttpRequest(); x.open('POST', '/echo', true);" +
                " x.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');" +
                " x.onloadend = function () { window.$name = x.status + ':' + x.responseText; }; x.send('a=1'); return 1; })()")
            result(view, name)
        })
        js(view, "(function () { fetch('/echo', { method: 'POST', body: 'f=1', headers: { 'Content-Type': 'text/plain' } })" +
            ".then(function (r) { return r.text().then(function (t) { window.cylFetch = r.status + ':' + t; }); })" +
            ".catch(function (e) { window.cylFetch = 'failed:' + e; }); return 1; })()")
        assertEquals("200:POST|f=1|native|ct=text/plain", result(view, "cylFetch"))
        // [EN] The synchronous request runs in a timer of the page: the page waits in `window.prompt`, the app does not.
        // [CN] 同步请求在页面的定时器中执行：页面在 `window.prompt` 中等待，App 不等待。
        js(view, "(function () { setTimeout(function () { try { var x = new XMLHttpRequest(); x.open('POST', '/echo', false); x.send('s=1');" +
            " window.cylSync = x.status + ':' + x.responseText; } catch (e) { window.cylSync = 'failed:' + e; } }, 0); return 1; })()")
        val sync = result(view, "cylSync")
        assertTrue(sync, sync.startsWith("200:POST|s=1|native|"))
        assertEquals(listOf("POST a=1", "POST f=1", "POST s=1"), server.requests.filter { it.path == "/echo" }.map { it.method + " " + it.body })
    }

    // [EN] The login chain of the SSO note on a real WebView: A answers 302 to B, B answers 302 back to A; each answer
    //      sets a cookie. Every hop is sent with the cookies `CookieManager` selects for its URL (host and path), and
    //      every `Set-Cookie` is stored at its hop.
    // [CN] SSO 笔记中的登录链路在真实 WebView 上的重放：A 以 302 跳到 B，B 再以 302 跳回 A，每个应答都设置 Cookie。
    //      每一跳带的是 `CookieManager` 按其 URL（主机与路径）选出的 Cookie，每条 `Set-Cookie` 都在所在的那一跳保存。
    @Test
    fun aRedirectChainOverTwoHostsSendsAndStoresTheCookiesOfEachHop() {
        cookies.setCookie(b, "preB=1; Path=/b")
        cookies.setCookie(b, "elsewhereB=1; Path=/elsewhere")
        val view = makeWebView(enableAjaxHook = true)
        load(view, "$a/page")

        val final = xhr(view, "GET", "/app/start", credentials = true)
        assertTrue(final, final.startsWith("200:final:"))
        assertTrue("the cookie of hop 1 was not sent to its own path: $final", final.contains("cylA=1"))
        assertFalse("a cookie of host B reached host A: $final", final.contains("cylB") || final.contains("preB"))

        val hops = server.requests.filter { it.path in setOf("/app/start", "/b/hop", "/app/final") }
        assertEquals(listOf("/app/start", "/b/hop", "/app/final"), hops.map { it.path })
        assertEquals(listOf("127.0.0.1", "localhost", "127.0.0.1"), hops.map { it.headers["host"].orEmpty().substringBefore(":") })
        assertFalse("every hop is sent by native code", hops.any { it.headers.containsKey("accept-language") })
        // [EN] Hop 2 (host B, path /b): the cookie of that path only. [CN] 第 2 跳（主机 B，路径 /b）：只带该路径的 Cookie。
        assertEquals("preB=1", hops[1].headers["cookie"].orEmpty())

        // [EN] Stored at each hop, in the store the page uses. [CN] 每一跳都已保存，且保存在页面所用的存储中。
        assertTrue(cookies.getCookie("$b/b/x").orEmpty(), cookies.getCookie("$b/b/x").orEmpty().contains("cylB=1"))
        assertFalse(cookies.getCookie("$b/").orEmpty().contains("cylB"))
        assertTrue(cookies.getCookie("$a/app/x").orEmpty().contains("cylA=1"))
        // [EN] Another path of host A does not get the cookie of /app. [CN] 主机 A 的其他路径拿不到 /app 的 Cookie。
        val other = xhr(view, "GET", "/other/cookies")
        assertEquals("200:other:", other)
    }

    // [EN] The switch while the app runs: it holds from the next page on, in both directions.
    // [CN] 运行期间的开关：两个方向都自下一个页面起生效。
    @Test
    fun theAjaxHookIsTurnedOnAndOffWhileTheAppRuns() {
        val view = makeWebView(enableAjaxHook = false)
        load(view, "$a/page")
        assertFalse(onMain { "ajax" in view.engine.moduleRegister.moduleNames() })
        assertTrue(xhr(view, "POST", "/echo", "n=0").startsWith("200:POST|n=0|webview|"))

        onMain { view.engine.isAjaxHookEnabled = true }
        assertTrue(onMain { "ajax" in view.engine.moduleRegister.moduleNames() })
        load(view, "$a/page")
        assertTrue(xhr(view, "POST", "/echo", "n=1").startsWith("200:POST|n=1|native|"))

        onMain { view.engine.isAjaxHookEnabled = false }
        assertFalse(onMain { "ajax" in view.engine.moduleRegister.moduleNames() })
        load(view, "$a/page")
        assertTrue(xhr(view, "POST", "/echo", "n=2").startsWith("200:POST|n=2|webview|"))
    }

    // [EN] The engine's switch to the main thread: from another thread the work is posted to the main looper, on the
    //      main thread it runs inside the call. An event dispatched from a worker thread reaches the page.
    // [CN] 引擎切换到主线程的方式：在其他线程时投递到主线程 Looper，已在主线程时在调用之内执行。工作线程分发的事件可以到达页面。
    @Test
    fun workFromAnotherThreadRunsOnTheMainThreadAndWorkOnTheMainThreadRunsAtOnce() {
        val view = makeWebView(enableAjaxHook = false)
        load(view, "$a/page")
        val main = Looper.getMainLooper().thread

        val ran = CountDownLatch(1)
        var ranOn: Thread? = null
        val caller = thread { view.engine.mainExecutor.execute { ranOn = Thread.currentThread(); ran.countDown() } }
        assertTrue(ran.await(10, TimeUnit.SECONDS))
        assertSame(main, ranOn)
        assertFalse(caller === main)

        val order = CopyOnWriteArrayList<String>()
        onMain {
            view.engine.mainExecutor.execute { order.add("first") }
            order.add("after first")
            view.engine.mainExecutor.execute { order.add("second") }
            order.add("after second")
        }
        assertEquals(listOf("first", "after first", "second", "after second"), order.toList())

        js(view, "(function () { window.cylSeen = ''; window.CYLJSBridge.on('cylEvent', function (data) { window.cylSeen += data.n + ';'; }); return 1; })()")
        thread {
            view.engine.dispatchEvent("cylEvent", JSONObject().put("n", 1))
            view.engine.dispatchEvent("cylEvent", JSONObject().put("n", 2))
        }.join()
        assertTrue(CYLWebViewTestSupport.waitUntil(10) { js(view, "window.cylSeen") == "1;2;" })
    }

    // [EN] The camera / microphone item of the WWDC note: the page asks, the client is asked, and the default answer is
    //      "no" (the page's promise is rejected).
    // [CN] WWDC 笔记中的摄像头 / 麦克风条目：页面发起请求，client 收到询问，默认应答为拒绝（页面的 promise 被拒绝）。
    @Test
    fun aPageThatAsksForTheMicrophoneIsRefusedByDefault() {
        val asked = CopyOnWriteArrayList<String>()
        val view = makeWebView(enableAjaxHook = false)
        onMain {
            view.webChromeClient = object : CYLWebChromeClient() {
                override fun onPermissionRequest(request: PermissionRequest) {
                    asked.addAll(request.resources)
                    super.onPermissionRequest(request)
                }
            }
        }
        load(view, "$a/page")
        js(view, "(function () { if (!navigator.mediaDevices) { window.cylMedia = 'no mediaDevices'; return 0; }" +
            " navigator.mediaDevices.getUserMedia({ audio: true }).then(function () { window.cylMedia = 'granted'; }," +
            " function (e) { window.cylMedia = 'refused:' + e.name; }); return 1; })()")
        val answer = result(view, "cylMedia")
        assertEquals(listOf(PermissionRequest.RESOURCE_AUDIO_CAPTURE), asked.toList())
        assertEquals("refused:NotAllowedError", answer)
    }
}
