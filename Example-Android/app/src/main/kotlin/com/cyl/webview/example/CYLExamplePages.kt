package com.cyl.webview.example

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorFilter
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.widget.Button
import android.widget.LinearLayout
import androidx.core.view.WindowCompat
import androidx.fragment.app.Fragment
import com.cyl.classifymenu.CYLIndexPath
import com.cyl.classifymenu.CYLMenuDataSource
import com.cyl.classifymenu.CYLMenuDelegate
import com.cyl.classifymenu.CYLMenuFoldControl
import com.cyl.classifymenu.CYLMenuFoldControlContent
import com.cyl.classifymenu.CYLMenuFoldControlPosition
import com.cyl.classifymenu.CYLMenuSelectionMode
import com.cyl.classifymenu.CYLMenuStyle
import com.cyl.classifymenu.CYLTag
import com.cyl.classifymenu.CYLTagBackgroundStyle
import com.cyl.classifymenu.CYLTagListView
import com.cyl.classifymenu.CYLTagLongPressActions
import com.cyl.classifymenu.cyl_imageWithRenderingModeAlwaysOriginal
import com.cyl.search.CYLSearchBarPreset
import com.cyl.search.CYLSearchBarView
import com.cyl.search.CYLSearchBarViewDelegate
import com.cyl.search.CYLSearchNavigationBar
import com.cyl.search.CYLSearchView
import com.cyl.search.CYLSearchViewDelegate
import com.cyl.tabbar.cylClearBadge
import com.cyl.tabbar.cylShowBadgeValue
import com.cyl.webview.CYLJSBridgeConfig
import com.cyl.webview.CYLJSBridgeEngine
import com.cyl.webview.CYLJSBridgeMethod
import com.cyl.webview.CYLJSBridgeModule
import com.cyl.webview.CYLWebView
import com.cyl.webview.CYLWebViewActivity
import com.cyl.webview.CYLWebViewContainer
import com.cyl.webview.CYLWebViewPool
import com.cyl.webview.CYLWebViewFragment
import org.json.JSONObject

/** [EN] The shared demo page, in the app's assets (Example-Shared). [CN] 共用演示页面，位于应用的 assets（Example-Shared）。 */
const val CYL_EXAMPLE_PAGE = "file:///android_asset/web/index.html"

// [EN] The demo catalog every platform shares (Example-Shared/catalog/cyl_webview_catalog.json). A row with `native` (`browser.tabBar`,
//      `browser.searchBar`) has no `page`: Android has a native browser and opens it, a platform without one skips the row.
//      [CN] 各平台共用的示例目录（Example-Shared/catalog/cyl_webview_catalog.json）。带 `native`（`browser.tabBar`、`browser.searchBar`）的行
//      没有 `page`：Android 有原生浏览器，直接打开；没有原生浏览器的平台跳过该行。
private fun cylExampleCatalog(context: Context): JSONObject =
    JSONObject(context.assets.open("catalog/cyl_webview_catalog.json").bufferedReader().use { it.readText() })

// [EN] Opens a row of the catalog: a web page in [CYLExampleDemoActivity], or the browser demo ([CYLExampleWebBrowserActivity], the
//      `style` extra is tabBar or searchBar) for a row with `native`. [CN] 打开目录中的一行：网页在 [CYLExampleDemoActivity] 中打开，
//      带 `native` 的行打开浏览器演示（[CYLExampleWebBrowserActivity]，`style` 为 tabBar 或 searchBar）。
private fun cylExampleOpen(context: Context, item: JSONObject) {
    val native = item.optString("native")
    if (native.isNotEmpty()) {
        if (!native.startsWith("browser.")) return
        context.startActivity(Intent(context, CYLExampleWebBrowserActivity::class.java).putExtra("style", native.removePrefix("browser.")).putExtra("url", "https://github.com/ChenYilong"))
    } else {
        context.startActivity(Intent(context, CYLExampleDemoActivity::class.java).putExtra(CYLWebViewActivity.EXTRA_URL, "file:///android_asset/" + item.getString("page")))
    }
}

// [EN] The popular addresses every platform shares (Example-Shared/catalog/cyl_webview_addresses.json, key `popular`). An entry
//      without a scheme is a file of Example-Shared, as the catalog's `page` is: here it is in the app's assets.
// [CN] 各平台共用的热门地址（Example-Shared/catalog/cyl_webview_addresses.json 的 `popular` 键）。不带协议的条目是 Example-Shared 中的
//      文件（与目录的 `page` 相同）：在这里它位于应用的 assets 中。
private fun cylExamplePopularAddresses(context: Context): List<String> {
    val popular = JSONObject(context.assets.open("catalog/cyl_webview_addresses.json").bufferedReader().use { it.readText() }).getJSONArray("popular")
    return (0 until popular.length()).map { popular.getString(it) }.map { if ("://" in it) it else "file:///android_asset/$it" }
}

