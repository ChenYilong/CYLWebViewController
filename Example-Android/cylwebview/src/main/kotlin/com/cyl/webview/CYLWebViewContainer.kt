package com.cyl.webview

import android.app.AlertDialog
import android.content.Context
import android.graphics.Bitmap
import android.net.http.SslError
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Message
import android.os.SystemClock
import android.view.ViewGroup
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.webkit.PermissionRequest
import android.webkit.SslErrorHandler
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.widget.FrameLayout
import android.widget.LinearLayout
import androidx.annotation.RequiresApi
import com.cyl.search.CYLSearchBarBackForwardButtonStyle
import com.cyl.search.CYLSearchBarPreset
import com.cyl.search.CYLSearchBarView
import com.cyl.search.CYLSearchBarViewDelegate
import com.cyl.search.CYLSearchNavigationBar
import com.cyl.search.CYLSearchPageLoadCoordinator
import com.cyl.search.CYLSearchURLCompletion

/**
 * [EN] The container of the core: one [CYLWebView] with the parts of docs/instructions/lifecycle.md. CYLSearchViewController
 *      coordinates them ([pageLoadCoordinator], a [CYLSearchPageLoadCoordinator]): the container reports the page's events
 *      to it and names no class of CYLTableViewPlaceHolder (this file is the only one of the core that needs the
 *      libraries; the engine, the dispatcher and [CYLWebView] compile without):
 *      - the address field: CYLSearchViewController's [CYLSearchBarView] in a toolbar above the page ([createAddressBar]),
 *        with a stop button while a page loads;
 *      - loading progress: CYLTableViewPlaceHolder's HUD as a thin bar along the top edge of the page ([onLoadProgressChanged]);
 *      - a failed load of the main frame: CYLTableViewPlaceHolder's "page load failed" placeholder with the error, the
 *        address and a Retry button ([onPageLoadFailed]);
 *      - pull to refresh: CYLRefresh, started only by a drag that began at the top of the page; it reloads ([onPullToRefresh]);
 *      - the lifecycle of the page: [pageLifecycle], kept with CYLDeallocBlockExecutor.
 *      It is a plain object with a view ([createView]), so every host shows the same container: [CYLWebViewActivity] (a
 *      whole screen) and [CYLWebViewFragment] (a page of a tab bar, or any other fragment host). Subclass it and register
 *      modules in [onWebViewCreated]. The web view's `WebViewClient` and `WebChromeClient` are the container's: override
 *      the `on…` methods here instead of replacing them. The host calls [destroy] when its view goes away.
 * [CN] 核心的容器：一个 [CYLWebView]，加上 docs/instructions/lifecycle.md 规定的各部分。它们由 CYLSearchViewController 协调
 *      （[pageLoadCoordinator]，即 [CYLSearchPageLoadCoordinator]）：容器只向它上报页面的各个时刻，不直接引用 CYLTableViewPlaceHolder 的类
 *      （核心中只有本文件需要这些库；引擎、分发器与 [CYLWebView] 不依赖它们即可编译）：
 *      - 地址栏：CYLSearchViewController 的 [CYLSearchBarView]，位于页面上方的工具栏中（[createAddressBar]），页面加载期间显示停止按钮；
 *      - 加载进度：CYLTableViewPlaceHolder 的 HUD，以页面顶部的细进度条显示（[onLoadProgressChanged]）；
 *      - 主 frame 加载失败：CYLTableViewPlaceHolder 的“页面加载失败”占位页，含错误信息、地址与“重试”按钮（[onPageLoadFailed]）；
 *      - 下拉刷新：CYLRefresh，只有从页面顶部开始的拖动才会触发；触发后重新加载（[onPullToRefresh]）；
 *      - 页面生命周期：[pageLifecycle]，由 CYLDeallocBlockExecutor 管理。
 *      它是一个带视图（[createView]）的普通对象，因此各种宿主展示的是同一个容器：[CYLWebViewActivity]（整屏）与
 *      [CYLWebViewFragment]（TabBar 的一个页面，或其他 Fragment 宿主）。继承后在 [onWebViewCreated] 中注册模块。WebView 的
 *      `WebViewClient` 与 `WebChromeClient` 由容器持有：请重写这里的 `on…` 方法，不要替换它们。宿主在其视图销毁时调用 [destroy]。
 */
open class CYLWebViewContainer(val context: Context) : CYLSearchBarViewDelegate {
    lateinit var webView: CYLWebView
        private set

    /**
     * [EN] The container's view: a vertical column with the toolbar of the address field and the page, which takes the
     *      space that is left. A subclass may add its own views to it in [onWebViewCreated].
     * [CN] 容器的视图：纵向排列，依次为地址栏所在的工具栏与网页区域（占据剩余空间）。子类可在 [onWebViewCreated] 中向其中添加自己的视图。
     */
    lateinit var contentView: LinearLayout
        private set

    /** [EN] The address field, or null when [createAddressBar] returned none. [CN] 地址栏；[createAddressBar] 返回 null 时为 null。 */
    var addressBar: CYLSearchBarView? = null
        private set

    /**
     * [EN] The lifecycle of the pages of [webView]. A module that keeps something for the page that is shown (a listener,
     *      a timer, a pending answer) registers its release here: `pageLifecycle.addPageCleanup { … }`.
     * [CN] [webView] 中各页面的生命周期。模块若为当前页面保留了内容（监听器、定时器、待应答的回调），在此注册其释放动作：
     *      `pageLifecycle.addPageCleanup { … }`。
     */
    val pageLifecycle = CYLWebViewPageLifecycle()

    /**
     * [EN] True keeps the page the server sent with a main frame answer of 401, 403 or 404: it counts as loaded. Default
     *      false: every status of 400 or more shows the error page. An answer with `Content-Length: 0` has no page to keep
     *      and shows the error page. A change counts for the next answer, not for the page on screen. A limit: an empty
     *      answer without a `Content-Length` (chunked, HTTP/2) shows WebView's own error page and counts as loaded.
     * [CN] 为 true 时保留主 frame 的 401、403、404 应答中服务器发来的页面，视为加载成功。默认 false：任何不小于 400 的状态码都显示错误页。
     *      `Content-Length: 0` 的应答没有可保留的页面，仍显示错误页。修改从下一个应答起生效，不影响屏幕上的页面。限制：
     *      没有 `Content-Length` 的空应答（分块传输、HTTP/2）显示 WebView 自带的错误页，并视为加载成功。
     */
    var keepsServerErrorPage: Boolean = false

    /** [EN] True after [createView]. [CN] 调用 [createView] 之后为 true。 */
    val isViewCreated: Boolean get() = ::contentView.isInitialized

    /**
     * [EN] CYLSearchViewController's coordinator of the page load, available after [createView]: it drives the address field
     *      (text, stop button, back and forward buttons), the progress bar, the error page and pull to refresh from the
     *      events the container reports. Change the look through it (`progressHUD`), read the load through its `state`.
     * [CN] CYLSearchViewController 的页面加载协调器，[createView] 之后可用：它根据容器上报的事件驱动地址栏（文本、停止按钮、
     *      前进后退按钮）、进度条、错误页与下拉刷新。可通过它调整外观（`progressHUD`），通过其 `state` 读取加载状态。
     */
    lateinit var pageLoadCoordinator: CYLSearchPageLoadCoordinator
        private set

