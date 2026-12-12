package com.cyl.webview

import android.content.Context
import android.os.SystemClock
import android.util.Log
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.cyl.webview.CYLWebViewTestSupport.js
import com.cyl.webview.CYLWebViewTestSupport.load
import com.cyl.webview.CYLWebViewTestSupport.onMain
import com.cyl.webview.CYLWebViewTestSupport.show
import com.cyl.webview.CYLWebViewTestSupport.waitUntil
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] The preloading notes on a real Android WebView: the preloader that fills the HTTP cache, what a web view made
 *      ahead of time saves (measured, written to the log), and a container that takes its web view from the pool.
 * [CN] 预加载相关笔记在真实 Android WebView 上的验证：填充 HTTP 缓存的预加载器、提前创建 WebView 节省的时间（实测并写入日志），
 *      以及从复用池取 WebView 的容器。
 */
@RunWith(AndroidJUnit4::class)
class CYLWebViewPreloadInstrumentedTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private lateinit var server: CYLTestServer
    private val a: String get() = server.origin("127.0.0.1")
    private val b: String get() = server.origin("localhost")
    private val made = ArrayList<CYLWebView>()

    @Before
    fun setUp() {
        server = CYLTestServer { request ->
            when (request.path) {
                "/big.js" -> CYLTestResponse("window.cylBig = 1;", headers = listOf("Cache-Control: public, max-age=3600"), contentType = "application/javascript")
                "/pre.html", "/real.html" -> CYLTestResponse("<html><body>${request.path}<script src=\"/big.js\"></script></body></html>")
                // [EN] The same resource URL, asked for by a page of another site. [CN] 同一个资源 URL，由另一个站点的页面请求。
                "/othersite.html" -> CYLTestResponse("<html><body>other<script src=\"$a/big.js\"></script></body></html>")
                else -> CYLTestResponse("<html><body>${request.path.trim('/')}</body></html>")
            }
        }
        onMain {
            CYLWebViewPool.clear()
            CYLWebViewPool.config = CYLJSBridgeConfig()
            // [EN] These tests count the idle web views exactly: no spare made by the core in between (one test turns it on).
            // [CN] 这些测试精确计算空闲 WebView 的数量：不让核心在其间补充（有一个测试会开启它）。
            CYLWebViewPool.refillsWhenIdle = false
        }
    }

    @After
    fun tearDown() {
        onMain {
            CYLWebViewPreloader.discardPrerenderedPages()
            made.forEach { it.destroy() }
            CYLWebViewPool.clear()
            CYLWebViewPool.refillsWhenIdle = true
        }
        server.close()
    }

    private fun count(path: String) = server.requests.count { it.path == path }

    // [EN] "Off-screen prerender": the page is loaded in a hidden web view from the pool; the web view that is handed
    //      out already shows it (its script has run), and the server saw the page once. A page that was not
    //      prerendered gives null; a page that was not taken goes back to the pool.
    // [CN] “离屏预渲染”：页面在取自复用池的隐藏 WebView 中加载；交出的 WebView 已显示该页面（脚本已执行），服务端只收到一次页面请求。
    //      未预渲染的页面返回 null；未被取走的页面回到复用池。
    @Test
    fun aPrerenderedPageIsHandedOutLoaded() {
        val url = "$a/real.html"
        assertTrue(onMain { CYLWebViewPreloader.prerender(instrumentation.targetContext, url) })
        assertFalse("the same page twice", onMain { CYLWebViewPreloader.prerender(instrumentation.targetContext, url) })
        assertTrue("the hidden page did not finish", waitUntil { onMain { CYLWebViewPreloader.hasFinishedPrerendering(url) } })
        assertEquals(null, onMain { CYLWebViewPreloader.takePrerenderedWebView(instrumentation.targetContext, "$a/never.html") })
        val webView = onMain { CYLWebViewPreloader.takePrerenderedWebView(instrumentation.targetContext, url) }!!
        made.add(webView)
        onMain { show(webView) }
        assertEquals("1", js(webView, "window.cylBig"))
        assertEquals(url, js(webView, "location.href"))
        assertEquals("true", js(webView, "!!window.CYLJSBridge"))
        assertEquals(1, count("/real.html"))
        assertEquals("taken once", null, onMain { CYLWebViewPreloader.takePrerenderedWebView(instrumentation.targetContext, url) })
        // [EN] A second page pushes the first out (one page is kept by default); what is not taken is given back.
        // [CN] 第二个页面会挤掉第一个（默认只保留一个）；未被取走的归还复用池。
        assertTrue(onMain { CYLWebViewPreloader.prerender(instrumentation.targetContext, "$a/one.html") })
        assertTrue(onMain { CYLWebViewPreloader.prerender(instrumentation.targetContext, "$a/two.html") })
        assertEquals(null, onMain { CYLWebViewPreloader.takePrerenderedWebView(instrumentation.targetContext, "$a/one.html") })
        val idleBefore = onMain { CYLWebViewPool.idleCount }
        onMain { CYLWebViewPreloader.discardPrerenderedPages() }
        assertEquals(idleBefore + 1, onMain { CYLWebViewPool.idleCount })
        assertEquals(null, onMain { CYLWebViewPreloader.takePrerenderedWebView(instrumentation.targetContext, "$a/two.html") })
    }

    // [EN] "Native preloads for the first H5 page": the preloader page is opened in a hidden web view, which is then
    //      destroyed; the real page of the same site gets the script from the cache (the server sees one request).
    // [CN] “原生为首个 H5 页面预加载”：隐藏的 WebView 打开预加载页后销毁；同站的正式页面从缓存取得脚本（服务端只收到一次请求）。
    @Test
    fun aResourceThePreloaderFetchedIsNotFetchedAgainByTheRealPage() {
        val finished = CountDownLatch(1)
        var loaded = emptyList<String>()
        assertTrue(onMain {
            CYLWebViewPreloader.preload(instrumentation.targetContext, listOf("$a/pre.html", "$a/second.html")) {
                loaded = it
                finished.countDown()
            }
        })
        assertTrue(onMain { CYLWebViewPreloader.isPreloading })
        assertFalse("a second preload starts while one runs", onMain { CYLWebViewPreloader.preload(instrumentation.targetContext, listOf("$a/pre.html")) })
        assertTrue("the preload did not finish", finished.await(40, TimeUnit.SECONDS))
        assertFalse(onMain { CYLWebViewPreloader.isPreloading })
        assertEquals(listOf("$a/pre.html", "$a/second.html"), loaded)
        assertEquals(1, count("/big.js"))

        val view = onMain { CYLWebView(instrumentation.targetContext).also { made.add(it) } }
        load(view, "$a/real.html")
        assertEquals("1", js(view, "window.cylBig"))
        assertEquals("the real page fetched the script again", 1, count("/big.js"))

        // [EN] The note's rule "the preloader page and the real page must be of one site", asked of this WebView: the
        //      same script URL, used by a page of another site. The number is written to the log, not asserted: it is
        //      the WebView's cache policy, not this library's.
        // [CN] 笔记的规则“预加载页与正式页面必须同站”，在本 WebView 上的实测：同一个脚本 URL 被另一个站点的页面使用。
        //      结果写入日志而不作断言：这是 WebView 的缓存策略，不是本库的行为。
        load(view, "$b/othersite.html")
        assertEquals("1", js(view, "window.cylBig"))
        Log.i(TAG, "preload: requests for /big.js after a page of another site used it = ${count("/big.js")} (1 = shared cache, 2 = cache kept per site)")
    }

    // [EN] An empty list (the server's switch is off) does nothing. [CN] 空列表（服务端开关关闭）不做任何事。
    @Test
    fun anEmptyListPreloadsNothing() {
        assertFalse(onMain { CYLWebViewPreloader.preload(instrumentation.targetContext, emptyList()) })
        assertFalse(onMain { CYLWebViewPreloader.isPreloading })
        assertEquals(0, server.requests.size)
    }

    // [EN] What a web view made ahead of time saves. Measured per round: the time to have a web view (made new, or
    //      taken from the pool after `prepare`) and the time until its first page has finished. The numbers go to the
    //      log (tag CYLPoolTiming); only "taking is not slower than making" is asserted, on the medians.
    // [CN] 提前创建 WebView 节省的时间。每轮测量：得到 WebView 的耗时（新建，或在 `prepare` 之后从池中取出）以及其首个页面加载完成的耗时。
    //      数值写入日志（tag 为 CYLPoolTiming）；只对中位数断言“取出不比新建慢”。
    @Test
    fun takingAPreparedWebViewIsNotSlowerThanMakingOne() {
        val context = instrumentation.targetContext
        val makeNew = ArrayList<Long>()
        val takePooled = ArrayList<Long>()
        val pageNew = ArrayList<Long>()
        val pagePooled = ArrayList<Long>()
        for (round in 0 until 5) {
            var start = SystemClock.elapsedRealtime()
            val fresh = onMain { CYLWebView(context).also { show(it) } }
            makeNew.add(SystemClock.elapsedRealtime() - start)
            load(fresh, "$a/new$round")
            pageNew.add(SystemClock.elapsedRealtime() - start)
            onMain { fresh.destroy() }

            // [EN] The idle moment: not part of what the user waits for. [CN] 空闲时刻：不计入用户等待的时间。
            onMain { CYLWebViewPool.prepare(context) }
            Thread.sleep(300)
            start = SystemClock.elapsedRealtime()
            val pooled = onMain { CYLWebViewPool.take(context).also { show(it) } }
            takePooled.add(SystemClock.elapsedRealtime() - start)
            load(pooled, "$a/pooled$round")
            pagePooled.add(SystemClock.elapsedRealtime() - start)
            onMain { pooled.destroy() }
        }
        fun median(values: List<Long>) = values.sorted()[values.size / 2]
        Log.i("CYLPoolTiming", "have a web view, ms per round: new=$makeNew pooled=$takePooled; medians new=${median(makeNew)} pooled=${median(takePooled)}")
        Log.i("CYLPoolTiming", "first page finished, ms per round: new=$pageNew pooled=$pagePooled; medians new=${median(pageNew)} pooled=${median(pagePooled)}")
        assertTrue("taking (${median(takePooled)} ms) is slower than making (${median(makeNew)} ms)", median(takePooled) <= median(makeNew))
    }

    // [EN] The core refills the pool: a pooled container that took the last idle web view leaves a spare once the main
    //      thread is idle, without a `prepare` call, and the next pooled container gets it.
    // [CN] 核心补充复用池：使用复用池的容器取走最后一个空闲 WebView 后，主线程空闲时会留下一个备用 WebView，无需调用 `prepare`；
    //      下一个使用复用池的容器拿到它。
    @Test
    fun aPooledContainerLeavesASpareWithoutPrepare() {
        onMain { CYLWebViewPool.refillsWhenIdle = true }
        assertEquals(0, onMain { CYLWebViewPool.idleCount })
        val first = onMain { PooledContainer(themed()).also { show(it.createView()) } }
        assertTrue("no spare was made", waitUntil { onMain { CYLWebViewPool.idleCount } == 1 })
        val second = onMain { PooledContainer(themed()).also { show(it.createView()) } }
        assertNotSame(onMain { first.webView }, onMain { second.webView })
        assertTrue("no spare was made again", waitUntil { onMain { CYLWebViewPool.idleCount } == 1 })
        onMain {
            first.destroy()
            second.destroy()
        }
    }

    private open inner class PooledContainer(context: Context) : CYLWebViewContainer(context) {
        override val usesWebViewPool: Boolean get() = true
    }

    private fun themed(): Context = instrumentation.targetContext

    // [EN] What the demo's pool page does, checked instead of read from its log: the container takes the prepared web
    //      view, gives it back when it is destroyed, and the next container gets the same one without the last page.
    // [CN] demo 复用池页面的行为，改为自动检查而不是读日志：容器取出提前创建的 WebView，销毁时归还，下一个容器拿到同一个且不带上一个页面。
    @Test
    fun aContainerTakesItsWebViewFromThePoolAndGivesItBack() {
        onMain { CYLWebViewPool.prepare(instrumentation.targetContext) }
        assertEquals(1, onMain { CYLWebViewPool.idleCount })
        val first = onMain { PooledContainer(themed()).also { show(it.createView()) } }
        val pooled = onMain { first.webView }
        assertEquals(0, onMain { CYLWebViewPool.idleCount })
        load(pooled, "$a/one")
        load(pooled, "$a/two")
        assertTrue(onMain { pooled.canGoBack() })
        onMain { first.destroy() }
        assertEquals(1, onMain { CYLWebViewPool.idleCount })

        val second = onMain { PooledContainer(themed()).also { show(it.createView()) } }
        assertSame(pooled, onMain { second.webView })
        assertTrue(waitUntil { js(pooled, "location.href") == "about:blank" })
        load(pooled, "$a/three")
        assertFalse("the history of the last container is still there", onMain { pooled.canGoBack() })

        // [EN] Other origin rules than the pool's: a web view of its own, the pool is left alone.
        // [CN] 来源规则与复用池不同：使用自己新建的 WebView，不动复用池。
        onMain { second.destroy() }
        assertEquals(1, onMain { CYLWebViewPool.idleCount })
        val scoped = onMain {
            object : PooledContainer(themed()) {
                override fun createBridgeConfig() = CYLJSBridgeConfig(setOf("https://example.com"))
            }.also { show(it.createView()) }
        }
        assertNotSame(pooled, onMain { scoped.webView })
        assertEquals(1, onMain { CYLWebViewPool.idleCount })
        onMain { scoped.destroy() }
        assertEquals(1, onMain { CYLWebViewPool.idleCount })
    }

    private open inner class PrerenderContainer(context: Context) : CYLWebViewContainer(context) {
        val created = ArrayList<CYLWebView>()
        val started = ArrayList<String?>()
        val finished = ArrayList<String?>()
        override val usesPrerenderedPages: Boolean get() = true
        override fun onWebViewCreated(webView: CYLWebView) {
            created.add(webView)
        }
        override fun onPageStarted(url: String?) {
            super.onPageStarted(url)
            started.add(url)
        }
        override fun onPageFinished(url: String?) {
            super.onPageFinished(url)
            finished.add(url)
        }
    }

    // [EN] What the Flutter and React Native packages use: a container with `usesPrerenderedPages` that is asked to
    //      load a prerendered address shows the hidden web view (the server saw the page once), `onWebViewCreated`
    //      ran for it, the load events are reported, and the web view goes back to the pool when the container is
    //      destroyed. An address that was not prerendered is loaded the normal way.
    // [CN] Flutter 与 React Native 包所用的能力：开启 `usesPrerenderedPages` 的容器在加载已预渲染的地址时直接显示那个隐藏的 WebView
    //      （服务端只收到一次页面请求），并为它调用 `onWebViewCreated`、补报加载事件；容器销毁时该 WebView 归还复用池。
    //      未预渲染的地址按普通方式加载。
    @Test
    fun aContainerShowsThePrerenderedPageWithoutASecondRequest() {
        val url = "$a/real.html"
        assertTrue(onMain { CYLWebViewPreloader.prerender(instrumentation.targetContext, url) })
        assertTrue("the hidden page did not finish", waitUntil { onMain { CYLWebViewPreloader.hasFinishedPrerendering(url) } })
        val container = onMain { PrerenderContainer(themed()).also { show(it.createView()) } }
        val own = onMain { container.webView }
        assertEquals(listOf(own), container.created)
        onMain { container.loadPage(url) }
        val shown = onMain { container.webView }
        assertNotSame(own, shown)
        assertEquals("onWebViewCreated did not run for the prerendered web view", listOf(own, shown), container.created)
        assertEquals(url, js(shown, "location.href"))
        assertEquals("1", js(shown, "window.cylBig"))
        assertEquals("true", js(shown, "!!window.CYLJSBridge"))
        assertTrue("the web view is not in the container", onMain { shown.parent != null && own.parent == null })
        assertEquals(listOf<String?>(url), container.started)
        assertEquals(listOf<String?>(url), container.finished)
        Thread.sleep(500)
        assertEquals("the page was requested again", 1, count("/real.html"))
        assertEquals(null, onMain { CYLWebViewPreloader.takePrerenderedWebView(instrumentation.targetContext, url) })

        // [EN] Not prerendered: the web view stays and loads the page itself. [CN] 未预渲染：WebView 不变，自己加载页面。
        onMain { container.loadPage("$a/plain.html") }
        assertTrue(waitUntil { js(shown, "location.href") == "$a/plain.html" })
        assertSame(shown, onMain { container.webView })
        assertEquals(1, count("/plain.html"))
        assertEquals(2, container.created.size)

        val idleBefore = onMain { CYLWebViewPool.idleCount }
        onMain { container.destroy() }
        assertEquals("the prerendered web view did not go back to the pool", idleBefore + 1, onMain { CYLWebViewPool.idleCount })

        // [EN] Other origin rules than the pool's: the prerendered web view (made with the pool's rules) is not shown;
        //      the container keeps its own web view and loads the page itself. The hidden page stays with the preloader.
        // [CN] 来源规则与复用池不同：不显示预渲染的 WebView（它按复用池的规则创建）；容器保留自己的 WebView 并自行加载页面。隐藏页面仍留在预加载器中。
        val other = "$a/pre.html"
        assertTrue(onMain { CYLWebViewPreloader.prerender(instrumentation.targetContext, other) })
        assertTrue(waitUntil { onMain { CYLWebViewPreloader.hasFinishedPrerendering(other) } })
        val scoped = onMain {
            object : PrerenderContainer(themed()) {
                override fun createBridgeConfig() = CYLJSBridgeConfig(setOf("https://example.com"))
            }.also { show(it.createView()) }
        }
        val scopedOwn = onMain { scoped.webView }
        onMain { scoped.loadPage(other) }
        assertSame(scopedOwn, onMain { scoped.webView })
        assertTrue(waitUntil { js(scopedOwn, "location.href") == other })
        assertEquals("the page is loaded by the container itself", 2, count("/pre.html"))
        assertTrue("the hidden page was taken", onMain { CYLWebViewPreloader.hasFinishedPrerendering(other) })
        onMain { scoped.destroy() }
    }

    // [EN] A pooled web view whose Ajax hook was turned on by its user comes out with the pool's setting again.
    // [CN] 使用者打开过 Ajax hook 的池中 WebView，再次取出时恢复为复用池的设置。
    @Test
    fun aPooledWebViewGetsThePoolsAjaxHookSettingBack() {
        val view = onMain { CYLWebViewPool.take(instrumentation.targetContext) }
        onMain { view.engine.isAjaxHookEnabled = true }
        assertTrue(onMain { "ajax" in view.engine.moduleRegister.moduleNames() })
        assertTrue(onMain { CYLWebViewPool.give(view) })
        val again = onMain { CYLWebViewPool.take(instrumentation.targetContext) }
        assertSame(view, again)
        assertFalse(onMain { again.engine.isAjaxHookEnabled })
        assertFalse(onMain { "ajax" in again.engine.moduleRegister.moduleNames() })
        onMain { CYLWebViewPool.give(again) }
    }

    private companion object {
        const val TAG = "CYLWebViewPreload"
    }
}