/**
 * [EN] The module the shared demo page (Example-Shared/web/index.html) talks to.
 * [CN] 共用演示页面（Example-Shared/web/index.html）所调用的模块。
 *
 * @param logsReport [EN] Whether the page's self-check is written to logcat (`adb logcat -s CYLWebViewDemo`). [CN] 是否把页面自检结果写入 logcat。
 * @param eventDispatched [EN] Called after the page asked for an event and it was dispatched. [CN] 页面请求事件且事件已派发后调用。
 * @param report [EN] Gets the page's self-check results. [CN] 接收页面的自检结果。
 */
class DemoModule(
    private val engine: CYLJSBridgeEngine,
    private val logsReport: Boolean = true,
    private val eventDispatched: () -> Unit = {},
    private val report: (JSONObject) -> Unit = {},
) : CYLJSBridgeModule {
    override val moduleName = "demo"
    override val methods = mapOf(
        "echo" to CYLJSBridgeMethod { params, callback -> callback?.invoke(params) },
        "deviceInfo" to CYLJSBridgeMethod { _, callback ->
            callback?.invoke(JSONObject().put("platform", "android").put("model", Build.MODEL).put("sdk", Build.VERSION.SDK_INT)
                .put("originScoped", engine.isOriginScoped))
        },
        "sendEvent" to CYLJSBridgeMethod { params, _ ->
            engine.dispatchEvent(params?.optString("name") ?: "demoEvent", JSONObject().put("from", "native"))
            eventDispatched()
        },
        // [EN] The page's self-check; read it with `adb logcat -s CYLWebViewDemo`. [CN] 页面自检结果；用 `adb logcat -s CYLWebViewDemo` 查看。
        "report" to CYLJSBridgeMethod { params, _ ->
            if (logsReport) Log.i("CYLWebViewDemo", "report " + params)
            params?.let(report)
        },
    )
}

/**
 * [EN] The icon of one check in the check list: a green disc with a check mark (passed) or a red disc with a cross (failed).
 * [CN] 检查列表中单项检查的图标：绿色圆内打勾（通过）或红色圆内打叉（未通过）。
 */
private class CYLCheckResultDrawable(private val passed: Boolean, private val size: Int) : Drawable() {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { strokeCap = Paint.Cap.ROUND }

    override fun draw(canvas: Canvas) {
        val side = minOf(bounds.width(), bounds.height()).toFloat()
        canvas.save()
        canvas.translate(bounds.left.toFloat(), bounds.top.toFloat())
        paint.style = Paint.Style.FILL
        paint.color = if (passed) Color.rgb(52, 199, 89) else Color.rgb(255, 59, 48)
        canvas.drawCircle(side / 2, side / 2, side / 2, paint)
        paint.style = Paint.Style.STROKE
        paint.color = Color.WHITE
        paint.strokeWidth = side / 9
        if (passed) {
            canvas.drawLine(side * 0.28f, side * 0.52f, side * 0.44f, side * 0.68f, paint)
            canvas.drawLine(side * 0.44f, side * 0.68f, side * 0.72f, side * 0.34f, paint)
        } else {
            canvas.drawLine(side * 0.33f, side * 0.33f, side * 0.67f, side * 0.67f, paint)
            canvas.drawLine(side * 0.67f, side * 0.33f, side * 0.33f, side * 0.67f, paint)
        }
        canvas.restore()
    }

    override fun getIntrinsicWidth(): Int = size

    override fun getIntrinsicHeight(): Int = size

    override fun setAlpha(alpha: Int) {
        paint.alpha = alpha
    }

    override fun setColorFilter(colorFilter: ColorFilter?) {
        paint.colorFilter = colorFilter
    }

    @Deprecated("Deprecated in Java")
    override fun getOpacity(): Int = PixelFormat.TRANSLUCENT
}

/** [EN] Whether the system is in dark mode. [CN] 系统是否处于深色模式。 */
internal fun cylExampleIsDark(context: Context): Boolean =
    context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES

/**
 * [EN] A tag list with the look every list of the example has: CollectionViewClassifyMenu's default style with its
 *      default Liquid Glass (tags and section board), nothing else changed, so what the library shows by default is what
 *      the example shows (owner, 2026-12-13: a wrong look is fixed in the library's core, never here). No selection; a
 *      long press shows the subtitle in a callout. The page background is the library's default: the gradient is TODO
 *      (its colours come from the Mac session, docs/instructions/examples.md, rule 2).
 * [CN] 示例中所有列表共用外观的标签列表：CollectionViewClassifyMenu 的默认样式加其默认液态玻璃（标签与分组底板），不改其他任何值，
 *      库默认显示什么示例就显示什么（所有者，2026-12-13：外观不对应在库的核心中修复，绝不在这里修）。不可选中；长按以气泡显示副标题。
 *      页面背景为库的默认值：渐变色为 TODO（颜色由 Mac 会话提供，见 docs/instructions/examples.md 规则 2）。
 */
