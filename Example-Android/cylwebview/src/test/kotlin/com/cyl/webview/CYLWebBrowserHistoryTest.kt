package com.cyl.webview

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * [EN] Which addresses of the history the browser's tags list ([CYLWebBrowserHistory.matching], iOS: CYLSearch's filter of its suggestion cache).
 * [CN] 浏览器标签列出历史中的哪些地址（[CYLWebBrowserHistory.matching]；iOS 为 CYLSearch 对建议缓存的过滤）。
 */
class CYLWebBrowserHistoryTest {
    private val cached = listOf("https://github.com/ChenYilong", "https://example.com", "https://Example.org/path")

    @Test
    fun emptyTextListsEverythingNewestFirst() {
        assertEquals(cached, CYLWebBrowserHistory.matching(cached, ""))
        assertEquals(cached, CYLWebBrowserHistory.matching(cached, "  "))
    }

    @Test
    fun typedTextKeepsTheAddressesThatContainItInAnyCase() {
        assertEquals(listOf("https://example.com", "https://Example.org/path"), CYLWebBrowserHistory.matching(cached, "EXAMPLE"))
        assertEquals(emptyList<String>(), CYLWebBrowserHistory.matching(cached, "nothing"))
    }

    @Test
    fun noHistoryListsNothing() {
        assertEquals(emptyList<String>(), CYLWebBrowserHistory.matching(emptyList(), ""))
    }
}
