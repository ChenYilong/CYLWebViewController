package com.cyl.webview.example

import android.content.Context
import android.content.Intent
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
import com.cyl.search.CYLSearchBarView
import com.cyl.tabbar.cylClearBadge
import com.cyl.tabbar.cylShowBadgeValue
import com.cyl.webview.CYLJSBridgeConfig
import com.cyl.webview.CYLJSBridgeEngine
import com.cyl.webview.CYLJSBridgeMethod
import com.cyl.webview.CYLJSBridgeModule
import com.cyl.webview.CYLWebView
import com.cyl.webview.CYLWebViewActivity
import com.cyl.webview.CYLWebViewContainer
import com.cyl.webview.CYLWebViewFragment
import org.json.JSONObject

/** [EN] The shared demo page, in the app's assets (Example-Shared). [CN] 共用演示页面，位于应用的 assets（Example-Shared）。 */
const val CYL_EXAMPLE_PAGE = "file:///android_asset/web/index.html"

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
 * [EN] The Browser tab (docs/Examples.md): the core's container, with its address field. On a debug build the extras
 *      `url` and `origins` of the launch intent choose the first page and the origins that get the bridge.
 *      TODO (rule 4): a tap on the field edits it in place; the second-level page with recent and popular addresses as
 *      tag lists is not built yet.
 * [CN] Browser 页（docs/Examples.md）：核心的容器及其地址栏。调试版中，启动 intent 的 `url` 与 `origins` 两个 extra 决定首个页面
 *      与可以使用桥的来源。TODO（规则 4）：目前点击地址栏为原地编辑；以标签列表展示最近与热门地址的二级页面尚未实现。
 */
class CYLExampleBrowserFragment : CYLWebViewFragment() {
    override fun createContainer(context: Context): CYLWebViewContainer = object : CYLWebViewContainer(context) {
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
 *      item's page in [CYLExampleDemoActivity]. TODO: the catalog's icons are SF Symbol names, not shown here.
 * [CN] Demos 页（规则 2）：把 Example-Shared/catalog/cyl_webview_catalog.json 展示为标签列表，目录的每个分组对应一个 section，
 *      超过 `foldRows` 行后折叠，末尾为展开控件。长按显示副标题；点击在 [CYLExampleDemoActivity] 中打开该项的页面。
 *      TODO：目录中的图标是 SF Symbol 名称，这里未显示。
 */
class CYLExampleDemosFragment : Fragment() {
    override fun onCreateView(inflater: LayoutInflater, container: ViewGroup?, savedInstanceState: Bundle?): View {
        val context = requireContext()
        val catalog = JSONObject(context.assets.open("catalog/cyl_webview_catalog.json").bufferedReader().use { it.readText() })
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
                override fun menuDidSelectItemAtIndexPath(menu: Any, indexPath: CYLIndexPath) {
                    val page = "file:///android_asset/" + item(indexPath).getString("page")
                    startActivity(Intent(context, CYLExampleDemoActivity::class.java).putExtra(CYLWebViewActivity.EXTRA_URL, page))
                }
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
        WindowCompat.getInsetsController(window, webView).isAppearanceLightStatusBars = true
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
            // [EN] The check list goes below the page. It takes no space until there are tags.
            // [CN] 检查列表放在网页下方；在有标签之前不占空间。
            checkList = cylExampleTagList(context).apply { visibility = View.GONE }
            contentView.addView(checkList, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            webView.engine.moduleRegister.registerModule(DemoModule(webView.engine) { report -> webView.post { showReport(report) } })
            webView.loadUrl(CYL_EXAMPLE_PAGE)
        }

        override fun onPageStarted(url: String?) {
            super.onPageStarted(url)
            // [EN] The check list belongs to one page. [CN] 检查列表只属于当前页面。
            checkList.title = null
            checkList.replaceTags(emptyList())
            checkList.visibility = View.GONE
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
            checkList.visibility = View.VISIBLE
        }
    }
}

/**
 * [EN] The About tab: the app's version, the platform id and the origin rules in force (of the Browser tab), as tags.
 *      TODO: the search over the catalog titles (CYLSearchBarView) is not built yet.
 * [CN] About 页：以标签展示应用版本、平台标识与当前生效的来源规则（Browser 页的）。TODO：对目录标题的搜索（CYLSearchBarView）尚未实现。
 */
class CYLExampleAboutFragment : Fragment() {
    override fun onCreateView(inflater: LayoutInflater, container: ViewGroup?, savedInstanceState: Bundle?): View {
        val context = requireContext()
        val version = context.packageManager.getPackageInfo(context.packageName, 0).versionName
        val origins = MainActivity.testOrigins?.split(",")?.toSet() ?: CYLJSBridgeConfig().allowedOriginRules
        val list = cylExampleTagList(context).apply {
            title = "About"
            replaceTags(listOf(
                CYLTag("version $version").apply { subtitle = "The version of the example app" },
                CYLTag("platform android").apply { subtitle = "The platform id the demo module reports (deviceInfo)" },
            ) + origins.map { CYLTag("origin $it").apply { subtitle = "allowedOriginRules: pages of this origin get the bridge" } })
        }
        // [EN] The list is the page: it fills the tab and scrolls by itself, so its background is the page's background.
        // [CN] 列表即页面：铺满整个标签页并自行滚动，列表的背景就是页面的背景。
        return list.apply { isScrollEnabled = true }
    }
}