internal fun cylExampleTagList(context: Context): CYLTagListView = CYLTagListView(context).apply {
    style = CYLMenuStyle.defaultStyle().apply {
        backgroundStyle = CYLTagBackgroundStyle.CYLTagBackgroundStyleLiquidGlass
        sectionBackgroundStyle = CYLTagBackgroundStyle.CYLTagBackgroundStyleLiquidGlass
    }
    selectionMode = CYLMenuSelectionMode.CYLMenuSelectionModeNone
    isScrollEnabled = false
    longPressAction = CYLTagLongPressActions.callout
}

/**
 * [EN] The second-level page of the Browser tab (rule 4): CYLSearchViewController's own search page ([CYLSearchView]),
 *      opened over the whole screen. Its field is the URL field (`applyURLFieldInput()`); its history is the library's
 *      suggestion cache (a database, kept between launches), which records every submitted text as the completed
 *      address. The page is the library's built-in launch view with two sections (`showsHistoryAndSuggestionsLaunchView`):
 *      Recent (the cache, newest first, with the list's clear button) and Popular (the shared file), one tag list with
 *      the library's default look (rules 16 and 18: nothing of the look is set here). It opens with the current address
 *      in the field, selected, over the two sections (`showsLaunchViewUntilTextChanges`). A tap on a tag submits it
 *      through the page, so it is recorded like a typed address; Go submits what was typed; Cancel and Back close the
 *      page and load nothing. While the person types, the library lists the matching recent and popular addresses itself.
 * [CN] Browser 页的二级页面（规则 4）：CYLSearchViewController 自带的搜索页（[CYLSearchView]），覆盖整个屏幕打开。
 *      其输入框为 URL 输入框（`applyURLFieldInput()`）；历史记录使用库的建议缓存（数据库，重启后仍在），每次提交的文本都以补全后的地址记录。
 *      页面内容是库自带的两分组 launch view（`showsHistoryAndSuggestionsLaunchView`）：Recent（缓存，最新在前，带列表自带的清除按钮）
 *      与 Popular（共用文件），同一个标签列表，外观为库的默认值（规则 16 与 18：这里不设置任何外观）。打开时输入框内是当前地址并被选中，
 *      两个分组同时显示（`showsLaunchViewUntilTextChanges`）。点击标签会通过该页面提交，因此与输入的地址一样被记录；
 *      “前往”提交输入的内容；取消与返回键关闭页面且不加载任何内容。输入过程中，匹配的最近与热门地址由库自行列出。
 *
 * @param addressChosen [EN] Gets the submitted text; the page then closes. [CN] 接收提交的文本；随后页面关闭。
 */
private class CYLExampleAddressPage(private val activity: Activity, private val addressChosen: (String) -> Unit) : CYLSearchViewDelegate {
    private val searchView = CYLSearchView(activity).apply {
        delegate = this@CYLExampleAddressPage
        searchBarView.applyURLFieldInput()
        searchBarView.placeholder = "Enter an address"
        suggestionCacheName = "CYLWebViewExampleAddresses"
        suggestions = cylExamplePopularAddresses(activity)
        submitsOnSuggestionSelection = true
        // [EN] The two section titles (text, not look). [CN] 两个分组的标题（文字内容，不是外观）。
        suggestionCacheTitleLabel.text = "Recent"
        suggestionsSectionTitle = "Popular"
        showsHistoryAndSuggestionsLaunchView = true
        showsLaunchViewUntilTextChanges = true
    }

    /**
     * [EN] Opens the page with `address` in the field. [CN] 打开页面，输入框内为 `address`。
     *
     * @param address [EN] The address the Browser tab's field shows. [CN] Browser 页地址栏当前显示的地址。
     */
    fun show(address: String?) {
        // [EN] Before showSearch: a text set from code is not a change, so the two sections stay over it. [CN] 须在 showSearch 之前：代码设置的文本不算改动，两个分组仍显示。
        searchView.setQuery(address, false)
        searchView.showSearch(activity)
    }

    /** [EN] The host's view goes away. [CN] 宿主的视图销毁。 */
    fun remove() {
        searchView.closeSearch(false)
        (searchView.parent as? ViewGroup)?.removeView(searchView)
    }

