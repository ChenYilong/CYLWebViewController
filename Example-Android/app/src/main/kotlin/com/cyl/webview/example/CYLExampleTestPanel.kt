package com.cyl.webview.example

import android.content.Context
import android.content.res.Configuration
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.core.view.isVisible
import com.cyl.classifymenu.CYLIndexPath
import com.cyl.classifymenu.CYLMenuDataSource
import com.cyl.classifymenu.CYLMenuDelegate
import com.cyl.classifymenu.CYLMenuSelectionMode
import com.cyl.classifymenu.CYLTagListView
import com.cyl.search.CYLSearchBarPreset
import com.cyl.search.CYLSearchBarView
import com.cyl.search.CYLSearchBarViewDelegate
import com.cyl.search.CYLSearchNavigationBar
import com.cyl.webview.CYLJSBridgeConfig
import com.cyl.webview.CYLWebViewContainer
import com.cyl.webview.CYLWebViewHttpDns
import org.json.JSONObject

/**
 * [EN] The one switch the example container reads when it makes its web view: `CYLWebViewContainer.usesWebViewPool` is a `protected open
 *      val`, so it can only be answered by an override. A change holds for the next Browser view that is created.
 * [CN] 示例容器创建 WebView 时读取的开关：`CYLWebViewContainer.usesWebViewPool` 是 `protected open val`，只能通过重写来回答。
 *      修改对之后创建的 Browser 视图生效。
 */
object CYLExampleTestSettings {
    var usesWebViewPool: Boolean = false
}

// [EN] The page rules of the Ajax hook, the library's process-wide settings. [CN] Ajax hook 的页面规则，库的进程级设置。
internal val cylExamplePageRules = CYLPanelPageRules(
    { CYLJSBridgeConfig.ajaxHookIncludedPageRules }, { CYLJSBridgeConfig.ajaxHookIncludedPageRules = it },
    { CYLJSBridgeConfig.ajaxHookExcludedPageRules }, { CYLJSBridgeConfig.ajaxHookExcludedPageRules = it })

/** [EN] The process has one proxy, so what the panel gave it outlives a panel's view. [CN] 进程只有一个代理，因此面板交给它的映射比面板视图存在得更久。 */
internal val cylExampleMapping = CYLPanelMapping(
    { CYLWebViewHttpDns.isEnabled },
    { CYLWebViewHttpDns.enable(it) },
    { CYLWebViewHttpDns.setHostMappings(it) },
    { CYLWebViewHttpDns.disable() },
)

/**
 * [EN] The Test panel (docs/Example-Test-Panel.md): opened by the Test button at the top right of the Browser tab. Part 1: one tag per
 *      switch of Example-Shared/catalog/cyl_webview_scenarios.json (a selected tag is on; a switch Android cannot serve is disabled and
 *      its reason is listed, never hidden); `host=ip` is typed into a CYLSearch field. Part 2: one tag per scenario; a tap puts exactly its
 *      `runWith` switches on, loads its URL in the Browser tab and shows pass or fail per probe. The state of a switch is read from the
 *      library (`engine.isAjaxHookEnabled`, `CYLWebViewHttpDns.isEnabled`), never remembered here.
 * [CN] 测试面板（docs/Example-Test-Panel.md）：由 Browser 页右上角的“Test”按钮打开。第 1 部分：Example-Shared/catalog/cyl_webview_scenarios.json
 *      中每个开关一个标签（选中即开启；Android 无法提供的开关为禁用并列出原因，不隐藏）；`host=ip` 输入在 CYLSearch 输入框中。
 *      第 2 部分：每个场景一个标签；点击后恰好开启其 `runWith` 开关，在 Browser 页加载其 URL，并逐项显示通过或失败。
 *      开关状态从库中读取（`engine.isAjaxHookEnabled`、`CYLWebViewHttpDns.isEnabled`），这里不保存。
 *
 * @param container [EN] The Browser tab's container, while it has a view. [CN] Browser 页的容器（有视图期间）。
 */