    private lateinit var pageContainer: FrameLayout

    // [EN] What was reported of the current load: after [stopLoading] the WebView's late reports are dropped until the next load
    //      (see searchBarViewStopButtonClicked). [CN] 当前加载已上报的状态：[stopLoading] 之后丢弃 WebView 迟到的上报，直到下一次加载
    //      （见 searchBarViewStopButtonClicked）。
    private var loadReport = CYLLoadReport()

    // [EN] True while [onRetryLoad] runs. [CN] [onRetryLoad] 执行期间为 true。
    private var retrying = false

    /**
     * [EN] Builds the web view and the container's view, then calls [onWebViewCreated]. Call it once; the host shows the
     *      view it returns ([contentView]).
     * [CN] 创建 WebView 与容器的视图，然后调用 [onWebViewCreated]。只调用一次；宿主展示返回的视图（[contentView]）。
     */
    fun createView(): LinearLayout {
        check(!isViewCreated) { "createView() was already called" }
        pageContainer = FrameLayout(context)
        installWebView()
        contentView = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            addView(pageContainer, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
        }
        addressBar = createAddressBar()?.also {
            it.delegate = addressBarDelegate
            embedAddressBar(it)
        }
        installPageLoadCoordinator()
        // [EN] The page has the focus at the start, not the address field (outside touch mode the first focusable view would take it).
        // [CN] 启动时焦点在网页上，而不是地址栏（非触摸模式下，第一个可获得焦点的视图会取得焦点）。
        webView.requestFocus()
        registerEngineCleanup()
        onWebViewCreated(webView)
        return contentView
    }

    /**
     * [EN] How many times the web view was made again because its render process was gone.
     * [CN] 因渲染进程退出而重新创建 WebView 的次数。
     */
    var renderProcessRebuildCount: Int = 0
        private set

    /**
     * [EN] True when the last lost render process followed another one shortly: a subclass that gives a page again by itself
     *      (HTML text) shows the error page instead. Read it after `super.onWebViewRenderProcessGone`.
     * [CN] 最近一次渲染进程丢失紧跟在另一次之后时为 true：自行重新给出页面（HTML 文本）的子类应改为显示错误页。在
     *      `super.onWebViewRenderProcessGone` 之后读取。
     */
    protected var renderProcessLostAgain = false
        private set

    // [EN] The address of the last committed page: what a new web view loads after the render process was gone.
    // [CN] 最近一次提交的页面地址：渲染进程退出后，新的 WebView 加载它。
    private var lastCommittedAddress: String? = null

    // [EN] The address the main frame was asked to load (`onPageStarted` does not come before an SSL error): an SSL error of this address, or of the web view's pending address, is a failed page; one of another address is a sub-resource.
    // [CN] 主 frame 被要求加载的地址（SSL 错误之前不会有 `onPageStarted`）：该地址或 WebView 待加载地址的 SSL 错误是页面加载失败，其他地址的是子资源。
    private var startedAddress: String? = null

    // [EN] The main frame's latest request. A form POST and Back / Forward set no [startedAddress], but the request is seen
    //      (on a background thread). [CN] 主 frame 最近一次请求。表单 POST 与后退 / 前进不会设置 [startedAddress]，但请求能看到
    //      （在后台线程上）。
    // [EN] No callback announces the target of a POST redirected with 307 or 308: its certificate error is held until
    //      `onPageFinished` names it. [CN] 没有回调预告 307 或 308 重定向 POST 的目标地址：其证书错误暂存到 `onPageFinished` 给出该地址为止。
    @Volatile
    private var requestedAddress: String? = null
    private val heldSslErrors = CYLHeldSslErrors()

    // [EN] The address of the load that failed, until another page starts: Retry loads it. [CN] 加载失败的地址，直到下一个页面开始加载：“重试”加载它。
    private var failedAddress: String? = null

    // [EN] The form question that is open, and the dialog of the default one. [CN] 尚未应答的表单询问，以及默认实现的对话框。
    private val formQuestion = CYLOpenQuestion()
    private var formDialog: AlertDialog? = null

    // [EN] The address of the failure the error page shows: a form POST is not sent again over it. [CN] 错误页所显示失败的地址：其上不重新提交表单 POST。
    private val shownFailure = CYLShownFailure()

    // [EN] When the last rebuild happened: a page that ends its render process on every load must not loop.
    // [CN] 上一次重建的时间：每次加载都会使渲染进程退出的页面不能造成死循环。
    private var lastRebuildUptime = 0L

    /**
     * [EN] The render process of the web view is gone (it crashed, or the system took its memory while the app was
     *      in the background): the screen would stay blank. The dead web view is destroyed, a new one takes its
     *      place, with a new [pageLoadCoordinator], and loads the address that was shown. A second loss within
     *      [REBUILD_QUIET_MILLIS] shows the error page with its retry button instead, so a page that crashes on load
     *      does not loop.
     * [CN] WebView 的渲染进程已退出（崩溃，或 App 在后台时被系统回收内存）：屏幕会一直空白。销毁失效的 WebView，
     *      新建一个放回原位（同时新建 [pageLoadCoordinator]）并加载原先显示的地址。在 [REBUILD_QUIET_MILLIS] 内再次退出时
     *      改为显示带重试按钮的错误页，避免“一加载就崩溃”的页面造成死循环。
     */
    protected open fun onWebViewRenderProcessGone(didCrash: Boolean) {
        val address = lastCommittedAddress
        val now = SystemClock.uptimeMillis()
        val again = lastRebuildUptime != 0L && now - lastRebuildUptime < REBUILD_QUIET_MILLIS
        lastRebuildUptime = now
        val dead = webView
        // [EN] What the coordinator put around and above the dead web view (refresh layout, progress bar, error page)
        //      goes with it. [CN] 协调器放在失效 WebView 周围与上方的视图（刷新布局、进度条、错误页）随它一起移除。
        pageLoadCoordinator.pageLeft()
        pageContainer.removeAllViews()
        destroyWebView(dead)
        installWebView()
        installPageLoadCoordinator()
        renderProcessRebuildCount += 1
        registerEngineCleanup()
        renderProcessLostAgain = again
        onWebViewCreated(webView)
        // [EN] The new web view has no history and reports none by itself: a host would go on swallowing Back.
        // [CN] 新的 WebView 没有历史，也不会自行上报：宿主会一直吞掉返回键。
        updateBackForwardButtons()
        showPageAfterRenderProcessLoss(address, again)
    }

    /**
     * [EN] What the new web view shows after a lost render process: [address], the last committed one, is loaded again; a
     *      loss that follows another one shortly ([again]) shows the error page instead. A subclass that gave the page
     *      itself (HTML text) overrides this, so that only one side reports.
     * [CN] 渲染进程丢失后新 WebView 显示什么：重新加载最后提交的 [address]；紧接着再次丢失（[again]）时改为显示错误页。
     *      自行给出页面（HTML 文本）的子类重写本方法，使失败只由一方上报。
     */
    protected open fun showPageAfterRenderProcessLoss(address: String?, again: Boolean) {
        if (address == null) return
        startedAddress = address
        if (again) return onPageLoadFailed(address, "The page ended its process again")
        willLoad()
        webView.loadUrl(address)
    }