    // [EN] Go, or a tag: the page has recorded the address; false lets it close. [CN] “前往”或点击标签：页面已记录该地址；返回 false 让页面关闭。
    override fun searchViewDidSubmitText(searchView: CYLSearchView, text: String): Boolean {
        addressChosen(text.trim())
        return false
    }
}

/**
 * [EN] The Browser tab (docs/Examples.md): the core's container, with its address field. On a debug build the extras
 *      `url` and `origins` of the launch intent choose the first page and the origins that get the bridge.
 *      Rule 4: a tap on the field does not edit it in place; it opens the second-level page ([CYLExampleAddressPage]),
 *      and the address chosen or typed there is loaded here, by the core's own Go handling.
 * [CN] Browser 页（docs/Examples.md）：核心的容器及其地址栏。调试版中，启动 intent 的 `url` 与 `origins` 两个 extra 决定首个页面
 *      与可以使用桥的来源。规则 4：点击地址栏不再原地编辑，而是打开二级页面（[CYLExampleAddressPage]）；
 *      在那里选择或输入的地址由核心自身的“前往”逻辑在此加载。
 */
class CYLExampleBrowserFragment : CYLWebViewFragment() {
    private var addressPage: CYLExampleAddressPage? = null
    private var testPanel: CYLExampleTestPanel? = null

    // [EN] The page, with the Test panel (docs/Example-Test-Panel.md) laid over it; the Test button is in the toolbar (embedAddressBar below).
    // [CN] 页面，其上叠放测试面板（docs/Example-Test-Panel.md）；“Test”按钮在工具栏中（见下面的 embedAddressBar）。
    override fun onCreateView(inflater: LayoutInflater, container: ViewGroup?, savedInstanceState: Bundle?): View {
        val page = super.onCreateView(inflater, container, savedInstanceState)
        val panel = CYLExampleTestPanel(requireContext()) { this.container }.also { testPanel = it }
        return android.widget.FrameLayout(requireContext()).apply {
            addView(page, MATCH_PARENT, MATCH_PARENT)
            addView(panel.view, MATCH_PARENT, MATCH_PARENT)
        }
    }

    /** [EN] The system Back key while this tab is shown; true when the Test panel used it. [CN] 本页显示时的系统返回键；测试面板处理了该键时返回 true。 */
    fun handleBack(): Boolean = testPanel?.handleBack() == true

    override fun onDestroyView() {
        addressPage?.remove()
        addressPage = null
        testPanel?.cancelRuns()
        testPanel = null
        super.onDestroyView()
    }

    override fun createContainer(context: Context): CYLWebViewContainer = object : CYLWebViewContainer(context) {
        // [EN] The field of this tab is the button that opens the second-level page (CYLSearchBarViewDelegate): it refuses
        //      editing and reports the tap. Its back, forward and stop buttons are not part of the field and work as before.
        // [CN] 本页的地址栏是打开二级页面的按钮（CYLSearchBarViewDelegate）：拒绝编辑并上报点击。
        //      它的后退、前进与停止按钮不属于输入框，仍照常工作。
        override fun searchBarViewShouldBeginEditing(searchBarView: CYLSearchBarView): Boolean = false

        // [EN] The title of the Test button is `topRightButton.title` of the shared file; its icon is an SF Symbol name, not shown here (as on the Demos tab).
        // [CN] “Test”按钮的标题取自共用文件的 `topRightButton.title`；其图标是 SF Symbol 名称，这里未显示（与 Demos 页相同）。
        override fun embedAddressBar(addressBar: CYLSearchBarView) {
            val toolbar = CYLSearchNavigationBar(context)
            contentView.addView(toolbar, 0, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            addressBar.embedInToolbar(toolbar)
            val title = JSONObject(context.assets.open("catalog/cyl_webview_scenarios.json").bufferedReader().use { it.readText() }).getJSONObject("topRightButton").getString("title")
            toolbar.menu.add(title).apply {
                setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_ALWAYS)
                setOnMenuItemClickListener { testPanel?.show(); true }
            }
        }

        // [EN] Read by the container when it makes its web view; the Test panel's switch writes it (CYLExampleTestSettings). [CN] 容器创建 WebView 时读取；测试面板的开关写入它。
        override val usesWebViewPool: Boolean get() = CYLExampleTestSettings.usesWebViewPool

        override fun onPageFinished(url: String?) {
            super.onPageFinished(url)
            testPanel?.pageFinished(url)
        }

        override fun onPageLoadFailed(url: String?, description: String?) {
            super.onPageLoadFailed(url, description)
            testPanel?.pageFailed(url, description)
        }

        override fun searchBarViewDidTapWhileNotEditable(searchBarView: CYLSearchBarView) {
            val page = addressPage ?: CYLExampleAddressPage(requireActivity()) { text ->
                // [EN] The same path as Go in the field: scheme completion, the field's text, the load. [CN] 与在地址栏中按“前往”相同的路径：补全协议、更新地址栏文本、加载。
                searchBarView.text = text
                searchBarViewSearchButtonClicked(searchBarView)
            }.also { addressPage = it }
            page.show(searchBarView.text)
        }

        override fun createBridgeConfig(): CYLJSBridgeConfig =
            MainActivity.testOrigins?.let { CYLJSBridgeConfig(it.split(",").toSet(), enableAjaxHook = MainActivity.testAjaxHook) }
                ?: CYLJSBridgeConfig(enableAjaxHook = MainActivity.testAjaxHook)

        // [EN] The core's address field, with the demo's placeholder text. [CN] 核心提供的地址栏，加上演示应用的占位文字。
        override fun createAddressBar(): CYLSearchBarView? = super.createAddressBar()?.apply { placeholder = "Enter an address" }

        override fun onWebViewCreated(webView: CYLWebView) {
            webView.engine.moduleRegister.registerModule(DemoModule(webView.engine))
            webView.engine.bridgeReadyCallback = { Log.i("CYLWebViewDemo", "bridge ready") }
            webView.loadUrl(MainActivity.testUrl ?: CYL_EXAMPLE_PAGE)
        }

        // [EN] What is registered for a page is released once, when that page goes away (CYLDeallocBlockExecutor, through
        //      pageLifecycle): the demo registers a line for logcat (`adb logcat -s CYLWebViewDemo`).
        // [CN] 为页面注册的内容在该页面离开时释放一次（经由 pageLifecycle 交给 CYLDeallocBlockExecutor）：
        //      演示应用注册一行 logcat 输出（`adb logcat -s CYLWebViewDemo`）。
        override fun onPageStarted(url: String?) {
            super.onPageStarted(url)
            val page = pageLifecycle.currentPage
            pageLifecycle.addPageCleanup { Log.i("CYLWebViewDemo", "page cleanup " + page.index + " " + page.leaveReason + " " + page.url) }
        }
    }
}