class CYLExampleTestPanel(internal val context: Context, internal val container: () -> CYLWebViewContainer?) {
    internal companion object {
        // [EN] The string resource of each `CYLPanelWords` key, named one by one so the build sees that they are used. [CN] 每个 `CYLPanelWords` 键对应的字符串资源，逐一列出，使构建能看出它们被使用。
        val WORD_RESOURCES: Map<String, Int> = mapOf(
            "not_run" to R.string.cyl_word_not_run, "passed" to R.string.cyl_word_passed, "failed" to R.string.cyl_word_failed,
            "manual" to R.string.cyl_word_manual, "not_ported" to R.string.cyl_word_not_ported, "summary_line" to R.string.cyl_word_summary_line,
            "page_ended" to R.string.cyl_word_page_ended, "neither" to R.string.cyl_word_neither,
            "not_loaded_expected" to R.string.cyl_word_not_loaded_expected, "it_loaded" to R.string.cyl_word_it_loaded,
            "did_not_load" to R.string.cyl_word_did_not_load, "page_loads" to R.string.cyl_word_page_loads, "loaded" to R.string.cyl_word_loaded,
            "page_did_not_load" to R.string.cyl_word_page_did_not_load, "timed_out_after" to R.string.cyl_word_timed_out_after,
            "loaded_unexpectedly" to R.string.cyl_word_loaded_unexpectedly, "failed_otherwise" to R.string.cyl_word_failed_otherwise,
            "checks_passed" to R.string.cyl_word_checks_passed, "checks_failed" to R.string.cyl_word_checks_failed,
            "column_result" to R.string.cyl_word_column_result, "column_on" to R.string.cyl_word_column_on, "column_off" to R.string.cyl_word_column_off,
            "same_result" to R.string.cyl_word_same_result, "switch_matters" to R.string.cyl_word_switch_matters, "timed_out" to R.string.cyl_word_timed_out,
            "load_failed" to R.string.cyl_word_load_failed, "load_limit" to R.string.cyl_word_load_limit, "no_web_view" to R.string.cyl_word_no_web_view,
            "type_pairs" to R.string.cyl_word_type_pairs, "type_rule" to R.string.cyl_word_type_rule, "no_host" to R.string.cyl_word_no_host,
            "no_proxy" to R.string.cyl_word_no_proxy, "no_switch" to R.string.cyl_word_no_switch, "side_by_side" to R.string.cyl_word_side_by_side,
            "switch_on" to R.string.cyl_word_switch_on, "switch_off" to R.string.cyl_word_switch_off, "effect_ajax" to R.string.cyl_word_effect_ajax,
            "effect_mapping" to R.string.cyl_word_effect_mapping, "effect_pool" to R.string.cyl_word_effect_pool,
            "effect_events" to R.string.cyl_word_effect_events, "not_available_list" to R.string.cyl_word_not_available_list,
            "why_cookieSetHook" to R.string.cyl_word_why_cookieSetHook, "why_cookieGetHook" to R.string.cyl_word_why_cookieGetHook,
            "why_cookieHookExcludedPages" to R.string.cyl_word_why_cookieHookExcludedPages,
            "why_removeCookiesMissingInWebView" to R.string.cyl_word_why_removeCookiesMissingInWebView,
            "why_cronetTransport" to R.string.cyl_word_why_cronetTransport, "why_offlinePackage" to R.string.cyl_word_why_offlinePackage,
            "why_remoteBridgeScript" to R.string.cyl_word_why_remoteBridgeScript, "mapping_not_applied" to R.string.cyl_word_mapping_not_applied,
        )
    }

    // [EN] Before anything that shows a word: the panel's results and messages come from the string resources. [CN] 在显示任何文字之前：面板的结果与提示来自字符串资源。
    init {
        val app = context.applicationContext
        CYLPanelWords.source = { key -> WORD_RESOURCES[key]?.let { app.getString(it) } }
        CYLExampleEventLog.start()
    }

