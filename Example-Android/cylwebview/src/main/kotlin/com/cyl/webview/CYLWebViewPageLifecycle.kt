package com.cyl.webview

import com.chenyilong.cyldeallocblockexecutor.WebPage
import com.chenyilong.cyldeallocblockexecutor.WebPageController

/**
 * [EN] One page shown in the web view, from the start of its load until the next page starts or the web view is
 *      destroyed: CYLDeallocBlockExecutor's `WebPage`, the owner object of the page (`index`, `url`, `document`, `registry`).
 * [CN] WebView 中展示的一个页面：从开始加载，到下一个页面开始加载或 WebView 被销毁为止。即 CYLDeallocBlockExecutor 的 `WebPage`，
 *      页面的 owner 对象（`index`、`url`、`document`、`registry`）。
 */
typealias CYLWebViewPage = WebPage

/**
 * [EN] The lifecycle of the pages of one web view: a thin use of CYLDeallocBlockExecutor's `WebPageController`
 *      (docs/instructions/lifecycle.md, rule 5). A cleanup registered for the current page is a cleanup of that page's
 *      document scope (`WebPage.document`), and it runs once when the page goes away: a navigation or a reload
 *      ([pageStarted]) or the destruction of the web view ([destroy]). The controller also fires the library's web page
 *      events (`LifecycleEvent.webPageDidStart`, `webPageDidCommit`, `webPageDidFinish`, `webPageDidFail`, `webPageDidLeave`): add blocks for
 *      them on [controller]`.registry`. It has no Android class in it, so it is tested on the JVM. Not thread-safe: use it
 *      on the main thread, as the WebView callbacks are.
 * [CN] 一个 WebView 中各页面的生命周期：对 CYLDeallocBlockExecutor 的 `WebPageController` 的一层薄封装
 *      （docs/instructions/lifecycle.md 规则 5）。为当前页面注册的清理动作即该页面文档作用域（`WebPage.document`）的清理动作，
 *      在页面离开时执行一次：导航或刷新（[pageStarted]），或 WebView 销毁（[destroy]）。控制器还会发出该库的网页事件
 *      （`LifecycleEvent.webPageDidStart`、`webPageDidCommit`、`webPageDidFinish`、`webPageDidFail`、`webPageDidLeave`）：在 [controller]`.registry`
 *      上添加对应的 block。不含任何 Android 类，可在 JVM 上测试。非线程安全：与 WebView 的回调一样，在主线程使用。
 */
class CYLWebViewPageLifecycle {
    /**
     * [EN] CYLDeallocBlockExecutor's controller behind this object: its `registry` takes blocks for the web page events of
     *      every page. Report the pages through the methods of this class, not through the controller.
     * [CN] 本对象背后的 CYLDeallocBlockExecutor 控制器：其 `registry` 可为每个页面的网页事件添加 block。
     *      页面的各个时刻请通过本类的方法上报，不要直接调用控制器。
     */
    val controller = WebPageController(this)

    /**
     * [EN] The page that is shown; index 0 is the blank page before the first load.
     * [CN] 当前展示的页面；index 为 0 的是首次加载之前的空白页。
     */
    val currentPage: CYLWebViewPage get() = controller.currentPage

    /** [EN] True after [destroy]. [CN] 调用 [destroy] 之后为 true。 */
    val isDestroyed: Boolean get() = controller.isDestroyed

    /** [EN] How many cleanups wait for the current page to go away. [CN] 等待当前页面离开的清理动作数量。 */
    val pageCleanupCount: Int get() = currentPage.document.cleanupCount

    /**
     * [EN] Registers [cleanup] for the current page; it runs once, when that page goes away. With a [key], it replaces the
     *      cleanup registered before under that key for this page. Returns the identifier for [cancelPageCleanup].
     *      After [destroy] there is no page: [cleanup] runs at once and 0 is returned.
     * [CN] 为当前页面注册 [cleanup]；在该页面离开时执行一次。带 [key] 时替换本页面此前以同一 key 注册的清理动作。
     *      返回可用于 [cancelPageCleanup] 的标识。[destroy] 之后已没有页面：[cleanup] 立即执行，返回 0。
     */
    @JvmOverloads
    fun addPageCleanup(key: String? = null, cleanup: () -> Unit): Int = currentPage.document.addCleanup(key, cleanup)

