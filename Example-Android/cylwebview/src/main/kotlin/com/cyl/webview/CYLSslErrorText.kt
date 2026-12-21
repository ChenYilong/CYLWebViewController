package com.cyl.webview

import android.net.http.SslError

/**
 * [EN] The words the error page shows for an SSL error (`SslError.primaryError`); a plain object so a JVM test can read it.
 * [CN] 错误页对 SSL 错误（`SslError.primaryError`）显示的文字；用普通 object 实现，以便 JVM 测试读取。
 */
internal object CYLSslErrorText {
    fun of(primaryError: Int): String = when (primaryError) {
        SslError.SSL_NOTYETVALID -> "SSL: the certificate is not valid yet"
        SslError.SSL_EXPIRED -> "SSL: the certificate has expired"
        SslError.SSL_IDMISMATCH -> "SSL: the certificate is for another host name"
        SslError.SSL_UNTRUSTED -> "SSL: the certificate is not trusted"
        SslError.SSL_DATE_INVALID -> "SSL: the certificate date is invalid"
        else -> "SSL: the certificate is not valid"
    }
}
