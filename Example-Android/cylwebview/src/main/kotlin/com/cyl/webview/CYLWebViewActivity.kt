package com.cyl.webview

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.widget.LinearLayout
import androidx.activity.OnBackPressedCallback
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.cyl.search.CYLSearchBarView
import com.cyl.search.CYLSearchBarViewDelegate

/**
 * [EN] A screen that shows one URL in the core's container ([CYLWebViewContainer]: the address field, the progress HUD,
 *      the error page, pull to refresh and the page lifecycle of docs/instructions/lifecycle.md). The activity adds what
 *      a whole screen needs: the window insets, Back (the page's history first), the title of an action bar. Subclass it
 *      and register modules in [onWebViewCreated]; the `on…` and `create…` methods here are the container's, forwarded,
 *      so a subclass of the activity overrides them as before. For a page inside a tab bar use [CYLWebViewFragment].
 * [CN] 用核心的容器（[CYLWebViewContainer]：docs/instructions/lifecycle.md 规定的地址栏、进度 HUD、错误页、下拉刷新与页面生命周期）
 *      展示一个 URL 的整屏页面。Activity 只补充整屏所需的部分：窗口 insets、返回键（先在网页历史中后退）、ActionBar 标题。
 *      继承后在 [onWebViewCreated] 中注册模块；这里的 `on…` 与 `create…` 方法即容器的对应方法（转发），子类照旧重写即可。
 *      TabBar 中的页面请使用 [CYLWebViewFragment]。
 */
open class CYLWebViewActivity : AppCompatActivity(), CYLSearchBarViewDelegate {
    // [EN] The container whose hooks are the activity's methods below. [CN] 其各个钩子即下方 Activity 方法的容器。
    private inner class HostContainer : CYLWebViewContainer(this@CYLWebViewActivity) {
        override fun createBridgeConfig() = this@CYLWebViewActivity.createBridgeConfig()
        override fun onWebViewCreated(webView: CYLWebView) = this@CYLWebViewActivity.onWebViewCreated(webView)
        override fun onReceivedTitle(title: String?) {
            if (intent.getStringExtra(EXTRA_TITLE) == null) supportActionBar?.title = title
        }
        override val addressBarDelegate: CYLSearchBarViewDelegate get() = this@CYLWebViewActivity
        // [EN] embedInToolbar puts the bar into the action bar's toolbar when the theme has one, else into a toolbar it
        //      adds at the top of contentView (CYLSearchViewController's own example does the same).
        // [CN] 主题带 ActionBar 时，embedInToolbar 把搜索栏放进 ActionBar 的工具栏；否则在 contentView 顶部添加一个工具栏
        //      （与 CYLSearchViewController 自己的示例相同）。
        override fun embedAddressBar(addressBar: CYLSearchBarView) {
            addressBar.embedInToolbar(this@CYLWebViewActivity, contentView)
        }
        override fun createAddressBar() = this@CYLWebViewActivity.createAddressBar()
        override fun addressForInput(text: String) = this@CYLWebViewActivity.addressForInput(text)
        override fun onAddressChanged(url: String?) = this@CYLWebViewActivity.onAddressChanged(url)
        override fun onPageStarted(url: String?) = this@CYLWebViewActivity.onPageStarted(url)
        override fun onPageFinished(url: String?) = this@CYLWebViewActivity.onPageFinished(url)
        override fun onLoadProgressChanged(progress: Int) = this@CYLWebViewActivity.onLoadProgressChanged(progress)
        override fun onPageLoadFailed(url: String?, description: String?) = this@CYLWebViewActivity.onPageLoadFailed(url, description)
        override fun onRetryLoad() = this@CYLWebViewActivity.onRetryLoad()
        override fun onPullToRefresh() = this@CYLWebViewActivity.onPullToRefresh()
        override fun confirmFormResubmission(answer: (Boolean) -> Unit) = this@CYLWebViewActivity.confirmFormResubmission(answer)

        fun defaultCreateAddressBar() = super.createAddressBar()
        fun defaultAddressForInput(text: String) = super.addressForInput(text)
        fun defaultOnAddressChanged(url: String?) = super.onAddressChanged(url)
        fun defaultOnPageStarted(url: String?) = super.onPageStarted(url)
        fun defaultOnPageFinished(url: String?) = super.onPageFinished(url)
        fun defaultOnLoadProgressChanged(progress: Int) = super.onLoadProgressChanged(progress)
        fun defaultOnPageLoadFailed(url: String?, description: String?) = super.onPageLoadFailed(url, description)
        fun defaultOnRetryLoad() = super.onRetryLoad()
        fun defaultOnPullToRefresh() = super.onPullToRefresh()
        fun defaultConfirmFormResubmission(answer: (Boolean) -> Unit) = super.confirmFormResubmission(answer)
    }

