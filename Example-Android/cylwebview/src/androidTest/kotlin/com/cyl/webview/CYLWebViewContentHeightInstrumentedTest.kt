package com.cyl.webview

import android.view.View
import android.webkit.WebView
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] The content height of a page on a real Android WebView (iOS: observing `scrollView.contentSize`). Android has
 *      no observer for it: `WebView.getContentHeight()` is read when needed, or the page reports its height through
 *      the bridge with a `ResizeObserver`, the recipe that is the same on every platform.
 * [CN] 真实 Android WebView 上的页面内容高度（iOS：观察 `scrollView.contentSize`）。Android 没有对应的观察者：
 *      需要时读取 `WebView.getContentHeight()`，或由页面用 `ResizeObserver` 通过 bridge 上报高度（各平台通用的做法）。
 */
@RunWith(AndroidJUnit4::class)
class CYLWebViewContentHeightInstrumentedTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private var webView: CYLWebView? = null
    private val reported = CopyOnWriteArrayList<Int>()

    private val tallPage = "<html><head><meta name='viewport' content='width=device-width'></head>" +
        "<body style='margin:0'><div style='height:3000px'>tall</div></body></html>"

    @After
    fun tearDown() {
        instrumentation.runOnMainSync { webView?.destroy() }
        webView = null
    }

    private fun load(html: String) {
        val finished = CountDownLatch(1)
        instrumentation.runOnMainSync {
            val view = CYLWebView(instrumentation.targetContext)
            view.settings.javaScriptEnabled = true
            view.webViewClient = object : CYLWebViewClient() {
                override fun onPageFinished(view: WebView, url: String?) {
                    super.onPageFinished(view, url)
                    finished.countDown()
                }
            }
            view.engine.moduleRegister.registerModule(object : CYLJSBridgeModule {
                override val moduleName = "page"
                override val methods = mapOf(
                    "height" to CYLJSBridgeMethod { params, _ -> params?.optInt("height")?.let { reported.add(it) } },
                )
            })
            // [EN] No window in this test: the view is given a size by hand. [CN] 本测试没有 window：手动给视图一个尺寸。
            view.measure(View.MeasureSpec.makeMeasureSpec(1080, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(1920, View.MeasureSpec.EXACTLY))
            view.layout(0, 0, 1080, 1920)
            webView = view
            view.loadDataWithBaseURL("https://example.invalid/", html, "text/html", "utf-8", null)
        }
        assertTrue("the page did not load", finished.await(30, TimeUnit.SECONDS))
    }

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

    /** [EN] `WebView.getContentHeight()`: CSS pixels, read on the main thread. [CN] `WebView.getContentHeight()`：CSS 像素，在主线程读取。 */
    private fun contentHeight(): Int {
        var height = 0
        instrumentation.runOnMainSync { height = webView?.contentHeight ?: 0 }
        return height
    }

    private fun waitUntil(seconds: Int = 20, condition: () -> Boolean): Boolean {
        val deadline = System.currentTimeMillis() + seconds * 1000
        while (System.currentTimeMillis() < deadline) {
            if (condition()) return true
            Thread.sleep(100)
        }
        return condition()
    }

    private val grow = "(function () { var d = document.createElement('div'); d.style.height = '2000px'; document.body.appendChild(d); return 1; })()"

    // [EN] The native way: `contentHeight` follows the page and agrees with the script. [CN] 原生方式：`contentHeight` 跟随页面变化，并与脚本一致。
    @Test
    fun contentHeightFollowsThePage() {
        load(tallPage)
        assertTrue("contentHeight is ${contentHeight()}", waitUntil { contentHeight() == 3000 })
        assertEquals("3000", js("document.documentElement.scrollHeight"))
        js(grow)
        assertTrue("contentHeight is ${contentHeight()}", waitUntil { contentHeight() == 5000 })
        assertEquals("5000", js("document.documentElement.scrollHeight"))
    }

    // [EN] The recipe for every platform: a `ResizeObserver` in the page calls a module with the new height.
    // [CN] 各平台通用的做法：页面中的 `ResizeObserver` 把新高度交给一个模块。
    @Test
    fun thePageReportsItsHeightThroughTheBridge() {
        load(tallPage)
        js("(function () { new ResizeObserver(function () {" +
            " window.CYLJSBridge.call('page', 'height', { height: document.documentElement.scrollHeight });" +
            " }).observe(document.documentElement); return 1; })()")
        assertTrue("reported $reported", waitUntil { reported.lastOrNull() == 3000 })
        js(grow)
        assertTrue("reported $reported", waitUntil { reported.lastOrNull() == 5000 })
    }

    // [EN] As on iOS: what an iframe's own document adds is not part of the page's height.
    // [CN] 与 iOS 相同：iframe 自身文档增加的内容不计入页面高度。
    @Test
    fun theContentOfAnIframeIsNotInThePageHeight() {
        load("<html><head><meta name='viewport' content='width=device-width'></head><body style='margin:0'>" +
            "<iframe id='f' srcdoc='<body>inner</body>' style='display:block;border:0;width:300px;height:200px'></iframe></body></html>")
        assertTrue("contentHeight is ${contentHeight()}", waitUntil { contentHeight() >= 200 })
        val before = contentHeight()
        js("(function () { var doc = document.getElementById('f').contentDocument; var d = doc.createElement('div');" +
            " d.style.height = '4000px'; doc.body.appendChild(d); return 1; })()")
        Thread.sleep(1000)
        assertEquals(before, contentHeight())
        // [EN] The page is shorter than the view, so both values are the height of the view in CSS pixels; the native
        //      one is rounded another way (733 against 732 on the test device).
        // [CN] 页面比视图矮，两个值都是视图高度（CSS 像素）；原生值的取整方式不同（测试设备上为 733 与 732）。
        assertTrue(kotlin.math.abs(before - js("document.documentElement.scrollHeight").toInt()) <= 1)
        assertTrue(js("document.getElementById('f').contentDocument.documentElement.scrollHeight").toInt() >= 4000)
    }
}
