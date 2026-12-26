package com.cyl.webview

import android.net.http.SslError
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * [EN] Every `SslError` kind has its own words on the error page; an unknown kind still says the certificate is not valid.
 * [CN] 每种 `SslError` 在错误页上有各自的文字；未知类型仍然提示证书无效。
 */
class CYLSslErrorTextTest {
    @Test
    fun everyKindHasItsOwnWords() {
        val kinds = listOf(SslError.SSL_NOTYETVALID, SslError.SSL_EXPIRED, SslError.SSL_IDMISMATCH, SslError.SSL_UNTRUSTED, SslError.SSL_DATE_INVALID)
        val words = kinds.map { CYLSslErrorText.of(it) }
        assertEquals(kinds.size, words.toSet().size)
        assertTrue(words.all { it.startsWith("SSL: ") })
    }

    // [EN] An error that no callback announced is held, and reported when the page ends at its address. [CN] 没有回调预告的错误先保留，页面在该地址结束时上报。
    @Test
    fun aHeldErrorIsReportedOnceWhenThePageEndsAtItsAddress() {
        val held = CYLHeldSslErrors()
        held.hold("https://B.test/next", "SSL: x")
        assertEquals("https://B.test/next" to "SSL: x", held.take("https://b.test/next/#top", null))
        assertNull(held.take("https://b.test/next", null))
        held.hold("https://b.test/next", "SSL: x")
        assertEquals("the shown address counts too", "SSL: x", held.take("http://a.test/form", "https://b.test/next")?.second)
    }

    @Test
    fun aSubResourceErrorLeavesThePageAlone() {
        val held = CYLHeldSslErrors()
        held.hold("https://cdn.test/app.js", "SSL: x")
        assertNull(held.take("https://a.test/", "https://a.test/"))
        assertNull(held.take(null, null))
    }

    @Test
    fun aLaterSubResourceErrorDoesNotHideTheMainOne() {
        val held = CYLHeldSslErrors()
        held.hold("https://b.test/next", "SSL: main")
        repeat(3) { held.hold("https://cdn.test/$it.js", "SSL: sub") }
        assertEquals("SSL: main", held.take("https://b.test/next", null)?.second)
    }

    @Test
    fun theListIsShortAndKeepsTheLatest() {
        val held = CYLHeldSslErrors()
        repeat(100) { held.hold("https://cdn.test/$it.js", "SSL: sub") }
        assertNull(held.take("https://cdn.test/0.js", null))
        assertEquals("https://cdn.test/99.js", held.take("https://cdn.test/99.js", null)?.first)
    }

    @Test
    fun clearedErrorsAreNotReported() {
        val held = CYLHeldSslErrors()
        held.hold("https://b.test/next", "SSL: x")
        held.clear()
        assertNull(held.take("https://b.test/next", null))
    }

    // [EN] Review of #69: the main-frame decision. [CN] #69 评审：主 frame 的判断。
    @Test
    fun mainFrameIsTheStartedOrTheShownAddress() {
        assertTrue(CYLSslErrorText.isMainFrame("https://a.test/x", "https://a.test/x", null))
        assertTrue(CYLSslErrorText.isMainFrame("https://a.test/x", null, "https://a.test/x"))
        assertFalse("another address is a sub-resource", CYLSslErrorText.isMainFrame("https://cdn.test/app.js", "https://a.test/x", "https://a.test/x"))
        assertFalse(CYLSslErrorText.isMainFrame(null, "https://a.test/", null))
        assertFalse(CYLSslErrorText.isMainFrame("", "", ""))
    }

    @Test
    fun aTrailingSlashAFragmentAndTheCaseOfTheHostDoNotMatter() {
        assertTrue(CYLSslErrorText.isMainFrame("https://host/", "https://host", null))
        assertTrue(CYLSslErrorText.isMainFrame("https://host", "https://host/", null))
        assertTrue(CYLSslErrorText.isMainFrame("https://HOST/Path", "https://host/Path#top", null))
        assertFalse("the path keeps its case", CYLSslErrorText.isMainFrame("https://host/path", "https://host/Path", null))
        assertFalse("another query is another address", CYLSslErrorText.isMainFrame("https://host/p?a=1", "https://host/p?a=2", null))
        assertFalse("another scheme is another address", CYLSslErrorText.isMainFrame("http://host/", "https://host/", null))
    }

    @Test
    fun aRedirectTargetCountsOnceItIsTheStartedAddress() {
        // [EN] `shouldOverrideUrlLoading` sets the started address to the redirect target; before that the error is not the main frame's. [CN] `shouldOverrideUrlLoading` 把起始地址设为重定向目标；在此之前该错误不属于主 frame。
        assertFalse(CYLSslErrorText.isMainFrame("https://b.test/landing", "https://a.test/", "https://a.test/"))
        assertTrue(CYLSslErrorText.isMainFrame("https://b.test/landing", "https://b.test/landing", "https://a.test/"))
    }

    @Test
    fun unknownKindIsStillAnError() {
        assertEquals("SSL: the certificate is not valid", CYLSslErrorText.of(99))
    }
}
