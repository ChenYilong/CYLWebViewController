package com.cyl.webview

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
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

    // [EN] A reused pooled web view still holds the history of the screen before until its first page is committed. [CN] 复用池中的 WebView 在首个页面加载完成前仍带着上一个页面的历史。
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

    // [EN] A download link reports progress and full progress, no start and no end; a 204 reports an end. [CN] 下载链接只上报进度与满进度，没有开始也没有结束；204 会上报结束。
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

    // [EN] WebView 149 to 159 reports 10 for a download link or a 204, not 100: the web view's own progress counts. [CN] WebView 149 至 159 对下载链接与 204 上报 10 而非 100：以 WebView 自身的进度为准。
    @Test
    fun theWebViewsOwnProgressCounts() {
        assertEquals(10, cylShownProgress(10, 10))
        assertEquals(100, cylShownProgress(10, 100))
        assertEquals(100, cylShownProgress(100, 100))
        assertEquals(40, cylShownProgress(40, 40))
    }

    // [EN] The 100 of a stopped load that arrives in the next one does not end it. [CN] 被停止加载的 100 在下一次加载中到达时不结束它。
    @Test
    fun aLateFullProgressEndsNothing() {
        assertEquals(10, cylShownProgress(100, 10))
    }

    @Test
    fun aFailedLoadIsNotEndedAgainByItsErrorPage() {
        val report = CYLLoadReport()
        report.started()
        report.failed()
        assertEquals(true, report.webViewFinished())
        report.ended()
        report.historyStepped()
        assertEquals(false, report.progressShown(80))
        assertEquals(false, report.progressShown(100))
        assertEquals(true, report.closesStateOnly)
    }

    @Test
    fun anHttpErrorBeforeTheStartIsNotEndedAgain() {
        val report = CYLLoadReport()
        report.failed()
        report.started()
        report.ended()
        report.historyStepped()
        report.progressShown(80)
        assertEquals(false, report.progressShown(100))
        assertEquals(true, report.closesStateOnly)
    }

    @Test
    fun aPushStateOnAFinishedPageEndsOnlyTheState() {
        val report = CYLLoadReport()
        report.started()
        report.ended()
        repeat(2) {
            report.progressShown(10)
            report.historyStepped()
            assertEquals(false, report.progressShown(100))
            assertEquals(true, report.closesStateOnly)
        }
        // [EN] A form POST answered with a download afterwards is still closed. [CN] 之后以下载应答的表单 POST 仍会结束。
        report.progressShown(10)
        assertEquals(true, report.progressShown(100))
        assertEquals(false, report.closesStateOnly)
    }

    @Test
    fun aNewLoadForgetsTheHistoryStep() {
        val report = CYLLoadReport()
        report.historyStepped()
        report.newLoad()
        report.progressShown(10)
        assertEquals(true, report.progressShown(100))
    }

    @Test
    fun aLoadAskedForWhileAPageLoadsDoesNotEndThatPage() {
        val report = CYLLoadReport()
        report.started()
        report.progressShown(70)
        report.newLoad()
        assertEquals(false, report.progressShown(100))
    }

    @Test
    fun theAddressOfANetworkFailureIsKept() {
        val failure = CYLShownFailure()
        failure.pageStarted(false)
        failure.failed(b)
        assertEquals(b, failure.address)
        failure.gone()
        assertEquals(null, failure.address)
    }

    // [EN] An HTTP error arrives before its page starts, and the error page stays. [CN] HTTP 错误早于其页面开始，错误页保留。
    @Test
    fun theAddressOfAnHttpErrorOutlivesItsPageStart() {
        val failure = CYLShownFailure()
        failure.failed(b)
        failure.pageStarted(true)
        assertEquals(b, failure.address)
    }

    // [EN] A good page, also a server error page that is kept. [CN] 正常页面，包括被保留的服务器错误页。
    @Test
    fun aPageThatShowsNoFailureForgetsTheAddress() {
        val failure = CYLShownFailure()
        failure.failed(b)
        failure.pageStarted(false)
        assertEquals(null, failure.address)
    }

    private fun reused() = CYLPooledHistory().apply {
        givenBack()
        taken()
    }

    @Test
    fun aLateHistoryStepOfTheOldPageClearsNothing() {
        val history = CYLPooledHistory()
        history.givenBack()
        history.started(a)
        assertEquals(false, history.clearsNow(a))
        history.taken()
        assertEquals(true, history.pending)
        assertEquals(false, history.clearsNow(a))
        history.started("about:blank")
        assertEquals(false, history.clearsNow(a))
        assertEquals(false, history.clearsNow("about:blank"))
        history.started(b)
        assertEquals(true, history.clearsNow(b))
        assertEquals(false, history.pending)
        assertEquals(false, history.clearsNow(b))
    }

    @Test
    fun aNewWebViewHasNoHistoryToClear() {
        val history = CYLPooledHistory()
        history.taken()
        assertEquals(false, history.pending)
        history.started(a)
        assertEquals(false, history.clearsNow(a))
    }

    // [EN] HTML without a base address is the app's page at about:blank. [CN] 没有基准地址的 HTML 是 about:blank 上的应用页面。
    @Test
    fun htmlWithoutABaseAddressClearsTheOldHistory() {
        val history = reused()
        history.appPageComing()
        history.started("about:blank")
        assertEquals(true, history.clearsNow("about:blank"))
        history.started(a)
        assertEquals(false, history.clearsNow(a))
    }

    // [EN] Back between an HTTP error's headers and its commit: the failed load still reports an end. [CN] 在 HTTP 错误的响应头与提交之间后退：失败的加载仍会上报结束。
    @Test
    fun aStopOfALoadThatFailedBeforeItStartedDropsItsEnd() {
        val report = CYLLoadReport()
        report.newLoad()
        report.failed()
        report.stopped()
        assertEquals(false, report.webViewFinished())
    }

    @Test
    fun aStopAfterAFailedLoadHasEndedDropsNothing() {
        val report = CYLLoadReport()
        report.failed()
        report.started()
        report.webViewFinished()
        report.ended()
        report.stopped()
        assertEquals(true, report.webViewFinished())
    }

    // [EN] A link answered 204 ends with its own address and no page start: the address shown is reported. [CN] 应答 204 的链接以它自己的地址结束且没有页面开始：上报实际显示的地址。
    @Test
    fun anEndWithoutAPageStartHasTheAddressThatIsShown() {
        assertEquals(a, cylFinishedAddress(b, a, CYLLoadEnd(false, false, 100)))
        assertEquals(b, cylFinishedAddress(b, a, CYLLoadEnd(false, true, 100)))
        assertEquals(b, cylFinishedAddress(b, a, CYLLoadEnd(false, false, 80)))
        assertEquals(b, cylFinishedAddress(b, null, CYLLoadEnd(false, false, 100)))
        assertEquals(b, cylFinishedAddress(b, "about:blank", CYLLoadEnd(false, false, 100)))
        assertEquals(a, cylFinishedAddress(b, a, CYLLoadEnd(true, true, 10)))
    }

    // [EN] A failed load still ends: that end keeps the failed address. [CN] 失败的加载仍会结束：该结束事件保留失败的地址。
    @Test
    fun theEndOfAFailedLoadKeepsItsAddress() {
        val report = CYLLoadReport()
        report.started()
        report.failed(b)
        assertEquals(true, report.webViewFinished())
        assertEquals(b, cylFinishedAddress(b, a, CYLLoadEnd(false, report.pageStarted, 100), report.failedAddress))
        report.ended()
        assertEquals(b, report.failedAddress)
        // [EN] An end with another address is still read as a link without a page. [CN] 地址不同的结束仍按没有页面的链接处理。
        assertEquals(a, cylFinishedAddress("https://c.example/", a, CYLLoadEnd(false, false, 100), b))
        report.newLoad()
        assertEquals(null, report.failedAddress)
        report.failed(b)
        report.started()
        assertEquals(null, report.failedAddress)
        report.failed(b)
        report.stopped()
        assertEquals(null, report.failedAddress)
    }

    // [EN] Full progress can close a failed load before its end: that close names the failed address too. [CN] 满进度可能在结束事件之前结束失败的加载：该结束同样给出失败的地址。
    @Test
    fun fullProgressAfterAFailureKeepsTheFailedAddress() {
        val report = CYLLoadReport()
        report.started()
        report.failed(b)
        report.progressShown(80)
        assertEquals(true, report.progressShown(100))
        assertEquals(b, report.failedAddress)
        val source = java.io.File("src/main/kotlin/com/cyl/webview/CYLWebViewContainer.kt").readText()
        assertTrue("if (closes) onPageFinished(loadReport.failedAddress ?: webView.url)" in source)
    }

    // [EN] A shorter history of a reused web view drops the old place first, then the HTML takes its own. [CN] 复用 WebView 的历史变短时，先丢弃旧位置，HTML 再记录自己的位置。
    @Test
    fun theHtmlTakesItsPlaceAgainAfterTheHistoryGotShorter() {
        val page = CYLGivenHtmlPage()
        page.given(null)
        page.committed("about:blank", null, 3, 4)
        page.committed("about:blank", null, 0, 1)
        page.open(b, 1)
        page.open("about:blank", 0, 2)
        assertTrue(page.isShown)
    }

    private fun CYLGivenHtmlPage.open(url: String, index: Int, size: Int = index + 1) {
        pageStarted(url)
        committed(url, null, index, size)
    }

    @Test
    fun backToTheGivenHtmlShowsItAgain() {
        for (base in listOf(null, a)) {
            val page = CYLGivenHtmlPage()
            page.given(base)
            val html = base ?: "about:blank"
            page.committed(html, null, 0, 1)
            page.open(b, 1)
            assertFalse(page.isShown)
            page.open(html, 0, 2)
            assertTrue(page.isShown)
            page.open(b, 1, 2)
            assertFalse(page.isShown)
        }
    }

    @Test
    fun anotherPageAtTheHtmlsPlaceIsNotTheHtml() {
        val page = CYLGivenHtmlPage()
        page.given(a)
        page.committed(a, null, 1, 2)
        // [EN] Replaced at its own place. [CN] 在原位置被替换。
        page.open(b, 1, 2)
        page.open(a, 1, 2)
        assertFalse(page.isShown)
        // [EN] A new navigation from an earlier entry drops the HTML from the history. [CN] 从更早的记录发起的新导航会把 HTML 从历史中移除。
        val dropped = CYLGivenHtmlPage()
        dropped.given(null)
        dropped.committed("about:blank", null, 2, 3)
        dropped.open(b, 1, 2)
        dropped.open(b, 2, 3)
        dropped.open("about:blank", 2, 3)
        assertFalse(dropped.isShown)
    }

    @Test
    fun aPushStateOfTheHtmlAndAFailedLoadKeepIt() {
        val page = CYLGivenHtmlPage()
        page.given(a)
        page.committed(a, null, 0, 1)
        page.committed(a + "step", null, 1, 2)
        assertTrue(page.isShown)
        page.pageStarted(b)
        page.committed(b, b, 2, 3)
        assertTrue(page.isShown)
    }

    @Test
    fun aPageThatWasNeverGivenIsNotShown() {
        val page = CYLGivenHtmlPage()
        page.open("about:blank", 0)
        assertFalse(page.isShown)
    }

    @Test
    fun oneFormQuestionIsOpenAtATime() {
        val log = ArrayList<String>()
        val question = CYLOpenQuestion()
        val first = question.ask({ log += "first $it" }, { log += "first dropped" })
        val second = question.ask({ log += "second $it" }, { log += "second dropped" })
        first(true)
        second(false)
        second(true)
        question.drop()
        assertEquals(listOf("first dropped", "second false"), log)
        val third = question.ask({ log += "third $it" }, { log += "third dropped" })
        question.drop()
        third(true)
        assertEquals("third dropped", log.last())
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

    // [EN] What a page given as HTML text commits as; any other address is another page. [CN] 以 HTML 文本给出的页面提交时的地址；其他地址都是别的页面。
    @Test
    fun givenHtmlAddress() {
        assertTrue(cylIsGivenHtmlAddress("about:blank", null))
        assertTrue(cylIsGivenHtmlAddress("about:blank", "https://a.example/"))
        assertTrue(cylIsGivenHtmlAddress("data:text/html;charset=utf-8;base64,", null))
        assertTrue(cylIsGivenHtmlAddress("https://a.example/", "https://a.example"))
        assertTrue(cylIsGivenHtmlAddress("https://a.example/x/#top", "https://a.example/x/"))
        assertFalse(cylIsGivenHtmlAddress("https://b.example/", "https://a.example/"))
        assertFalse(cylIsGivenHtmlAddress("https://a.example/next", "https://a.example/"))
        assertFalse(cylIsGivenHtmlAddress("https://a.example/", null))
    }

    // [EN] The container needs a WebView, so its certificate paths are checked in its source. [CN] 容器需要 WebView，因此在源码中检查其证书路径。
    @Test
    fun aCertificateErrorFailsOnePageOnce() {
        val source = java.io.File("src/main/kotlin/com/cyl/webview/CYLWebViewContainer.kt").readText().replace("\r\n", "\n")
        // [EN] Reported at once: a held error of the same address is not reported again. [CN] 已立即上报：同一地址暂存的错误不再上报。
        assertTrue(Regex("heldSslErrors\\.clear\\(\\)\\s*onPageLoadFailed\\(error\\.url, CYLSslErrorText").containsMatchIn(source))
        // [EN] The page with the form keeps its address. [CN] 表单所在页面保留自己的地址。
        assertFalse("addressChanged(failed)" in source)
    }

    @Test
    fun aLaterRequestForgetsTheFailedAddress() {
        val report = CYLLoadReport()
        report.newLoad()
        report.failed("https://f.example/")
        // [EN] A form POST of the page that is still loaded: no link callback, no page start. [CN] 仍在加载中的页面提交表单：没有链接回调，也没有页面开始。
        report.requested()
        report.progressShown(10)
        assertTrue(report.progressShown(100))
        assertEquals(null, report.failedAddress)
        val source = java.io.File("src/main/kotlin/com/cyl/webview/CYLWebViewContainer.kt").readText().replace("\r\n", "\n")
        assertTrue(Regex("requestedAddress = request\\.url\\?\\.toString\\(\\)\\s*loadReport\\.requested\\(\\)").containsMatchIn(source))
    }

    @Test
    fun aLinkToTheHtmlsAddressAfterBackIsNotTheHtml() {
        val page = CYLGivenHtmlPage()
        page.open("https://a.example/start", 0)
        page.given(a)
        page.committed(a, null, 1, 2)
        page.open("https://a.example/start", 0, 2)
        page.newNavigation()
        page.open(a, 1, 2)
        assertFalse(page.isShown)
        // [EN] The HTML left the history: Forward to that place is the server's page. [CN] HTML 已离开历史记录：前进到该位置是服务器的页面。
        page.open("https://a.example/start", 0, 2)
        page.open(a, 1, 2)
        assertFalse(page.isShown)
    }

    @Test
    fun aLinkFromTheHtmlLeavesItAndBackShowsItAgain() {
        val page = CYLGivenHtmlPage()
        page.given(a)
        page.committed(a, null, 0, 1)
        page.newNavigation()
        // [EN] A server redirect starts a second page for the same navigation. [CN] 服务器重定向会为同一次导航再开始一个页面。
        page.pageStarted("https://b.example/r")
        page.open(a, 1, 2)
        assertFalse(page.isShown)
        page.open(a, 0, 2)
        assertTrue(page.isShown)
        // [EN] A fragment link starts no page; a navigation that never commits ends with its load. [CN] 片段链接不开始页面；从未提交的导航随其加载结束。
        page.newNavigation()
        page.committed(a + "#part", null, 1, 2)
        assertTrue(page.isShown)
        page.newNavigation()
        page.ended()
        page.open(a, 0, 2)
        assertTrue(page.isShown)
    }

    @Test
    fun theNavigationsThatAreNewAreTold() {
        fun read(path: String) = java.io.File(path).readText().replace("\r\n", "\n")
        val container = read("src/main/kotlin/com/cyl/webview/CYLWebViewContainer.kt")
        assertTrue(Regex("if \\(!overridden && request\\.isForMainFrame && !request\\.isRedirect\\) onNewNavigation\\(\\)").containsMatchIn(container))
        assertEquals(3, Regex("\\n +onNewNavigation\\(\\)|\\) onNewNavigation\\(\\)").findAll(container).count())
    }
}
