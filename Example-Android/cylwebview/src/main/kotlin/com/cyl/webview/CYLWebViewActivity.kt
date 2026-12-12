package com.cyl.webview

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.os.Bundle
import android.text.InputType
import android.util.TypedValue
import android.view.ViewGroup
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.inputmethod.EditorInfo
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.widget.FrameLayout
import android.widget.LinearLayout
import androidx.activity.OnBackPressedCallback
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.cyl.placeholder.CYLPlaceholderAction
import com.cyl.placeholder.CYLPlaceholderActionHandler
import com.cyl.placeholder.CYLPlaceholderHUD
import com.cyl.placeholder.CYLPlaceholderScenario
import com.cyl.placeholder.CYLPlaceholderStackView
import com.cyl.search.CYLSearchBarPreset
import com.cyl.search.CYLSearchBarView
import com.cyl.search.CYLSearchBarViewDelegate
import com.cyl.search.CYLSearchView
import com.cyl.search.CYLTextAutocapitalizationType
import com.cyl.search.CYLTextAutocorrectionType

/**
 * [EN] A page that shows one URL in a [CYLWebView], with the parts of docs/instructions/lifecycle.md, each from the
 *      library that owns it and through its public API only (this file is the only one of the core that needs them;
 *      the engine, the dispatcher and [CYLWebView] compile without):
 *      - the address field: CYLSearchViewController's [CYLSearchBarView] in a toolbar above the page ([createAddressBar]);
 *      - loading progress: CYLTableViewPlaceHolder's HUD ([CYLPlaceholderHUD]) over the page ([onLoadProgressChanged]);
 *      - a failed load of the main frame: CYLTableViewPlaceHolder's placeholder with a Retry button ([onPageLoadFailed]);
 *      - pull to refresh: CYLRefresh, added by `CYLSearchView.setRefreshHandler`; it reloads ([onPullToRefresh]);
 *      - the lifecycle of the page: [pageLifecycle], kept with CYLDeallocBlockExecutor.
 *      Back goes back in the page's history first. Subclass it and register modules in [onWebViewCreated]. The web view's
 *      `WebViewClient` and `WebChromeClient` are the activity's: override the `on…` methods here instead of replacing them.
 * [CN] 用 [CYLWebView] 展示一个 URL 的页面，包含 docs/instructions/lifecycle.md 规定的各部分，均来自各自所属的库，且只使用其公开 API
 *      （核心中只有本文件需要这些库；引擎、分发器与 [CYLWebView] 不依赖它们即可编译）：
 *      - 地址栏：CYLSearchViewController 的 [CYLSearchBarView]，位于页面上方的工具栏中（[createAddressBar]）；
 *      - 加载进度：CYLTableViewPlaceHolder 的 HUD（[CYLPlaceholderHUD]），覆盖在页面之上（[onLoadProgressChanged]）；
 *      - 主 frame 加载失败：CYLTableViewPlaceHolder 带“重试”按钮的占位页（[onPageLoadFailed]）；
 *      - 下拉刷新：CYLRefresh，通过 `CYLSearchView.setRefreshHandler` 添加；触发后重新加载（[onPullToRefresh]）；
 *      - 页面生命周期：[pageLifecycle]，由 CYLDeallocBlockExecutor 管理。
 *      返回键先在网页历史中后退。继承后在 [onWebViewCreated] 中注册模块。WebView 的 `WebViewClient` 与 `WebChromeClient`
 *      由本 Activity 持有：请重写这里的 `on…` 方法，不要替换它们。
 */
open class CYLWebViewActivity : AppCompatActivity(), CYLSearchBarViewDelegate {
    lateinit var webView: CYLWebView
        private set

