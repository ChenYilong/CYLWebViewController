package com.cyl.webview.example

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import com.cyl.classifymenu.CYLIndexPath
import com.cyl.classifymenu.CYLMenuDataSource
import com.cyl.classifymenu.CYLMenuDelegate
import com.cyl.classifymenu.CYLMenuSelectionMode
import com.cyl.classifymenu.CYLMenuStyle
import com.cyl.classifymenu.CYLSectionStyle
import com.cyl.classifymenu.CYLTagBackgroundStyle
import com.cyl.classifymenu.CYLTagListView
import com.cyl.search.CYLSearchNavigationBar
import com.cyl.webview.CYLJSBridgeConfig
import com.cyl.webview.CYLWebView
import com.cyl.webview.CYLWebViewContainer

/**
 * [EN] CVCM tags that show the state of switches and cannot be changed (a tap puts the selection back): [on] are the highlighted ones.
 *      The tag list is the example's own with CVCM's plain section style and no header (a row of tags inside a card).
 * [CN] 显示开关状态、不可更改的 CVCM 标签（点击后选中状态会被恢复）：[on] 是高亮的。标签列表是示例自己的，使用 CVCM 的 plain 分组样式且无标题（卡片里的一行标签）。
 */
internal fun cylExampleReadOnlyTags(context: Context, titles: List<String>, on: List<Int>): CYLTagListView {
    val wanted = on.map { CYLIndexPath(it, 0) }
    return cylExampleTagList(context).apply {
        showsSectionHeaders = false
        style = CYLMenuStyle.defaultStyle().apply {
            backgroundStyle = CYLTagBackgroundStyle.CYLTagBackgroundStyleLiquidGlass
            sectionStyle = CYLSectionStyle.CYLSectionStylePlain
        }
        selectionMode = CYLMenuSelectionMode.CYLMenuSelectionModeMultiple
        menuDataSource = object : CYLMenuDataSource {
            override fun numberOfSectionsInMenu() = 1
            override fun menuNumberOfItemsInSection(section: Int) = titles.size
            override fun menuTitleForSection(section: Int) = ""
            override fun menuTitleForItemAtIndexPath(indexPath: CYLIndexPath) = titles[indexPath.item]
        }
        menuDelegate = object : CYLMenuDelegate {
            override fun menuDidChangeSelectedItems(menu: Any, indexPaths: List<CYLIndexPath>) {
                if (indexPaths.toSet() != wanted.toSet()) post { selectedIndexPaths = wanted }
            }
        }
        reloadMenuData()
        selectedIndexPaths = wanted
    }
}

/** [EN] The small look helpers the Showcase views share (dark mode aware). [CN] 展示视图共用的外观小工具（支持深色模式）。 */
private class CYLShowcaseLook(val context: Context) {
    val night = cylExampleIsDark(context)
    val ink get() = if (night) 0xFFE8EAED.toInt() else 0xFF1B1F23.toInt()
    val dim get() = if (night) 0xFFB0B7BD.toInt() else 0xFF5F6B73.toInt()
    val fill get() = if (night) 0xFF1E2226.toInt() else 0xFFFFFFFF.toInt()
    val line get() = if (night) 0xFF3A4046.toInt() else 0xFFD0D5DA.toInt()
    fun dp(value: Int) = (value * context.resources.displayMetrics.density).toInt()
    fun rounded(radius: Int) = GradientDrawable().apply { setColor(fill); cornerRadius = dp(radius).toFloat(); setStroke(dp(1), line) }
    fun text(value: String, size: Float, color: Int? = null, bold: Boolean = false) = TextView(context).apply {
        text = value; textSize = size; setTextColor(color ?: ink); if (bold) typeface = Typeface.DEFAULT_BOLD
    }
    fun button(label: String, primary: Boolean, action: () -> Unit) = Button(context).apply {
        text = label; isAllCaps = false; if (primary) typeface = Typeface.DEFAULT_BOLD; setOnClickListener { action() }
    }