/**
 * [EN] The Demos tab (rule 2): Example-Shared/catalog/cyl_webview_catalog.json as a tag list, one section per catalog
 *      section, folded after `foldRows` rows behind the tail control. A long press shows the subtitle; a tap opens the
 *      item's page in [CYLExampleDemoActivity]. TODO: the catalog's icons are SF Symbol names, not shown here: the Android
 *      libraries of CYLTabBarController and CollectionViewClassifyMenu ship no image under those names (searched at the
 *      pinned commits, 2026-12-13; docs/Examples.md), and none is drawn or downloaded for the example.
 * [CN] Demos 页（规则 2）：把 Example-Shared/catalog/cyl_webview_catalog.json 展示为标签列表，目录的每个分组对应一个 section，
 *      超过 `foldRows` 行后折叠，末尾为展开控件。长按显示副标题；点击在 [CYLExampleDemoActivity] 中打开该项的页面。
 *      TODO：目录中的图标是 SF Symbol 名称，这里未显示：CYLTabBarController 与 CollectionViewClassifyMenu 的 Android 库中
 *      没有以这些名称提供的图片（2026-12-13 在固定提交上搜索；见 docs/Examples.md），示例也不自行绘制或下载。
 */
class CYLExampleDemosFragment : Fragment() {
    override fun onCreateView(inflater: LayoutInflater, container: ViewGroup?, savedInstanceState: Bundle?): View {
        val context = requireContext()
        val catalog = cylExampleCatalog(context)
        val sections = catalog.getJSONArray("sections")
        fun item(indexPath: CYLIndexPath): JSONObject = sections.getJSONObject(indexPath.section).getJSONArray("items").getJSONObject(indexPath.item)
        val list = cylExampleTagList(context).apply {
            foldControl = CYLMenuFoldControl().apply {
                position = CYLMenuFoldControlPosition.TAIL
                content = CYLMenuFoldControlContent.CYLMenuFoldControlContentIcon
            }
            defaultVisibleRows = catalog.optInt("foldRows", 3)
            menuDataSource = object : CYLMenuDataSource {
                override fun numberOfSectionsInMenu() = sections.length()
                override fun menuNumberOfItemsInSection(section: Int) = sections.getJSONObject(section).getJSONArray("items").length()
                override fun menuTitleForSection(section: Int): String = sections.getJSONObject(section).getString("title")
                override fun menuTitleForItemAtIndexPath(indexPath: CYLIndexPath): String = item(indexPath).getString("title")
                override fun menuSubtitleForItemAtIndexPath(indexPath: CYLIndexPath): String? = item(indexPath).optString("subtitle").takeIf { it.isNotEmpty() }
            }
            menuDelegate = object : CYLMenuDelegate {
                override fun menuDidSelectItemAtIndexPath(menu: Any, indexPath: CYLIndexPath) = cylExampleOpen(context, item(indexPath))
            }
            reloadMenuData()
        }
        // [EN] The list is the page: it fills the tab and scrolls by itself, so its background is the page's background.
        // [CN] 列表即页面：铺满整个标签页并自行滚动，列表的背景就是页面的背景。
        return list.apply { isScrollEnabled = true }
    }
}

