package com.cyl.webview

import android.annotation.SuppressLint
import android.webkit.CookieManager
import androidx.webkit.CookieManagerCompat
import androidx.webkit.WebViewFeature

/**
 * [EN] Where the native `ajax` module reads and saves cookies. The engine uses the WebView's own store
 *      ([CYLJSBridgeWebKitCookieStore]), so a request native code sends carries the cookies of the page and a
 *      `Set-Cookie` of its response is seen by the page.
 * [CN] 原生 `ajax` 模块读取与保存 Cookie 的位置。引擎使用 WebView 自己的存储（[CYLJSBridgeWebKitCookieStore]），
 *      因此原生发送的请求带有页面的 Cookie，响应中的 `Set-Cookie` 页面也能看到。
 */
interface CYLJSBridgeAjaxCookieStore {
    /** [EN] The `Cookie` header for [url], or null. [CN] [url] 对应的 `Cookie` 请求头，没有时为 null。 */
    fun cookieHeader(url: String): String?

    /** [EN] Saves one `Set-Cookie` header answered by [url]. [CN] 保存 [url] 应答的一条 `Set-Cookie`。 */
    fun setCookie(url: String, setCookieHeader: String)

    /**
     * [EN] The `Cookie` header for a `withCredentials` request to [url] from a page of another site, on [pageHost] (empty
     *      for an opaque page): without the cookies marked SameSite Strict or Lax, unless their Domain covers [pageHost].
     *      A store that cannot tell how a cookie is marked returns null, the default: no cookie is sent. A cookie with no
     *      SameSite mark is sent.
     * [CN] 另一站点页面（主机 [pageHost]，不透明页面为空）向 [url] 发 `withCredentials` 请求时的 `Cookie` 头：不含标记为
     *      SameSite Strict 或 Lax 的 Cookie（其 Domain 覆盖 [pageHost] 的除外）。无法得知标记的存储返回 null（默认值），即
     *      不发送任何 Cookie。没有 SameSite 标记的 Cookie 照常发送。
     */
    fun crossSiteCookieHeader(url: String, pageHost: String): String? = null
}

// [EN] [cookies] as `CookieManagerCompat.getCookieInfo` gives them: `name=value; domain=…; samesite=…`. [CN] 即 `getCookieInfo` 的格式。
internal fun cylCrossSiteCookies(cookies: List<String>, pageHost: String): String? = cookies.mapNotNull { cookie ->
    val parts = cookie.split(';').map { it.trim() }
    fun attribute(name: String) = parts.drop(1).firstOrNull { it.substringBefore('=').equals(name, ignoreCase = true) }?.substringAfter('=', "")?.lowercase()
    val marked = attribute("samesite").let { it == "strict" || it == "lax" }
    val domain = attribute("domain").orEmpty()
    val covers = domain.startsWith(".") && (pageHost == domain.drop(1) || pageHost.endsWith(domain))
    parts.first().takeIf { it.isNotEmpty() && (!marked || covers) }
}.joinToString("; ").takeIf { it.isNotEmpty() }

/**
 * [EN] The cookie store of every WebView of the app (`android.webkit.CookieManager`).
 * [CN] App 内所有 WebView 共用的 Cookie 存储（`android.webkit.CookieManager`）。
 */
class CYLJSBridgeWebKitCookieStore : CYLJSBridgeAjaxCookieStore {
    override fun cookieHeader(url: String): String? = CookieManager.getInstance().getCookie(url)?.takeIf { it.isNotEmpty() }

    @SuppressLint("RequiresFeature")
    override fun crossSiteCookieHeader(url: String, pageHost: String): String? =
        if (!WebViewFeature.isFeatureSupported(WebViewFeature.GET_COOKIE_INFO)) null
        else cylCrossSiteCookies(CookieManagerCompat.getCookieInfo(CookieManager.getInstance(), url), pageHost)

    override fun setCookie(url: String, setCookieHeader: String) {
        CookieManager.getInstance().setCookie(url, setCookieHeader)
        // [EN] Written to disk now: a cookie the native request received must survive the end of the process, as one
        //      the WebView received does.
        // [CN] 立即写入磁盘：原生请求收到的 Cookie 应与 WebView 收到的一样，在进程结束后仍然存在。
        CookieManager.getInstance().flush()
    }
}