    /** [EN] A smaller button for the banner: it must not take the page's room. [CN] 横幅用的小按钮：不能占用页面的空间。 */
    fun smallButton(label: String, primary: Boolean, action: () -> Unit) = button(label, primary, action).apply {
        textSize = 13f; minHeight = 0; minimumHeight = 0; setPadding(dp(12), dp(4), dp(12), dp(4))
    }
}

/**
 * [EN] The caption above a demo page while it runs: what to tap and what you should see, the state of the switch the demo compares, a button that
 *      flips that switch and reloads (a `sequential` demo), and Hide. Sits under the toolbar, above the page.
 * [CN] 示例页面运行时上方的说明：点什么、应该看到什么，所比较开关的状态，切换该开关并刷新的按钮（`sequential` 示例），以及“隐藏”。位于工具栏之下、页面之上。
 *
 * @param flip [EN] Label and action of the flip button, or null. [CN] 切换按钮的文字与动作，或 null。
 */
internal class CYLExampleShowcaseBanner(context: Context, title: String, caption: String, state: String?, flip: Pair<String, () -> Unit>?, onHide: () -> Unit) : LinearLayout(context) {
    private val look = CYLShowcaseLook(context)
    private val stateView = look.text(state.orEmpty(), 13f, bold = true)
    private val flipButton = flip?.let { (label, action) -> look.smallButton(label, true, action) }

    init {
        orientation = VERTICAL
        background = look.rounded(12)
        setPadding(look.dp(12), look.dp(8), look.dp(12), look.dp(8))
        val header = LinearLayout(context)
        header.addView(look.text(title, 13f, look.dim, bold = true), LayoutParams(0, WRAP_CONTENT, 1f))
        header.addView(look.smallButton(if (java.util.Locale.getDefault().language == "zh") "隐藏" else "Hide", false, onHide))
        addView(header)
        addView(look.text(caption, 13f))
        if (state != null || flipButton != null) {
            // [EN] The state and the button share a row when they fit. [CN] 状态与按钮能放下时同在一行。
            val row = LinearLayout(context).apply { gravity = android.view.Gravity.CENTER_VERTICAL; setPadding(0, look.dp(4), 0, 0) }
            if (state != null) row.addView(stateView, LayoutParams(0, WRAP_CONTENT, 1f))
            flipButton?.let { row.addView(it) }
            addView(row)
        }
        layoutParams = LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { setMargins(look.dp(8), look.dp(4), look.dp(8), look.dp(4)) }
    }

    /** [EN] Shows the new state after a flip. [CN] 切换之后显示新的状态。 */
    fun update(state: String, flipLabel: String) {
        stateView.text = state
        flipButton?.text = flipLabel
    }
}

/**
 * [EN] The Showcase group of the Test panel: one card per demo of `showcase` in the shared file (title, one-line promise, the switches it uses as CVCM
 *      tags, how ON and OFF are compared, an Open demo button). Open demo starts the app's server for a local demo, sets the demo's switches (every other
 *      live switch off), loads the page in the Browser tab with the caption banner above it; a `sideBySide` demo opens [CYLExampleCompareActivity] instead.
 * [CN] 测试面板的展示（Showcase）组：共用文件 `showcase` 的每个示例一张卡片（标题、一句话承诺、用到的开关（CVCM 标签）、开与关如何对比、“Open demo”按钮）。
 *      “Open demo”会为本地示例启动 App 的服务、设置示例的开关（其他可用开关一律关闭）、在 Browser 页加载页面并在上方显示说明横幅；`sideBySide` 示例改为打开 [CYLExampleCompareActivity]。
 */
internal class CYLExampleShowcase(private val context: Context, private val panel: CYLExampleTestPanel, private val container: () -> CYLWebViewContainer?) {
    private val look = CYLShowcaseLook(context)
    private val language: String get() = java.util.Locale.getDefault().language
    private var banner: View? = null

    val demos: List<CYLShowcaseDemo> = CYLShowcase.parse(panel.data)

