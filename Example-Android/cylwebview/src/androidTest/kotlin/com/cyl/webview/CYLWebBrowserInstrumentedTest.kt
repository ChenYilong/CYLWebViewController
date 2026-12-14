package com.cyl.webview

import android.view.ContextThemeWrapper
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] [CYLWebBrowser] on a real WebView: the flat tab bar controls the history through the per-item click action of each reserved
 *      item (`CYLTabBarItem.cyl_tapBlock`), Back and Forward follow `canGoBack` / `canGoForward` (iOS: KVO), New page adds a page
 *      and the page count follows, and a tap on a disabled Back does nothing.
 * [CN] 真实 WebView 上的 [CYLWebBrowser]：扁平 TabBar 通过各保留项自己的点击动作（`CYLTabBarItem.cyl_tapBlock`）控制历史，后退与前进
 *      跟随 `canGoBack` / `canGoForward`（iOS 使用 KVO），新建页面增加一个页面且页面数量随之变化，点击不可用的后退不起作用。
 */
@RunWith(AndroidJUnit4::class)
class CYLWebBrowserInstrumentedTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val server = CYLTestServer { CYLTestResponse("<html><body>${it.path}</body></html>") }
    private lateinit var browser: CYLWebBrowser

    @After
    fun tearDown() {
        instrumentation.runOnMainSync { if (::browser.isInitialized) browser.destroy() }
        server.close()
    }

    private fun create(style: CYLWebNavigationStyle = CYLWebNavigationStyle.TabBar) {
        val context = ContextThemeWrapper(instrumentation.targetContext, androidx.appcompat.R.style.Theme_AppCompat)
        instrumentation.runOnMainSync {
            browser = CYLWebBrowser(context, style)
            browser.createView()
        }
    }

    private fun onMain(block: () -> Unit) = instrumentation.runOnMainSync(block)

    private fun waitUntil(condition: () -> Boolean) {
        val end = System.currentTimeMillis() + 15_000
        var done = false
        while (!done && System.currentTimeMillis() < end) {
            instrumentation.runOnMainSync { done = condition() }
            if (!done) Thread.sleep(100)
        }
        var state = ""
        instrumentation.runOnMainSync { state = "url=${browser.currentPage?.webView?.url} canGoBack=${browser.currentPage?.webView?.canGoBack()} back=${browser.backItem.isEnabled} forward=${browser.forwardItem.isEnabled}" }
        assertTrue("timed out: $state", done)
    }

    private fun tap(item: com.cyl.tabbar.CYLTabBarItem) = onMain { item.cyl_visiableTabButton!!.performClick() }

    private fun url() = browser.currentPage!!.webView.url.orEmpty()

    // [EN] A load that starts before the page finished replaces its history entry (WebView treats it as a redirect), so wait for the end. [CN] 在页面加载结束前开始的加载会替换其历史项（WebView 视为重定向），因此要等到加载结束。
    private fun loaded(suffix: String) = url().endsWith(suffix) && browser.currentPage!!.webView.progress == 100

    @Test
    fun theTabBarControlsTheHistoryAndTheButtonsFollowIt() {
        create()
        onMain { browser.openPage(server.origin() + "/a") }
        waitUntil { loaded("/a") }
        // [EN] One page so far: nothing to go back to. [CN] 目前只有一个页面：没有可后退的历史。
        onMain { assertFalse(browser.backItem.isEnabled); assertFalse(browser.forwardItem.isEnabled) }

        onMain { browser.currentPage!!.webView.loadUrl(server.origin() + "/b") }
        waitUntil { loaded("/b") && browser.backItem.isEnabled }

        tap(browser.backItem)
        waitUntil { loaded("/a") && browser.forwardItem.isEnabled }
        onMain { assertFalse(browser.backItem.isEnabled) }

        tap(browser.forwardItem)
        waitUntil { loaded("/b") && !browser.forwardItem.isEnabled }
        onMain { assertTrue(browser.backItem.isEnabled) }
    }

    @Test
    fun aTapOnADisabledBackDoesNothing() {
        create()
        onMain { browser.openPage(server.origin() + "/a") }
        waitUntil { url().endsWith("/a") }
        onMain { assertFalse(browser.backItem.isEnabled) }
        tap(browser.backItem)
        Thread.sleep(300)
        onMain { assertTrue(browser.currentPage!!.webView.url!!.endsWith("/a")) }
    }

    @Test
    fun newPageAddsAPageAndShowPageSwitches() {
        create()
        // [EN] createView opens the first blank page; openPage in the test adds the second. [CN] createView 打开第一个空白页；测试中的 openPage 添加第二页。
        onMain { browser.openPage(server.origin() + "/a") }
        waitUntil { url().endsWith("/a") }
        val first = browser.pages[0]
        tap(browser.newPageItem)
        onMain {
            assertEquals(3, browser.pages.size)
            assertTrue(browser.currentPage === browser.pages[2])
            browser.showPage(0)
            assertTrue(browser.currentPage === first)
            browser.showPage(99)
            assertTrue(browser.currentPage === first)
        }
    }

    @Test
    fun theSearchBarStyleHasNoBackOrForwardItemOnTheTabBar() {
        create(CYLWebNavigationStyle.SearchBar)
        onMain {
            val items = browser.tabBar.items
            assertFalse(browser.backItem in items)
            assertFalse(browser.forwardItem in items)
            assertTrue(browser.newPageItem in items)
            assertTrue(browser.addressBar.showsBackForwardButtons)
        }
        onMain { browser.destroy() }
        create(CYLWebNavigationStyle.TabBar)
        onMain {
            assertTrue(browser.backItem in browser.tabBar.items)
            assertFalse(browser.addressBar.showsBackForwardButtons)
        }
    }
}
