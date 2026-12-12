package com.cyl.webview

import android.annotation.SuppressLint
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient

/**
 * [EN] Fills the HTTP cache before the first H5 page is opened: a web view that is in no window opens each preloader
 *      page of [preload] in turn (a small page of the H5 project that names the scripts, styles and images the real
 *      pages need) and is destroyed afterwards. The real page then gets those resources from the cache.
 *      What it does not do: it does not render the real page ahead of time, and it does not help API requests whose
 *      answers are not cacheable. Keep the preloader page on the same site as the real page: Chromium may keep its
 *      cache per top-level site, and then a resource cached under another site is fetched again. On the emulator this
 *      was measured on (WebView 124) a page of another site did get the cached script, so this is the WebView's
 *      policy of the day, not something to build on
 *      (`CYLWebViewCookieRestartInstrumentedTest`). The list of pages (and whether to preload at all) is the app's: pass
 *      what its server sent; an empty list does nothing. Main thread only.
 * [CN] 在打开首个 H5 页面之前填充 HTTP 缓存：一个不在任何 window 中的 WebView 依次打开 [preload] 中的每个预加载页
 *      （H5 工程提供的小页面，列出正式页面所需的脚本、样式与图片），随后销毁。正式页面即可从缓存取得这些资源。
 *      不包含的能力：不会提前渲染正式页面；对应答不可缓存的 API 请求没有帮助。预加载页应与正式页面同站：Chromium 可能按顶层站点
 *      划分缓存，此时缓存在其他站点名下的资源会被重新请求。在实测所用的模拟器（WebView 124）上，其他站点的页面同样拿到了缓存的脚本，
 *      因此这属于 WebView 当前的策略，不应依赖（`CYLWebViewCookieRestartInstrumentedTest`）。页面列表（以及是否预加载）
 *      由 App 决定：传入其服务端下发的内容；空列表不做任何事。仅限主线程。
 *
 * ```kotlin
 * // when the main thread is idle, with the list the server sent
 * CYLWebViewPreloader.preload(applicationContext, listOf("https://m.example.com/preload.html"))
 * ```
 */
object CYLWebViewPreloader {
    /** [EN] True while a preload runs. A second [preload] in that time is refused. [CN] 预加载进行期间为 true；此时再次调用 [preload] 会被拒绝。 */
    var isPreloading: Boolean = false
        private set

    /**
     * [EN] Opens [urls] one after another in a hidden web view and destroys it. Returns false (and does nothing) when
     *      the list is empty or a preload is running.
     * [CN] 在隐藏的 WebView 中依次打开 [urls]，完成后销毁。列表为空或已有预加载在进行时返回 false（不做任何事）。
     *
     * @param timeoutMillis [EN] the longest one page may take; it is then left and the next one starts. [CN] 单个页面的最长用时；超时后放弃并开始下一个。
     * @param onFinished [EN] called once on the main thread, after the web view was destroyed, with the pages whose
     *   main document finished without an error. [CN] WebView 销毁后在主线程调用一次，参数为主文档加载完成且没有出错的页面。
     */
    @SuppressLint("SetJavaScriptEnabled")
    @JvmStatic
    @JvmOverloads
    fun preload(context: Context, urls: List<String>, timeoutMillis: Long = 15_000L, onFinished: ((loaded: List<String>) -> Unit)? = null): Boolean {
        check(Looper.myLooper() == Looper.getMainLooper()) { "CYLWebViewPreloader is used on the main thread only" }
        if (urls.isEmpty() || isPreloading) return false
        isPreloading = true
        val handler = Handler(Looper.getMainLooper())
        val webView = WebView(context.applicationContext)
        webView.settings.javaScriptEnabled = true
        val loaded = ArrayList<String>()
        var index = -1
        var failed = false
        var finishedIndex = -1
        var timeout: Runnable? = null

        fun next() {
            timeout?.let { handler.removeCallbacks(it) }
            index += 1
            if (index >= urls.size) {
                // [EN] Posted: a web view must not be destroyed inside its own callback. [CN] 延后执行：不能在 WebView 自己的回调中销毁它。
                handler.post {
                    webView.stopLoading()
                    webView.destroy()
                    isPreloading = false
                    onFinished?.invoke(loaded)
                }
                return
            }
            failed = false
            val expected = index
            timeout = Runnable { if (index == expected) next() }.also { handler.postDelayed(it, timeoutMillis) }
            webView.loadUrl(urls[index])
        }

        webView.webViewClient = object : WebViewClient() {
            override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
                if (request.isForMainFrame) failed = true
            }

            override fun onPageFinished(view: WebView, url: String?) {
                // [EN] One step per page: a second `onPageFinished` of the same page (a redirect) is ignored.
                // [CN] 每个页面只前进一步：同一页面的第二次 `onPageFinished`（重定向）被忽略。
                if (index !in urls.indices || url == "about:blank" || finishedIndex == index) return
                finishedIndex = index
                if (!failed) loaded.add(urls[index])
                next()
            }

            // [EN] A preloader page whose render process is gone ends the whole preload; the app is not ended.
            // [CN] 预加载页的渲染进程退出时结束整个预加载；App 不会因此被结束。
            override fun onRenderProcessGone(view: WebView, detail: android.webkit.RenderProcessGoneDetail): Boolean {
                index = urls.size - 1
                next()
                return true
            }
        }
        next()
        return true
    }
}
