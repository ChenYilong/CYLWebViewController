package com.cyl.webview

import android.app.Activity
import android.app.AlertDialog
import android.content.Context
import android.content.ContextWrapper
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorFilter
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.PorterDuff
import android.graphics.PorterDuffColorFilter
import android.graphics.RectF
import android.graphics.drawable.Drawable
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.widget.FrameLayout
import android.widget.LinearLayout
import com.cyl.classifymenu.CYLMenuSelectionMode
import com.cyl.classifymenu.CYLTagListView
import com.cyl.search.CYLSearchBarBackForwardButtonStyle
import com.cyl.search.CYLSearchBarCancelButtonStyle
import com.cyl.search.CYLSearchBarPreset
import com.cyl.search.CYLSearchBarView
import com.cyl.search.CYLSearchBarViewDelegate
import com.cyl.search.CYLSearchNavigationBar
import com.cyl.search.CYLSearchSuggestionCache
import com.cyl.search.CYLSearchTagListStyle
import com.cyl.search.CYLSearchView
import com.cyl.tabbar.CYLFlatDesignTabBarDelegate
import com.cyl.tabbar.CYLTabBar
import com.cyl.tabbar.CYLTabBarItem

/**
 * [EN] Where the back and forward buttons are: on the flat tab bar (items 1 and 2) or on the search bar. Never both.
 *      The same as iOS `CYLWebNavigationStyle`.
 * [CN] 前进后退按钮的位置：扁平 TabBar（第 1、2 项）或搜索栏两侧，不会同时出现。与 iOS `CYLWebNavigationStyle` 相同。
 */
enum class CYLWebNavigationStyle { TabBar, SearchBar }

/**
 * [EN] A browser page stack in the Chrome layout, the Android twin of iOS `CYLWebBrowserViewController`: an address field,
 *      the shown page (a [CYLWebViewContainer], so every page keeps the container's progress bar, error page, pull to refresh
 *      and lifecycle) and CYLTabBarController's flat tab bar used on its own (`CYLTabBar.items`, no controller) with back,
 *      forward, new page, the page count and the app's own items. Each reserved item has its own click action
 *      (`CYLTabBarItem.cyl_tapBlock`), which is how the bar controls the history: Back calls `goBack`, Forward `goForward`.
 *      An item of the app has no `cyl_tapBlock`; a tap on it calls [customItemHandler].
 *      A plain object with a view ([createView]), like the container; the host calls [destroy] when its view goes away. The pages live in
 *      this object: a host that is recreated on rotation keeps them by handling the configuration change itself (the demo activity
 *      declares `android:configChanges`) or by keeping the browser in a retained holder.
 *      As on iOS: while the address is edited the field has a cross in a grey circle that ends editing, and CYLSearch's history of
 *      submitted addresses ([suggestionCache]) is listed as Liquid Glass tags over the page ([suggestionView]); in the
 *      [CYLWebNavigationStyle.SearchBar] style a cross at the start of the bar leaves the browser ([closeHandler]), hidden while typing.
 * [CN] Chrome 布局的浏览器页面栈，对应 iOS `CYLWebBrowserViewController`：地址栏、当前页面（[CYLWebViewContainer]，因此每个页面都
 *      保留容器的进度条、错误页、下拉刷新与生命周期），以及单独使用（`CYLTabBar.items`，不带控制器）的 CYLTabBarController 扁平
 *      TabBar：后退、前进、新建页面、页面数量与 App 自定义项。保留项各有自己的点击动作（`CYLTabBarItem.cyl_tapBlock`），TabBar
 *      即通过它控制历史：后退调用 `goBack`，前进调用 `goForward`。App 自定义项没有 `cyl_tapBlock`，点击时调用 [customItemHandler]。
 *      与容器一样是带视图（[createView]）的普通对象；宿主在其视图销毁时调用 [destroy]。页面保存在该对象中：旋转时会重建的宿主，
 *      需自行处理配置变化（演示的 Activity 声明了 `android:configChanges`）或把浏览器放在保留的持有者中，才能保留页面。
 *      与 iOS 相同：编辑地址时地址框带灰色圆形的 ✕（结束编辑），CYLSearch 的历史记录（提交过的地址，[suggestionCache]）以液态玻璃标签
 *      列在页面之上（[suggestionView]）；[CYLWebNavigationStyle.SearchBar] 样式中，栏首的 ✕ 离开浏览器（[closeHandler]），输入时隐藏。
 */
