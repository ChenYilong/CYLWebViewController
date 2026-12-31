package com.cyl.webview.example

import com.cyl.webview.CYLJSBridgeConfig
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** [EN] The switch `eventLog` of the Test panel: the lines its tags show. [CN] 测试面板的开关 `eventLog`：其标签显示的行。 */
class CYLExampleEventLogTest {
    @After
    fun tearDown() {
        CYLExampleEventLog.set(false)
        CYLExampleEventLog.onChange = null
    }

    private fun report(event: String, info: Map<String, Any>) = CYLJSBridgeConfig.ajaxHookEventHandler!!(event, info)

    @Test
    fun aRequestShowsItsMethodAddressStatusSizeAndTime() {
        CYLExampleEventLog.set(true)
        var changes = 0
        CYLExampleEventLog.onChange = { changes++ }
        report("requestFinished", mapOf("method" to "GET", "url" to "https://a.example/x", "status" to 200, "size" to 4L, "time" to 12L))
        report("requestFailed", mapOf("url" to "https://a.example/y", "error" to "network error"))
        assertEquals(listOf("requestFailed https://a.example/y network error", "requestFinished GET 200 4 B 12 ms https://a.example/x"), CYLExampleEventLog.lines)
        assertEquals(2, changes)
        report("pageSwitchedHook", mapOf("enabled" to false, "url" to "https://a.example/z"))
        assertEquals("pageSwitchedHook false https://a.example/z", CYLExampleEventLog.lines.first())
    }

    @Test
    fun onlyTheNewestTwentyAreKept() {
        CYLExampleEventLog.set(true)
        repeat(25) { report("requestFailed", mapOf("url" to "u$it", "error" to "e")) }
        assertEquals(20, CYLExampleEventLog.lines.size)
        assertEquals("requestFailed u24 e", CYLExampleEventLog.lines.first())
    }

    @Test
    fun itStartsOnUntilTurnedOffAndOffRemovesTheHandlerAndTheLines() {
        CYLExampleEventLog.reset()
        CYLExampleEventLog.start()
        assertTrue(CYLExampleEventLog.isOn)
        report("requestFailed", mapOf("url" to "u", "error" to "e"))
        CYLExampleEventLog.set(false)
        assertNull(CYLJSBridgeConfig.ajaxHookEventHandler)
        assertEquals(emptyList<String>(), CYLExampleEventLog.lines)
        CYLExampleEventLog.start()
        assertNull(CYLJSBridgeConfig.ajaxHookEventHandler)
    }
}