    /** [EN] The cards, in a column. [CN] 卡片，纵向排列。 */
    fun view(): View = LinearLayout(context).apply {
        orientation = LinearLayout.VERTICAL
        demos.forEach { addView(card(it), LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { setMargins(look.dp(12), look.dp(4), look.dp(12), look.dp(4)) }) }
    }

    private fun card(demo: CYLShowcaseDemo): View = LinearLayout(context).apply {
        orientation = LinearLayout.VERTICAL
        background = look.rounded(14)
        setPadding(look.dp(14), look.dp(12), look.dp(14), look.dp(12))
        val where = if (demo.isLocal) CYLPanelText("on the phone, no internet needed", "在手机上，不需要联网") else CYLPanelText("real site, needs internet", "真实网站，需要联网")
        addView(look.text(demo.title.pick(language), 16f, bold = true))
        addView(look.text(where.pick(language), 12f, look.dim))
        addView(look.text(demo.promise.pick(language), 14f).apply { setPadding(0, look.dp(4), 0, look.dp(4)) })
        addView(look.text(if (language == "zh") "用到的开关（高亮 = 开启）" else "Switches used (highlighted = on)", 12f, look.dim, bold = true))
        val used = demo.switches.keys.toList()
        if (used.isEmpty()) addView(look.text(if (language == "zh") "无：没有需要开关的功能" else "None: nothing to turn on or off", 13f))
        else addView(cylExampleReadOnlyTags(context, used.map { panel.toggleTitle(it) }, used.indices.filter { demo.switches.getValue(used[it]) }), LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        addView(look.text(CYLShowcase.compareLine(demo, language), 12f, look.dim).apply { setPadding(0, look.dp(4), 0, 0) })
        val openDemo = look.button(if (language == "zh") "打开示例" else "Open demo", true) { panel.locks.unlessBusy { panel.say(open(demo)) } }
        panel.locks.add("showcase") { openDemo.isEnabled = it; openDemo.alpha = if (it) 1f else 0.4f }
        addView(openDemo, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
    }

    /** [EN] Opens [demo]; returns why it could not, or null. [CN] 打开 [demo]；无法打开时返回原因，否则返回 null。 */
    fun open(demo: CYLShowcaseDemo): String? {
        val url = CYLShowcase.urlFor(demo, if (demo.isLocal) CYLExampleLocalServer.start(context) else 0, CYLExampleLocalServer.token)
        val caption = demo.caption.pick(language)
        if (demo.isSideBySide) {
            val switch = demo.compareSwitch ?: return "a side by side demo needs a compareSwitch"
            // [EN] Every other live switch off (a host mapping is process wide and would reach both halves); the compared one is set per half. [CN] 其余可用开关全部关闭（主机映射作用于整个进程，会影响两半）；被对比的开关由每一半自己设置。
            panel.applyForShowcase(demo.switches - switch, CYLShowcase.mappingText(demo))?.let { return it }
            panel.hide()
            context.startActivity(Intent(context, CYLExampleCompareActivity::class.java).addFlags(if (context is Activity) 0 else Intent.FLAG_ACTIVITY_NEW_TASK)
                .putExtra("url", CYLShowcase.halfUrl(url)).putExtra("title", demo.title.pick(language)).putExtra("caption", caption).putExtra("switchTitle", panel.toggleTitle(switch)))
            return null
        }
        val web = container()?.webView ?: return "the Browser tab has no web view"
        panel.applyForShowcase(demo.switches, CYLShowcase.mappingText(demo))?.let { return it }
        panel.hide()
        web.loadUrl(url)
        showBanner(demo, caption)
        return null
    }

    private fun showBanner(demo: CYLShowcaseDemo, caption: String) {
        val content = container()?.contentView ?: return
        hideBanner()
        val switch = demo.compareSwitch.takeIf { demo.isSequential }
        val title = panel.toggleTitle(switch ?: "")
        fun state(on: Boolean) = CYLShowcase.stateLine(title, on, language)
        lateinit var created: CYLExampleShowcaseBanner
        created = CYLExampleShowcaseBanner(context, if (language == "zh") "看什么" else "What to look at", caption, switch?.let { state(panel.isOn(it)) },
            switch?.let { id ->
                CYLShowcase.flipLabel(panel.isOn(id), language) to {
                    // [EN] The switch is process wide (or this web view's): flip it, then reload so the page is loaded with the new state. [CN] 开关作用于整个进程（或这个 WebView）：切换后刷新，让页面以新状态加载。
                    panel.applyOne(id, !panel.isOn(id))?.let { problem -> created.update(problem, CYLShowcase.flipLabel(panel.isOn(id), language)) } ?: run {
                        created.update(state(panel.isOn(id)), CYLShowcase.flipLabel(panel.isOn(id), language))
                        container()?.webView?.reload()
                    }
                }
            }) { hideBanner() }
        content.addView(created, if (content.getChildAt(0) is CYLSearchNavigationBar) 1 else 0)
        banner = created
    }

    fun hideBanner() {
        banner?.let { (it.parent as? android.view.ViewGroup)?.removeView(it) }
        banner = null
    }
}

/**
 * [EN] A `sideBySide` demo: the same page in two web views at once, one with the Ajax hook ON and one OFF (the hook is the engine's, so it is per
 *      web view; a switch that is process wide, like the host mapping, cannot be shown this way and is `sequential`). Portrait: ON above OFF;
 *      landscape: ON left of OFF. Each half has a CVCM tag with the state; the caption banner sits above both.
 * [CN] `sideBySide` 示例：同一页面同时显示在两个 WebView 中，一个 Ajax hook 开启、一个关闭（该开关属于引擎，因此是单个 WebView 的；
 *      像主机映射这样作用于整个进程的开关无法这样显示，用 `sequential`）。竖屏：开启在上、关闭在下；横屏：开启在左。每一半有一个显示状态的 CVCM 标签，说明横幅在两者之上。
 */
class CYLExampleCompareActivity : AppCompatActivity() {
    private val webViews = ArrayList<CYLWebView>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val look = CYLShowcaseLook(this)
        androidx.core.view.WindowCompat.getInsetsController(window, window.decorView).isAppearanceLightStatusBars = !look.night
        val url = intent.getStringExtra("url").orEmpty()
        val switchTitle = intent.getStringExtra("switchTitle").orEmpty()
        val landscape = resources.configuration.orientation == android.content.res.Configuration.ORIENTATION_LANDSCAPE
        val (onTitle, offTitle) = CYLShowcase.halfTitles(switchTitle)
        val halves = LinearLayout(this).apply { orientation = if (landscape) LinearLayout.HORIZONTAL else LinearLayout.VERTICAL }
        listOf(true to onTitle, false to offTitle).forEach { (on, title) ->
            val web = CYLWebView(this, null, CYLJSBridgeConfig(enableAjaxHook = on)).also { webViews += it }
            val half = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                addView(cylExampleReadOnlyTags(this@CYLExampleCompareActivity, listOf(title), if (on) listOf(0) else emptyList()), LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
                addView(web, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
            }
            halves.addView(half, LinearLayout.LayoutParams(if (landscape) 0 else MATCH_PARENT, if (landscape) MATCH_PARENT else 0, 1f).apply { setMargins(look.dp(4), look.dp(4), look.dp(4), look.dp(4)) })
            web.loadUrl(url)
        }
        val toolbar = CYLSearchNavigationBar(this).apply { title = intent.getStringExtra("title").orEmpty() }
        var banner: View? = null
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(if (look.night) 0xFF121417.toInt() else 0xFFFFFFFF.toInt())
            addView(toolbar, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            banner = CYLExampleShowcaseBanner(this@CYLExampleCompareActivity, if (java.util.Locale.getDefault().language == "zh") "看什么" else "What to look at", intent.getStringExtra("caption").orEmpty(), null, null) {
                banner?.visibility = View.GONE
            }.also { addView(it) }
            addView(halves, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
        }
        setContentView(root)
    }

    override fun onDestroy() {
        webViews.forEach { (it.parent as? android.view.ViewGroup)?.removeView(it); it.destroy() }
        webViews.clear()
        super.onDestroy()
    }
}
