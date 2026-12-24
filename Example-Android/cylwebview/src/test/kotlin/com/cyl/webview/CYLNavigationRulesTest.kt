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
        assertEquals(CYLReloadPlan.Retry, cylReloadPlan(true, false, false, a, a))
        assertEquals(CYLReloadPlan.DefaultRetry, cylReloadPlan(true, true, false, a, a))
    }

    @Test
    fun reloadWithNothingCommittedLoadsTheAddressThatWasAskedFor() {
        assertEquals(CYLReloadPlan.Reload, cylReloadPlan(false, false, false, b, b))
        assertEquals(CYLReloadPlan.Load(a), cylReloadPlan(false, false, true, a, null))
        assertEquals(CYLReloadPlan.Load(a), cylReloadPlan(false, false, true, a, b))
        assertEquals(CYLReloadPlan.Load(b), cylReloadPlan(false, false, true, null, b))
        assertEquals(CYLReloadPlan.Nothing, cylReloadPlan(false, false, true, null, null))
        assertEquals(CYLReloadPlan.Nothing, cylReloadPlan(false, false, true, null, "about:blank"))
    }

    // [EN] Nothing is committed without an address, or while a reused web view still waits to clear its history; the
    //      address about:blank alone says nothing. [CN] 没有地址，或复用的 WebView 仍在等待清除历史时，才算尚未提交任何页面；
    //      仅凭 about:blank 不能判断。
    @Test
    fun nothingCommittedIsNotReadFromAboutBlank() {
        assertEquals(true, cylNothingCommitted(null, false))
        assertEquals(true, cylNothingCommitted(a, true))
        assertEquals(false, cylNothingCommitted("about:blank", false))
        assertEquals(false, cylNothingCommitted(a, false))
    }

    // [EN] HTML given with a base address shows about:blank: reload() and a stopped load over it keep the page. [CN] 带基础地址的 HTML 显示为 about:blank：刷新以及在其上停止加载都保留该页面。
    @Test
    fun reloadKeepsAnHtmlPage() {
        assertEquals(CYLReloadPlan.Reload, cylReloadPlan(false, false, cylNothingCommitted("about:blank", false), a, null))
        assertEquals(CYLReloadPlan.Reload, cylReloadPlan(false, false, cylNothingCommitted("about:blank", false), b, a))
    }

    // [EN] A page given as HTML without a base address is about:blank itself: it is reloaded, not replaced by the page before. [CN] 不带基础地址的 HTML 页面本身就是 about:blank：刷新它，而不是换成之前的页面。
    @Test
    fun reloadKeepsAPageThatIsAboutBlankItself() {
        assertEquals(CYLReloadPlan.Reload, cylReloadPlan(false, false, false, "about:blank", a))
        assertEquals(CYLReloadPlan.Reload, cylReloadPlan(false, false, true, "about:blank", a))
    }

    @Test
    fun anErrorPageOfANeverCommittedAddressLiesOverThePageBeforeIt() {
        assertEquals(true, cylErrorPageOverPage(true, b, false, a, a))
        assertEquals(false, cylErrorPageOverPage(false, b, false, a, a))
        assertEquals(false, cylErrorPageOverPage(true, null, false, a, a))
        assertEquals(false, cylErrorPageOverPage(true, b, false, b, a))
        assertEquals(false, cylErrorPageOverPage(true, b, false, a, b))
        assertEquals(false, cylErrorPageOverPage(true, b, true, null, null))
        assertEquals(false, cylErrorPageOverPage(true, b, true, a, null))
        // [EN] A certificate error over an HTML page. [CN] HTML 页面上的证书错误。
        assertEquals(true, cylErrorPageOverPage(true, b, false, "about:blank", null))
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
        assertEquals(true, cylClearsHistoryNow(true, a))
        assertEquals(false, cylClearsHistoryNow(true, "about:blank"))
        assertEquals(false, cylClearsHistoryNow(true, null))
        assertEquals(false, cylClearsHistoryNow(false, a))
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

    // [EN] After a stop no end counts until a page starts or fails: the stopped load can report more than one, and a new load that never
    //      commits cannot be told apart from it. [CN] 停止后，直到某个页面开始或失败之前，任何结束都不算：被停止的加载可能上报不止一次，
    //      而从不提交的新加载无法与它区分。
    @Test
    fun afterAStopEveryEndIsDroppedUntilAPageStartsOrFails() {
        val report = CYLLoadReport()
        report.started()
        report.stopped()
        report.newLoad()
        assertEquals(false, report.webViewFinished())
        assertEquals(false, report.webViewFinished())
        report.started()
        assertEquals(true, report.webViewFinished())
        report.started()
        report.stopped()
        report.failed()
        assertEquals(true, report.webViewFinished())
    }

    // [EN] Stopped before anything was reported (loadUrl and stop in one turn). [CN] 尚未上报任何内容就停止（loadUrl 与停止在同一轮）。
    @Test
    fun aStopOfALoadThatWasOnlyAskedForDropsItsEndToo() {
        val report = CYLLoadReport()
        report.newLoad()
        assertEquals(false, report.stopped())
        report.newLoad()
        assertEquals(false, report.webViewFinished())
    }

    // [EN] A download link reports progress 10 and 100, no start and no end; a 204 reports an end. [CN] 下载链接只上报进度 10 与 100，没有开始也没有结束；204 会上报结束。
    @Test
    fun fullProgressClosesALoadThatHadNoPageStartOnce() {
        val report = CYLLoadReport()
        report.newLoad()
        assertEquals(false, report.progressShown(10))
        assertEquals(true, report.progressShown(100))
        assertEquals(false, report.progressShown(100))
        assertEquals(false, report.webViewFinished())
        assertEquals(false, report.stopped())
    }

    @Test
    fun fullProgressClosesNothingThatStartedOrAlreadyEnded() {
        val report = CYLLoadReport()
        report.progressShown(10)
        report.started()
        assertEquals(false, report.progressShown(100))
        assertEquals(true, report.webViewFinished())
        report.ended()
        report.newLoad()
        report.progressShown(10)
        assertEquals(true, report.webViewFinished())
        report.ended()
        assertEquals(false, report.progressShown(100))
    }

    @Test
    fun theEndAfterALoadClosedByProgressIsSwallowedOnlyBeforeTheNextLoad() {
        val report = CYLLoadReport()
        report.progressShown(10)
        report.progressShown(100)
        report.newLoad()
        assertEquals(true, report.webViewFinished())
    }

    // [EN] A download, a stop, then a link answered 204: its full progress closes it, its end is dropped. [CN] 下载、停止，再点击应答 204 的链接：满进度结束它，它的结束事件被丢弃。
    @Test
    fun aLoadAfterAStopThatNeverStartsIsStillClosed() {
        val report = CYLLoadReport()
        report.progressShown(10)
        report.stopped()
        report.newLoad()
        report.progressShown(10)
        assertEquals(false, report.webViewFinished())
        assertEquals(true, report.progressShown(100))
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