    private val host = HostContainer()

    /** [EN] The core's container this screen shows. [CN] 本页面展示的核心容器。 */
    val container: CYLWebViewContainer get() = host

    val webView: CYLWebView get() = host.webView

    /**
     * [EN] The activity's content: the container's view, a vertical column with the toolbar of the address field (when
     *      there is no action bar) and the page. A subclass may add its own views to it in [onWebViewCreated].
     * [CN] Activity 的内容：容器的视图，纵向排列，依次为地址栏所在的工具栏（没有 ActionBar 时）与网页区域。
     *      子类可在 [onWebViewCreated] 中向其中添加自己的视图。
     */
    val contentView: LinearLayout get() = host.contentView

    /** [EN] The address field, or null when [createAddressBar] returned none. [CN] 地址栏；[createAddressBar] 返回 null 时为 null。 */
    val addressBar: CYLSearchBarView? get() = host.addressBar

    /** [EN] The lifecycle of the pages of [webView] (the container's). [CN] [webView] 中各页面的生命周期（即容器的）。 */
    val pageLifecycle: CYLWebViewPageLifecycle get() = host.pageLifecycle

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(host.createView())
        // [EN] With target SDK 35 the window is edge to edge: keep the content clear of the system bars, the cutout and the keyboard (the window no longer resizes for it).
        // [CN] 目标 SDK 35 起窗口为全面屏布局：让内容避开系统栏、刘海区域与输入法（窗口不再随输入法调整大小）。
        ViewCompat.setOnApplyWindowInsetsListener(contentView) { view, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout() or WindowInsetsCompat.Type.ime())
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            WindowInsetsCompat.CONSUMED
        }
        intent.getStringExtra(EXTRA_TITLE)?.let { supportActionBar?.title = it }
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                if (!host.goBack()) finish()
            }
        })
        intent.getStringExtra(EXTRA_URL)?.let { host.loadPage(it) }
    }

    /**
     * [EN] The settings of the bridge, asked for once, before the web view is created. Override it to name the origins that get the bridge.
     * [CN] 桥的设置，在创建 WebView 之前取一次。重写它以指定可以使用桥的来源。
     */
    protected open fun createBridgeConfig(): CYLJSBridgeConfig = CYLJSBridgeConfig()

    /**
     * [EN] Register modules and change settings here, before the page loads. It runs inside `onCreate`, before `setContentView`.
     * [CN] 在此注册模块、修改设置（页面加载之前）。它在 `onCreate` 中、`setContentView` 之前执行。
     */
    protected open fun onWebViewCreated(webView: CYLWebView) {}

    // region [EN] The container's methods, for a subclass of the activity (see [CYLWebViewContainer] for each) [CN] 容器的各方法，供 Activity 的子类重写（说明见 [CYLWebViewContainer]）

    /** [EN] [CYLWebViewContainer.createAddressBar]; null hides the field. The activity is its delegate. [CN] 同 [CYLWebViewContainer.createAddressBar]；返回 null 则不显示。Activity 是它的 delegate。 */
    protected open fun createAddressBar(): CYLSearchBarView? = host.defaultCreateAddressBar()

    /** [EN] [CYLWebViewContainer.addressForInput]. [CN] 同 [CYLWebViewContainer.addressForInput]。 */
    protected open fun addressForInput(text: String): String = host.defaultAddressForInput(text)

    /** [EN] [CYLWebViewContainer.onAddressChanged]. [CN] 同 [CYLWebViewContainer.onAddressChanged]。 */
    protected open fun onAddressChanged(url: String?) = host.defaultOnAddressChanged(url)

    // [EN] Go, Cancel and the end of editing: the container's behaviour. [CN] “前往”、取消与结束编辑：沿用容器的行为。
    override fun searchBarViewSearchButtonClicked(searchBarView: CYLSearchBarView) = host.searchBarViewSearchButtonClicked(searchBarView)

    override fun searchBarViewCancelButtonClicked(searchBarView: CYLSearchBarView) = host.searchBarViewCancelButtonClicked(searchBarView)

    override fun searchBarViewDidEndEditing(searchBarView: CYLSearchBarView) = host.searchBarViewDidEndEditing(searchBarView)

    // [EN] The stop button and the back and forward buttons of the field: the container's behaviour. [CN] 地址栏的停止按钮与前进后退按钮：沿用容器的行为。
    override fun searchBarViewStopButtonClicked(searchBarView: CYLSearchBarView) = host.searchBarViewStopButtonClicked(searchBarView)

    override fun searchBarViewBackButtonClicked(searchBarView: CYLSearchBarView) = host.searchBarViewBackButtonClicked(searchBarView)

    override fun searchBarViewForwardButtonClicked(searchBarView: CYLSearchBarView) = host.searchBarViewForwardButtonClicked(searchBarView)

    /** [EN] [CYLWebViewContainer.onPageStarted]. [CN] 同 [CYLWebViewContainer.onPageStarted]。 */
    protected open fun onPageStarted(url: String?) = host.defaultOnPageStarted(url)

    /** [EN] [CYLWebViewContainer.onPageFinished]. [CN] 同 [CYLWebViewContainer.onPageFinished]。 */
    protected open fun onPageFinished(url: String?) = host.defaultOnPageFinished(url)

    /** [EN] [CYLWebViewContainer.onLoadProgressChanged]. [CN] 同 [CYLWebViewContainer.onLoadProgressChanged]。 */
    protected open fun onLoadProgressChanged(progress: Int) = host.defaultOnLoadProgressChanged(progress)

    /** [EN] [CYLWebViewContainer.onPageLoadFailed]. [CN] 同 [CYLWebViewContainer.onPageLoadFailed]。 */
    protected open fun onPageLoadFailed(url: String?, description: String?) = host.defaultOnPageLoadFailed(url, description)

    /** [EN] Retry on the error page: loads the failed address again. [CN] 错误页上的“重试”：重新加载失败的地址。 */
    protected open fun onRetryLoad() = host.defaultOnRetryLoad()

    /** [EN] The user pulled the page down, in a drag that started with the page at its top: reloads it. [CN] 用户下拉页面（拖动开始时页面位于顶部）：重新加载。 */
    protected open fun onPullToRefresh() = host.defaultOnPullToRefresh()

    /** [EN] [CYLWebViewContainer.confirmFormResubmission]. [CN] 同 [CYLWebViewContainer.confirmFormResubmission]。 */
    protected open fun confirmFormResubmission(answer: (Boolean) -> Unit) = host.defaultConfirmFormResubmission(answer)

    // endregion

    override fun onDestroy() {
        host.destroy()
        super.onDestroy()
    }

    companion object {
        const val EXTRA_URL = "com.cyl.webview.URL"
        const val EXTRA_TITLE = "com.cyl.webview.TITLE"

        @JvmStatic
        @JvmOverloads
        fun intent(context: Context, url: String, title: String? = null): Intent =
            Intent(context, CYLWebViewActivity::class.java).putExtra(EXTRA_URL, url).putExtra(EXTRA_TITLE, title)
    }
}
