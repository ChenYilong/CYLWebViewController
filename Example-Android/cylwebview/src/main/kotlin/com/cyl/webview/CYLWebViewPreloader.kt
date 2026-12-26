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
 *      What [preload] does not do: it does not render the real page ahead of time ([prerender] does), and it does not
 *      help API requests whose answers are not cacheable. Keep the preloader page on the same site as the real page: Chromium may keep its
 *      cache per top-level site, and then a resource cached under another site is fetched again. On the emulator this
 *      was measured on (WebView 124) a page of another site did get the cached script, so this is the WebView's
 *      policy of the day, not something to build on
 *      (`CYLWebViewCookieRestartInstrumentedTest`). The list of pages (and whether to preload at all) is the app's: pass
 *      what its server sent; an empty list does nothing. Main thread only.
 * [CN] 在打开首个 H5 页面之前填充 HTTP 缓存：一个不在任何 window 中的 WebView 依次打开 [preload] 中的每个预加载页
 *      （H5 工程提供的小页面，列出正式页面所需的脚本、样式与图片），随后销毁。正式页面即可从缓存取得这些资源。
 *      [preload] 不包含的能力：不会提前渲染正式页面（[prerender] 负责）；对应答不可缓存的 API 请求没有帮助。预加载页应与正式页面同站：Chromium 可能按顶层站点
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
        val step = Step()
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
            step.reset()
            val expected = index
            timeout = Runnable { if (index == expected) next() }.also { handler.postDelayed(it, timeoutMillis) }
            webView.loadUrl(urls[index])
        }

        webView.webViewClient = object : WebViewClient() {
            override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
                if (request.isForMainFrame && index in urls.indices) step.mainFrameError(request.url.toString() == urls[index])
            }

            override fun onPageStarted(view: WebView, url: String?, favicon: android.graphics.Bitmap?) {
                if (url != "about:blank") step.pageStarted()
            }

            override fun onPageFinished(view: WebView, url: String?) {
                // [EN] One step per page: a second `onPageFinished` of the same page (a redirect) is ignored.
                // [CN] 每个页面只前进一步：同一页面的第二次 `onPageFinished`（重定向）被忽略。
                if (index !in urls.indices || !step.ends(url, urls[index], urls.getOrNull(index - 1)) || finishedIndex == index) return
                finishedIndex = index
                if (step.succeeded) loaded.add(urls[index])
                next()
            }

            // [EN] A preloader page whose render process is gone ends the whole preload; the app is not ended.
            // [CN] 预加载页的渲染进程退出时结束整个预加载；App 不会因此被结束。
            override fun onRenderProcessGone(view: WebView, detail: android.webkit.RenderProcessGoneDetail): Boolean {
                // [EN] The renderer can go after the last page, when the end is already posted: it is reported once. [CN] 渲染进程可能在最后一页之后退出，此时结束已投递：只上报一次。
                if (index in urls.indices) {
                    index = urls.size - 1
                    next()
                }
                return true
            }
        }
        next()
        return true
    }

    /**
     * [EN] The page the preloader is on. A page counts only once it has started: the finish (or error) of the page that was just given up after a timeout
     *      arrives after the next `loadUrl` and must not be taken for the next page's. [CN] 预加载器当前的页面。页面开始后才算数：超时放弃的页面，
     *      其结束（或出错）回调会在下一次 `loadUrl` 之后到达，不能当作下一个页面的。
     */
    internal class Step {
        private var started = false
        var failed = false
            private set

        /** [EN] Whether the page counts as loaded: it started and had no error. [CN] 页面是否算加载成功：已开始且没有出错。 */
        val succeeded: Boolean get() = started && !failed

        fun reset() {
            started = false
            failed = false
        }

        fun pageStarted() {
            started = true
        }

        fun mainFrameError(sameAddress: Boolean) {
            if (started || sameAddress) failed = true
        }

        /**
         * [EN] Whether this finish ends the current page: the page has started, or the finish names [address], the page's own (a page that ends
         *      before its start event would else wait for the time limit). [CN] 此次结束是否属于当前页面：页面已开始，或结束事件给出的就是
         *      该页面自己的地址 [address]（否则在开始事件之前结束的页面要等到超时）。
         */
        fun ends(url: String?, address: String? = null, previous: String? = null): Boolean {
            // [EN] After the same address, a finish before the start may be the late one of the page before. [CN] 与上一个地址相同时，开始之前的结束可能是上一个页面迟到的结束。
            val repeated = address != null && previous != null && normalized(address) == normalized(previous)
            return url != "about:blank" && (started || (!repeated && url != null && address != null && normalized(url) == normalized(address)))
        }

        /** [EN] Scheme and host in lower case, an empty path as `/`, as the web view reports an address. [CN] 协议与主机小写、空路径记为 `/`，与 WebView 上报的地址一致。 */
        private fun normalized(address: String): String = runCatching {
            val uri = java.net.URI(address)
            val path = uri.rawPath.orEmpty().ifEmpty { "/" }
            "${uri.scheme.lowercase()}://${uri.rawAuthority.lowercase()}$path${uri.rawQuery?.let { "?$it" }.orEmpty()}${uri.rawFragment?.let { "#$it" }.orEmpty()}"
        }.getOrDefault(address)
    }

    private class Prerendered(val webView: CYLWebView) {
        val record = CYLPrerenderRecord()
        var finished = false
    }

    private val prerendered = LinkedHashMap<String, Prerendered>()

    /** [EN] How many pages [prerender] may hold at once; the oldest is destroyed for a new one. Default 1. [CN] [prerender] 同时保留的页面数量上限；超出时销毁最早的。默认 1。 */
    @JvmStatic
    var maximumPrerenderedPages: Int = 1

    /**
     * [EN] Off-screen prerender: loads [url] in a web view from [CYLWebViewPool] that is in no window, and keeps it
     *      until [takePrerenderedWebView] hands it out with the page already loaded. The page's scripts run while
     *      it is hidden (requests, timers, statistics), so use it for a page the user is about to open. Returns
     *      false when [url] is prerendered already. Call [discardPrerenderedPages] in `onTrimMemory`.
     * [CN] 离屏预渲染：在取自 [CYLWebViewPool]、不在任何 window 中的 WebView 里加载 [url] 并保留，
     *      直到 [takePrerenderedWebView] 把已加载好页面的 WebView 交出。页面脚本在隐藏期间就会运行（请求、定时器、统计），
     *      因此只用于用户即将打开的页面。[url] 已在预渲染时返回 false。请在 `onTrimMemory` 中调用 [discardPrerenderedPages]。
     *
     * @param configure [EN] runs before the page loads: register modules here. [CN] 在页面加载之前执行：在这里注册模块。
     */
    @JvmStatic
    @JvmOverloads
    fun prerender(context: Context, url: String, configure: ((CYLWebView) -> Unit)? = null): Boolean {
        check(Looper.myLooper() == Looper.getMainLooper()) { "CYLWebViewPreloader is used on the main thread only" }
        if (prerendered.containsKey(url)) return false
        while (prerendered.size >= maximumPrerenderedPages.coerceAtLeast(1)) {
            val oldest = prerendered.keys.first()
            prerendered.remove(oldest)?.let { CYLWebViewPool.give(it.webView) }
        }
        val webView = CYLWebViewPool.take(context.applicationContext)
        val entry = Prerendered(webView)
        webView.webViewClient = object : CYLWebViewClient() {
            override fun onPageStarted(view: WebView, url: String?, favicon: android.graphics.Bitmap?) {
                super.onPageStarted(view, url, favicon)
                entry.record.pageStarted(url)
            }

            override fun onPageCommitVisible(view: WebView, url: String?) {
                super.onPageCommitVisible(view, url)
                entry.record.pageCommitted(url)
            }

            // [EN] A web view in no window may report no visible commit. [CN] 不在任何 window 中的 WebView 可能不上报可见的提交。
            override fun doUpdateVisitedHistory(view: WebView, url: String?, isReload: Boolean) {
                super.doUpdateVisitedHistory(view, url, isReload)
                entry.record.historyStepped(url)
            }

            override fun onPageFinished(view: WebView, url: String?) {
                super.onPageFinished(view, url)
                entry.record.pageFinished(url)
                if (url != null && url != "about:blank") entry.finished = true
            }

            override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
                super.onReceivedError(view, request, error)
                if (request.isForMainFrame) entry.record.mainFrameFailed()
            }

            override fun onReceivedHttpError(view: WebView, request: WebResourceRequest, errorResponse: android.webkit.WebResourceResponse) {
                super.onReceivedHttpError(view, request, errorResponse)
                if (request.isForMainFrame) entry.record.mainFrameFailed()
            }

            override fun onReceivedSslError(view: WebView, handler: android.webkit.SslErrorHandler, error: android.net.http.SslError) {
                super.onReceivedSslError(view, handler, error)
                if (CYLSslErrorText.isMainFrame(error.url, url, view.url)) entry.record.mainFrameFailed()
            }
        }
        configure?.invoke(webView)
        prerendered[url] = entry
        webView.loadUrl(url)
        return true
    }

    /** [EN] True when the page of [url] has finished loading in its hidden web view. [CN] [url] 的页面在隐藏的 WebView 中加载完成后为 true。 */
    @JvmStatic
    fun hasFinishedPrerendering(url: String): Boolean = prerendered[url]?.let { it.finished && !it.webView.isRenderProcessGone } ?: false

    /**
     * [EN] The web view that holds the page of [url], for [context] (an activity), or null when [url] was not
     *      prerendered or its render process is gone. The page may still be loading ([hasFinishedPrerendering]).
     *      The web view has a plain [CYLWebViewClient] again: set your own. Give it back with [CYLWebViewPool.give].
     * [CN] 返回保存着 [url] 页面的 WebView，用于 [context]（Activity）；[url] 未预渲染或其渲染进程已退出时返回 null。
     *      页面可能仍在加载（见 [hasFinishedPrerendering]）。WebView 的 client 恢复为普通的 [CYLWebViewClient]：请设置自己的。
     *      用完后通过 [CYLWebViewPool.give] 归还。
     */
    @JvmStatic
    fun takePrerenderedWebView(context: Context, url: String): CYLWebView? = take(context, url)?.webView

    // [EN] For `loadPage`: a page that failed goes back to the pool, so the address is loaded the normal way. [CN] 供 `loadPage` 使用：加载失败的页面归还复用池，按普通方式加载该地址。
    internal fun takeForPage(context: Context, url: String): Pair<CYLWebView, CYLPrerenderRecord>? {
        val entry = take(context, url) ?: return null
        if (entry.record.failed) {
            CYLWebViewPool.give(entry.webView)
            return null
        }
        return entry.webView to entry.record
    }

    private fun take(context: Context, url: String): Prerendered? {
        check(Looper.myLooper() == Looper.getMainLooper()) { "CYLWebViewPreloader is used on the main thread only" }
        val entry = prerendered.remove(url) ?: return null
        val webView = entry.webView
        if (webView.isRenderProcessGone) {
            CYLWebViewPool.give(webView)
            return null
        }
        webView.webViewClient = CYLWebViewClient()
        (webView.context as? android.content.MutableContextWrapper)?.baseContext = context
        return entry
    }

    /** [EN] Gives every prerendered page that was not taken back to the pool. [CN] 把所有未被取走的预渲染页面归还复用池。 */
    @JvmStatic
    fun discardPrerenderedPages() {
        check(Looper.myLooper() == Looper.getMainLooper()) { "CYLWebViewPreloader is used on the main thread only" }
        val entries = prerendered.values.toList()
        prerendered.clear()
        entries.forEach { CYLWebViewPool.give(it.webView) }
    }
}