open class CYLWebBrowser(val context: Context, val navigationStyle: CYLWebNavigationStyle = CYLWebNavigationStyle.TabBar) :
    CYLSearchBarViewDelegate, CYLFlatDesignTabBarDelegate {

    /** [EN] The pages, in opening order. [CN] 各页面，按打开顺序。 */
    val pages: List<CYLWebViewContainer> get() = pageList.toList()

    /** [EN] The shown page, or null before [createView]. [CN] 当前显示的页面；[createView] 之前为 null。 */
    var currentPage: CYLWebViewContainer? = null
        private set

    val addressBar: CYLSearchBarView = CYLSearchBarView(context)

    /**
     * [EN] CYLSearch's history of the addresses submitted in this browser, newest first (a database kept between launches, named
     *      [SUGGESTION_CACHE_NAME]; iOS `suggestionView.suggestionCache`). A host may read or clear it. Null when the library has no cache.
     * [CN] CYLSearch 保存的、本浏览器提交过的地址历史，最新在前（数据库，重启后仍在，名称为 [SUGGESTION_CACHE_NAME]；对应 iOS 的
     *      `suggestionView.suggestionCache`）。宿主可读取或清空。库没有缓存时为 null。
     */
    val suggestionCache: CYLSearchSuggestionCache? by lazy {
        CYLSearchView(context).apply { suggestionCacheName = SUGGESTION_CACHE_NAME }.suggestionCache
    }

    /**
     * [EN] The history shown while the address is edited: one Liquid Glass tag per address (CollectionViewClassifyMenu's default look, as
     *      the suggestions of CYLSearch), over the page; a tap loads the address. Empty history, or no match for the typed text, leaves
     *      the page visible. Gone before [createView] and while the address is not edited. iOS `suggestionView`.
     * [CN] 编辑地址时显示的历史记录：每个地址一个液态玻璃标签（CollectionViewClassifyMenu 默认外观，与 CYLSearch 的备选框相同），
     *      盖在页面之上；点击即加载该地址。历史为空或与输入文字不匹配时保持页面可见。[createView] 之前以及不编辑地址时为隐藏。对应 iOS 的 `suggestionView`。
     */
    val suggestionView: CYLTagListView = CYLTagListView(context).apply {
        CYLSearchTagListStyle.applyDefaultStyle(this)
        CYLSearchTagListStyle.applyBackgroundStyle("liquidGlass", this)
        selectionMode = CYLMenuSelectionMode.CYLMenuSelectionModeNone
        showsSectionHeaders = false
        isScrollEnabled = true
        visibility = View.GONE
    }

    /**
     * [EN] Called when the cross at the start of the bar is tapped ([CYLWebNavigationStyle.SearchBar] only): the host leaves the browser.
     *      Null (default): the [Activity] of [context], if any, finishes. iOS: the navigation bar's back button, which shows a cross.
     * [CN] 点击栏首的 ✕ 时调用（仅 [CYLWebNavigationStyle.SearchBar]）：宿主离开浏览器。为 null（默认）时，[context] 所属的 [Activity]
     *      结束。对应 iOS 导航栏的返回按钮（显示为 ✕）。
     */
    var closeHandler: (() -> Unit)? = null
    val tabBar: CYLTabBar = CYLTabBar(context)

    /**
     * [EN] The app's items, after the reserved ones; a tap calls [customItemHandler]. [CN] App 自定义项，排在保留项之后；点击时调用 [customItemHandler]。
     */
    var customItems: List<CYLTabBarItem> = emptyList()
        set(value) { field = value; reloadItems() }
    var customItemHandler: ((CYLTabBarItem) -> Unit)? = null

    /**
     * [EN] Whether the item with the page count (it opens the page list) is shown. Default true. [CN] 是否显示页面数量项（点击打开页面列表）。默认显示。
     */
    var showsPageCountItem: Boolean = true
        set(value) { field = value; reloadItems() }

    /**
     * [EN] Makes the container of a new page; replace it to register modules or use another configuration. [CN] 创建新页面的容器；需要注册模块或使用其他配置时替换。
     */
    var makePage: () -> CYLWebViewContainer = { BrowserPage(this) }

    /**
     * [EN] The search engine for text that is no web address; `{query}` is the encoded text (see [CYLWebBrowserAddress]). [CN] 不是网址的文本所用的搜索引擎；`{query}` 为编码后的文本（见 [CYLWebBrowserAddress]）。
     */
    var searchEngineURLTemplate: String = CYLWebBrowserAddress.DEFAULT_SEARCH_ENGINE_URL_TEMPLATE

    val backItem: CYLTabBarItem = reservedItem("Back", CYLWebBrowserIcons.back(context))
    val forwardItem: CYLTabBarItem = reservedItem("Forward", CYLWebBrowserIcons.forward(context))
    val newPageItem: CYLTabBarItem = reservedItem("New page", CYLWebBrowserIcons.newPage(context))
    val pageCountItem: CYLTabBarItem = reservedItem("Pages", CYLWebBrowserIcons.pageCount(context, 1))

    private val pageList = ArrayList<CYLWebViewContainer>()
    private var isEditingAddress = false
    private var listedAddresses: List<String> = emptyList()
    private lateinit var pageHost: FrameLayout
    private lateinit var toolbar: CYLSearchNavigationBar

    /** [EN] The browser's view; null before [createView]. [CN] 浏览器的视图；[createView] 之前为 null。 */
    lateinit var contentView: LinearLayout
        private set

    /**
     * [EN] Builds the view (the address field, the page area, the tab bar) and opens a first blank page. Call it once.
     * [CN] 创建视图（地址栏、页面区域、TabBar）并打开第一个空白页。只调用一次。
     */
    fun createView(): LinearLayout {
        check(!::contentView.isInitialized) { "createView() was already called" }
        pageHost = FrameLayout(context)
        contentView = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
        addressBar.apply {
            applyPreset(CYLSearchBarPreset.NavigationField)
            applyURLFieldInput()
            showsBackForwardButtons = navigationStyle == CYLWebNavigationStyle.SearchBar
            backForwardButtonStyle = CYLSearchBarBackForwardButtonStyle.Flat
            // [EN] As in Chrome: while typing, a cross in a grey circle ends editing. [CN] 与 Chrome 一致：输入时显示灰色圆形的关闭按钮，点击结束编辑。
            cancelButtonStyle = CYLSearchBarCancelButtonStyle.Icon
            showsCancelButtonWhenEditing = true
            delegate = this@CYLWebBrowser
        }
        toolbar = CYLSearchNavigationBar(context)
        contentView.addView(toolbar, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        addressBar.embedInToolbar(toolbar)
        showCloseCross(true)
        suggestionView.tagClickHandler = { index, _ -> listedAddresses.getOrNull(index)?.let { chooseAddress(it) } }
        suggestionView.setBackgroundColor(pageBackgroundColor())
        val pageArea = FrameLayout(context)
        pageArea.addView(pageHost, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        pageArea.addView(suggestionView, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        contentView.addView(pageArea, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
        contentView.addView(tabBar, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        tabBar.delegate = this
        reloadItems()
        openPage(null)
        return contentView
    }

    /**
     * [EN] Adds a page, shows it and loads [url] when there is one. [CN] 新增页面并显示；有 [url] 时加载。
     */
    fun openPage(url: String?): CYLWebViewContainer {
        check(::contentView.isInitialized) { "openPage() is called after createView()" }
        val page = makePage()
        page.createView()
        pageList.add(page)
        showPage(pageList.size - 1)
        if (url != null) page.loadPage(url)
        return page
    }

    /**
     * [EN] Shows the page at [index]; an index out of range does nothing. [CN] 显示第 [index] 个页面；下标越界时不做任何事。
     */
    fun showPage(index: Int) {
        val page = pageList.getOrNull(index) ?: return
        pageHost.removeAllViews()
        pageHost.addView(page.contentView, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        currentPage = page
        updateState()
    }

    /**
     * [EN] Back in the shown page's history; false when there is none (the host then leaves the screen). [CN] 在当前页面的历史中后退；没有历史时返回 false（宿主随后退出页面）。
     */
    fun goBack(): Boolean = currentPage?.goBack() ?: false

    /**
     * [EN] Forward in the shown page's history. [CN] 在当前页面的历史中前进。
     */
    fun goForward(): Boolean {
        val webView = currentPage?.webView ?: return false
        if (!webView.canGoForward()) return false
        webView.goForward()
        return true
    }

    /**
     * [EN] Releases every page. [CN] 释放所有页面。
     */
    fun destroy() {
        pageList.forEach { it.destroy() }
        pageList.clear()
        currentPage = null
    }

    // region [EN] State (the Android counterpart of the iOS KVO) [CN] 状态（对应 iOS 的 KVO）

    /**
     * [EN] Enables Back and Forward from the shown page's history and shows its address and the page count. Android has no
     *      KVO: the page calls it when its address or history changes.
     * [CN] 根据当前页面的历史启用后退与前进，并显示其地址与页面数量。Android 没有 KVO：页面的地址或历史变化时调用它。
     */
    internal fun updateState() {
        val webView = currentPage?.webView
        val canGoBack = webView?.canGoBack() ?: false
        val canGoForward = webView?.canGoForward() ?: false
        backItem.isEnabled = canGoBack
        forwardItem.isEnabled = canGoForward
        for (item in listOf(backItem, forwardItem, newPageItem, pageCountItem)) item.cyl_iconColor = iconColor(item.isEnabled)
        addressBar.canGoBack = canGoBack
        addressBar.canGoForward = canGoForward
        if (!isEditingAddress) addressBar.text = webView?.url
        pageCountItem.image = CYLWebBrowserIcons.pageCount(context, pageList.size)
        // [EN] The reserved buttons draw the new image and color. [CN] 保留项的按钮按新的图片与颜色重新绘制。
        for (item in listOf(backItem, forwardItem, newPageItem, pageCountItem)) item.cyl_visiableTabButton?.let { button -> button.apply(false, tabBar) }
    }

    private fun themeColor(attribute: Int): Int {
        val value = android.util.TypedValue()
        context.theme.resolveAttribute(attribute, value, true)
        return if (value.resourceId != 0) context.getColor(value.resourceId) else value.data
    }

    private fun pageBackgroundColor() = themeColor(android.R.attr.colorBackground)

    // [EN] As in Chrome: a usable button is dark (the theme's primary text color), an unusable one (Back with no history) is light grey. [CN] 与 Chrome 一致：可用按钮为深色（主题的主文字颜色），不可用（无历史时的后退）为浅灰。
    private fun iconColor(enabled: Boolean): Int {
        val dark = themeColor(android.R.attr.textColorPrimary)
        return if (enabled) dark else (dark and 0x00FFFFFF) or 0x40000000
    }

    private fun reloadItems() {
        val reserved = ArrayList<CYLTabBarItem>()
        if (navigationStyle == CYLWebNavigationStyle.TabBar) reserved += listOf(backItem, forwardItem)
        reserved += newPageItem
        if (showsPageCountItem) reserved += pageCountItem
        tabBar.items = reserved + customItems
        if (::contentView.isInitialized) updateState()
    }

    private fun reservedItem(label: String, icon: Drawable) = CYLTabBarItem().apply {
        image = icon
        selectedImage = icon
        accessibilityLabel = label
    }.also { item ->
        // [EN] Each reserved item has its own click action: the bar does not select it. [CN] 保留项各有自己的点击动作：TabBar 不会选中它。
        item.cyl_tapBlock = { onReservedItemTapped(item) }
    }

    private fun onReservedItemTapped(item: CYLTabBarItem) {
        // [EN] A tool bar button leaves the address field. [CN] 点底部按钮即离开地址栏。
        addressBar.hideKeyboard()
        when (item) {
            backItem -> currentPage?.webView?.takeIf { it.canGoBack() }?.goBack()
            forwardItem -> goForward()
            newPageItem -> openPage(null)
            pageCountItem -> showPageList()
        }
    }

    private fun showPageList() {
        val titles = pageList.map { page -> page.webView.title?.takeIf { it.isNotEmpty() } ?: page.webView.url ?: "New page" }
        AlertDialog.Builder(context).setItems(titles.toTypedArray()) { _, index -> showPage(index) }
            .setNegativeButton(android.R.string.cancel, null).show()
    }

    // endregion

    // region [EN] The cross of the search bar style and the history [CN] 搜索栏样式的 ✕ 与历史记录

    // [EN] The cross at the start of the bar (search bar style): it leaves the browser, so it is not shown while typing, when the
    //      field's own cross ends editing and is the only one. [CN] 栏首的 ✕（搜索栏样式）：离开浏览器；输入时不显示，此时只保留地址框的 ✕（结束编辑）。
    private fun showCloseCross(shown: Boolean) {
        if (navigationStyle != CYLWebNavigationStyle.SearchBar) return
        if (!shown) {
            toolbar.navigationIcon = null
            return
        }
        toolbar.navigationIcon = CYLWebBrowserIcons.close(context).apply { colorFilter = PorterDuffColorFilter(iconColor(true), PorterDuff.Mode.SRC_IN) }
        toolbar.navigationContentDescription = "Close"
        toolbar.setNavigationOnClickListener {
            addressBar.hideKeyboard()
            closeHandler?.invoke() ?: activityOf(context)?.finish()
        }
    }

    private fun activityOf(context: Context): Activity? {
        var current: Context? = context
        while (current is ContextWrapper) {
            if (current is Activity) return current
            current = current.baseContext
        }
        return null
    }

    // [EN] As in Chrome: on focus everything is listed, typing filters. With nothing to list the page stays visible. [CN] 与 Chrome 一致：聚焦时展示全部，输入后过滤；没有可展示的内容时保持网页可见。
    private fun showSuggestions(query: String) {
        listedAddresses = CYLWebBrowserHistory.matching(suggestionCache?.cachedQueries().orEmpty(), query)
        suggestionView.visibility = if (listedAddresses.isEmpty()) View.GONE else View.VISIBLE
        suggestionView.setTagsWithTitles(listedAddresses)
        // [EN] The list lies outside the bar: a touch on a tag must not end editing. [CN] 备选列表在地址框之外：点击标签不应结束编辑。
        addressBar.dismissesKeyboardOnOutsideTouch = listedAddresses.isEmpty()
    }

    private fun chooseAddress(address: String) {
        addressBar.text = address
        searchBarViewSearchButtonClicked(addressBar)
    }

    // endregion

    // region [EN] Delegates [CN] 代理

    /** [EN] A tap on an item of the app (no `cyl_tapBlock`). [CN] 点击 App 自定义项（没有 `cyl_tapBlock`）。 */
    @Suppress("FunctionName")
    override fun tabBar_didSelectItem(tabBar: CYLTabBar, item: CYLTabBarItem) {
        addressBar.hideKeyboard()
        customItemHandler?.invoke(item)
    }

    override fun searchBarViewSearchButtonClicked(searchBarView: CYLSearchBarView) {
        val text = searchBarView.text.orEmpty().trim()
        if (text.isEmpty()) return
        val address = CYLWebBrowserAddress.urlFor(text, searchEngineURLTemplate)
        suggestionCache?.addQuery(text)
        searchBarView.hideKeyboard()
        searchBarView.text = address
        currentPage?.webView?.loadUrl(address)
    }

    override fun searchBarViewBackButtonClicked(searchBarView: CYLSearchBarView) {
        currentPage?.webView?.takeIf { it.canGoBack() }?.goBack()
    }

    override fun searchBarViewForwardButtonClicked(searchBarView: CYLSearchBarView) {
        goForward()
    }

    override fun searchBarViewDidBeginEditing(searchBarView: CYLSearchBarView) {
        // [EN] As in Chrome, the field takes the whole bar while typing. [CN] 与 Chrome 一致：输入时地址框占满整栏。
        isEditingAddress = true
        searchBarView.showsBackForwardButtons = false
        showCloseCross(false)
        showSuggestions("")
    }

    override fun searchBarViewTextDidChange(searchBarView: CYLSearchBarView, text: String) = showSuggestions(text)

    override fun searchBarViewDidEndEditing(searchBarView: CYLSearchBarView) {
        isEditingAddress = false
        searchBarView.showsBackForwardButtons = navigationStyle == CYLWebNavigationStyle.SearchBar
        showCloseCross(true)
        suggestionView.visibility = View.GONE
        searchBarView.dismissesKeyboardOnOutsideTouch = true
        searchBarView.text = currentPage?.webView?.url
    }

    // endregion

    companion object {
        /** [EN] The name of the CYLSearch cache that holds the history (as iOS). [CN] 保存历史记录的 CYLSearch 缓存名称（与 iOS 相同）。 */
        const val SUGGESTION_CACHE_NAME = "CYLWebBrowser"
    }

    // [EN] A page of the browser: the container without its own address field; its address and history changes reach the browser. [CN] 浏览器的一个页面：没有自带地址栏的容器；其地址与历史变化会通知浏览器。
    private class BrowserPage(private val browser: CYLWebBrowser) : CYLWebViewContainer(browser.context) {
        override fun createAddressBar(): CYLSearchBarView? = null
        override fun onAddressChanged(url: String?) {
            super.onAddressChanged(url)
            if (browser.currentPage === this) browser.updateState()
        }
        // [EN] The history is settled when the load ends (a committed address can come before it). [CN] 加载结束时历史已确定（已提交的地址可能先于它上报）。
        override fun onPageFinished(url: String?) {
            super.onPageFinished(url)
            if (browser.currentPage === this) browser.updateState()
        }
        override fun updateBackForwardButtons() {
            super.updateBackForwardButtons()
            if (browser.currentPage === this) browser.updateState()
        }
    }
}

/**
 * [EN] Which addresses of the history the tags list: all of them, newest first, for an empty text; for typed text those that contain it
 *      (any case). [CN] 标签列出历史中的哪些地址：文字为空时全部（最新在前）；输入文字后列出包含该文字（不区分大小写）的地址。
 */
internal object CYLWebBrowserHistory {
    fun matching(cached: List<String>, query: String): List<String> {
        val text = query.trim()
        return if (text.isEmpty()) cached else cached.filter { it.contains(text, ignoreCase = true) }
    }
}

/**
 * [EN] The icons of the reserved items, drawn in code: one black glyph each, tinted by the tab bar. [CN] 保留项的图标，用代码绘制：各为一个黑色图形，由 TabBar 着色。
 */
internal object CYLWebBrowserIcons {
    private const val SIZE_DP = 24

    private fun stroke(context: Context) = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
        color = Color.BLACK
        strokeWidth = 2f * context.resources.displayMetrics.density
    }

    private fun drawable(context: Context, draw: (Canvas, Paint, Float) -> Unit): Drawable {
        val density = context.resources.displayMetrics.density
        val paint = stroke(context)
        return object : Drawable() {
            override fun draw(canvas: Canvas) {
                val unit = bounds.width() / 24f
                canvas.save()
                canvas.translate(bounds.left.toFloat(), bounds.top.toFloat())
                draw(canvas, paint, unit)
                canvas.restore()
            }
            override fun setAlpha(alpha: Int) { paint.alpha = alpha }
            override fun setColorFilter(colorFilter: ColorFilter?) { paint.colorFilter = colorFilter }
            @Suppress("OVERRIDE_DEPRECATION")
            override fun getOpacity() = PixelFormat.TRANSLUCENT
            override fun getIntrinsicWidth() = (SIZE_DP * density).toInt()
            override fun getIntrinsicHeight() = (SIZE_DP * density).toInt()
        }
    }

    private fun chevron(canvas: Canvas, paint: Paint, unit: Float, pointsLeft: Boolean) {
        val x0 = if (pointsLeft) 15f else 9f
        val x1 = if (pointsLeft) 9f else 15f
        val path = android.graphics.Path().apply {
            moveTo(x0 * unit, 5f * unit); lineTo(x1 * unit, 12f * unit); lineTo(x0 * unit, 19f * unit)
        }
        canvas.drawPath(path, paint)
    }

    /** [EN] A cross, the glyph of the bar's close button (search bar style; iOS `xmark`). [CN] ✕，栏上关闭按钮的图形（搜索栏样式；iOS 的 `xmark`）。 */
    fun close(context: Context) = drawable(context) { canvas, paint, unit ->
        canvas.drawLine(6f * unit, 6f * unit, 18f * unit, 18f * unit, paint)
        canvas.drawLine(18f * unit, 6f * unit, 6f * unit, 18f * unit, paint)
    }

    fun back(context: Context) = drawable(context) { canvas, paint, unit -> chevron(canvas, paint, unit, true) }
    fun forward(context: Context) = drawable(context) { canvas, paint, unit -> chevron(canvas, paint, unit, false) }

    fun newPage(context: Context) = drawable(context) { canvas, paint, unit ->
        canvas.drawCircle(12f * unit, 12f * unit, 9f * unit, paint)
        canvas.drawLine(12f * unit, 7.5f * unit, 12f * unit, 16.5f * unit, paint)
        canvas.drawLine(7.5f * unit, 12f * unit, 16.5f * unit, 12f * unit, paint)
    }

    /** [EN] A rounded square with the number of pages in it (at most 50, as iOS `N.square`). [CN] 圆角方框，内为页面数量（最多 50，同 iOS 的 `N.square`）。 */
    fun pageCount(context: Context, count: Int) = drawable(context) { canvas, paint, unit ->
        canvas.drawRoundRect(RectF(4f * unit, 4f * unit, 20f * unit, 20f * unit), 3.5f * unit, 3.5f * unit, paint)
        val text = Paint(paint).apply {
            style = Paint.Style.FILL
            textAlign = Paint.Align.CENTER
            textSize = 9f * unit
            isFakeBoldText = true
        }
        canvas.drawText(count.coerceIn(1, 50).toString(), 12f * unit, 15.2f * unit, text)
    }
}
