package com.cyl.webview

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * [EN] What `loadPage` reports again for a prerendered page: what the preloader saw, and nothing else.
 * [CN] `loadPage` 对预渲染页面补报的内容：预加载器见到的那些，不多不少。
 */
class CYLPrerenderRecordTest {
    private val record = CYLPrerenderRecord()
    private val events = ArrayList<String>()
    private fun replay() = record.replay({ events += "started $it" }, { events += "committed $it" }, { events += "finished $it" })

    // [EN] A page that replaced its address before it was taken keeps the commit of the loaded one and shows the new one. [CN] 取走前替换了地址的页面：保留已加载地址的提交，并显示新地址。
    @Test
    fun anAddressReplacedBeforeThePageIsTakenComesAfterTheCommit() {
        record.pageStarted("http://a/")
        record.historyStepped("http://a/")
        record.historyStepped("http://a/home")
        record.pageCommitted("http://a/home")
        record.pageFinished("http://a/home")
        record.replay({ events += "started $it" }, { events += "committed $it" }, { events += "finished $it" }, { events += "moved $it" })
        assertEquals(listOf("started http://a/", "committed http://a/", "moved http://a/home", "finished http://a/home"), events)
    }

    @Test
    fun nothingSeenReportsNothing() {
        record.pageStarted("about:blank")
        record.pageFinished("about:blank")
        replay()
        assertEquals(emptyList<String>(), events)
        assertEquals(null, record.startedAddress)
    }

    @Test
    fun aFinishOrCommitWithoutAStartIsNotReported() {
        record.pageCommitted("http://a/")
        record.pageFinished("http://a/")
        replay()
        assertEquals(emptyList<String>(), events)
    }

    @Test
    fun whatWasSeenIsReportedInOrder() {
        record.pageStarted("http://a/")
        replay()
        record.pageCommitted("http://a/")
        record.pageFinished("http://a/")
        replay()
        assertEquals(listOf("started http://a/", "started http://a/", "committed http://a/", "finished http://a/"), events)
        assertEquals("http://a/", record.committedAddress)
    }

    @Test
    fun aLaterStartBeginsAgain() {
        record.pageStarted("http://a/")
        record.pageCommitted("http://a/")
        record.pageFinished("http://a/")
        record.pageStarted("http://b/")
        replay()
        assertEquals(listOf("started http://b/"), events)
    }

    // [EN] An HTTP error arrives before the start of its page. [CN] HTTP 错误早于其页面的开始到达。
    @Test
    fun aFailureStaysThroughTheStart() {
        assertFalse(record.failed)
        record.mainFrameFailed()
        record.pageStarted("http://a/")
        assertTrue(record.failed)
    }
}