    internal val data = JSONObject(context.assets.open("catalog/cyl_webview_scenarios.json").bufferedReader().use { it.readText() })
    internal val toggles = CYLExampleScenarios.toggles(data)
    internal val cards = CYLPanelCard.parse(data)
    internal val handler = Handler(Looper.getMainLooper())
    internal val fields = HashMap<String, CYLSearchBarView>()
    internal val status = TextView(context)
    internal val statuses = LinkedHashMap<String, CYLPanelStatus>().apply { cards.forEach { put(it.id, it.status0) } }
    internal val outcomes = HashMap<String, CYLPanelOutcome>()
    internal val chips = HashMap<String, StatusTag>()
    internal val locks = CYLPanelBusy()
    internal val night = (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
    private lateinit var switchList: CYLTagListView
    internal lateinit var listBody: LinearLayout
    internal lateinit var detailBody: LinearLayout
    internal lateinit var summaryText: TextView
    internal var detailCard: CYLPanelCard? = null
    internal var detailField: CYLSearchBarView? = null

    // [EN] The Showcase group (CYLExampleShowcase.kt); lazy, so it is made after the fields above and before [view] is built. [CN] 展示组（CYLExampleShowcase.kt）；惰性创建，在上面的字段之后、构建 [view] 之前生成。
    internal val showcase by lazy { CYLExampleShowcase(context, this, container) }

    /** [EN] The panel's view, hidden until [show]. [CN] 面板的视图，[show] 之前隐藏。 */
    val view: View = build().apply { visibility = View.GONE }

    private lateinit var eventBlock: LinearLayout

    // [EN] The hooked requests as read-only tags. [CN] 以只读标签显示被接管的请求。
    private fun showEvents() {
        eventBlock.removeAllViews()
        val lines = CYLExampleEventLog.lines
        if (lines.isNotEmpty()) eventBlock.addView(readOnlyTags(lines, emptyList()))
    }

    fun show() {
        showEvents()
        CYLExampleEventLog.onChange = { if (view.isVisible) showEvents() }
        syncSwitches()
        refresh()
        view.visibility = View.VISIBLE
        scroller.scrollTo(0, 0)
    }

    fun hide() {
        view.visibility = View.GONE
    }

    /** [EN] The system Back key; true when the panel used it. [CN] 系统返回键；面板处理了该键时返回 true。 */
    fun handleBack(): Boolean {
        when (cylPanelBack(view.isVisible, detailCard != null, busy)) {
            CYLPanelBack.CloseDetail -> closeDetail()
            CYLPanelBack.HidePanel -> hide()
            CYLPanelBack.Ignore -> Unit
            CYLPanelBack.Web -> return false
        }
        return true
    }

    /** [EN] The panel's view is destroyed: a running run and "Run all" stop, their timers are dropped and what they changed is put back. [CN] 面板视图被销毁：正在进行的运行与“全部运行”停止，定时器丢弃，改过的设置恢复。 */
    fun cancelRuns() {
        CYLExampleEventLog.onChange = null
        runs.cancel()
        handler.removeCallbacksAndMessages(null)
    }

    // region the live state of a switch, read from the library

    internal fun stateOf(id: String): Boolean = when (id) {
        "ajaxHook" -> container()?.webView?.engine?.isAjaxHookEnabled ?: false
        "hostMapping" -> CYLWebViewHttpDns.isEnabled
        "webViewPool" -> CYLExampleTestSettings.usesWebViewPool
        CYLExampleEventLog.SWITCH -> CYLExampleEventLog.isOn
        in CYL_PAGE_RULE_SWITCHES -> cylExamplePageRules.isOn(id)
        else -> false
    }

    /** [EN] Switches `id`; returns why it failed, or null. Main thread (`isAjaxHookEnabled` demands it). [CN] 切换开关；失败返回原因，否则返回 null。主线程（`isAjaxHookEnabled` 要求）。 */
    internal fun apply(id: String, on: Boolean): String? = when (id) {
        "ajaxHook" -> container()?.webView.let { web -> if (web == null) CYLPanelWords.of("no_web_view") else { web.engine.isAjaxHookEnabled = on; null } }
        "hostMapping" -> if (!on) { CYLWebViewHttpDns.disable(); null } else {
            val mappings = CYLExampleScenarios.hostMappings(fields["hostMapping"]?.text)
            when {
                mappings == null -> CYLPanelWords.of("type_pairs")
                cylExampleMapping.enable(mappings) -> null
                else -> CYLPanelWords.of("no_proxy")
            }
        }
        "webViewPool" -> { CYLExampleTestSettings.usesWebViewPool = on; null }
        CYLExampleEventLog.SWITCH -> { CYLExampleEventLog.set(on); null }
        in CYL_PAGE_RULE_SWITCHES -> if (cylExamplePageRules.set(id, on, fields[id]?.text)) null else CYLPanelWords.of("type_rule")
        else -> CYLPanelWords.of("no_switch", id)
    }

    private fun effect(id: String) = when (id) {
        "ajaxHook", in CYL_PAGE_RULE_SWITCHES -> CYLPanelWords.of("effect_ajax")
        "hostMapping" -> CYLPanelWords.of("effect_mapping")
        "webViewPool" -> CYLPanelWords.of("effect_pool")
        CYLExampleEventLog.SWITCH -> CYLPanelWords.of("effect_events")
        else -> ""
    }

    // endregion

    // region for the Showcase group: the same switches, the same rules (CYLExampleShowcase.kt)

    internal fun toggleTitle(id: String): String = toggles.firstOrNull { it.id == id }?.title ?: id

    internal fun isOn(id: String): Boolean = stateOf(id)

    internal fun say(text: String?) = message(text)

    /** [EN] Switches one switch and shows the result in the panel's switch tags; returns why it failed, or null. [CN] 切换一个开关并同步面板中的开关标签；失败返回原因，否则返回 null。 */
    internal fun applyOne(id: String, on: Boolean): String? =
        (tapRefusal(id, on) ?: apply(id, on)).also { syncSwitches() }

    private fun tapRefusal(id: String, on: Boolean): String? = cylTapRefusal(id, on) { fields[it]?.text }?.let { CYLPanelWords.of(it) }

    /**
     * [EN] Puts exactly [wanted] on (true) or off (false) and every other live switch off; [mappingText] is the `host=ip` text for the host mapping field. Returns why
     *      it failed, or null.
     * [CN] 恰好开启（true）或关闭（false）[wanted] 中的开关，其他可用开关一律关闭；[mappingText] 是主机映射输入框的 `host=ip` 文字。失败返回原因，否则返回 null。
     */
    internal fun applyForShowcase(wanted: Map<String, Boolean>, mappingText: String): String? {
        if (mappingText.isNotEmpty()) fields["hostMapping"]?.text = mappingText
        val errors = switchable().mapNotNull { toggle ->
            val want = wanted[toggle.id] ?: false
            if (stateOf(toggle.id) == want) null else apply(toggle.id, want)?.let { "${toggle.title}: $it" }
        }
        if (wanted["hostMapping"] == true && CYLWebViewHttpDns.isEnabled) CYLExampleScenarios.hostMappings(mappingText)?.let { cylExampleMapping.replace(it) }
        syncSwitches()
        return errors.joinToString("; ").ifEmpty { null }
    }

    // endregion

    internal fun live() = toggles.filter { it.unavailable == null }

    // [EN] The switches a run or a demo sets: `eventLog` only watches and stays as the user left it. [CN] 运行或示例会设置的开关：`eventLog` 只做观察，保持用户的选择。
    internal fun switchable() = live().filter { it.id != CYLExampleEventLog.SWITCH }

    internal fun syncSwitches() {
        switchList.selectedIndexPaths = toggles.indices.filter { toggles[it].unavailable == null && stateOf(toggles[it].id) }.map { CYLIndexPath(it, 0) }
    }

    private fun switchesChanged(selected: List<CYLIndexPath>) {
        // [EN] A run owns the switches: a tap is put back. [CN] 运行期间开关归运行所有：点击会被撤销。
        if (busy) return syncSwitches()
        val on = selected.map { it.item }.toSet()
        // [EN] A changed tag ends the demo's banner: it would go on naming the old state. [CN] 改动标签即关闭示例横幅：否则它仍显示旧状态。
        if (toggles.indices.any { toggles[it].unavailable == null && (it in on) != stateOf(toggles[it].id) }) showcase.hideBanner()
        val messages = ArrayList<String>()
        toggles.forEachIndexed { index, toggle ->
            if (toggle.unavailable != null || (index in on) == stateOf(toggle.id)) return@forEachIndexed
            val want = index in on
            val refusal = tapRefusal(toggle.id, want)
            if (refusal != null) {
                messages += "${toggle.title}: $refusal"
                return@forEachIndexed
            }
            val error = apply(toggle.id, want)
            messages += if (error == null) CYLPanelWords.of(if (want) "switch_on" else "switch_off", toggle.title, effect(toggle.id)) else "${toggle.title}: $error"
        }
        message(messages.joinToString("\n"))
        syncSwitches()
    }

    internal val runs = CYLPanelRunScope { delay, action -> handler.postDelayed(action, delay) }
    internal val gate = runs.gate { container()?.webView?.loadUrl(it) }
    internal val busy: Boolean get() = locks.isBusy
    internal val PROBE_SECONDS = 10

    internal lateinit var switchBlock: View
    private lateinit var scroller: ScrollView

    private fun build(): View {
        val background = TypedValue().also { context.theme.resolveAttribute(android.R.attr.colorBackground, it, true) }.data
        val toolbar = CYLSearchNavigationBar(context).apply {
            title = str(R.string.cyl_panel_title)
            menu.add(str(R.string.cyl_panel_close)).apply {
                setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_ALWAYS)
                setOnMenuItemClickListener { hide(); true }
            }
        }
        switchList = cylExampleTagList(context).apply {
            selectionMode = CYLMenuSelectionMode.CYLMenuSelectionModeMultiple
            menuDataSource = object : CYLMenuDataSource {
                override fun numberOfSectionsInMenu() = 1
                override fun menuNumberOfItemsInSection(section: Int) = toggles.size
                override fun menuTitleForSection(section: Int) = str(R.string.cyl_panel_switches)
                override fun menuTitleForItemAtIndexPath(indexPath: CYLIndexPath) = toggles[indexPath.item].title
                override fun menuSubtitleForItemAtIndexPath(indexPath: CYLIndexPath): String? = toggles[indexPath.item].let { toggle -> toggle.unavailable?.let { CYLPanelWords.reason(toggle.id, it) } ?: toggle.subtitle }
                override fun menuItemIsEnabledAtIndexPath(indexPath: CYLIndexPath) = !busy && toggles[indexPath.item].unavailable == null
            }
            menuDelegate = object : CYLMenuDelegate {
                override fun menuDidChangeSelectedItems(menu: Any, indexPaths: List<CYLIndexPath>) = switchesChanged(indexPaths)
            }
            reloadMenuData()
        }
        locks.add("switches") { switchList.reloadMenuData() }
        switchBlock = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            addView(switchList, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            eventBlock = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
            addView(eventBlock, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            // [EN] One CYLSearch field per switch that is live and has an input. [CN] 每个可用且带输入的开关一个 CYLSearch 输入框。
            toggles.filter { it.unavailable == null && it.input != null }.forEach { toggle ->
                val field = CYLSearchBarView(context).apply {
                    applyPreset(CYLSearchBarPreset.NavigationField)
                    placeholder = toggle.title + ": " + toggle.input
                    delegate = object : CYLSearchBarViewDelegate {
                        // [EN] A run owns the fields. [CN] 运行期间输入框归运行所有。
                        override fun searchBarViewShouldBeginEditing(searchBarView: CYLSearchBarView): Boolean = !busy

                        // [EN] Go applies the field to a switch that is on: the mappings to the running proxy, or the page rules. [CN] “前往”把输入应用到已开启的开关：正在运行的代理映射，或页面规则。
                        override fun searchBarViewSearchButtonClicked(searchBarView: CYLSearchBarView) {
                            searchBarView.hideKeyboard()
                            if (busy) return
                            // [EN] A blank or broken mapping is refused; the running one stays. [CN] 空白或格式错误的映射被拒绝；正在生效的保持不变。
                            if (!stateOf(toggle.id)) return
                            if (toggle.id in CYL_PAGE_RULE_SWITCHES) {
                                return message("${toggle.title}: " + (apply(toggle.id, true) ?: effect(toggle.id)))
                            }
                            val mappings = cylUsableMapping(searchBarView.text)
                            if (mappings == null) message("${toggle.title}: " + CYLPanelWords.of("type_pairs")) else cylExampleMapping.replace(mappings)
                        }
                    }
                }
                fields[toggle.id] = field
                locks.add("fields") { field.isEnabled = it; field.alpha = if (it) 1f else 0.4f; if (!it) field.hideKeyboard() }
                addView(field, LinearLayout.LayoutParams(MATCH_PARENT, dp(48)).apply { setMargins(dp(8), dp(4), dp(8), dp(4)) })
            }
            // [EN] The switches this platform cannot serve, with the reason (the same text is the long press of the tag). [CN] 本平台无法提供的开关及原因（同一文字也是标签的长按提示）。
            addView(text(CYLPanelWords.of("not_available_list") + "\n" + toggles.filter { it.unavailable != null }.joinToString("\n") { "- ${it.title}: ${CYLPanelWords.reason(it.id, it.unavailable.orEmpty())}" }, 12f, dim).apply { setPadding(dp(16), dp(8), dp(16), dp(8)) })
        }
        listBody = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
        detailBody = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL; visibility = View.GONE }
        buildCardChips()
        val body = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            addView(status.apply { textSize = 12f; setPadding(dp(16), dp(6), dp(16), dp(2)); visibility = View.GONE; setTextColor(ink) })
            addView(listBody)
            addView(detailBody)
        }
        return LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(background)
            isClickable = true
            addView(toolbar, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            scroller = ScrollView(context).apply { addView(body) }
            addView(scroller, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
        }
    }

    // endregion
}