    /**
     * [EN] The activity's content: a vertical column with the toolbar of the address field (when there is no action bar)
     *      and the page, which takes the space that is left. A subclass may add its own views to it in [onWebViewCreated].
     * [CN] Activity 的内容：纵向排列，依次为地址栏所在的工具栏（没有 ActionBar 时）与网页区域（占据剩余空间）。
     *      子类可在 [onWebViewCreated] 中向其中添加自己的视图。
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

    private lateinit var pageContainer: FrameLayout
    private lateinit var progressHUD: CYLPlaceholderHUD
    private var errorView: CYLPlaceholderStackView? = null

    // [EN] The address whose failure was reported before its onPageStarted (an HTTP error arrives with the response's
    //      headers, the page starts when the response is committed): that page start must keep the error page.
    // [CN] 在 onPageStarted 之前就已报告失败的地址（HTTP 错误随响应头到达，而页面在响应提交时才开始）：该次页面开始须保留错误页。
    private var failedBeforeStart: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        webView = CYLWebView(this, null, createBridgeConfig())
        webView.webViewClient = object : CYLWebViewClient() {
            override fun onPageStarted(view: WebView, url: String?, favicon: Bitmap?) {
                super.onPageStarted(view, url, favicon)
                this@CYLWebViewActivity.onPageStarted(url)
            }

            override fun onPageFinished(view: WebView, url: String?) {
                super.onPageFinished(view, url)
                this@CYLWebViewActivity.onPageFinished(url)
            }

            // [EN] Called for every committed navigation, also after a redirect and for Back. [CN] 每次导航提交时调用，包括重定向之后与后退。
            override fun doUpdateVisitedHistory(view: WebView, url: String?, isReload: Boolean) {
                super.doUpdateVisitedHistory(view, url, isReload)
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

            override fun onReceivedTitle(view: WebView, title: String?) {
                if (intent.getStringExtra(EXTRA_TITLE) == null) supportActionBar?.title = title
            }
        }
        pageContainer = FrameLayout(this).apply {
            addView(webView, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        }
        contentView = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            addView(pageContainer, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
        }
        // [EN] embedInToolbar puts the bar into the action bar's toolbar when the theme has one, else into a toolbar it
        //      adds at the top of contentView (CYLSearchViewController's own example does the same).
        // [CN] 主题带 ActionBar 时，embedInToolbar 把搜索栏放进 ActionBar 的工具栏；否则在 contentView 顶部添加一个工具栏
        //      （与 CYLSearchViewController 自己的示例相同）。
        addressBar = createAddressBar()?.also {
            it.delegate = this
            it.embedInToolbar(this, contentView)
        }
        setContentView(contentView)
        // [EN] With target SDK 35 the window is edge to edge: keep the content clear of the system bars, the cutout and the keyboard (the window no longer resizes for it).
        // [CN] 目标 SDK 35 起窗口为全面屏布局：让内容避开系统栏、刘海区域与输入法（窗口不再随输入法调整大小）。
        ViewCompat.setOnApplyWindowInsetsListener(contentView) { view, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout() or WindowInsetsCompat.Type.ime())
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            WindowInsetsCompat.CONSUMED
        }
        // [EN] Pull to refresh: CYLSearchView moves the web view into CYLTableViewPlaceHolder's CYLRefreshLayout, which lets
        //      a pull start only while the web view cannot scroll up (the page is at its top).
        // [CN] 下拉刷新：CYLSearchView 把 WebView 移入 CYLTableViewPlaceHolder 的 CYLRefreshLayout；只有 WebView 无法再向上滚动
        //      （页面位于顶部）时才能开始下拉。
        CYLSearchView.setRefreshHandler({ onPullToRefresh() }, webView)
        progressHUD = CYLPlaceholderHUD(this, pageContainer)
        // [EN] The page has the focus at the start, not the address field (outside touch mode the first focusable view would take it).
        // [CN] 启动时焦点在网页上，而不是地址栏（非触摸模式下，第一个可获得焦点的视图会取得焦点）。
        webView.requestFocus()
        intent.getStringExtra(EXTRA_TITLE)?.let { supportActionBar?.title = it }
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                if (webView.canGoBack()) webView.goBack() else finish()
            }
        })
        registerEngineCleanup()
        onWebViewCreated(webView)
        intent.getStringExtra(EXTRA_URL)?.let { webView.loadUrl(it) }
    }

    /**
     * [EN] The settings of the bridge, asked for once, before the web view is created. Override it to name the origins that get the bridge.
     * [CN] 桥的设置，在创建 WebView 之前取一次。重写它以指定可以使用桥的来源。
     */
    protected open fun createBridgeConfig(): CYLJSBridgeConfig = CYLJSBridgeConfig()