/**
 * [EN] One demo of the catalog, pushed from the Demos tab: the core's screen ([CYLWebViewActivity]) with the demo module.
 * [CN] 示例目录中的单个示例，从 Demos 页打开：核心的整屏页面（[CYLWebViewActivity]）加上演示模块。
 */
class CYLExampleDemoActivity : CYLWebViewActivity() {
    override fun onWebViewCreated(webView: CYLWebView) {
        WindowCompat.getInsetsController(window, webView).isAppearanceLightStatusBars = !cylExampleIsDark(this)
        webView.engine.moduleRegister.registerModule(DemoModule(webView.engine))
    }
}

/**
 * [EN] The Events tab: a button dispatches `demoEvent` from native (`engine.dispatchEvent`), the shared page below
 *      writes what its `on()` listener got into its log, and the tab's badge (CYLTabBarController) counts the events
 *      dispatched since the tab was last opened: opening the tab marks them read and clears the badge.
 * [CN] Events 页：按钮从原生派发 `demoEvent`（`engine.dispatchEvent`），下方的共用页面把 `on()` 监听到的内容写入其日志，
 *      Tab 的角标（CYLTabBarController）显示自上次打开该 Tab 以来派发的事件数：打开该 Tab 即视为已读并清除角标。
 */
class CYLExampleEventsFragment : CYLWebViewFragment() {
    private var dispatched = 0
    private var unread = 0

    private fun eventDispatched() {
        dispatched += 1
        unread += 1
        showUnread()
    }

    private fun showUnread() {
        if (unread > 0) cylShowBadgeValue(unread.toString()) else cylClearBadge()
    }

