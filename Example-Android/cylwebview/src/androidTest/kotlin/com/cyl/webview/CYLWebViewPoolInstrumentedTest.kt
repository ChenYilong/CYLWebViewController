package com.cyl.webview

import android.view.View
import android.webkit.WebView
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.net.InetAddress
import java.net.ServerSocket
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread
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
 * [EN] The pool and the container on a real Android WebView: what a web view keeps from its last use, and what happens
 *      when the render process is gone (the "white screen" of iOS).
 * [CN] 真实 Android WebView 上的复用池与容器：WebView 是否残留上一次使用的内容，以及渲染进程退出后的处理（对应 iOS 的“白屏”）。
 */
@RunWith(AndroidJUnit4::class)
class CYLWebViewPoolInstrumentedTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private lateinit var server: ServerSocket
    private val requests = CopyOnWriteArrayList<String>()
    private val origin: String get() = "http://127.0.0.1:${server.localPort}"

    @Before
    fun setUp() {
        server = ServerSocket(0, 16, InetAddress.getByName("127.0.0.1"))
        thread(isDaemon = true) {
            while (!server.isClosed) {
                val client = runCatching { server.accept() }.getOrNull() ?: break
                thread(isDaemon = true) {
                    // [EN] A web view that is destroyed closes its connection; the write then throws, and an exception
                    //      that leaves this thread would end the whole test process.
                    // [CN] WebView 被销毁时会关闭连接，此时写入会抛出异常；异常若离开本线程，整个测试进程会结束。
                    runCatching { client.use {
                        val line = it.getInputStream().bufferedReader().readLine().orEmpty()
                        val path = line.split(" ").getOrElse(1) { "/" }
                        requests.add(path)
                        val body = "<html><body>${path.trim('/')}</body></html>".toByteArray()
                        it.getOutputStream().apply {
                            write(("HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nContent-Length: ${body.size}\r\n" +
                                "Cache-Control: no-store\r\nConnection: close\r\n\r\n").toByteArray())
                            write(body)
                            flush()
                        }
                    } }
                }
            }
        }
        instrumentation.runOnMainSync { CYLWebViewPool.clear() }
    }

    @After
    fun tearDown() {
        instrumentation.runOnMainSync { CYLWebViewPool.clear() }
        server.close()
    }

    private fun <T> onMain(block: () -> T): T {
        var value: T? = null
        instrumentation.runOnMainSync { value = block() }
        @Suppress("UNCHECKED_CAST")
        return value as T
    }

    private fun show(view: View) {
        view.measure(View.MeasureSpec.makeMeasureSpec(1080, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(1920, View.MeasureSpec.EXACTLY))
        view.layout(0, 0, 1080, 1920)
    }

    private fun js(webView: WebView, script: String): String =
        answer(webView, script, 20) ?: throw AssertionError("no answer for $script")

    // [EN] null: no answer in time. A question asked while a navigation commits can get no callback at all (seen on WebView 158
    //      right after `give`, which loads about:blank): whoever waits for a page asks again.
    // [CN] null：超时未应答。在导航提交时发出的问题可能永远收不到回调（在 WebView 158 上 `give` 加载 about:blank 之后出现）：
    //      等待页面的一方需要重新询问。
    private fun answer(webView: WebView, script: String, seconds: Long): String? {
        val done = CountDownLatch(1)
        var value = ""
        instrumentation.runOnMainSync {
            webView.evaluateJavascript("String($script)") { result ->
                value = result.orEmpty().removeSurrounding("\"")
                done.countDown()
            }
        }
        return if (done.await(seconds, TimeUnit.SECONDS)) value else null
    }

    private fun waitUntil(seconds: Int = 30, condition: () -> Boolean): Boolean {
        val deadline = System.currentTimeMillis() + seconds * 1000
        while (System.currentTimeMillis() < deadline) {
            if (condition()) return true
            Thread.sleep(100)
        }
        return condition()
    }

    private fun text(webView: WebView): String? = answer(webView, "document.body ? document.body.innerText : ''", 2)

    private fun load(webView: WebView, path: String) {
        onMain { webView.loadUrl(origin + path) }
        assertTrue("$path did not load: '${text(webView)}'", waitUntil { text(webView) == path.trim('/') })
    }

    // [EN] The collection-view question of the Q&A note: a reused web view must not show or keep the last user's data.
    // [CN] Q&A 笔记中的列表复用问题：被复用的 WebView 不得显示或保留上一个使用者的数据。
    @Test
    fun aWebViewGivenBackComesOutClean() {
        val first = onMain { CYLWebViewPool.take(instrumentation.targetContext).also { show(it) } }
        load(first, "/old")
        load(first, "/old2")
        js(first, "sessionStorage.setItem('k', 'old')")
        onMain {
            first.engine.moduleRegister.registerModule(object : CYLJSBridgeModule {
                override val moduleName = "extra"
                override val methods = emptyMap<String, CYLJSBridgeMethod>()
            })
        }
        assertTrue(onMain { first.canGoBack() })
        assertTrue(onMain { CYLWebViewPool.give(first) })

        val second = onMain { CYLWebViewPool.take(instrumentation.targetContext).also { show(it) } }
        assertSame(first, second)
        assertTrue("the old page is still there: '${text(second)}'", waitUntil { text(second) == "" })
        assertFalse(onMain { "extra" in second.engine.moduleRegister.moduleNames() })
        load(second, "/new")
        assertEquals("null", js(second, "sessionStorage.getItem('k')"))
        assertFalse("the history of the last user is still there", onMain { second.canGoBack() })
    }

    @Test
    fun theAjaxSettingsOfAWebViewGivenBackGoBackToTheConfiguration() {
        val first = onMain { CYLWebViewPool.take(instrumentation.targetContext).also { show(it) } }
        onMain {
            first.engine.ajaxSameSiteHosts = setOf("a.example", "b.example")
            first.engine.ajaxMaxResponseBytes = 1000
        }
        assertTrue(onMain { CYLWebViewPool.give(first) })
        val second = onMain { CYLWebViewPool.take(instrumentation.targetContext).also { show(it) } }
        assertSame(first, second)
        assertEquals(second.engine.config.ajaxSameSiteHosts, onMain { second.engine.ajaxSameSiteHosts })
        assertEquals(second.engine.config.ajaxMaxResponseBytes, onMain { second.engine.ajaxMaxResponseBytes })
        onMain { CYLWebViewPool.give(second) }
    }

    // [EN] A web view whose render process is gone is destroyed when it is given back, and the next one works.
    // [CN] 渲染进程已退出的 WebView 在归还时被销毁，下一个取出的 WebView 可以正常使用。
    @Test
    fun aWebViewWhoseRenderProcessIsGoneIsNotUsedAgain() {
        val first = onMain { CYLWebViewPool.take(instrumentation.targetContext).also { show(it) } }
        load(first, "/before")
        onMain { first.loadUrl("chrome://crash") }
        assertTrue("the render process is still there", waitUntil { onMain { first.isRenderProcessGone } })
        assertFalse(onMain { CYLWebViewPool.give(first) })
        assertEquals(0, onMain { CYLWebViewPool.idleCount })

        val second = onMain { CYLWebViewPool.take(instrumentation.targetContext).also { show(it) } }
        assertNotSame(first, second)
        assertFalse(onMain { second.isRenderProcessGone })
        load(second, "/after")
        onMain { CYLWebViewPool.give(second) }
    }

    // [EN] The white-screen question: the container makes a new web view and loads the page that was shown.
    // [CN] 白屏问题：容器新建 WebView 并重新加载原先显示的页面。
    @Test
    fun theContainerShowsThePageAgainAfterTheRenderProcessIsGone() {
        val container = onMain {
            CYLWebViewContainer(instrumentation.targetContext).also { show(it.createView()) }
        }
        val first = container.webView
        load(first, "/shown")
        onMain { first.loadUrl("chrome://crash") }
        assertTrue("the web view was not made again", waitUntil { onMain { container.renderProcessRebuildCount == 1 } })
        val second = onMain { container.webView }
        assertNotSame(first, second)
        onMain { show(container.contentView) }
        assertTrue("the page did not come back: '${text(second)}'", waitUntil { text(second) == "shown" })
        assertEquals(2, requests.count { it == "/shown" })
        onMain { container.destroy() }
    }
}
