package com.cyl.webview

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.concurrent.Executor

/** The page lifecycle on the JVM, with the real CYLDeallocBlockExecutor core (no Android class, no Robolectric). */
class CYLWebViewPageLifecycleTest {
    private val lifecycle = CYLWebViewPageLifecycle()
    private val released = ArrayList<String>()

    @Test
    fun aCleanupRunsOnceWhenTheNextPageStarts() {
        lifecycle.addPageCleanup { released.add("listener") }
        lifecycle.addPageCleanup { released.add("timer") }
        assertEquals(2, lifecycle.pageCleanupCount)
        assertTrue(released.isEmpty())
        val first = lifecycle.currentPage
        lifecycle.pageStarted() // a navigation
        assertEquals(listOf("listener", "timer"), released)
        assertNotSame(first, lifecycle.currentPage)
        assertEquals(first.index + 1, lifecycle.currentPage.index)
        assertEquals(0, lifecycle.pageCleanupCount)
        lifecycle.pageStarted() // a reload
        assertEquals(listOf("listener", "timer"), released)
    }

    @Test
    fun aCleanupBelongsToThePageItWasRegisteredFor() {
        lifecycle.addPageCleanup { released.add("page 0") }
        lifecycle.pageStarted()
        lifecycle.addPageCleanup { released.add("page 1") }
        assertEquals(listOf("page 0"), released)
        lifecycle.pageStarted() // a reload is a new page
        assertEquals(listOf("page 0", "page 1"), released)
    }

    @Test
    fun destroyRunsTheCleanupsOfTheCurrentPageOnce() {
        lifecycle.pageStarted()
        lifecycle.addPageCleanup { released.add("page 1") }
        lifecycle.destroy()
        lifecycle.destroy()
        lifecycle.pageStarted()
        assertEquals(listOf("page 1"), released)
        assertTrue(lifecycle.isDestroyed)
        assertEquals(0, lifecycle.pageCleanupCount)
    }

    @Test
    fun aCleanupRegisteredAfterDestroyRunsAtOnce() {
        lifecycle.destroy()
        assertEquals(0, lifecycle.addPageCleanup { released.add("late") })
        assertEquals(listOf("late"), released)
    }

    @Test
    fun aKeyReplacesTheCleanupRegisteredBeforeUnderIt() {
        lifecycle.addPageCleanup("engine") { released.add("first") }
        lifecycle.addPageCleanup("engine") { released.add("second") }
        assertEquals(1, lifecycle.pageCleanupCount)
        lifecycle.pageStarted()
        assertEquals(listOf("second"), released)
    }

    @Test
    fun aCancelledCleanupDoesNotRun() {
        val identifier = lifecycle.addPageCleanup { released.add("cancelled") }
        assertTrue(lifecycle.cancelPageCleanup(identifier))
        assertFalse(lifecycle.cancelPageCleanup(identifier))
        lifecycle.pageStarted()
        assertTrue(released.isEmpty())
    }

    /** An HTTP error arrives before the start of its page: it must not fail (or replace) the page that is still shown. */
    @Test
    fun aFailureReportedBeforeThePageStartIsNotPassedOn() {
        lifecycle.pageStarted("http://a/")
        lifecycle.pageFinished("http://a/")
        lifecycle.pageFailed("http://b/", "HTTP 404")
        assertEquals(1, lifecycle.currentPage.index)
        assertFalse(lifecycle.currentPage.isFailed)
        lifecycle.pageStarted("http://c/")
        lifecycle.pageFailed("http://c/", "net::ERR_CONNECTION_REFUSED")
        assertEquals(2, lifecycle.currentPage.index)
        assertTrue(lifecycle.currentPage.isFailed)
        assertEquals("http://c/", lifecycle.currentPage.url)
    }

    @Test
    fun anHttpErrorBeforeThePageStartFailsThatPageWhenItStarts() {
        lifecycle.pageStarted("http://a/")
        lifecycle.pageFinished("http://a/")
        lifecycle.httpFailed("http://b/", 404, "HTTP 404")
        lifecycle.pageFailed("http://b/", "HTTP 404") // the container reports it too
        assertFalse(lifecycle.currentPage.isFailed)
        lifecycle.pageStarted("http://b/")
        assertTrue(lifecycle.currentPage.isFailed)
        assertEquals(404, lifecycle.currentPage.error!!.code)
        lifecycle.pageFinished("http://b/")
        assertFalse(lifecycle.currentPage.isFinished)
    }