    // [EN] The prerendered web view [loadPage] took, until [installWebView] uses it; and the one that is shown now
    //      (it came from the pool and goes back to it).
    // [CN] [loadPage] 取到的预渲染 WebView，在 [installWebView] 使用之前暂存于此；以及当前正在显示的那个（它取自复用池，用完归还）。
    private var prerenderedForInstall: CYLWebView? = null
    private var shownPrerenderedWebView: CYLWebView? = null

    /**
     * [EN] Loads [url]. With [usesPrerenderedPages], and when `CYLWebViewPreloader.prerender` holds a web view for
     *      exactly this address, that web view takes the place of the container's own one instead: the page is there
     *      already and is not requested again. [onWebViewCreated] runs for it, so modules are registered on it; the
     *      page was loaded before that, so a page that calls a module while it loads must be ready to call it later.
     *      Call it after [createView], on the main thread.
     * [CN] 加载 [url]。开启 [usesPrerenderedPages] 且 `CYLWebViewPreloader.prerender` 正好保存着该地址的 WebView 时，
     *      改为用那个 WebView 替换容器自己的：页面已经在其中，不会再次请求。会为它调用 [onWebViewCreated]，因此模块会注册到它上面；
     *      但页面在此之前已加载，加载过程中就调用模块的页面需要能在之后再调用。须在 [createView] 之后、主线程上调用。
     */
    fun loadPage(url: String) {
        check(isViewCreated) { "loadPage() is called after createView()" }
        // [EN] A prerendered web view was made with the pool's configuration and its page has run with it: it is shown
        //      only when this container asks for the same origin rules, `requiresOriginScoping`, `ajaxConnectionFactory`,
        //      `ajaxMaxResponseBytes`, `ajaxSameSiteHosts` and Ajax hook switch.
        // [CN] 预渲染的 WebView 是按复用池配置创建的，页面也已按该配置运行：只有本容器要求相同的来源规则、`requiresOriginScoping`、
        //      `ajaxConnectionFactory`、`ajaxMaxResponseBytes`、`ajaxSameSiteHosts` 与 Ajax hook 开关时才显示它。
        val config = createBridgeConfig()
        val usable = usesPrerenderedPages && hasPoolOriginRules(config) && CYLWebViewPool.config.enableAjaxHook == config.enableAjaxHook
        val taken = if (usable) CYLWebViewPreloader.takeForPage(context, url) else null
        if (taken == null) {
            startedAddress = url
            willLoad()
            onNewNavigation()
            webView.loadUrl(url)
            return
        }
        val old = webView
        pageLoadCoordinator.pageLeft()
        pageContainer.removeAllViews()
        destroyWebView(old)
        val (prerendered, record) = taken
        prerenderedForInstall = prerendered
        installWebView()
        installPageLoadCoordinator()
        registerEngineCleanup()
        onWebViewCreated(webView)
        startedAddress = record.startedAddress ?: url
        (record.latestAddress ?: record.committedAddress)?.let { lastCommittedAddress = it }
        // [EN] The load events of this page went to the preloader: what it saw is reported here, so the field, the progress
        //      bar and the page lifecycle see the page. The rest the web view reports itself, the start too when there was
        //      none yet. [CN] 该页面的加载事件发生在预加载器中：在这里补报它见到的部分，使地址栏、进度条与页面生命周期得知该页面。
        //      其余由 WebView 自行上报；尚未开始时，开始事件也是如此。
        if (record.startedAddress == null) willLoad()
        record.replay(::onPageStarted, { pageLifecycle.documentCommitted(); onPageCommitted(it) }, ::onPageFinished, ::onAddressChanged)
    }

    // [EN] Makes the web view, wires it to the container and puts it at the back of the page area.
    // [CN] 创建 WebView，与容器接好，并放在页面区域的最底层。
    private fun installWebView() {
        loadReport = CYLLoadReport()
        shownFailure.gone()
        webView = prerenderedForInstall ?: createWebView(createBridgeConfig())
        heldSslErrors.clear()
        if (prerenderedForInstall != null) shownPrerenderedWebView = webView
        prerenderedForInstall = null
        // [EN] Posted: the dead web view must not be destroyed inside its own callback. To the main looper, not to
        //      the view: `View.post` of a view that is in no window waits until it is attached.
        // [CN] 延后执行：不能在失效 WebView 自己的回调中销毁它。投递到主线程 Looper 而不是 view：
        //      不在任何 window 中的 view，其 `View.post` 会一直等到被添加为止。
        webView.onRenderProcessGone = { gone, didCrash ->
            Handler(Looper.getMainLooper()).post { if (isViewCreated && gone === webView) onWebViewRenderProcessGone(didCrash) }
        }
        webView.webViewClient = object : CYLWebViewClient() {
            override fun onPageStarted(view: WebView, url: String?, favicon: Bitmap?) {
                super.onPageStarted(view, url, favicon)
                startedAddress = url
                this@CYLWebViewContainer.onPageStarted(url)
            }

            override fun onPageCommitVisible(view: WebView, url: String?) {
                super.onPageCommitVisible(view, url)
                onPageCommitted(url)
            }

            override fun onPageFinished(view: WebView, url: String?) {
                super.onPageFinished(view, url)
                // [EN] Read before the held error below: that one is not a failure of an earlier callback. [CN] 在下面的暂存错误之前读取：暂存错误不是此前回调报告的失败。
                val failedBefore = loadReport.failedAddress
                heldSslErrors.take(url, view.url)?.let { (failed, description) ->
                    pageLifecycle.redirectedTo(failed)
                    onPageLoadFailed(failed, description)
                }
                // [EN] A load that [stopLoading] or full progress closed is not ended twice; after a stop the address is the one shown. [CN] 已由 [stopLoading] 或满进度结束的加载不再结束第二次；停止之后上报实际显示的地址。
                if (loadReport.webViewFinished()) {
                    this@CYLWebViewContainer.onPageFinished(cylFinishedAddress(url, view.url, CYLLoadEnd(loadReport.dropsProgress, loadReport.pageStarted, view.progress), failedBefore))
                }
            }

            // [EN] Called for the main frame's link taps and server redirects (API 24+): the target is the address an SSL error may come from, and no `onPageStarted` comes before it. The load goes on (false). [CN] 主 frame 的链接点击与服务器重定向时调用（API 24+）：目标就是 SSL 错误可能来自的地址，且它之前没有 `onPageStarted`。加载继续（返回 false）。
            @RequiresApi(Build.VERSION_CODES.N)
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                if (request.isForMainFrame) {
                    startedAddress = request.url?.toString()
                    willLoad()
                }
                val overridden = super.shouldOverrideUrlLoading(view, request)
                if (!overridden && request.isForMainFrame && !request.isRedirect) onNewNavigation()
                return overridden
            }

            override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? {
                if (request.isForMainFrame) {
                    requestedAddress = request.url?.toString()
                    loadReport.requested()
                }
                return super.shouldInterceptRequest(view, request)
            }

            override fun onFormResubmission(view: WebView, dontResend: Message, resend: Message) {
                resubmit(view, dontResend, resend)
            }

            // [EN] Called for every committed navigation, also after a redirect and for Back. [CN] 每次导航提交时调用，包括重定向之后与后退。
            override fun doUpdateVisitedHistory(view: WebView, url: String?, isReload: Boolean) {
                super.doUpdateVisitedHistory(view, url, isReload)
                if (url != null && url != "about:blank") lastCommittedAddress = url
                if (url != null) onHistoryCommitted(url)
                heldSslErrors.clear()
                loadReport.historyStepped()
                pageLifecycle.documentCommitted()
                onAddressChanged(url)
            }

            override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
                super.onReceivedError(view, request, error)
                if (request.isForMainFrame) onPageLoadFailed(request.url?.toString(), error.description?.toString())
            }

