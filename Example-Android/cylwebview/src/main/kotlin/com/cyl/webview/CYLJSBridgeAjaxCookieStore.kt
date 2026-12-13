package com.cyl.webview

import android.webkit.CookieManager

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
}

/**
 * [EN] The cookie store of every WebView of the app (`android.webkit.CookieManager`).
 * [CN] App 内所有 WebView 共用的 Cookie 存储（`android.webkit.CookieManager`）。
 */
class CYLJSBridgeWebKitCookieStore : CYLJSBridgeAjaxCookieStore {
    override fun cookieHeader(url: String): String? = CookieManager.getInstance().getCookie(url)?.takeIf { it.isNotEmpty() }

    override fun setCookie(url: String, setCookieHeader: String) {
        CookieManager.getInstance().setCookie(url, setCookieHeader)
        // [EN] Written to disk now: a cookie the native request received must survive the end of the process, as one
        //      the WebView received does.
        // [CN] 立即写入磁盘：原生请求收到的 Cookie 应与 WebView 收到的一样，在进程结束后仍然存在。
        CookieManager.getInstance().flush()
    }
}
