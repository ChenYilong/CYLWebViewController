package com.cyl.webview

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CYLWebViewPreloaderStepTest {
    // [EN] Review of PR 73 (android-6). [CN] PR 73 评审（android-6）。
    @Test
    fun theLateFinishOfATimedOutPageDoesNotCountForTheNextOne() {
        val step = CYLWebViewPreloader.Step()
        step.reset()
        step.pageStarted()
        step.reset() // [EN] timed out, the next URL is loading [CN] 超时，正在加载下一个
        assertFalse(step.ends("https://first.test/", "https://second.test/", "https://first.test/"))
        step.mainFrameError(sameAddress = false)
        assertFalse(step.failed)
        step.pageStarted()
        assertTrue(step.ends("https://second.test/"))
        assertFalse(step.ends("about:blank"))
        step.mainFrameError(sameAddress = false)
        assertTrue(step.failed)
    }

    // [EN] A page that ends before its start event frees its place at once; the late finish of another page still does not. [CN] 在开始事件之前就结束的页面立即让出位置；其他页面迟到的结束事件仍不算。
    @Test
    fun aPageThatEndsBeforeItsStartEventEndsTheStep() {
        val step = CYLWebViewPreloader.Step()
        step.reset()
        assertTrue(step.ends("https://a.test/file.zip", "https://a.test/file.zip"))
        assertTrue(step.ends("https://a.test/", "https://A.test"))
        assertTrue(step.ends("https://a.test/p?q=1", "HTTPS://a.test/p?q=1"))
        assertFalse(step.ends("https://first.test/", "https://second.test/"))
        assertFalse(step.ends("https://a.test/P", "https://a.test/p"))
        assertFalse(step.ends("about:blank", "about:blank"))
        assertFalse(step.ends(null, "https://a.test/"))
    }

    // [EN] The same address twice in a row: a late finish of the first page looks like the second's own, so only a finish after a start counts. [CN] 连续两个相同地址：第一个页面迟到的结束与第二个自身的无法区分，因此只有开始之后的结束才算数。
    @Test
    fun aLateFinishDoesNotEndTheSameAddressAgain() {
        val step = CYLWebViewPreloader.Step()
        step.reset()
        assertFalse(step.ends("https://a.test/", "https://a.test/", "https://a.test/"))
        assertFalse(step.ends("https://a.test/", "https://A.test", "https://a.test/"))
        step.pageStarted()
        assertTrue(step.ends("https://a.test/", "https://a.test/", "https://a.test/"))
    }

    // [EN] Such a page gives up its place, but it did not load and is not listed. [CN] 这样的页面让出位置，但没有加载成功，不计入列表。
    @Test
    fun aPageThatNeverStartedIsNotListedAsLoaded() {
        val step = CYLWebViewPreloader.Step()
        step.reset()
        assertTrue(step.ends("https://a.test/file.zip", "https://a.test/file.zip"))
        assertFalse(step.succeeded)
        step.pageStarted()
        assertTrue(step.succeeded)
        step.mainFrameError(sameAddress = false)
        assertFalse(step.succeeded)
    }
}