    override fun createContainer(context: Context): CYLWebViewContainer = object : CYLWebViewContainer(context) {
        // [EN] No address field on this page. [CN] 本页不显示地址栏。
        override fun createAddressBar(): CYLSearchBarView? = null

        // [EN] This page takes its web view from the pool and gives it back when it closes; the core keeps a spare ready.
        // [CN] 本页的 WebView 取自复用池，页面关闭时归还；核心会自行准备一个备用 WebView。
        override val usesWebViewPool: Boolean get() = true

        override fun onPageFinished(url: String?) {
            super.onPageFinished(url)
            webView.post { Log.d("CYLWebViewPool", "page: url=$url canGoBack=${webView.canGoBack()} idle=${CYLWebViewPool.idleCount}") }
        }

        override fun onWebViewCreated(webView: CYLWebView) {
            val button = Button(context).apply {
                text = "dispatchEvent(\"demoEvent\")"
                isAllCaps = false
                setOnClickListener {
                    webView.engine.dispatchEvent("demoEvent", JSONObject().put("from", "native").put("count", dispatched + 1))
                    eventDispatched()
                }
            }
            contentView.addView(button, 0, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            // [EN] The page asks for one event when it loads; its report is the Self-check page's business, not logged here.
            // [CN] 页面加载时会请求一次事件；其自检报告由 Self-check 页负责，这里不写日志。
            webView.engine.moduleRegister.registerModule(DemoModule(webView.engine, logsReport = false, eventDispatched = { webView.post { eventDispatched() } }))
            webView.loadUrl(CYL_EXAMPLE_PAGE)
        }
    }

    // [EN] The tab bar shows and hides its pages: shown again means the tab was opened. [CN] TabBar 通过显示与隐藏切换页面：再次显示即表示该 Tab 被打开。
    override fun onHiddenChanged(hidden: Boolean) {
        super.onHiddenChanged(hidden)
        if (!hidden) {
            unread = 0
            showUnread()
        }
    }
}

/**
 * [EN] The Self-check page, behind the plus button: the shared page runs every check, and its `report` data is shown
 *      below it as a tag list (rule 14): one tag per check, its state in the icon and the subtitle, the pass count in the title.
 * [CN] Self-check 页（PlusButton 的页面）：共用页面执行全部检查，其 `report` 数据在下方以标签列表展示（规则 14）：
 *      每项检查一个标签，状态体现在图标与副标题上，标题为通过数量。
 */
class CYLExampleSelfCheckFragment : CYLWebViewFragment() {
    override fun createContainer(context: Context): CYLWebViewContainer = object : CYLWebViewContainer(context) {
        private lateinit var checkList: CYLTagListView

        override fun createAddressBar(): CYLSearchBarView? = null

        override fun onWebViewCreated(webView: CYLWebView) {
            // [EN] The check list goes below the page. With no title and no tags the library draws nothing.
            // [CN] 检查列表放在网页下方；没有标题也没有标签时，库不绘制任何内容。
            checkList = cylExampleTagList(context)
            contentView.addView(checkList, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            webView.engine.moduleRegister.registerModule(DemoModule(webView.engine) { report -> webView.post { showReport(report) } })
            webView.loadUrl(CYL_EXAMPLE_PAGE)
        }

        override fun onPageStarted(url: String?) {
            super.onPageStarted(url)
            // [EN] The check list belongs to one page. [CN] 检查列表只属于当前页面。
            checkList.title = null
            checkList.replaceTags(emptyList())
        }

        // [EN] Rule 14: one tag per check; its state is the icon and the subtitle (shown on a long press). Values that are not
        //      check results are not shown.
        // [CN] 规则 14：每项检查一个标签；状态体现在图标与副标题（长按显示）上。不是检查结果的值不展示。
        private fun showReport(report: JSONObject) {
            val names = report.keys().asSequence().filter { report.opt(it) is Boolean }.toList()
            if (names.isEmpty()) return
            val iconSize = (18 * context.resources.displayMetrics.density).toInt()
            checkList.title = "Self-check: ${names.count { report.optBoolean(it) }} of ${names.size} passed"
            checkList.replaceTags(names.map { name ->
                val passed = report.optBoolean(name)
                CYLTag(name).apply {
                    subtitle = if (passed) "passed" else "failed"
                    image = CYLCheckResultDrawable(passed, iconSize).cyl_imageWithRenderingModeAlwaysOriginal()
                }
            })
        }
    }
}

/**
 * [EN] The About tab: a search field (CYLSearchBarView, rule 15) above one tag list that is the page. With an empty field
 *      the list has the section About (the app's version, the platform id, the origin rules in force on the Browser tab)
 *      and the section Catalog (every title of the shared catalog). While the person types, only the catalog titles that
 *      contain the text (any case) are listed; with no match the list has no section and shows what the library shows
 *      for an empty list. A long press shows the subtitle; a tap on a catalog title opens its page, as on the Demos tab.
 * [CN] About 页：搜索框（CYLSearchBarView，规则 15）位于作为页面的标签列表上方。搜索框为空时，列表包含 About 分组
 *      （应用版本、平台标识、Browser 页当前生效的来源规则）与 Catalog 分组（共用目录的全部标题）。输入时只列出包含该文本
 *      （不区分大小写）的目录标题；没有匹配时列表没有分组，显示库对空列表的默认表现。长按显示副标题；
 *      点击目录标题打开其页面，与 Demos 页相同。
 */
class CYLExampleAboutFragment : Fragment(), CYLSearchBarViewDelegate, CYLMenuDataSource, CYLMenuDelegate {
    // [EN] One tag: its title, the subtitle for the long press and, for a catalog title, its page. [CN] 一个标签：标题、长按显示的副标题，目录标题另有其页面。
    private class Tag(val title: String, val subtitle: String?, val item: JSONObject? = null)

    private var about: List<Tag> = emptyList()
    private var catalog: List<Tag> = emptyList()
    private var sections: List<Pair<String, List<Tag>>> = emptyList()
    private lateinit var list: CYLTagListView

