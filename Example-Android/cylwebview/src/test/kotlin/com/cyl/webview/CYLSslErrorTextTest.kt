package com.cyl.webview

import android.net.http.SslError
import org.junit.Assert.assertEquals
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

    @Test
    fun unknownKindIsStillAnError() {
        assertEquals("SSL: the certificate is not valid", CYLSslErrorText.of(99))
    }
}
