package com.cyl.webview

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** [EN] Which answers of 400 or more keep the page the server sent. [CN] 哪些不小于 400 的应答保留服务器发来的页面。 */
class CYLServerErrorPageTest {
    private val page = mapOf("Content-Length" to "120")

    @Test
    fun offByDefaultEveryStatusShowsTheErrorPage() {
        for (status in listOf(400, 401, 403, 404, 410, 500)) assertFalse("$status", cylKeepsServerPage(false, status, page))
    }

    @Test
    fun onOnly401And403And404KeepTheServerPage() {
        for (status in listOf(401, 403, 404)) assertTrue("$status", cylKeepsServerPage(true, status, page))
        for (status in listOf(400, 402, 405, 407, 410, 429, 500, 503)) assertFalse("$status", cylKeepsServerPage(true, status, page))
    }

    @Test
    fun anAnswerWithoutABodyHasNoPageToKeep() {
        assertFalse(cylKeepsServerPage(true, 404, mapOf("Content-Length" to "0")))
        assertFalse(cylKeepsServerPage(true, 404, mapOf("content-length" to " 0 ")))
        // [EN] Without the header (chunked) the body is not known to be empty. [CN] 没有该头（分块传输）时无法得知正文为空。
        assertTrue(cylKeepsServerPage(true, 404, emptyMap()))
        assertTrue(cylKeepsServerPage(true, 404, null))
    }
}
