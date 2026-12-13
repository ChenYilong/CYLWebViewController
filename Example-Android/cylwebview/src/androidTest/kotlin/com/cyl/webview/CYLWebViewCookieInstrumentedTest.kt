package com.cyl.webview

import android.webkit.CookieManager
import android.webkit.WebView
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] The cookie problems of iOS WKWebView (two cookie stores in two processes: the page's and the app's), asked of a
 *      real Android WebView. On Android the page and the app share one store, `android.webkit.CookieManager`, and the
 *      native `ajax` module reads and writes the same store, so no `document.cookie` hook and no copy step is needed.
 *      Each test is one of the questions.
 * [CN] iOS WKWebView 的 Cookie 问题（页面与 App 分处两个进程、各有一份 Cookie 存储）在真实 Android WebView 上的验证。
 *      Android 上页面与 App 共用一份存储 `android.webkit.CookieManager`，原生 `ajax` 模块读写的也是它，
 *      因此不需要 `document.cookie` hook，也不需要复制步骤。每个测试对应其中一个问题。
 */
@RunWith(AndroidJUnit4::class)
class CYLWebViewCookieInstrumentedTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val cookies: CookieManager get() = CookieManager.getInstance()
    private lateinit var server: ServerSocket
    private var webView: CYLWebView? = null
    private var pageFinished = CountDownLatch(1)

    private val origin: String get() = "http://127.0.0.1:${server.localPort}"

    @Before
    fun setUp() {
        server = ServerSocket(0, 16, InetAddress.getByName("127.0.0.1"))
        thread(isDaemon = true) {
            while (!server.isClosed) {
                val client = try { server.accept() } catch (e: Exception) { break }
                thread(isDaemon = true) { runCatching { client.use { serve(it) } } }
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

    /** [EN] Routes: /page, /session, /persistent, /httponly, /setc, /delc, /cookies. [CN] 路由见左。 */
    private fun serve(client: Socket) {
        val reader = client.getInputStream().bufferedReader()
        val requestLine = reader.readLine() ?: return
        var cookieHeader = ""
        while (true) {
            val line = reader.readLine() ?: break
            if (line.isEmpty()) break
            if (line.startsWith("cookie:", ignoreCase = true)) cookieHeader = line.substring(7).trim()
        }
        val path = requestLine.split(" ").getOrElse(1) { "/" }.substringBefore("?")
        var extraHeaders = ""
        var body = "<html><body>page</body></html>"
        when (path) {
            "/session" -> extraHeaders = "Set-Cookie: cylSession=1; Path=/\r\n"
            "/persistent" -> extraHeaders = "Set-Cookie: cylPersistent=1; Path=/; Max-Age=3600\r\n"
            "/httponly" -> extraHeaders = "Set-Cookie: cylHttpOnly=1; Path=/; HttpOnly\r\n"
            "/setc" -> { extraHeaders = "Set-Cookie: cylNative=1; Path=/\r\n"; body = "set" }
            "/delc" -> { extraHeaders = "Set-Cookie: cylNative=; Path=/; Max-Age=0\r\n"; body = "deleted" }
            "/cookies" -> body = "cookies:$cookieHeader"
        }
        val bytes = body.toByteArray()
        client.getOutputStream().apply {
            write(("HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: ${bytes.size}\r\n" +
                "Cache-Control: no-store\r\nConnection: close\r\n$extraHeaders\r\n").toByteArray())
            write(bytes)
            flush()
        }
    }

    private fun load(path: String, enableAjaxHook: Boolean = false) {
        pageFinished = CountDownLatch(1)
        instrumentation.runOnMainSync {
            val view = webView ?: CYLWebView(instrumentation.targetContext, null, CYLJSBridgeConfig(enableAjaxHook = enableAjaxHook)).also {
                it.settings.javaScriptEnabled = true
                it.webViewClient = object : CYLWebViewClient() {
                    override fun onPageFinished(view: WebView, url: String?) {
                        super.onPageFinished(view, url)
                        pageFinished.countDown()
                    }
                }
                webView = it
            }
            view.loadUrl(origin + path)
        }
        assertTrue("the page $path did not load", pageFinished.await(30, TimeUnit.SECONDS))
    }

    /** [EN] Runs [script] in the page; the result as text. [CN] 在页面中执行 [script]，返回文本结果。 */
    private fun js(script: String): String {
        val done = CountDownLatch(1)
        var value = ""
        instrumentation.runOnMainSync {
            webView?.evaluateJavascript("String($script)") { result ->
                value = result.orEmpty().removeSurrounding("\"")
                done.countDown()
            }
        }
        assertTrue("no answer for $script", done.await(20, TimeUnit.SECONDS))
        return value
    }

    /** [EN] An XMLHttpRequest of the page; its response text. [CN] 页面发出的 XMLHttpRequest，返回响应文本。 */
    private fun xhr(path: String): String {
        js("(function () { window.cylText = ''; var x = new XMLHttpRequest(); x.open('GET', '$path', true);" +
            " x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; }; x.send(); return 1; })()")
        val deadline = System.currentTimeMillis() + 20_000
        while (System.currentTimeMillis() < deadline) {
            val text = js("window.cylText")
            if (text.isNotEmpty()) return text
            Thread.sleep(100)
        }
        return ""
    }

    private fun appCookies(): String = cookies.getCookie(origin).orEmpty()

    // [EN] The `document.cookie` hooks of the iOS core are switched off on Android: there is nothing to copy.
    // [CN] iOS 核心的 `document.cookie` hook 在 Android 上是关闭的：没有需要复制的内容。
    @Test
    fun theCookieHooksOfTheIOSCoreAreOff() {
        load("/page")
        assertEquals("false:false", js("window.CYLJSBridgeConfig.cookieSetHook + ':' + window.CYLJSBridgeConfig.cookieGetHook"))
    }

    // [EN] Problem 1 of the note (page -> app). [CN] 笔记的问题一（页面 → App）。
    @Test
    fun aCookieSetByThePageIsInTheAppStoreAtOnce() {
        load("/page")
        js("document.cookie = 'cylPage=1; path=/'")
        assertTrue(appCookies(), appCookies().contains("cylPage=1"))
    }

    // [EN] Problem 2 of the note (app -> page). [CN] 笔记的问题二（App → 页面）。
    @Test
    fun aCookieSetByTheAppIsSeenByThePageAtOnce() {
        load("/page")
        cookies.setCookie(origin, "cylApp=1; Path=/")
        val seen = js("document.cookie")
        assertTrue(seen, seen.contains("cylApp=1"))
    }

    // [EN] "Session cookies" of the note: shared without an expiry date, and still a session cookie afterwards.
    // [CN] 笔记的“session cookie”：无需过期时间即可共享，之后仍然是 session cookie。
    @Test
    fun aSessionCookieIsSharedAndStaysASessionCookie() {
        load("/session")
        load("/persistent")
        assertTrue(appCookies(), appCookies().contains("cylSession=1") && appCookies().contains("cylPersistent=1"))
        assertTrue(js("document.cookie").contains("cylSession=1"))
        val removed = CountDownLatch(1)
        instrumentation.runOnMainSync { cookies.removeSessionCookies { removed.countDown() } }
        assertTrue(removed.await(10, TimeUnit.SECONDS))
        assertFalse("the session cookie was removed as a session cookie", appCookies().contains("cylSession"))
        assertTrue("the cookie with an expiry date stays", appCookies().contains("cylPersistent=1"))
    }

    // [EN] "When to sync" of the note: a request sent by native code (the `ajax` module) carries the page's cookie, and
    //      the cookie of its response is in `document.cookie` when the request has ended.
    // [CN] 笔记的“什么时候需要同步”：由原生（`ajax` 模块）发送的请求带有页面的 Cookie；请求结束时，响应设置的 Cookie
    //      已经在 `document.cookie` 中。
    @Test
    fun aRequestSentByNativeCodeSharesCookiesWithThePage() {
        load("/page", enableAjaxHook = true)
        js("document.cookie = 'cylPage=1; path=/'")
        val sent = xhr("/cookies")
        assertTrue(sent, sent.startsWith("200:cookies:") && sent.contains("cylPage=1"))
        assertEquals("200:set", xhr("/setc"))
        val seen = js("document.cookie")
        assertTrue(seen, seen.contains("cylNative=1"))
        assertTrue(appCookies(), appCookies().contains("cylNative=1"))
    }

    // [EN] A `Set-Cookie` that deletes, answered to a request native code sent: gone for the page and for the app.
    // [CN] 原生发送的请求收到删除 Cookie 的 `Set-Cookie`：页面与 App 两侧都不再有该 Cookie。
    @Test
    fun aCookieDeletedByAResponseIsGoneOnBothSides() {
        load("/page", enableAjaxHook = true)
        assertEquals("200:set", xhr("/setc"))
        assertTrue(appCookies().contains("cylNative=1"))
        assertEquals("200:deleted", xhr("/delc"))
        assertFalse(js("document.cookie"), js("document.cookie").contains("cylNative"))
        assertFalse(appCookies(), appCookies().contains("cylNative"))
        val next = xhr("/cookies")
        assertFalse(next, next.contains("cylNative"))
    }

    // [EN] An HttpOnly cookie is in the app's store and is sent, and the page's script cannot read it (as in a browser).
    // [CN] HttpOnly Cookie 在 App 的存储中并会被发送，页面脚本读不到（与浏览器一致）。
    @Test
    fun anHttpOnlyCookieIsInTheStoreAndHiddenFromThePage() {
        load("/httponly", enableAjaxHook = true)
        assertTrue(appCookies(), appCookies().contains("cylHttpOnly=1"))
        assertFalse(js("document.cookie").contains("cylHttpOnly"))
        val sent = xhr("/cookies")
        assertTrue(sent, sent.contains("cylHttpOnly=1"))
    }
}
