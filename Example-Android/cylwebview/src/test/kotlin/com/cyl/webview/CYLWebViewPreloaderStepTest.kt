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
        assertFalse(step.ends("https://first.test/"))
        step.mainFrameError(sameAddress = false)
        assertFalse(step.failed)
        step.pageStarted()
        assertTrue(step.ends("https://second.test/"))
        assertFalse(step.ends("about:blank"))
        step.mainFrameError(sameAddress = false)
        assertTrue(step.failed)
    }
}