    @Test
    fun anHttpErrorOfThePageBeforeLeavesAPageThatStillLoads() {
        lifecycle.pageStarted("http://a/")
        lifecycle.httpFailed("http://b/", 500, "HTTP 500")
        lifecycle.pageFailed("http://b/", "HTTP 500")
        assertFalse(lifecycle.currentPage.isFailed)
        lifecycle.pageFinished("http://a/")
        assertFalse(lifecycle.currentPage.isFailed)
        lifecycle.pageStarted("http://b/")
        assertTrue(lifecycle.currentPage.isFailed)
    }

    @Test
    fun anHttpErrorAfterTheStartFailsAtOnce() {
        lifecycle.pageStarted("http://a/")
        lifecycle.httpFailed("http://a/", 404, "HTTP 404")
        assertTrue(lifecycle.currentPage.isFailed)
    }

    /** After a server redirect the start can carry the first address: the error is delivered when the page finishes. */
    @Test
    fun anHttpErrorOfARedirectFailsThePageBeforeItFinishes() {
        lifecycle.httpFailed("http://a/final", 404, "HTTP 404")
        lifecycle.pageStarted("http://a/first")
        assertFalse(lifecycle.currentPage.isFailed)
        lifecycle.pageFinished("http://a/final")
        assertTrue(lifecycle.currentPage.isFailed)
        assertFalse(lifecycle.currentPage.isFinished)
    }

    @Test
    fun anHttpErrorWhosePageNeverStartsIsForgottenAfterTheNextPage() {
        lifecycle.httpFailed("http://b/", 404, "HTTP 404")
        lifecycle.pageStarted("http://c/")
        lifecycle.pageFinished("http://c/")
        lifecycle.pageStarted("http://b/")
        assertFalse(lifecycle.currentPage.isFailed)
    }

    @Test
    fun aSecondHttpErrorOfTheSameAddressFailsTheSecondPage() {
        lifecycle.httpFailed("http://a/", 404, "HTTP 404")
        lifecycle.pageStarted("http://a/")
        lifecycle.pageFinished("http://a/")
        lifecycle.httpFailed("http://a/", 404, "HTTP 404") // Retry
        lifecycle.pageStarted("http://a/")
        assertEquals(2, lifecycle.currentPage.index)
        assertTrue(lifecycle.currentPage.isFailed)
    }

    @Test
    fun aRetryThatSucceedsFinishesTheSecondPage() {
        lifecycle.httpFailed("http://a/", 404, "HTTP 404")
        lifecycle.pageStarted("http://a/")
        lifecycle.pageFinished("http://a/")
        lifecycle.pageStarted("http://a/")
        lifecycle.pageFinished("http://a/")
        assertFalse(lifecycle.currentPage.isFailed)
        assertTrue(lifecycle.currentPage.isFinished)
    }

    @Test
    fun theCommitOfAPageIsReportedOnce() {
        lifecycle.pageStarted("http://a/")
        assertTrue(lifecycle.pageCommitted("http://a/"))
        assertTrue(lifecycle.currentPage.isCommitted)
        assertFalse(lifecycle.pageCommitted("http://a/"))
    }

    /** What CYLWebViewContainer registers: the dispatcher's pending callbacks are released with the page. */
    @Test
    fun theDispatchersPendingCallbacksAreReleasedWithThePage() {
        val scripts = ArrayList<String>()
        val register = CYLJSBridgeModuleRegister()
        val dispatcher = CYLJSBridgeMessageDispatcher(register, Executor { it.run() }) { scripts.add(it) }
        var late: CYLJSBridgeResponseCallback? = null
        register.registerModule(object : CYLJSBridgeModule {
            override val moduleName = "slow"
            override val methods = mapOf("later" to CYLJSBridgeMethod { _, callback -> late = callback })
        })
        lifecycle.addPageCleanup("engine") { dispatcher.releasePageCallbacks() }
        dispatcher.dispatchMessageFromJS("""{"module":"slow","method":"later","callbackId":"cb_1"}""")
        lifecycle.pageStarted()
        late!!.invoke(null)
        assertTrue(scripts.isEmpty())
    }

    /** A commit that names an older address must not write it into the page. */
    @Test
    fun aCommitDoesNotPutAnOlderAddressBackIntoThePage() {
        lifecycle.pageStarted("http://a/")
        lifecycle.addressChanged("http://a/replaced")
        assertTrue(lifecycle.pageCommitted("http://a/"))
        assertEquals("http://a/replaced", lifecycle.currentPage.url)
    }

