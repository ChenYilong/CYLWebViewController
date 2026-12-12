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
}
