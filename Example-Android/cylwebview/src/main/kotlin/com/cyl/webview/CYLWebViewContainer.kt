package com.cyl.webview

import android.content.Context
import android.graphics.Bitmap
import android.text.InputType
import android.util.TypedValue
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.inputmethod.EditorInfo
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.widget.FrameLayout
import android.widget.LinearLayout
import com.cyl.placeholder.CYLPlaceholderAction
import com.cyl.placeholder.CYLPlaceholderActionHandler
import com.cyl.placeholder.CYLPlaceholderHUD
import com.cyl.placeholder.CYLPlaceholderScenario
import com.cyl.placeholder.CYLPlaceholderStackView
import com.cyl.refresh.layout.CYLRefreshLayout
import com.cyl.refresh.layout.listener.ScrollBoundaryDecider
import com.cyl.search.CYLSearchBarBackForwardButtonStyle
import com.cyl.search.CYLSearchBarPreset
import com.cyl.search.CYLSearchBarView
import com.cyl.search.CYLSearchBarViewDelegate
import com.cyl.search.CYLSearchNavigationBar
import com.cyl.search.CYLSearchView
import com.cyl.search.CYLTextAutocapitalizationType
import com.cyl.search.CYLTextAutocorrectionType

/**
 * [EN] The container of the core: one [CYLWebView] with the parts of docs/instructions/lifecycle.md, each from the
 *      library that owns it and through its public API only (this file is the only one of the core that needs them;
 *      the engine, the dispatcher and [CYLWebView] compile without):
 *      - the address field: CYLSearchViewController's [CYLSearchBarView] in a toolbar above the page ([createAddressBar]);
 *      - loading progress: CYLTableViewPlaceHolder's HUD ([CYLPlaceholderHUD]) over the page ([onLoadProgressChanged]);
 *      - a failed load of the main frame: CYLTableViewPlaceHolder's placeholder with a Retry button ([onPageLoadFailed]);
 *      - pull to refresh: CYLRefresh, added by `CYLSearchView.setRefreshHandler`; it reloads ([onPullToRefresh]);
 *      - the lifecycle of the page: [pageLifecycle], kept with CYLDeallocBlockExecutor.
 *      It is a plain object with a view ([createView]), so every host shows the same container: [CYLWebViewActivity] (a
 *      whole screen) and [CYLWebViewFragment] (a page of a tab bar, or any other fragment host). Subclass it and register
 *      modules in [onWebViewCreated]. The web view's `WebViewClient` and `WebChromeClient` are the container's: override
 *      the `on…` methods here instead of replacing them. The host calls [destroy] when its view goes away.
 * [CN] 核心的容器：一个 [CYLWebView]，加上 docs/instructions/lifecycle.md 规定的各部分，均来自各自所属的库，且只使用其公开 API
 *      （核心中只有本文件需要这些库；引擎、分发器与 [CYLWebView] 不依赖它们即可编译）：
 *      - 地址栏：CYLSearchViewController 的 [CYLSearchBarView]，位于页面上方的工具栏中（[createAddressBar]）；
 *      - 加载进度：CYLTableViewPlaceHolder 的 HUD（[CYLPlaceholderHUD]），覆盖在页面之上（[onLoadProgressChanged]）；
 *      - 主 frame 加载失败：CYLTableViewPlaceHolder 带“重试”按钮的占位页（[onPageLoadFailed]）；
 *      - 下拉刷新：CYLRefresh，通过 `CYLSearchView.setRefreshHandler` 添加；触发后重新加载（[onPullToRefresh]）；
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

    /** [EN] True after [createView]. [CN] 调用 [createView] 之后为 true。 */
    val isViewCreated: Boolean get() = ::contentView.isInitialized

    private lateinit var pageContainer: FrameLayout
    private lateinit var progressHUD: CYLPlaceholderHUD
    private var errorView: CYLPlaceholderStackView? = null

    // [EN] The address whose failure was reported before its onPageStarted (an HTTP error arrives with the response's
    //      headers, the page starts when the response is committed): that page start must keep the error page.
    // [CN] 在 onPageStarted 之前就已报告失败的地址（HTTP 错误随响应头到达，而页面在响应提交时才开始）：该次页面开始须保留错误页。
    private var failedBeforeStart: String? = null

    // [EN] Whether the page was scrolled to its top when the finger went down (see createView, pull to refresh).
    // [CN] 手指按下时页面是否位于顶部（见 createView 中的下拉刷新）。
    private var dragStartedAtTop = true

    /**
     * [EN] Builds the web view and the container's view, then calls [onWebViewCreated]. Call it once; the host shows the
     *      view it returns ([contentView]).
     * [CN] 创建 WebView 与容器的视图，然后调用 [onWebViewCreated]。只调用一次；宿主展示返回的视图（[contentView]）。
     */
    fun createView(): LinearLayout {
        check(!isViewCreated) { "createView() was already called" }
        // [EN] The frame sees every touch before the refresh layout inside it does: it records where the drag starts.
        // [CN] 该容器先于其中的刷新布局收到每次触摸：在此记录拖动的起点。
        pageContainer = object : FrameLayout(context) {
            override fun onInterceptTouchEvent(event: MotionEvent): Boolean {
                if (event.actionMasked == MotionEvent.ACTION_DOWN) dragStartedAtTop = !webView.canScrollVertically(-1)
                return super.onInterceptTouchEvent(event)
            }
        }
        installWebView()
        contentView = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            addView(pageContainer, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
        }
        addressBar = createAddressBar()?.also {
            it.delegate = addressBarDelegate
            embedAddressBar(it)
        }
        progressHUD = CYLPlaceholderHUD(context, pageContainer)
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

    // [EN] The address of the last committed page: what a new web view loads after the render process was gone.
    // [CN] 最近一次提交的页面地址：渲染进程退出后，新的 WebView 加载它。
    private var lastCommittedAddress: String? = null

    // [EN] When the last rebuild happened: a page that ends its render process on every load must not loop.
    // [CN] 上一次重建的时间：每次加载都会使渲染进程退出的页面不能造成死循环。
    private var lastRebuildUptime = 0L

    /**
     * [EN] The render process of the web view is gone (it crashed, or the system took its memory while the app was
     *      in the background): the screen would stay blank. The dead web view is destroyed, a new one takes its
     *      place and loads the address that was shown. A second loss within [REBUILD_QUIET_MILLIS] shows the error
     *      page with its retry button instead, so a page that crashes on load does not loop.
     * [CN] WebView 的渲染进程已退出（崩溃，或 App 在后台时被系统回收内存）：屏幕会一直空白。销毁失效的 WebView，
     *      新建一个放回原位并加载原先显示的地址。在 [REBUILD_QUIET_MILLIS] 内再次退出时改为显示带重试按钮的错误页，
     *      避免“一加载就崩溃”的页面造成死循环。
     */
    protected open fun onWebViewRenderProcessGone(didCrash: Boolean) {
        val address = lastCommittedAddress
        val now = SystemClock.uptimeMillis()
        val again = lastRebuildUptime != 0L && now - lastRebuildUptime < REBUILD_QUIET_MILLIS
        lastRebuildUptime = now
        val dead = webView
        // [EN] The refresh layout that wraps the web view goes with it. [CN] 包裹 WebView 的刷新布局随它一起移除。
        var wrapper: View = dead
        while (wrapper.parent is View && wrapper.parent !== pageContainer) wrapper = wrapper.parent as View
        if (wrapper !== dead && wrapper.parent === pageContainer) pageContainer.removeView(wrapper)
        progressHUD.dismiss()
        destroyWebView(dead)
        installWebView()
        renderProcessRebuildCount += 1
        registerEngineCleanup()
        onWebViewCreated(webView)
        if (address == null) return
        if (again) onPageLoadFailed(address, "The page ended its process again") else webView.loadUrl(address)
    }

    // [EN] Makes the web view, wires it to the container and puts it at the back of the page area.
    // [CN] 创建 WebView，与容器接好，并放在页面区域的最底层。
    private fun installWebView() {
        webView = createWebView(createBridgeConfig())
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
                this@CYLWebViewContainer.onPageStarted(url)
            }

            override fun onPageFinished(view: WebView, url: String?) {
                super.onPageFinished(view, url)
                this@CYLWebViewContainer.onPageFinished(url)
            }

            // [EN] Called for every committed navigation, also after a redirect and for Back. [CN] 每次导航提交时调用，包括重定向之后与后退。
            override fun doUpdateVisitedHistory(view: WebView, url: String?, isReload: Boolean) {
                super.doUpdateVisitedHistory(view, url, isReload)
                if (url != null && url != "about:blank") lastCommittedAddress = url
                onAddressChanged(url)
            }

            override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
                super.onReceivedError(view, request, error)
                if (request.isForMainFrame) onPageLoadFailed(request.url?.toString(), error.description?.toString())
            }

            override fun onReceivedHttpError(view: WebView, request: WebResourceRequest, errorResponse: WebResourceResponse) {
                super.onReceivedHttpError(view, request, errorResponse)
                if (request.isForMainFrame) onPageLoadFailed(request.url?.toString(), "HTTP " + errorResponse.statusCode)
            }
        }
        webView.webChromeClient = object : CYLWebChromeClient() {
            override fun onProgressChanged(view: WebView, newProgress: Int) = onLoadProgressChanged(newProgress)

            override fun onReceivedTitle(view: WebView, title: String?) = this@CYLWebViewContainer.onReceivedTitle(title)
        }
        pageContainer.addView(webView, 0, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        // [EN] Pull to refresh: CYLSearchView moves the web view into CYLTableViewPlaceHolder's CYLRefreshLayout, which lets
        //      a pull start only while the web view cannot scroll up (the page is at its top).
        // [CN] 下拉刷新：CYLSearchView 把 WebView 移入 CYLTableViewPlaceHolder 的 CYLRefreshLayout；只有 WebView 无法再向上滚动
        //      （页面位于顶部）时才能开始下拉。
        CYLSearchView.setRefreshHandler({ onPullToRefresh() }, webView)
        // [EN] Only a drag that STARTED with the page at its top may become a pull: without this, a drag that starts in the
        //      middle of the page and reaches the top carries on into the pull and reloads. CYLRefresh has
        //      `CYLRefreshTriggerMode.OnEdge` for it, but records the start of a drag for a RecyclerView only
        //      (docs/Lifecycle.md, gaps), so the container records it (pageContainer above) and answers the layout's public
        //      `ScrollBoundaryDecider`. A decider replaces the layout's own check, so "at the top now" is asked here too.
        // [CN] 只有“开始时页面就在顶部”的拖动才能变成下拉：否则从页面中部开始、拖到顶部的手势会继续成为下拉并触发刷新。
        //      CYLRefresh 为此提供 `CYLRefreshTriggerMode.OnEdge`，但它只为 RecyclerView 记录拖动起点（见 docs/Lifecycle.md 的缺口），
        //      因此由容器记录（上面的 pageContainer），并通过刷新布局公开的 `ScrollBoundaryDecider` 作答。
        //      decider 会取代布局自身的判断，所以这里也判断“此刻位于顶部”。
        (webView.parent as? CYLRefreshLayout)?.setScrollBoundaryDecider(object : ScrollBoundaryDecider {
            override fun canRefresh(content: View): Boolean = dragStartedAtTop && !webView.canScrollVertically(-1)

            // [EN] The container has no footer. [CN] 容器没有上拉加载。
            override fun canLoadMore(content: View): Boolean = false
        })
    }

    /**
     * [EN] Goes back in the page's history. Returns false when there is no page to go back to (the host then leaves).
     * [CN] 在网页历史中后退。没有可后退的页面时返回 false（由宿主决定离开）。
     */
    fun goBack(): Boolean {
        if (!isViewCreated || !webView.canGoBack()) return false
        webView.goBack()
        return true
    }

    /**
     * [EN] The host's view goes away: the cleanups of the current page run, the web view is destroyed. Call it once.
     * [CN] 宿主的视图销毁：执行当前页面的清理动作并销毁 WebView。只调用一次。
     */
    fun destroy() {
        pageLifecycle.destroy()
        if (!isViewCreated) return
        progressHUD.dismiss()
        destroyWebView(webView)
    }

    /**
     * [EN] Makes the web view of this container. Override it together with [destroyWebView] to take it from
     *      [CYLWebViewPool] (`CYLWebViewPool.take(context)`; the pool's configuration applies, not [config]).
     * [CN] 创建本容器的 WebView。与 [destroyWebView] 一起重写即可从 [CYLWebViewPool] 取用
     *      （`CYLWebViewPool.take(context)`；此时使用复用池的配置，而不是 [config]）。
     */
    protected open fun createWebView(config: CYLJSBridgeConfig): CYLWebView = CYLWebView(context, null, config)

    /**
     * [EN] Ends the web view when the container is destroyed. Override it to give a pooled web view back
     *      (`CYLWebViewPool.give(webView)`).
     * [CN] 容器销毁时结束 WebView。重写它以归还复用池中的 WebView（`CYLWebViewPool.give(webView)`）。
     */
    protected open fun destroyWebView(webView: CYLWebView) {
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
     * [EN] Creates the address field, asked for once. The default is a [CYLSearchBarView] with the navigation preset, the
     *      URL keyboard, no capitalisation, no correction, Go as the return key, Cancel while editing, and the whole text
     *      selected on focus. Override it to change the field (`super.createAddressBar()?.apply { … }`) or return null
     *      for a page without one. [addressBarDelegate] is its delegate.
     * [CN] 创建地址栏，只调用一次。默认是 [CYLSearchBarView]：导航栏预设、URL 键盘、不自动大写、不自动纠错、回车键为“前往”、
     *      编辑时显示取消、获得焦点时全选。重写它可修改地址栏（`super.createAddressBar()?.apply { … }`），返回 null 则不显示。
     *      它的 delegate 是 [addressBarDelegate]。
     */
    protected open fun createAddressBar(): CYLSearchBarView? = CYLSearchBarView(context).apply {
        applyPreset(CYLSearchBarPreset.NavigationField)
        keyboardType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_URI
        autocapitalizationType = CYLTextAutocapitalizationType.None
        autocorrectionType = CYLTextAutocorrectionType.No
        returnKeyType = EditorInfo.IME_ACTION_GO
        showsCancelButtonWhenEditing = true
        // [EN] Back before the field and forward after it, enabled from the web view's history (updateBackForwardButtons).
        // [CN] 后退按钮在地址栏之前、前进按钮在其之后，根据 web view 的历史启用（updateBackForwardButtons）。
        showsBackForwardButtons = true
        backForwardButtonStyle = backForwardButtonStyle()
        // [EN] The bar has no property for it; `textField` is its public text field (docs/Lifecycle.md, gaps). [CN] 搜索栏没有对应属性；`textField` 是它公开的输入框（见 docs/Lifecycle.md 的缺口）。
        textField.setSelectAllOnFocus(true)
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
        addressBar?.let {
            it.canGoBack = webView.canGoBack()
            it.canGoForward = webView.canGoForward()
        }
    }

    // [EN] The buttons of the bar go through the history of the web view. [CN] 地址栏的按钮在 web view 的历史中前进后退。
    override fun searchBarViewBackButtonClicked(searchBarView: CYLSearchBarView) {
        if (webView.canGoBack()) webView.goBack()
    }

    override fun searchBarViewForwardButtonClicked(searchBarView: CYLSearchBarView) {
        if (webView.canGoForward()) webView.goForward()
    }

    /**
     * [EN] Turns what the user typed into the address to load. The default gives a text without a scheme one: http for
     *      this machine (localhost, 127.0.0.1, 10.0.2.2), https otherwise. CYLSearchBarView has no API for it yet.
     * [CN] 把用户输入的文本变为要加载的地址。默认给没有协议的文本补上协议：本机（localhost、127.0.0.1、10.0.2.2）用 http，
     *      其余用 https。CYLSearchBarView 暂无对应 API。
     */
    protected open fun addressForInput(text: String): String = when {
        Regex("^[A-Za-z][A-Za-z0-9+.-]*://").containsMatchIn(text) -> text
        Regex("^(localhost|127\\.0\\.0\\.1|10\\.0\\.2\\.2)([:/]|$)").containsMatchIn(text) -> "http://$text"
        else -> "https://$text"
    }

    /**
     * [EN] The address of the page changed (a navigation was committed, also after a redirect and for Back): the field
     *      shows it, unless the user is typing.
     * [CN] 页面地址发生变化（导航已提交，包括重定向之后与后退）：地址栏显示新地址，用户正在输入时除外。
     */
    protected open fun onAddressChanged(url: String?) {
        addressBar?.let { if (!it.isActive) it.text = url }
        updateBackForwardButtons()
    }

    // [EN] Go (the return key) and the search button: load the text. [CN] “前往”（回车键）与搜索按钮：加载输入的文本。
    override fun searchBarViewSearchButtonClicked(searchBarView: CYLSearchBarView) {
        val text = searchBarView.text.orEmpty().trim()
        if (text.isEmpty()) return
        val address = addressForInput(text)
        searchBarView.hideKeyboard()
        searchBarView.text = address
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
     *      run ([pageLifecycle]), an error page is removed, the progress HUD is shown.
     * [CN] 页面开始加载（`WebViewClient.onPageStarted`；刷新也是）。上一个页面已离开：执行其清理动作（[pageLifecycle]），
     *      移除错误页，显示进度 HUD。
     */
    protected open fun onPageStarted(url: String?) {
        pageLifecycle.pageStarted()
        registerEngineCleanup()
        if (url == null || url != failedBeforeStart) hideErrorView()
        failedBeforeStart = null
        // [EN] The field shows the address that loads; a load that fails never reaches doUpdateVisitedHistory.
        // [CN] 地址栏显示正在加载的地址；加载失败时不会走到 doUpdateVisitedHistory。
        onAddressChanged(url)
        // [EN] Before the first progress of this load arrives, WebView.getProgress() can still be the 100 of the page before.
        // [CN] 本次加载的第一个进度到达之前，WebView.getProgress() 可能仍是上一个页面的 100。
        onLoadProgressChanged(webView.progress.takeIf { it < 100 } ?: 0)
    }

    /**
     * [EN] The load ended (`WebViewClient.onPageFinished`; it is also called after a failed load): the HUD and the
     *      refresh indicator go away.
     * [CN] 加载结束（`WebViewClient.onPageFinished`；加载失败之后也会调用）：隐藏 HUD 与刷新指示。
     */
    protected open fun onPageFinished(url: String?) {
        failedBeforeStart = null
        progressHUD.dismiss()
        CYLSearchView.endRefreshing(webView)
    }

    /**
     * [EN] The load progress, 0 to 100 (`WebChromeClient.onProgressChanged`): shown as the progress bar of
     *      CYLTableViewPlaceHolder's HUD while a page loads; not during a pull to refresh, which has its own indicator.
     * [CN] 加载进度，0 到 100（`WebChromeClient.onProgressChanged`）：页面加载期间以 CYLTableViewPlaceHolder 的 HUD 进度条显示；
     *      下拉刷新期间不显示（它有自己的指示）。
     */
    protected open fun onLoadProgressChanged(progress: Int) {
        if (CYLSearchView.isRefreshing(webView)) return
        if (progress >= 100) progressHUD.dismiss() else progressHUD.showProgress(progress / 100f)
    }

    /**
     * [EN] The main frame could not be loaded (`onReceivedError`, or `onReceivedHttpError` with a status of 400 or
     *      more): CYLTableViewPlaceHolder's placeholder covers the page; its Retry button calls [onRetryLoad].
     * [CN] 主 frame 加载失败（`onReceivedError`，或状态码不小于 400 的 `onReceivedHttpError`）：用 CYLTableViewPlaceHolder 的
     *      占位页盖住网页；其“重试”按钮调用 [onRetryLoad]。
     */
    protected open fun onPageLoadFailed(url: String?, description: String?) {
        progressHUD.dismiss()
        CYLSearchView.endRefreshing(webView)
        failedBeforeStart = url
        if (errorView != null) return
        val background = TypedValue().also { context.theme.resolveAttribute(android.R.attr.colorBackground, it, true) }
        val retry: CYLPlaceholderActionHandler = { onRetryLoad() }
        errorView = CYLPlaceholderStackView(context, CYLPlaceholderScenario.RetryOutlinedButton, mapOf(CYLPlaceholderAction.Retry to retry)).also {
            it.setBackgroundColor(background.data)
            // [EN] Touches do not reach the page under it. [CN] 触摸不会传到下面的网页。
            it.isClickable = true
            pageContainer.addView(it, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        }
    }

    /** [EN] Retry on the error page: loads the failed address again. [CN] 错误页上的“重试”：重新加载失败的地址。 */
    protected open fun onRetryLoad() {
        // [EN] A web view that was made again after its render process was gone has no page to reload. [CN] 渲染进程退出后重建的 WebView 没有可重新加载的页面。
        val address = lastCommittedAddress
        if (webView.url == null && address != null) webView.loadUrl(address) else webView.reload()
    }

    /** [EN] The user pulled the page down at its top: reloads it. [CN] 用户在页面顶部下拉：重新加载。 */
    protected open fun onPullToRefresh() = webView.reload()

    // endregion

    private fun hideErrorView() {
        errorView?.let { pageContainer.removeView(it) }
        errorView = null
    }

    // [EN] What the engine keeps for a page is released with that page, through CYLDeallocBlockExecutor. [CN] 引擎为页面保留的内容随该页面一起释放，经由 CYLDeallocBlockExecutor。
    private fun registerEngineCleanup() {
        pageLifecycle.addPageCleanup(ENGINE_CLEANUP_KEY) { webView.engine.releasePageResources() }
    }

    private companion object {
        const val ENGINE_CLEANUP_KEY = "com.cyl.webview.engine"
        const val REBUILD_QUIET_MILLIS = 10_000L
    }
}
