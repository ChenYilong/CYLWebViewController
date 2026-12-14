package com.cyl.webview

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * [EN] The text of the browser's address field: an address is completed, any other text is a search (not `https://<text>`).
 * [CN] 浏览器地址栏的文本：网址被补全，其他文本是搜索（而不是 `https://<文本>`）。
 */
class CYLWebBrowserAddressTest {
    private val template = "https://search.test/?q={query}"

    @Test
    fun addressesAreCompleted() {
        assertEquals("https://example.com", CYLWebBrowserAddress.urlFor("example.com", template))
        assertEquals("https://a.com/x?y=1", CYLWebBrowserAddress.urlFor(" https://a.com/x?y=1 ", template))
        assertEquals("http://10.0.2.2:8080/x", CYLWebBrowserAddress.urlFor("10.0.2.2:8080/x", template))
        assertEquals("http://localhost:3000", CYLWebBrowserAddress.urlFor("localhost:3000", template))
        assertEquals("about:blank", CYLWebBrowserAddress.urlFor("about:blank", template))
    }

    @Test
    fun otherTextIsASearch() {
        assertEquals("https://search.test/?q=swift+concurrency", CYLWebBrowserAddress.urlFor("swift concurrency", template))
        assertEquals("https://search.test/?q=kotlin", CYLWebBrowserAddress.urlFor("kotlin", template))
        assertEquals("https://search.test/?q=%E4%BD%A0%E5%A5%BD", CYLWebBrowserAddress.urlFor("你好", template))
        assertEquals("https://search.test/?q=what+is+example.com", CYLWebBrowserAddress.urlFor("what is example.com", template))
    }

    @Test
    fun emptyTextStaysEmptyAndTheDefaultEngineIsUsed() {
        assertEquals("", CYLWebBrowserAddress.urlFor("   "))
        assertTrue(CYLWebBrowserAddress.urlFor("kotlin").startsWith("https://www.google.com/search?q="))
        assertFalse(CYLWebBrowserAddress.isAddress("kotlin"))
        assertTrue(CYLWebBrowserAddress.isAddress("example.com"))
    }
}