    /** [EN] Removes a cleanup of the current page without running it; true when one was removed. [CN] 移除当前页面的一个清理动作且不执行；确有移除时返回 true。 */
    fun cancelPageCleanup(identifier: Int): Boolean = currentPage.document.cancelCleanup(identifier = identifier)

    /**
     * [EN] A page starts to load at [url] (a navigation or a reload): the cleanups of the page before it run, in the order
     *      they were registered, then [currentPage] is the new page. Call it from `WebViewClient.onPageStarted`.
     * [CN] 页面开始加载 [url]（导航或刷新）：先按注册顺序执行上一个页面的清理动作，然后 [currentPage] 变为新页面。
     *      在 `WebViewClient.onPageStarted` 中调用。
     */
    @JvmOverloads
    fun pageStarted(url: String? = null) {
        controller.pageStarted(url)
        addresses.clear()
        url?.let { addresses.add(it) }
        val held = heldHttpFailure ?: return
        // [EN] Kept over one start of another address (a redirect may start with the first one), then forgotten.
        // [CN] 跨过一次其他地址的开始仍保留（重定向的开始可能带首个地址），之后丢弃。
        if (!deliverHttpFailure(url)) {
            if (held.passedAStart) heldHttpFailure = null else held.passedAStart = true
        }
    }

    /**
     * [EN] The first content of the current page is visible (`WebViewClient.onPageCommitVisible`): `webPageDidCommit` fires,
     *      once per page. A [url] the page never had is the commit of the page before and is ignored. The page keeps its own
     *      address: the one given here can be older. Returns whether it fired.
     * [CN] 当前页面的首批内容已可见（`WebViewClient.onPageCommitVisible`）：发出 `webPageDidCommit`，每个页面一次。页面从未有过的 [url]
     *      属于上一个页面的提交，忽略。页面保留自己的地址：这里传入的可能是旧地址。返回是否发出。
     */
    @JvmOverloads
    fun pageCommitted(url: String? = null): Boolean = currentPage.isStarted && had(url) && controller.pageCommitted(null)

    // [EN] The addresses the current page had since its start; a start without an address leaves it open. [CN] 当前页面自开始以来用过的地址；开始时没有地址则不作限定。
    private val addresses = HashSet<String>()

    private fun had(url: String?): Boolean = url == null || addresses.isEmpty() || url in addresses

    // [EN] The page whose document is committed: an HTTP error that arrives now belongs to a later one. [CN] 文档已提交的页面：此后到达的 HTTP 错误属于之后的页面。
    private var committedPage: CYLWebViewPage? = null

    /**
     * [EN] The navigation of the current page is committed (`WebViewClient.doUpdateVisitedHistory`, and only that).
     * [CN] 当前页面的导航已提交（仅来自 `WebViewClient.doUpdateVisitedHistory`）。
     */
    fun documentCommitted() {
        committedPage = currentPage
    }

    /** [EN] The load was stopped: an HTTP error still waiting for its page is forgotten. [CN] 加载已停止：丢弃仍在等待其页面的 HTTP 错误。 */
    fun loadStopped() {
        heldHttpFailure = null
    }

    /**
     * [EN] The server answered the main document at [url] with [status], 400 or more
     *      (`WebViewClient.onReceivedHttpError`): `webPageDidFail` fires once, with [status] as the code. The answer
     *      usually arrives before the start of its page; it is then held until that page starts, or, after a redirect,
     *      until it finishes. The page shown before is never failed by it. True: the current page was committed already, so
     *      the error is held for the next one.
     * [CN] 服务器以 400 及以上的 [status] 应答了 [url] 的主文档（`WebViewClient.onReceivedHttpError`）：发出一次
     *      `webPageDidFail`，[status] 为错误码。应答通常早于其页面的开始到达，此时保留到该页面开始时发出；重定向后则保留到它结束时。
     *      此前展示的页面不会因此失败。返回 true：当前页面已提交，错误保留给下一个页面。
     */
    fun httpFailed(url: String?, status: Int, description: String? = null): Boolean {
        val page = currentPage
        val committed = committedPage === page
        heldHttpFailure = HttpFailure(url, status, description, if (committed) page else null)
        if (page.url == url) deliverHttpFailure(url)
        return committed
    }

