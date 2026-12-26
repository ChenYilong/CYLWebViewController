package com.cyl.webview

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.cyl.webview.CYLWebViewTestSupport.onMain
import com.cyl.webview.CYLWebViewTestSupport.waitUntil
import java.util.concurrent.CopyOnWriteArrayList
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] `keepsServerErrorPage` on a real WebView: the server's page for 401, 403 and 404 is a loaded page; everything else shows the error page.
 * [CN] 真实 WebView 上的 `keepsServerErrorPage`：401、403、404 的服务器页面视为加载成功；其余显示错误页。
 */
@RunWith(AndroidJUnit4::class)
class CYLWebViewServerErrorPageInstrumentedTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val failures = CopyOnWriteArrayList<String>()
    private val finished = CopyOnWriteArrayList<String>()
    private val server = CYLTestServer { request ->
        val status = request.path.removePrefix("/").substringBefore("-").toIntOrNull()
        when {
            status == null -> CYLTestResponse("<html><title>ok</title><body>ok</body></html>")
            request.path.endsWith("-empty") -> CYLTestResponse("", "$status Error")
            else -> CYLTestResponse("<html><title>server $status</title><body>page of the server</body></html>", "$status Error")
        }
    }

    @After
    fun tearDown() = server.close()

    private fun container(keeps: Boolean): CYLWebViewContainer = onMain {
        object : CYLWebViewContainer(instrumentation.targetContext) {
            override fun onPageLoadFailed(url: String?, description: String?) {
                super.onPageLoadFailed(url, description)
                failures.add(url.orEmpty().substringAfterLast("/"))
            }

            override fun onPageFinished(url: String?) {
                super.onPageFinished(url)
                finished.add(url.orEmpty().substringAfterLast("/"))
            }
        }.also {
            CYLWebViewTestSupport.show(it.createView())
            it.keepsServerErrorPage = keeps
        }
    }

    private fun load(container: CYLWebViewContainer, path: String) {
        onMain { container.loadPage(server.origin() + "/" + path) }
        assertTrue("$path did not end", waitUntil { path in finished })
    }

    private fun title(container: CYLWebViewContainer) = onMain { container.webView.title.orEmpty() }

    private fun expect(keeps: Boolean, path: String, kept: Boolean) {
        val container = container(keeps)
        load(container, path)
        // [EN] A late error callback would come within this time. [CN] 迟到的错误回调会在这段时间内到达。
        Thread.sleep(500)
        assertEquals("$keeps $path: $failures", !kept, path in failures)
        if (kept) {
            assertEquals("server ${path.substringBefore("-")}", title(container))
            assertTrue(onMain { container.pageLifecycle.currentPage.isFinished && !container.pageLifecycle.currentPage.isFailed })
        }
        onMain { container.destroy() }
    }

    @Test
    fun offA404ShowsTheErrorPage() = expect(false, "404", false)

    @Test
    fun on401And403And404KeepTheServerPage() {
        for (path in listOf("401", "403", "404")) expect(true, path, true)
    }

    @Test
    fun on500And410And404WithoutABodyShowTheErrorPage() {
        for (path in listOf("500", "410", "404-empty")) expect(true, path, false)
    }

    @Test
    fun backOverAKept404IsAnOrdinaryStep() {
        val container = container(true)
        load(container, "first")
        load(container, "404")
        load(container, "third")
        finished.clear()
        onMain { assertTrue(container.goBack()) }
        assertTrue(waitUntil { "404" in finished })
        assertEquals("server 404", title(container))
        finished.clear()
        onMain { assertTrue(container.goBack()) }
        assertTrue(waitUntil { "first" in finished })
        assertTrue("$failures", failures.isEmpty())
        onMain { container.destroy() }
    }
}