    @Test
    fun aLateCommitOfThePageBeforeDoesNotCount() {
        lifecycle.pageStarted("http://a/")
        lifecycle.pageStarted("http://b/")
        assertFalse(lifecycle.pageCommitted("http://a/"))
        assertFalse(lifecycle.currentPage.isCommitted)
        assertTrue(lifecycle.pageCommitted(null))
    }

    /** A reload answered 404 while the images of the page still load. */
    @Test
    fun anHttpErrorAfterTheCommitBelongsToTheNextPage() {
        lifecycle.pageStarted("http://a/")
        lifecycle.documentCommitted()
        assertTrue(lifecycle.httpFailed("http://a/", 404, "HTTP 404"))
        lifecycle.pageFailed("http://a/", "HTTP 404")
        val first = lifecycle.currentPage
        assertFalse(first.isFailed)
        lifecycle.pageStarted("http://a/")
        lifecycle.pageFinished("http://a/")
        assertFalse(first.isFailed)
        assertTrue(lifecycle.currentPage.isFailed)
        assertFalse(lifecycle.currentPage.isFinished)
    }

    @Test
    fun theEndOfThePageBeforeDoesNotTakeThatError() {
        lifecycle.pageStarted("http://a/")
        lifecycle.documentCommitted()
        lifecycle.httpFailed("http://a/", 500, "HTTP 500")
        val first = lifecycle.currentPage
        lifecycle.pageFinished("http://a/")
        assertFalse(first.isFailed)
        assertTrue(first.isFinished)
        lifecycle.pageStarted("http://a/")
        assertTrue(lifecycle.currentPage.isFailed)
    }

    @Test
    fun anHttpErrorBeforeTheCommitIsNotHeldForThatReason() {
        lifecycle.pageStarted("http://a/")
        assertFalse(lifecycle.httpFailed("http://a/", 404, "HTTP 404"))
        assertTrue(lifecycle.currentPage.isFailed)
    }

    @Test
    fun aStopForgetsAnHttpErrorWhosePageHasNotStarted() {
        lifecycle.httpFailed("http://b/", 404, "HTTP 404")
        lifecycle.loadStopped()
        lifecycle.pageStarted("http://b/")
        assertFalse(lifecycle.currentPage.isFailed)
    }

    @Test
    fun anEndWithoutAStartForgetsAnErrorThatAFinishedPageCannotTake() {
        lifecycle.pageStarted("http://a/")
        lifecycle.pageFinished("http://a/")
        lifecycle.httpFailed("http://b/", 404, "HTTP 404")
        lifecycle.pageFinished("http://b/")
        lifecycle.pageStarted("http://b/")
        assertFalse(lifecycle.currentPage.isFailed)
    }

    /** A certificate error of a link must not fail the page that still loads. */
    @Test
    fun aFailureOfAnotherAddressDoesNotFailThePage() {
        lifecycle.pageStarted("http://a/")
        lifecycle.pageFailed("https://b/", "certificate")
        assertFalse(lifecycle.currentPage.isFailed)
        lifecycle.addressChanged("http://a/redirected")
        lifecycle.pageFailed("http://a/", "net::ERR")
        assertTrue(lifecycle.currentPage.isFailed)
        lifecycle.pageStarted("http://c/")
        lifecycle.pageFailed(null, "net::ERR")
        assertTrue(lifecycle.currentPage.isFailed)
    }

    @Test
    fun theFailedTargetOfARedirectedFormFailsThePageWithTheForm() {
        lifecycle.pageStarted("https://a.example/form")
        val page = lifecycle.currentPage
        lifecycle.redirectedTo("https://bad.example/x")
        lifecycle.pageFailed("https://bad.example/x", "certificate")
        assertTrue(page.isFailed)
        assertEquals("https://a.example/form", page.url)
        lifecycle.pageFinished("https://bad.example/x")
        assertFalse(page.isFinished)
        // [EN] A finished page stays as it ended. [CN] 已结束的页面保持原状。
        lifecycle.pageStarted("https://a.example/done")
        lifecycle.pageFinished("https://a.example/done")
        lifecycle.redirectedTo("https://bad.example/x")
        lifecycle.pageFailed("https://bad.example/x", "certificate")
        assertFalse(lifecycle.currentPage.isFailed)
    }

    @Test
    fun theContainerFailsThePageForAHeldCertificateError() {
        val source = java.io.File("src/main/kotlin/com/cyl/webview/CYLWebViewContainer.kt").readText().replace("\r\n", "\n")
        assertTrue(Regex("pageLifecycle\\.redirectedTo\\(failed\\)\\s*onPageLoadFailed\\(failed, description\\)").containsMatchIn(source))
    }
}