    private class HttpFailure(
        val url: String?,
        val status: Int,
        val description: String?,
        val notFor: CYLWebViewPage?,
        var passedAStart: Boolean = false,
    )

    private var heldHttpFailure: HttpFailure? = null

    private fun deliverHttpFailure(url: String?): Boolean {
        val held = heldHttpFailure ?: return false
        val page = currentPage
        // [EN] A page that failed is not finished either: an error of the same address that arrives now is the next page's.
        // [CN] 已失败的页面同样未结束：此时到达的同一地址的错误属于下一个页面。
        val anotherPage = held.url != url || page === held.notFor
        val ended = page.isFinished || page.isFailed
        if (anotherPage || !page.isStarted || ended) return false
        heldHttpFailure = null
        controller.pageFailed(url, held.status, held.description)
        return true
    }

    /**
     * [EN] The current page finished loading (`WebViewClient.onPageFinished`): `webPageDidFinish` fires, once per page and
     *      never for a page that failed.
     * [CN] 当前页面加载完成（`WebViewClient.onPageFinished`）：发出 `webPageDidFinish`，每个页面一次，加载失败的页面不发。
     */
    fun pageFinished(url: String? = null) {
        // [EN] A page that started after the answer and ends without it: the answer was not for it. So is an end with no
        //      start since, when the page shown is done already: the answer's page never started.
        // [CN] 在应答之后开始、结束时仍未匹配的页面：应答并非针对它。应答之后没有任何开始、而当前页面早已结束或失败时的结束同样如此：
        //      应答对应的页面从未开始。
        val page = currentPage
        val pageDone = page.isFinished || page.isFailed
        if (!deliverHttpFailure(url) && heldHttpFailure?.let { it.passedAStart || pageDone } == true) heldHttpFailure = null
        controller.pageFinished(url)
    }

    /**
     * [EN] The main document of the current page could not be loaded: `webPageDidFail` fires, once per page. A failure
     *      reported before the start of its page (an HTTP error arrives with the response's headers) is not passed on:
     *      the controller would open a page for it, and `WebViewClient.onPageStarted` opens that page a moment later.
     * [CN] 当前页面的主文档加载失败：发出 `webPageDidFail`，每个页面一次。早于页面开始上报的失败（HTTP 错误随响应头到达）不会转交：
     *      否则控制器会为它新开一个页面，而 `WebViewClient.onPageStarted` 随后还会再开一次。
     */
    fun pageFailed(url: String? = null, description: String? = null) {
        // [EN] [httpFailed] holds this failure for its own page. [CN] [httpFailed] 正为其自身页面保留该失败。
        if (heldHttpFailure?.let { it.url == url } == true) return
        val page = currentPage
        if (page.isStarted && !page.isFinished && had(url)) controller.pageFailed(url, 0, description)
    }

    /**
     * [EN] A redirect without a callback (a form POST answered 307 or 308) reached [url]: a page still loading takes it as one of its
     *      addresses, so [pageFailed] counts its failure. The page keeps its own address.
     * [CN] 没有回调的重定向（307 或 308 应答的表单 POST）到达了 [url]：仍在加载的页面将其记为自己的地址之一，因此 [pageFailed] 认可其失败。
     *      页面保留自己的地址。
     */
    internal fun redirectedTo(url: String) {
        if (currentPage.isStarted && !currentPage.isFinished) addresses.add(url)
    }

    /**
     * [EN] The address of the current page changed without a new page (`WebViewClient.doUpdateVisitedHistory`: a redirect,
     *      a fragment, `pushState`): [currentPage]`.url` follows it.
     * [CN] 当前页面的地址变化但页面未更换（`WebViewClient.doUpdateVisitedHistory`：重定向、fragment、`pushState`）：
     *      [currentPage]`.url` 随之更新。
     */
    fun addressChanged(url: String?) {
        url?.let { addresses.add(it) }
        controller.historyUpdated(url)
    }

    /**
     * [EN] The web view is destroyed: the cleanups of the current page run. Call it before `WebView.destroy()`.
     * [CN] WebView 被销毁：执行当前页面的清理动作。在 `WebView.destroy()` 之前调用。
     */
    fun destroy() = controller.destroy()
}
