package com.cyl.webview

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * [EN] The decisions of the container's reload, Back and stop that need no Android view.
 * [CN] 容器的刷新、后退与停止中不依赖 Android 视图的判断。
 */
class CYLNavigationRulesTest {
    private val a = "https://a.example/"
    private val b = "https://b.example/"

    // [EN] The state that shows the error page decides, not only the failed address. [CN] 由显示错误页的状态决定，而不只看失败地址。
    @Test
    fun reloadOnAFailedPageIsItsRetryAndDoesNotRetryInsideARetry() {
        assertEquals(CYLReloadPlan.Retry, cylReloadPlan(true, false, a, a, a))
        assertEquals(CYLReloadPlan.DefaultRetry, cylReloadPlan(true, true, a, a, a))
    }

    @Test
    fun reloadWithNothingCommittedLoadsTheAddressThatWasAskedFor() {
        assertEquals(CYLReloadPlan.Reload, cylReloadPlan(false, false, a, b, b))
        assertEquals(CYLReloadPlan.Load(a), cylReloadPlan(false, false, null, a, null))
        assertEquals(CYLReloadPlan.Load(a), cylReloadPlan(false, false, "about:blank", a, b))
        assertEquals(CYLReloadPlan.Load(b), cylReloadPlan(false, false, "about:blank", null, b))
        assertEquals(CYLReloadPlan.Nothing, cylReloadPlan(false, false, null, null, null))
        assertEquals(CYLReloadPlan.Nothing, cylReloadPlan(false, false, "about:blank", null, "about:blank"))
    }

    // [EN] A page given as HTML without a base address is about:blank itself: it is reloaded, not replaced by the page before. [CN] 不带基础地址的 HTML 页面本身就是 about:blank：刷新它，而不是换成之前的页面。
    @Test
    fun reloadKeepsAPageThatIsAboutBlankItself() {
        assertEquals(CYLReloadPlan.Reload, cylReloadPlan(false, false, "about:blank", "about:blank", a))
    }

    @Test
    fun anErrorPageOfANeverCommittedAddressLiesOverThePageBeforeIt() {
        assertEquals(true, cylErrorPageOverPage(true, b, a, a))
        assertEquals(false, cylErrorPageOverPage(false, b, a, a))
        assertEquals(false, cylErrorPageOverPage(true, null, a, a))
        assertEquals(false, cylErrorPageOverPage(true, b, b, a))
        assertEquals(false, cylErrorPageOverPage(true, b, a, b))
        assertEquals(false, cylErrorPageOverPage(true, b, null, null))
        assertEquals(false, cylErrorPageOverPage(true, b, "about:blank", null))
    }

    // [EN] A reused pooled web view still holds the history of the screen before until its first page has finished. [CN] 复用池中的 WebView 在首个页面加载完成前仍带着上一个页面的历史。
    @Test
    fun historyThatIsToBeClearedCountsAsNoHistory() {
        assertEquals(true, cylCanGoBack(false, false, true))
        assertEquals(false, cylCanGoBack(false, true, true))
        assertEquals(false, cylCanGoBack(false, false, false))
        assertEquals(true, cylCanGoBack(true, false, false))
    }

    @Test
    fun aStoppedFirstLoadDoesNotUseUpTheClearingOfTheHistory() {
        assertEquals(true, cylClearsHistoryNow(true, a, a))
        assertEquals(false, cylClearsHistoryNow(true, a, "about:blank"))
        assertEquals(false, cylClearsHistoryNow(true, "about:blank", "about:blank"))
        assertEquals(false, cylClearsHistoryNow(true, null, a))
        assertEquals(false, cylClearsHistoryNow(false, a, a))
    }

    @Test
    fun aStopOfAnOpenLoadClosesItOnceAndDropsWhatTheWebViewStillReports() {
        val report = CYLLoadReport()
        report.started()
        assertEquals(true, report.stopped())
        assertEquals(true, report.dropsProgress)
        assertEquals(false, report.webViewFinished())
        assertEquals(false, report.stopped())
    }

    // [EN] Stop followed at once by a new load: the progress of the new one counts, the late end of the stopped one does not. [CN] 停止后立即开始新的加载：新加载的进度有效，被停止加载的迟到结束无效。
    @Test
    fun aNewLoadTakesProgressAgainButStillNotTheStoppedPagesEnd() {
        val report = CYLLoadReport()
        report.progressShown(10)
        assertEquals(true, report.stopped())
        report.newLoad()
        assertEquals(false, report.dropsProgress)
        assertEquals(false, report.webViewFinished())
        report.started()
        assertEquals(true, report.webViewFinished())
    }

    // [EN] A link that never commits (a download, a 204) reports no start: its end must still close it. [CN] 从不提交的链接（下载、204）不会报告开始：它的结束仍须结束加载状态。
    @Test
    fun afterTheStoppedPagesEndTheNextEndIsForwardedEvenWithoutAStart() {
        val report = CYLLoadReport()
        report.started()
        report.stopped()
        assertEquals(false, report.webViewFinished())
        report.newLoad()
        report.progressShown(10)
        assertEquals(true, report.webViewFinished())
    }

    @Test
    fun aNewLoadBeforeTheStoppedPagesEndDropsOneEndOnly() {
        val report = CYLLoadReport()
        report.started()
        report.stopped()
        report.newLoad()
        assertEquals(false, report.webViewFinished())
        assertEquals(true, report.webViewFinished())
    }

    @Test
    fun aStopWithNothingOpenClosesNothing() {
        val report = CYLLoadReport()
        assertEquals(false, report.stopped())
        assertEquals(true, report.webViewFinished())
        report.started()
        report.ended()
        assertEquals(false, report.stopped())
        report.started()
        report.failed()
        assertEquals(false, report.stopped())
        report.progressShown(100)
        assertEquals(false, report.stopped())
    }
}