    override fun onCreateView(inflater: LayoutInflater, container: ViewGroup?, savedInstanceState: Bundle?): View {
        val context = requireContext()
        val version = context.packageManager.getPackageInfo(context.packageName, 0).versionName
        val origins = MainActivity.testOrigins?.split(",")?.toSet() ?: CYLJSBridgeConfig().allowedOriginRules
        about = listOf(
            Tag("version $version", "The version of the example app"),
            Tag("platform android", "The platform id the demo module reports (deviceInfo)"),
        ) + origins.map { Tag("origin $it", "allowedOriginRules: pages of this origin get the bridge") }
        val catalogSections = cylExampleCatalog(context).getJSONArray("sections")
        catalog = (0 until catalogSections.length()).map { catalogSections.getJSONObject(it).getJSONArray("items") }
            .flatMap { items -> (0 until items.length()).map { items.getJSONObject(it) } }
            .map { Tag(it.getString("title"), it.optString("subtitle").takeIf { subtitle -> subtitle.isNotEmpty() }, it) }
        // [EN] The list is the page: it takes the space under the field and scrolls by itself, so its background is the page's background.
        // [CN] 列表即页面：占据搜索框下方的空间并自行滚动，列表的背景就是页面的背景。
        list = cylExampleTagList(context).apply {
            isScrollEnabled = true
            menuDataSource = this@CYLExampleAboutFragment
            menuDelegate = this@CYLExampleAboutFragment
        }
        showTags("")
        // [EN] The field, in CYLSearchViewController's toolbar above the list, as the core's container places its address field.
        // [CN] 搜索框放在列表上方 CYLSearchViewController 的工具栏中，与核心容器放置地址栏的方式相同。
        val toolbar = CYLSearchNavigationBar(context)
        CYLSearchBarView(context).apply {
            applyPreset(CYLSearchBarPreset.NavigationField)
            placeholder = "Search the catalog"
            delegate = this@CYLExampleAboutFragment
            embedInToolbar(toolbar)
        }
        return LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            addView(toolbar, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            addView(list, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
        }
    }

    private fun showTags(query: String) {
        val text = query.trim()
        sections = (if (text.isEmpty()) listOf("About" to about, "Catalog" to catalog)
        else listOf("Catalog" to catalog.filter { it.title.contains(text, ignoreCase = true) })).filter { it.second.isNotEmpty() }
        list.reloadMenuData()
    }

    private fun tag(indexPath: CYLIndexPath): Tag = sections[indexPath.section].second[indexPath.item]

    // region CYLSearchBarViewDelegate

    override fun searchBarViewTextDidChange(searchBarView: CYLSearchBarView, text: String) = showTags(text)

    // [EN] The search button and the return key: the list already shows the matches. [CN] 搜索按钮与回车键：列表已显示匹配项。
    override fun searchBarViewSearchButtonClicked(searchBarView: CYLSearchBarView) = searchBarView.hideKeyboard()

    // endregion

    // region CYLMenuDataSource, CYLMenuDelegate

    override fun numberOfSectionsInMenu() = sections.size
    override fun menuNumberOfItemsInSection(section: Int) = sections[section].second.size
    override fun menuTitleForSection(section: Int): String = sections[section].first
    override fun menuTitleForItemAtIndexPath(indexPath: CYLIndexPath): String = tag(indexPath).title
    override fun menuSubtitleForItemAtIndexPath(indexPath: CYLIndexPath): String? = tag(indexPath).subtitle

    override fun menuDidSelectItemAtIndexPath(menu: Any, indexPath: CYLIndexPath) {
        cylExampleOpen(requireContext(), tag(indexPath).item ?: return)
    }

    // endregion
}

/**
 * [EN] The browser demo ([CYLWebBrowser]): the address field, the pages and CYLTabBarController's flat tab bar used on its own, with Back,
 *      Forward, New page, the page count and one item of the app. Debug builds open it with `--ez browser true` (`--es url …` for the first
 *      page, `--es style searchBar` for the other navigation style); the Demos and About tabs list it in the section Browser, both styles.
 * [CN] 浏览器演示（[CYLWebBrowser]）：地址栏、页面，以及单独使用的 CYLTabBarController 扁平 TabBar（后退、前进、新建页面、页面数量
 *      与一个 App 自定义项）。调试版用 `--ez browser true` 打开（`--es url …` 指定首个页面，`--es style searchBar` 使用另一种导航样式）；
 *      Demos 与 About 页在 Browser 分组中列出它（两种样式）。
 */
class CYLExampleWebBrowserActivity : androidx.appcompat.app.AppCompatActivity() {
    private lateinit var browser: com.cyl.webview.CYLWebBrowser

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val style = if (intent.getStringExtra("style") == "searchBar") com.cyl.webview.CYLWebNavigationStyle.SearchBar else com.cyl.webview.CYLWebNavigationStyle.TabBar
        browser = com.cyl.webview.CYLWebBrowser(this, style)
        browser.customItems = listOf(com.cyl.tabbar.CYLTabBarItem(mapOf(com.cyl.tabbar.CYLConstants.CYLTabBarItemTitle to "Share")).apply { layoutCentered = true })
        browser.customItemHandler = { item -> android.widget.Toast.makeText(this, item.title, android.widget.Toast.LENGTH_SHORT).show() }
        val view = browser.createView()
        WindowCompat.setDecorFitsSystemWindows(window, true)
        setContentView(view)
        intent.getStringExtra("url")?.let { browser.currentPage?.loadPage(it) }
        onBackPressedDispatcher.addCallback(this, object : androidx.activity.OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                if (!browser.goBack()) finish()
            }
        })
    }

    override fun onDestroy() {
        browser.destroy()
        super.onDestroy()
    }
}
