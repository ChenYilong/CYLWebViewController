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

/**
 * [EN] SSL errors that are not the main frame's as far as the callbacks told, such as the certificate of the address a form POST was redirected
 *      to (307, 308): when the page then ends at one of them, it was the main frame after all. A short list, the oldest goes first.
 * [CN] 按回调所知不属于主 frame 的 SSL 错误，例如表单 POST 被重定向（307、308）到的地址的证书错误：页面随后在其中某个地址结束时，它其实属于主 frame。
 *      列表很短，最早的先丢弃。
 */
internal class CYLHeldSslErrors {
    private val held = ArrayDeque<Pair<String, String>>()

    fun hold(url: String?, text: String) {
        if (url.isNullOrEmpty()) return
        if (held.size == 16) held.removeFirst()
        held.addLast(url to text)
    }

    /** [EN] The address and words of the error the page ended at, or null; a match forgets all. [CN] 页面结束处对应错误的地址与文字，没有则为 null；匹配后全部丢弃。 */
    fun take(finishedUrl: String?, viewUrl: String?): Pair<String, String>? {
        val match = held.lastOrNull { CYLSslErrorText.isMainFrame(it.first, finishedUrl, viewUrl) } ?: return null
        held.clear()
        return match
    }

    fun clear() = held.clear()
}