    /** [EN] Register modules and change settings here, before the page loads. [CN] 在此注册模块、修改设置（页面加载之前）。 */
    protected open fun onWebViewCreated(webView: CYLWebView) {}

    // region [EN] Address field (docs/instructions/examples.md, rules 10 to 13) [CN] 地址栏（docs/instructions/examples.md 规则 10 至 13）

    /**
     * [EN] Creates the address field, asked for once. The default is a [CYLSearchBarView] with the navigation preset, the
     *      URL keyboard, no capitalisation, no correction, Go as the return key, Cancel while editing, and the whole text
     *      selected on focus. Override it to change the field (`super.createAddressBar()?.apply { … }`) or return null
     *      for a page without one. The activity is its delegate.
     * [CN] 创建地址栏，只调用一次。默认是 [CYLSearchBarView]：导航栏预设、URL 键盘、不自动大写、不自动纠错、回车键为“前往”、
     *      编辑时显示取消、获得焦点时全选。重写它可修改地址栏（`super.createAddressBar()?.apply { … }`），返回 null 则不显示。
     *      Activity 是它的 delegate。
     */
    protected open fun createAddressBar(): CYLSearchBarView? = CYLSearchBarView(this).apply {
        applyPreset(CYLSearchBarPreset.NavigationField)
        keyboardType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_URI
        autocapitalizationType = CYLTextAutocapitalizationType.None
        autocorrectionType = CYLTextAutocorrectionType.No
        returnKeyType = EditorInfo.IME_ACTION_GO
        showsCancelButtonWhenEditing = true
        // [EN] The bar has no property for it; `textField` is its public text field (docs/Lifecycle.md, gaps). [CN] 搜索栏没有对应属性；`textField` 是它公开的输入框（见 docs/Lifecycle.md 的缺口）。
        textField.setSelectAllOnFocus(true)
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
        val background = TypedValue().also { theme.resolveAttribute(android.R.attr.colorBackground, it, true) }
        val retry: CYLPlaceholderActionHandler = { onRetryLoad() }
        errorView = CYLPlaceholderStackView(this, CYLPlaceholderScenario.RetryOutlinedButton, mapOf(CYLPlaceholderAction.Retry to retry)).also {
            it.setBackgroundColor(background.data)
            // [EN] Touches do not reach the page under it. [CN] 触摸不会传到下面的网页。
            it.isClickable = true
            pageContainer.addView(it, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        }
    }

    /** [EN] Retry on the error page: loads the failed address again. [CN] 错误页上的“重试”：重新加载失败的地址。 */
    protected open fun onRetryLoad() = webView.reload()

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

    override fun onDestroy() {
        pageLifecycle.destroy()
        progressHUD.dismiss()
        (webView.parent as? ViewGroup)?.removeView(webView)
        webView.destroy()
        super.onDestroy()
    }

    companion object {
        const val EXTRA_URL = "com.cyl.webview.URL"
        const val EXTRA_TITLE = "com.cyl.webview.TITLE"
        private const val ENGINE_CLEANUP_KEY = "com.cyl.webview.engine"

        @JvmStatic
        @JvmOverloads
        fun intent(context: Context, url: String, title: String? = null): Intent =
            Intent(context, CYLWebViewActivity::class.java).putExtra(EXTRA_URL, url).putExtra(EXTRA_TITLE, title)
    }
}