            // [EN] The default cancels a bad certificate without `onReceivedError`, so the page stayed white and silent; the main frame now fails like any other load. The connection stays cancelled.
            // [CN] 默认实现会取消证书错误的连接，且不调用 `onReceivedError`，页面保持空白且没有任何提示；现在主 frame 与其他加载失败一样报错。连接仍被取消。
            override fun onReceivedSslError(view: WebView, handler: SslErrorHandler, error: SslError) {
                super.onReceivedSslError(view, handler, error)
                if (CYLSslErrorText.isMainFrame(error.url, startedAddress, view.url) || CYLSslErrorText.isMainFrame(error.url, requestedAddress, null)) {
                    // [EN] One failure for one load: an error of this address that was held before goes. [CN] 一次加载只失败一次：此前暂存的同一地址错误丢弃。
                    heldSslErrors.clear()
                    onPageLoadFailed(error.url, CYLSslErrorText.of(error.primaryError))
                } else {
                    // [EN] No callback names the target of a redirected form POST (307, 308): `onPageFinished` decides. [CN] 被重定向的表单 POST（307、308）的目标没有回调预告：由 `onPageFinished` 判断。
                    heldSslErrors.hold(error.url, CYLSslErrorText.of(error.primaryError))
                }
            }

            override fun onReceivedHttpError(view: WebView, request: WebResourceRequest, errorResponse: WebResourceResponse) {
                super.onReceivedHttpError(view, request, errorResponse)
                if (request.isForMainFrame && !cylKeepsServerPage(keepsServerErrorPage, errorResponse.statusCode, errorResponse.responseHeaders)) {
                    val description = "HTTP " + errorResponse.statusCode
                    // [EN] Over a committed page the error is the next page's: the coordinator lets go of this one, so the
                    //      error page stays when the next one starts. [CN] 在已提交的页面上，该错误属于下一个页面：协调器先放开本页面，
                    //      使下一个页面开始时错误页仍然保留。
                    if (pageLifecycle.httpFailed(request.url?.toString(), errorResponse.statusCode, description)) {
                        pageLoadCoordinator.pageFinished(webView.url)
                    }
                    onPageLoadFailed(request.url?.toString(), description)
                }
            }
        }
        webView.webChromeClient = object : CYLWebChromeClient() {
            override fun onProgressChanged(view: WebView, newProgress: Int) = onLoadProgressChanged(newProgress)

            override fun onReceivedTitle(view: WebView, title: String?) = this@CYLWebViewContainer.onReceivedTitle(title)

            override fun onPermissionRequest(request: PermissionRequest) = this@CYLWebViewContainer.onPermissionRequest(request)
        }
        pageContainer.addView(webView, 0, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
    }

    private fun installPageLoadCoordinator() {
        // [EN] CYLSearchViewController coordinates the rest: the field's text and stop button, the progress bar at the top edge
        //      (CYLTableViewPlaceHolder's HUD), the error page with Retry (its PageLoadFailed placeholder) and pull to refresh
        //      (its CYLRefresh with CYLRefreshTriggerMode.OnEdge: only a drag that started with the page at its top becomes a
        //      pull). Setting refreshHandler moves the web view into the refresh layout, so the web view has its parent first.
        // [CN] 其余部分由 CYLSearchViewController 协调：地址栏的文本与停止按钮、顶部的进度条（CYLTableViewPlaceHolder 的 HUD）、
        //      带“重试”的错误页（其 PageLoadFailed 占位页）以及下拉刷新（其 CYLRefresh，使用 CYLRefreshTriggerMode.OnEdge：
        //      只有开始时页面位于顶部的拖动才会成为下拉）。设置 refreshHandler 会把 WebView 移入刷新布局，因此须先让 WebView 有父视图。
        pageLoadCoordinator = CYLSearchPageLoadCoordinator(pageContainer, webView, addressBar).apply {
            retryHandler = {
                willLoad()
                retrying = true
                try {
                    onRetryLoad()
                } finally {
                    retrying = false
                }
            }
            refreshHandler = {
                willLoad()
                onPullToRefresh()
            }
        }
    }

    /**
     * [EN] Goes back in the page's history. On an error page that lies over the page before it (a certificate error: nothing was
     *      committed), the error page goes away and that page is there again. Returns false when there is no page to go back to
     *      (the host then leaves); the history a reused web view is about to clear does not count.
     * [CN] 在网页历史中后退。错误页盖在前一个页面之上时（证书错误：没有提交任何内容），移除错误页即回到该页面。没有可后退的页面时
     *      返回 false（由宿主决定离开）；复用的 WebView 即将清除的历史不算。
     */
    fun goBack(): Boolean {
        if (!isViewCreated) return false
        if (errorPageOverPage()) {
            showPageBelowErrorPage()
            return true
        }
        if (!cylCanGoBack(false, webView.clearsHistoryOnNextPage, webView.canGoBack())) return false
        willLoad()
        webView.goBack()
        return true
    }

    private fun nothingCommitted(): Boolean = cylNothingCommitted(webView.url, webView.clearsHistoryOnNextPage)

    private fun errorPageOverPage(): Boolean =
        cylErrorPageOverPage(pageLoadCoordinator.state.showsFailure, failedAddress, nothingCommitted(), webView.url, lastCommittedAddress)

    private fun showPageBelowErrorPage() {
        // [EN] The failed load may still go on (Back between an HTTP error's headers and its commit): it would replace the
        //      page without an error page. [CN] 失败的加载可能仍在进行（在 HTTP 错误的响应头与提交之间按后退）：它会换掉页面而没有错误页。
        webView.stopLoading()
        pageLifecycle.loadStopped()
        loadReport.stopped()
        heldSslErrors.clear()
        val shown = webView.url
        failedAddress = null
        shownFailure.gone()
        startedAddress = shown
        // [EN] The coordinator keeps a failed state until a page starts: it forgets the page, then takes the one that is there. [CN] 协调器在新页面开始前保持失败状态：先让它忘掉该页面，再接收仍在显示的页面。
        pageLoadCoordinator.pageLeft()
        onPageFinished(shown)
        onAddressChanged(shown)
    }

    /**
     * [EN] Loads the page again. While the error page is shown this is its Retry ([onRetryLoad]), so the address that
     *      failed is loaded, not the page behind it. With nothing committed yet (a first load that was stopped) the address that
     *      was asked for is loaded. Returns false before [createView], and when there is no address to load.
     * [CN] 重新加载页面。错误页展示时等同于其“重试”（[onRetryLoad]），即加载失败的那个地址，而不是它后面的页面。尚未提交任何页面时
     *      （首次加载被停止）加载被要求的地址。[createView] 之前，或没有可加载的地址时返回 false。
     */
    fun reload(): Boolean {
        if (!isViewCreated) return false
        val failed = failedAddress != null || pageLoadCoordinator.state.showsFailure
        val plan = cylReloadPlan(failed, retrying, nothingCommitted(), startedAddress, lastCommittedAddress)
        if (plan == CYLReloadPlan.Nothing) return false
        willLoad()
        when (plan) {
            CYLReloadPlan.Retry -> pageLoadCoordinator.retry()
            CYLReloadPlan.DefaultRetry -> loadFailedAddress()
            CYLReloadPlan.Reload -> webView.reload()
            is CYLReloadPlan.Load -> webView.loadUrl(plan.address)
            CYLReloadPlan.Nothing -> Unit
        }
        return true
    }

    /**
     * [EN] Stops the load, as the stop button of the address field does. A load that was reported is ended once, through
     *      [onPageFinished] with the address that is shown. Returns false before [createView].
     * [CN] 停止加载，与地址栏的停止按钮相同。已上报过的加载经 [onPageFinished] 结束一次，带实际显示的地址。[createView] 之前返回 false。
     */
    fun stopLoading(): Boolean {
        heldSslErrors.clear()
        if (!isViewCreated) return false
        formQuestion.drop()
        webView.stopLoading()
        pageLifecycle.loadStopped()
        if (loadReport.stopped()) onPageFinished(webView.url) else pageLoadCoordinator.pageFinished(webView.url)
        // [EN] A stopped Retry shows the page before again: the next reload() must not load the failed address.
        // [CN] 停止“重试”后显示的仍是之前的页面：下一次 reload() 不应再加载失败的地址。
        if (!pageLoadCoordinator.state.showsFailure) {
            failedAddress = null
            shownFailure.gone()
        }
        // [EN] The coordinator writes the field only on a change, and already holds the page that is shown: after Go and
        //      Stop the field would keep the address that never loaded.
        // [CN] 协调器只在变化时写地址栏，而它持有的已经是正在显示的页面：按“前往”后再停止，地址栏会一直保留从未加载的地址。
        val shown = webView.url
        addressBar?.let { if (!it.isActive && shown != null && shown != "about:blank") it.text = shown }
        return true
    }

    /**
     * [EN] A navigation that is not a step through the history starts: a link, [loadPage] or the address field.
     * [CN] 开始一次不属于历史前进后退的导航：链接、[loadPage] 或地址栏。
     */
    protected open fun onNewNavigation() {}

    /**
     * [EN] Call this before a load that goes to [webView] directly (`loadUrl`, `loadDataWithBaseURL`), so the progress of a load
     *      that follows [stopLoading] is shown.
     * [CN] 直接对 [webView] 发起加载（`loadUrl`、`loadDataWithBaseURL`）之前调用，使 [stopLoading] 之后的加载能显示进度。
     */
    protected fun willLoad() {
        formQuestion.drop()
        heldSslErrors.clear()
        loadReport.newLoad()
    }

    /**
     * [EN] The host's view goes away: the cleanups of the current page run, the web view is destroyed. Call it once.
     * [CN] 宿主的视图销毁：执行当前页面的清理动作并销毁 WebView。只调用一次。
     */
    fun destroy() {
        formQuestion.drop()
        pageLifecycle.destroy()
        if (!isViewCreated) return
        pageLoadCoordinator.pageLeft()
        destroyWebView(webView)
    }

    /**
     * [EN] Makes the web view of this container: a new one, or one of [CYLWebViewPool] when [usesWebViewPool] is true.
     * [CN] 创建本容器的 WebView：新建，或在 [usesWebViewPool] 为 true 时取自 [CYLWebViewPool]。
     */
    protected open fun createWebView(config: CYLJSBridgeConfig): CYLWebView {
        // [EN] A pooled web view was created with the pool's configuration. The origin rules cannot change afterwards, so
        //      the pool is used only when they are the same; the Ajax hook switch can, and is set to this container's value.
        // [CN] 池中的 WebView 是按复用池的配置创建的。来源规则之后无法修改，因此只有规则相同时才使用复用池；
        //      Ajax hook 开关可以修改，这里设置为本容器的值。
        if (usesWebViewPool && hasPoolOriginRules(config)) {
            return CYLWebViewPool.take(context).also {
                it.engine.isAjaxHookEnabled = config.enableAjaxHook
                // [EN] The next pooled screen gets a web view made ahead of time, without a `prepare` call of the app.
                // [CN] 下一个使用复用池的页面拿到提前创建的 WebView，App 无需调用 `prepare`。
                CYLWebViewPool.refillWhenIdle(context)
            }
        }
        return CYLWebView(context, null, config)
    }

    // [EN] True when a web view of the pool has what [config] asks for and cannot be changed later. [CN] 池中 WebView 具备 [config] 所要求且之后无法修改的设置时为 true。
    private fun hasPoolOriginRules(config: CYLJSBridgeConfig): Boolean {
        val pool = CYLWebViewPool.config
        return pool.allowedOriginRules == config.allowedOriginRules && pool.requiresOriginScoping == config.requiresOriginScoping &&
            pool.ajaxConnectionFactory === config.ajaxConnectionFactory &&
            pool.ajaxMaxResponseBytes == config.ajaxMaxResponseBytes &&
            pool.ajaxSameSiteHosts == config.ajaxSameSiteHosts
    }

    /**
     * [EN] true: the web view of this container comes from [CYLWebViewPool] and goes back to it in [destroy] (also after
     *      the render process was lost: the dead one is dropped by the pool, the new one is taken from it). The pool is
     *      used when [createBridgeConfig] names the same origin rules as `CYLWebViewPool.config`; otherwise a web view
     *      is made as usual. The pool fills itself: the first pooled screen makes its web view, and every take that
     *      leaves the pool empty makes a spare when the main thread is idle (`CYLWebViewPool.refillsWhenIdle`); calling
     *      `CYLWebViewPool.prepare` early only makes the very first screen faster too. Default false: a pooled web
     *      view keeps the `settings` of its last screen, so turn it on for screens that do not change them.
     * [CN] 为 true 时，本容器的 WebView 取自 [CYLWebViewPool]，并在 [destroy] 时归还（渲染进程丢失后同样如此：失效的那个被复用池丢弃，
     *      新的仍从池中取）。仅当 [createBridgeConfig] 的来源规则与 `CYLWebViewPool.config` 相同时才使用复用池，否则照常新建。复用池会自行补充：
     *      第一个使用复用池的页面自己创建 WebView，此后每次取用使复用池变空时，都会在主线程空闲时补充一个
     *      （`CYLWebViewPool.refillsWhenIdle`）；提前调用 `CYLWebViewPool.prepare` 只会让第一个页面也更快。默认 false：
     *      复用的 WebView 保留上一个页面设置的 `settings`，因此只对不修改它们的页面开启。
     */
    protected open val usesWebViewPool: Boolean get() = false

    /**
     * [EN] true: [loadPage] shows the web view `CYLWebViewPreloader.prerender` holds for the address, when there is
     *      one. That web view was made with `CYLWebViewPool.config`, so it is shown only when [createBridgeConfig]
     *      has the pool's origin rules, `requiresOriginScoping`, `ajaxConnectionFactory`, `ajaxMaxResponseBytes`,
     *      `ajaxSameSiteHosts` and Ajax hook switch (otherwise the page is loaded the normal way); it goes back to the
     *      pool in [destroy]. Default false.
     * [CN] 为 true 时，若 `CYLWebViewPreloader.prerender` 保存着该地址的 WebView，[loadPage] 会直接显示它。该 WebView 是按
     *      `CYLWebViewPool.config` 创建的，因此只有 [createBridgeConfig] 的来源规则、`requiresOriginScoping`、
     *      `ajaxConnectionFactory`、`ajaxMaxResponseBytes`、`ajaxSameSiteHosts` 与 Ajax hook 开关和复用池相同时才显示它
     *      （否则按普通方式加载页面）；它在 [destroy] 时归还复用池。默认 false。
     */
    protected open val usesPrerenderedPages: Boolean get() = false

    /**
     * [EN] The page asks for the camera, the microphone or another protected resource (`WebChromeClient.onPermissionRequest`).
     *      Refused by default. Override it to ask the user and call `request.grant(request.resources)`; the app needs the
     *      Android permission itself.
     * [CN] 页面请求摄像头、麦克风或其他受保护资源（`WebChromeClient.onPermissionRequest`）。默认拒绝。
     *      重写它以询问用户并调用 `request.grant(request.resources)`；App 自身需要相应的 Android 权限。
     */
    protected open fun onPermissionRequest(request: PermissionRequest) = request.deny()

    /**
     * [EN] A page that came from a form POST is loaded again (reload, pull to refresh): call [answer] once, true to send
     *      the form again. The default asks with a dialog. Not asked over an error page: there the address is loaded with GET.
     * [CN] 由表单 POST 得到的页面被再次加载（刷新、下拉刷新）：调用一次 [answer]，true 表示重新发送表单。默认弹出对话框询问。
     *      错误页上不询问：那里以 GET 加载该地址。
     */
    protected open fun confirmFormResubmission(answer: (Boolean) -> Unit) {
        formDialog = cylAskToResubmit(webView, answer)
    }

    // [EN] Without an answer the load never ends. [CN] 不应答则加载永远不会结束。
    private fun resubmit(view: WebView, dontResend: Message, resend: Message) {
        val failed = shownFailure.address
        if (failed != null) {
            dontResend.sendToTarget()
            startedAddress = failed
            willLoad()
            view.loadUrl(failed)
            return
        }
        val answer = formQuestion.ask({ yes ->
            formDialog = null
            if (view === webView) {
                if (yes) {
                    resend.sendToTarget()
                } else {
                    dontResend.sendToTarget()
                    loadReport.stopped()
                    onPageFinished(view.url)
                }
            }
        }, {
            formDialog?.dismiss()
            formDialog = null
            dontResend.sendToTarget()
        })
        confirmFormResubmission(answer)
    }

    /**
     * [EN] Ends the web view when the container is destroyed. Override it to give a pooled web view back
     *      (`CYLWebViewPool.give(webView)`).
     * [CN] 容器销毁时结束 WebView。重写它以归还复用池中的 WebView（`CYLWebViewPool.give(webView)`）。
     */
    protected open fun destroyWebView(webView: CYLWebView) {
        // [EN] `give` keeps a web view that came from the pool and destroys any other. [CN] `give` 保留取自复用池的 WebView，其余的销毁。
        if (usesWebViewPool || webView === shownPrerenderedWebView) {
            if (webView === shownPrerenderedWebView) shownPrerenderedWebView = null
            CYLWebViewPool.give(webView)
            return
        }
        (webView.parent as? ViewGroup)?.removeView(webView)
        webView.destroy()
    }

    /**
     * [EN] The settings of the bridge, asked for once, before the web view is created. Override it to name the origins that get the bridge.
     * [CN] 桥的设置，在创建 WebView 之前取一次。重写它以指定可以使用桥的来源。
     */
    protected open fun createBridgeConfig(): CYLJSBridgeConfig = CYLJSBridgeConfig()

    /** [EN] Register modules and change settings here, before the page loads. [CN] 在此注册模块、修改设置（页面加载之前）。 */
    protected open fun onWebViewCreated(webView: CYLWebView) {}

    /** [EN] The page's title changed (`WebChromeClient.onReceivedTitle`). Nothing by default. [CN] 网页标题变化（`WebChromeClient.onReceivedTitle`）。默认不处理。 */
    protected open fun onReceivedTitle(title: String?) {}

    /** [EN] The delegate given to the address field: the container. [CN] 交给地址栏的 delegate：容器自身。 */
    protected open val addressBarDelegate: CYLSearchBarViewDelegate get() = this

    /**
     * [EN] Puts the address field into the container: by default into a toolbar of CYLSearchViewController
     *      ([CYLSearchNavigationBar]) added at the top of [contentView].
     * [CN] 把地址栏放入容器：默认放进 CYLSearchViewController 的工具栏（[CYLSearchNavigationBar]），该工具栏添加在 [contentView] 顶部。
     */
    protected open fun embedAddressBar(addressBar: CYLSearchBarView) {
        val toolbar = CYLSearchNavigationBar(context)
        contentView.addView(toolbar, 0, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        addressBar.embedInToolbar(toolbar)
    }

    // region [EN] Address field (docs/instructions/examples.md, rules 10 to 13) [CN] 地址栏（docs/instructions/examples.md 规则 10 至 13）

    /**
     * [EN] Creates the address field, asked for once. The default is a [CYLSearchBarView] with the navigation preset and
     *      CYLSearchViewController's URL field input (`applyURLFieldInput()`: the URL keyboard, no capitalisation, no
     *      correction, Go as the return key, Cancel while editing, the whole text selected on focus). Override it to change the field (`super.createAddressBar()?.apply { … }`) or return null
     *      for a page without one. [addressBarDelegate] is its delegate.
     * [CN] 创建地址栏，只调用一次。默认是 [CYLSearchBarView]：导航栏预设，加上 CYLSearchViewController 的 URL 输入设置
     *      （`applyURLFieldInput()`：URL 键盘、不自动大写、不自动纠错、回车键为“前往”、编辑时显示取消、获得焦点时全选）。重写它可修改地址栏（`super.createAddressBar()?.apply { … }`），返回 null 则不显示。
     *      它的 delegate 是 [addressBarDelegate]。
     */
    protected open fun createAddressBar(): CYLSearchBarView? = CYLSearchBarView(context).apply {
        applyPreset(CYLSearchBarPreset.NavigationField)
        applyURLFieldInput()
        // [EN] Back before the field and forward after it, enabled from the web view's history (updateBackForwardButtons).
        // [CN] 后退按钮在地址栏之前、前进按钮在其之后，根据 web view 的历史启用（updateBackForwardButtons）。
        showsBackForwardButtons = true
        backForwardButtonStyle = backForwardButtonStyle()
    }

    /**
     * [EN] The look of the back and forward buttons: `Flat` (a solid circle) or `LiquidGlass` (translucent). Override it to
     *      switch the look, or set `addressBar.backForwardButtonStyle` at any time.
     * [CN] 前进后退按钮的外观：`Flat`（实心圆）或 `LiquidGlass`（半透明）。重写它以切换外观，也可随时设置
     *      `addressBar.backForwardButtonStyle`。
     */
    protected open fun backForwardButtonStyle(): CYLSearchBarBackForwardButtonStyle = CYLSearchBarBackForwardButtonStyle.Flat

    /**
     * [EN] Enables the back and forward buttons from the history of the web view (`canGoBack`, `canGoForward`).
     * [CN] 根据 web view 的历史（`canGoBack`、`canGoForward`）启用前进后退按钮。
     */
    protected open fun updateBackForwardButtons() {
        val canGoBack = cylCanGoBack(errorPageOverPage(), webView.clearsHistoryOnNextPage, webView.canGoBack())
        val canGoForward = !webView.clearsHistoryOnNextPage && webView.canGoForward()
        pageLoadCoordinator.historyChanged(canGoBack, canGoForward)
        reportedCanGoBack = canGoBack
        reportedCanGoForward = canGoForward
        onHistoryChanged(canGoBack, canGoForward)
    }

    /**
     * [EN] Whether [goBack] and a step forward can go anywhere now; reported when the buttons of the address field are updated,
     *      also when nothing changed. A host that handles the system Back key overrides it.
     * [CN] 此刻 [goBack] 与前进是否有页面可去；地址栏按钮更新时上报（即使没有变化）。处理系统返回键的宿主重写本方法。
     * [EN] A step inside an iframe may not be reported (not verified on a device).
     * [CN] iframe 内部的跳转可能不会上报（未在设备上验证）。
     */
    protected open fun onHistoryChanged(canGoBack: Boolean, canGoForward: Boolean) {}

    // [EN] The buttons of the bar go through the history of the web view. [CN] 地址栏的按钮在 web view 的历史中前进后退。
    override fun searchBarViewBackButtonClicked(searchBarView: CYLSearchBarView) {
        goBack()
    }

    override fun searchBarViewForwardButtonClicked(searchBarView: CYLSearchBarView) {
        goForwardInHistory()
    }

    internal fun goForwardInHistory(): Boolean {
        if (!isViewCreated || webView.clearsHistoryOnNextPage || !webView.canGoForward()) return false
        willLoad()
        webView.goForward()
        return true
    }

    // [EN] What [onHistoryChanged] reported last, for CYLWebBrowser. [CN] [onHistoryChanged] 最近一次上报的值，供 CYLWebBrowser 使用。
    internal var reportedCanGoBack = false
        private set
    internal var reportedCanGoForward = false
        private set

    // [EN] The stop button the field shows while a page loads. Kept in the container, because the coordinator has no "stopped"
    //      event (docs/Lifecycle.md, gaps). Seen on the emulator (WebView 145) for a load stopped before its response was
    //      committed: the WebView reports onPageFinished with the address that never loaded, and then one more progress below
    //      100, which the coordinator reads as a new load (the stop button stayed). So the container ends the loading state
    //      itself, drops the progress reports until the next load, and puts the address of the page that is still shown back.
    // [CN] 页面加载期间地址栏显示的停止按钮。保留在容器中处理，因为协调器没有“已停止”事件（见 docs/Lifecycle.md 的缺口）。
    //      在模拟器（WebView 145）上看到：停止一个响应尚未提交的加载时，WebView 会以从未加载成功的地址上报 onPageFinished，
    //      随后还会再上报一次小于 100 的进度，协调器把它当作新的加载（停止按钮一直显示）。因此由容器自行结束加载状态，
    //      在下一次加载之前丢弃进度上报，并把地址栏恢复为仍在显示的页面的地址。
    override fun searchBarViewStopButtonClicked(searchBarView: CYLSearchBarView) {
        stopLoading()
    }

    /**
     * [EN] Turns what the user typed into the address to load. The default is CYLSearchViewController's scheme completion
     *      (`CYLSearchURLCompletion.completedURL`): a text without a scheme gets http for `localhost` and IP literals
     *      (127.0.0.1, 10.0.2.2), https otherwise. Override it for another rule (a search for a text that is no address).
     * [CN] 把用户输入的文本变为要加载的地址。默认使用 CYLSearchViewController 的协议补全（`CYLSearchURLCompletion.completedURL`）：
     *      没有协议的文本，`localhost` 与 IP 字面量（127.0.0.1、10.0.2.2）补 http，其余补 https。
     *      需要其他规则时重写它（例如把不是地址的文本变为搜索）。
     */
    protected open fun addressForInput(text: String): String = CYLSearchURLCompletion.completedURL(text)

    /**
     * [EN] The address of the page changed (a navigation was committed, also after a redirect and for Back): the field
     *      shows it, unless the user is typing.
     * [CN] 页面地址发生变化（导航已提交，包括重定向之后与后退）：地址栏显示新地址，用户正在输入时除外。
     */
    protected open fun onAddressChanged(url: String?) {
        pageLifecycle.addressChanged(url)
        pageLoadCoordinator.addressChanged(url)
        updateBackForwardButtons()
    }

    // [EN] Go (the return key) and the search button: load the text. [CN] “前往”（回车键）与搜索按钮：加载输入的文本。
    override fun searchBarViewSearchButtonClicked(searchBarView: CYLSearchBarView) {
        val text = searchBarView.text.orEmpty().trim()
        if (text.isEmpty()) return
        val address = addressForInput(text)
        searchBarView.hideKeyboard()
        searchBarView.text = address
        willLoad()
        onNewNavigation()
        startedAddress = address
        webView.loadUrl(address)
    }

    // [EN] Cancel, or leaving the field in any other way, puts the address of the current page back.
    // [CN] 点击取消或以其他方式离开输入框时，恢复当前页面的地址。
    override fun searchBarViewCancelButtonClicked(searchBarView: CYLSearchBarView) {
        searchBarView.text = webView.url
    }

    override fun searchBarViewDidEndEditing(searchBarView: CYLSearchBarView) {
        searchBarView.text = webView.url
    }

    // endregion

    // region [EN] Load lifecycle (docs/instructions/lifecycle.md) [CN] 加载生命周期（docs/instructions/lifecycle.md）

    /**
     * [EN] A page starts to load (`WebViewClient.onPageStarted`; a reload too). The page before it is gone: its cleanups
     *      run ([pageLifecycle]); the coordinator removes an error page, shows the progress bar and the field's stop button.
     * [CN] 页面开始加载（`WebViewClient.onPageStarted`；刷新也是）。上一个页面已离开：执行其清理动作（[pageLifecycle]）；
     *      协调器移除错误页、显示进度条与地址栏的停止按钮。
     */
    protected open fun onPageStarted(url: String?) {
        formQuestion.drop()
        loadReport.started()
        failedAddress = null
        pageLifecycle.pageStarted(url)
        registerEngineCleanup()
        pageLoadCoordinator.pageStarted(url)
        shownFailure.pageStarted(pageLoadCoordinator.state.showsFailure)
        // [EN] The field shows the address that loads; a load that fails never reaches doUpdateVisitedHistory.
        // [CN] 地址栏显示正在加载的地址；加载失败时不会走到 doUpdateVisitedHistory。
        onAddressChanged(url)
    }

    // [EN] A navigation was committed (also a `pushState`): [url] is what the history holds now. [CN] 导航已提交（含 `pushState`）：[url] 是历史中当前的地址。
    protected open fun onHistoryCommitted(url: String) {}

    /**
     * [EN] The first content of the page is visible (`WebViewClient.onPageCommitVisible`, after [onPageStarted] and
     *      usually before [onPageFinished]): `webPageDidCommit` of [pageLifecycle] fires.
     * [CN] 页面首批内容已可见（`WebViewClient.onPageCommitVisible`，晚于 [onPageStarted]，通常早于 [onPageFinished]）：
     *      发出 [pageLifecycle] 的 `webPageDidCommit`。
     */
    protected open fun onPageCommitted(url: String?) {
        pageLifecycle.pageCommitted(url)
    }

    /**
     * [EN] The load ended (`WebViewClient.onPageFinished`; it is also called once after a failed load): the progress bar, the
     *      refresh indicator and the field's stop button go away. A load without a page start or end (a download, a 204) is
     *      ended here at full progress.
     * [CN] 加载结束（`WebViewClient.onPageFinished`；加载失败之后也会调用一次）：隐藏进度条、刷新指示与地址栏的停止按钮。
     *      没有页面开始与结束的加载（下载、204）在进度满时在此结束。
     */
    protected open fun onPageFinished(url: String?) {
        loadReport.ended()
        pageLifecycle.pageFinished(url)
        pageLoadCoordinator.pageFinished(url)
        // [EN] The history is settled when the load ends: the buttons follow it. [CN] 加载结束时历史已确定：按钮随之更新。
        updateBackForwardButtons()
    }

    /**
     * [EN] The load progress, 0 to 100 (`WebChromeClient.onProgressChanged`): shown as the thin bar of
     *      CYLTableViewPlaceHolder's HUD along the top edge while a page loads; not during a pull to refresh, which has its
     *      own indicator.
     * [CN] 加载进度，0 到 100（`WebChromeClient.onProgressChanged`）：页面加载期间以 CYLTableViewPlaceHolder 的 HUD 顶部细进度条显示；
     *      下拉刷新期间不显示（它有自己的指示）。
     */
    protected open fun onLoadProgressChanged(progress: Int) {
        if (loadReport.dropsProgress) return
        val shown = cylShownProgress(progress, webView.progress)
        val closes = loadReport.progressShown(shown)
        pageLoadCoordinator.progressChanged(shown / 100f)
        onLoadProgressShown(shown)
        // [EN] A download reports full progress, but no page start and no end. [CN] 下载只上报满进度，没有页面开始，也没有结束。
        if (closes) onPageFinished(loadReport.failedAddress ?: webView.url)
        // [EN] `pushState` and the error page of a failed load report progress too: only the loading state ends, nothing is reported. [CN] `pushState` 与失败加载的错误页也会上报进度：仅结束加载状态，不上报任何事件。
        if (loadReport.closesStateOnly) pageLoadCoordinator.pageFinished(webView.url)
    }

    /**
     * [EN] The progress that is shown: not called for what the WebView still reports after [stopLoading]. A host that passes
     *      progress on overrides this, not [onLoadProgressChanged].
     * [CN] 实际显示的进度：[stopLoading] 之后 WebView 仍上报的进度不会调用本方法。要转发进度的宿主重写本方法，而不是 [onLoadProgressChanged]。
     */
    protected open fun onLoadProgressShown(progress: Int) {}

    /**
     * [EN] The main frame could not be loaded (`onReceivedError`, or `onReceivedHttpError` with a status of 400 or
     *      more): CYLTableViewPlaceHolder's "page load failed" placeholder covers the page, with [description] and [url];
     *      its Retry button calls [onRetryLoad].
     * [CN] 主 frame 加载失败（`onReceivedError`，或状态码不小于 400 的 `onReceivedHttpError`）：用 CYLTableViewPlaceHolder 的
     *      “页面加载失败”占位页盖住网页，显示 [description] 与 [url]；其“重试”按钮调用 [onRetryLoad]。
     */
    protected open fun onPageLoadFailed(url: String?, description: String?) {
        failedAddress = url
        shownFailure.failed(url)
        loadReport.failed(url)
        pageLifecycle.pageFailed(url, description)
        pageLoadCoordinator.pageFailed(url, description)
        updateBackForwardButtons()
    }

    /** [EN] Retry on the error page: loads the failed address again. [CN] 错误页上的“重试”：重新加载失败的地址。 */
    protected open fun onRetryLoad() = loadFailedAddress()

    private fun loadFailedAddress() {
        // [EN] After an SSL error the web view still shows the page before, and a web view made again after its render process was gone shows none: `reload()` would not load the failed address.
        // [CN] SSL 错误之后 WebView 仍显示上一个页面，渲染进程退出后重建的 WebView 没有页面：`reload()` 都不会加载失败的地址。
        val address = cylRetryAddress(failedAddress, webView.url, lastCommittedAddress)
        if (address != null) webView.loadUrl(address) else webView.reload()
    }

    /** [EN] The user pulled the page down at its top: [reload]; with nothing to load the refresh ends at once. [CN] 用户在页面顶部下拉：执行 [reload]；没有可加载的内容时刷新立即结束。 */
    protected open fun onPullToRefresh() {
        if (!reload()) pageLoadCoordinator.pageFinished(webView.url)
    }

    // endregion

    // [EN] What the engine keeps for a page is released with that page, through CYLDeallocBlockExecutor. [CN] 引擎为页面保留的内容随该页面一起释放，经由 CYLDeallocBlockExecutor。
    private fun registerEngineCleanup() {
        pageLifecycle.addPageCleanup(ENGINE_CLEANUP_KEY) { webView.engine.releasePageResources() }
    }

    private companion object {
        const val ENGINE_CLEANUP_KEY = "com.cyl.webview.engine"
        const val REBUILD_QUIET_MILLIS = 10_000L
    }
}

/** [EN] Whether an answer of [status] keeps the server's page (`keepsServerErrorPage`). [CN] [status] 应答是否保留服务器页面（`keepsServerErrorPage`）。 */
internal fun cylKeepsServerPage(keeps: Boolean, status: Int, headers: Map<String, String>?): Boolean =
    keeps && (status == 401 || status == 403 || status == 404) &&
        headers?.entries?.none { it.key.equals("Content-Length", ignoreCase = true) && it.value.trim() == "0" } != false

/** [EN] What Retry loads: [failed] when the web view shows another page or none, else [committed] when it shows none; null: reload. [CN] “重试”要加载的地址：WebView 显示的是别的页面或没有页面时为 [failed]，否则没有页面时为 [committed]；null 表示刷新。 */
internal fun cylRetryAddress(failed: String?, shown: String?, committed: String?): String? = when {
    failed != null && failed != shown -> failed
    shown == null -> committed
    else -> null
}
