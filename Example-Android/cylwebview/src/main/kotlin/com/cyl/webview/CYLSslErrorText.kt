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

    /**
     * [EN] Whether an SSL error at [errorUrl] belongs to the main frame (a failed page) and not to a sub-resource: it does when it is the
     *      address the main frame was asked to load ([startedAddress], also each redirect target and tapped link, see `shouldOverrideUrlLoading`)
     *      or the one the web view shows ([viewUrl]). Addresses are compared without a fragment and a trailing slash, scheme and host in
     *      lower case (`https://host` is `https://host/`).
     * [CN] [errorUrl] 处的 SSL 错误是否属于主 frame（页面加载失败）而不是子资源：它是主 frame 被要求加载的地址（[startedAddress]，也包括每个重定向目标与点击的链接，见
     *      `shouldOverrideUrlLoading`）或 WebView 显示的地址（[viewUrl]）时成立。比较地址时忽略片段与末尾斜杠，scheme 与主机小写（`https://host` 等同 `https://host/`）。
     */
    fun isMainFrame(errorUrl: String?, startedAddress: String?, viewUrl: String?): Boolean {
        val wanted = normalized(errorUrl) ?: return false
        return wanted == normalized(startedAddress) || wanted == normalized(viewUrl)
    }

    private fun normalized(url: String?): String? {
        if (url.isNullOrEmpty()) return null
        val noFragment = url.substringBefore('#')
        val schemeEnd = noFragment.indexOf("://")
        if (schemeEnd < 0) return noFragment.trimEnd('/')
        val pathStart = noFragment.indexOf('/', schemeEnd + 3).let { if (it < 0) noFragment.length else it }
        return noFragment.substring(0, pathStart).lowercase() + noFragment.substring(pathStart).trimEnd('/')
    }
}
