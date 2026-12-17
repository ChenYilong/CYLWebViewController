package com.cyl.webview.example

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.webkit.CookieManager
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import com.cyl.classifymenu.CYLIndexPath
import com.cyl.classifymenu.CYLMenuDataSource
import com.cyl.classifymenu.CYLMenuDelegate
import com.cyl.classifymenu.CYLMenuSelectionMode
import com.cyl.classifymenu.CYLTagListView
import com.cyl.search.CYLSearchBarPreset
import com.cyl.search.CYLSearchBarView
import com.cyl.search.CYLSearchBarViewDelegate
import com.cyl.search.CYLSearchNavigationBar
import com.cyl.webview.CYLWebViewContainer
import com.cyl.webview.CYLWebViewHttpDns
import org.json.JSONArray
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
class CYLExampleTestPanel(private val context: Context, private val container: () -> CYLWebViewContainer?) {
    private val data = JSONObject(context.assets.open("catalog/cyl_webview_scenarios.json").bufferedReader().use { it.readText() })
    private val toggles = CYLExampleScenarios.toggles(data)
    private val scenarios = CYLExampleScenarios.scenarios(data)
    private val localScenarios = CYLExampleScenarios.localScenarios(data)
    private val handler = Handler(Looper.getMainLooper())
    private val fields = HashMap<String, CYLSearchBarView>()
    private val status = TextView(context)
    private val results = TextView(context).apply { typeface = android.graphics.Typeface.MONOSPACE }
    private var runId = 0
    private var waitingRun = 0
    private lateinit var switchList: CYLTagListView

    /** [EN] The panel's view, hidden until [show]. [CN] 面板的视图，[show] 之前隐藏。 */
    val view: View = build().apply { visibility = View.GONE }

    fun show() {
        syncSwitches()
        view.visibility = View.VISIBLE
    }

    fun hide() {
        view.visibility = View.GONE
    }

    // region the live state of a switch, read from the library

    private fun stateOf(id: String): Boolean = when (id) {
        "ajaxHook" -> container()?.webView?.engine?.isAjaxHookEnabled ?: false
        "hostMapping" -> CYLWebViewHttpDns.isEnabled
        "webViewPool" -> CYLExampleTestSettings.usesWebViewPool
        else -> false
    }

    /** [EN] Switches `id`; returns why it failed, or null. Main thread (`isAjaxHookEnabled` demands it). [CN] 切换开关；失败返回原因，否则返回 null。主线程（`isAjaxHookEnabled` 要求）。 */
    private fun apply(id: String, on: Boolean): String? = when (id) {
        "ajaxHook" -> container()?.webView.let { web -> if (web == null) "the Browser tab has no web view" else { web.engine.isAjaxHookEnabled = on; null } }
        "hostMapping" -> if (!on) { CYLWebViewHttpDns.disable(); null } else {
            val mappings = CYLExampleScenarios.hostMappings(fields["hostMapping"]?.text)
            when {
                mappings == null -> "type host=ip pairs, separated by commas"
                CYLWebViewHttpDns.enable(mappings) -> null
                else -> "this WebView has no proxy override"
            }
        }
        "webViewPool" -> { CYLExampleTestSettings.usesWebViewPool = on; null }
        else -> "no switch for $id"
    }

    private fun effect(id: String) = when (id) {
        "ajaxHook" -> "holds from the next page load"
        "hostMapping" -> "holds from the next load"
        "webViewPool" -> "holds for the next Browser view that is created, not this one"
        else -> ""
    }

    // endregion

    private fun live() = toggles.filter { it.unavailable == null }

    private fun syncSwitches() {
        switchList.selectedIndexPaths = toggles.indices.filter { toggles[it].unavailable == null && stateOf(toggles[it].id) }.map { CYLIndexPath(it, 0) }
    }

    private fun switchesChanged(selected: List<CYLIndexPath>) {
        val on = selected.map { it.item }.toSet()
        val messages = ArrayList<String>()
        toggles.forEachIndexed { index, toggle ->
            if (toggle.unavailable != null || (index in on) == stateOf(toggle.id)) return@forEachIndexed
            val want = index in on
            val error = apply(toggle.id, want)
            messages += if (error == null) "${toggle.title}: ${if (want) "on" else "off"}, ${effect(toggle.id)}" else "${toggle.title}: $error"
        }
        status.text = messages.joinToString("\n")
        syncSwitches()
    }

    // region scenarios

    private fun runScenario(scenario: CYLExampleScenario) {
        val web = container()?.webView ?: return
        // [EN] A "Local server" scenario starts the app's own server first (the port is only known then) and uses its mapping. [CN] “Local server”场景先启动 App 自己的服务（此时才知道端口），并使用它的映射。
        val url = if (scenario.isLocal) { CYLExampleLocalServer.start(context); CYLExampleLocalServer.resolve(scenario.url) } else scenario.url
        if (scenario.mapping.isNotEmpty()) fields["hostMapping"]?.text = scenario.mapping.entries.joinToString(",") { it.key + "=" + it.value }
        val errors = live().mapNotNull { toggle -> (toggle.id in scenario.runWith).let { want -> if (stateOf(toggle.id) == want) null else apply(toggle.id, want)?.let { "${toggle.title}: $it" } } }
        if (scenario.mapping.isNotEmpty() && CYLWebViewHttpDns.isEnabled) CYLWebViewHttpDns.setHostMappings(scenario.mapping)
        syncSwitches()
        val id = ++runId
        waitingRun = id
        results.text = "${scenario.title}: loading $url\nswitches on: ${live().filter { stateOf(it.id) }.joinToString { it.id }.ifEmpty { "none" }}" +
            errors.joinToString("") { "\n$it" }
        // [EN] Not finished in 30 seconds is a failure of the run. [CN] 30 秒内未完成视为本次运行失败。
        handler.postDelayed({ if (waitingRun == id) { waitingRun = 0; results.append("\nFAIL: the page did not finish loading in 30 s") } }, 30_000)
        if (scenario.notes.isNotEmpty()) results.append("\n" + scenario.notes)
        web.loadUrl(url)
        pendingScenario = scenario
    }

    private var pendingScenario: CYLExampleScenario? = null

    /** [EN] The container reports the end of a load. [CN] 容器上报加载结束。 */
    fun pageFinished() {
        val id = waitingRun.takeIf { it != 0 } ?: return
        val scenario = pendingScenario ?: return
        waitingRun = 0
        // [EN] A second for scripts that build the page after the load event. [CN] 留一秒给 load 事件之后才构建页面的脚本。
        handler.postDelayed({ if (runId == id) probe(scenario) }, 1000)
    }

    /** [EN] The container reports a failed load. [CN] 容器上报加载失败。 */
    fun pageFailed(description: String?) {
        if (waitingRun == 0) return
        waitingRun = 0
        results.append(if (pendingScenario?.expectLoadFail == true) "\nPASS: the load failed as this scenario expects: $description" else "\nFAIL: load failed: $description")
    }

    private fun probe(scenario: CYLExampleScenario) {
        val web = container()?.webView ?: return
        if (scenario.probes.isEmpty()) { results.append("\nno probes in the file for this scenario"); return }
        val lines = arrayOfNulls<String>(scenario.probes.size)
        var left = scenario.probes.size
        fun done(index: Int, probe: CYLExampleProbe, raw: String?) {
            val ok = CYLExampleScenarios.passes(probe.op, probe.expected, raw)
            lines[index] = (if (ok) "PASS " else "FAIL ") + probe.id + "  (" + probe.op + " " + probe.expected + ", got " + raw + ")"
            if (--left == 0) results.text = "${scenario.title}: ${lines.count { it!!.startsWith("PASS") }}/${lines.size} passed\n" + lines.joinToString("\n") + (if (scenario.notes.isEmpty()) "" else "\n\n" + scenario.notes)
        }
        scenario.probes.forEachIndexed { index, probe ->
            if (probe.where == "native") {
                // [EN] The cookie store of Android's WebView is the app's: names of the host's cookies, HttpOnly ones included. [CN] Android WebView 的 cookie 存储即 App 的存储：该主机的 cookie 名称（含 HttpOnly）。
                val names = CookieManager.getInstance().getCookie("https://" + probe.host)?.split(";")?.map { it.substringBefore("=").trim() }.orEmpty()
                done(index, probe, JSONArray(names).toString())
            } else {
                web.evaluateJavascript(probe.js ?: "null") { done(index, probe, it) }
            }
        }
    }

    // endregion

    // region view

    private fun dp(value: Int) = (value * context.resources.displayMetrics.density).toInt()

    private fun build(): View {
        val background = TypedValue().also { context.theme.resolveAttribute(android.R.attr.colorBackground, it, true) }.data
        val toolbar = CYLSearchNavigationBar(context).apply {
            title = "Test"
            menu.add("Close").apply {
                setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_ALWAYS)
                setOnMenuItemClickListener { hide(); true }
            }
        }
        switchList = cylExampleTagList(context).apply {
            selectionMode = CYLMenuSelectionMode.CYLMenuSelectionModeMultiple
            menuDataSource = object : CYLMenuDataSource {
                override fun numberOfSectionsInMenu() = 1
                override fun menuNumberOfItemsInSection(section: Int) = toggles.size
                override fun menuTitleForSection(section: Int) = "Switches"
                override fun menuTitleForItemAtIndexPath(indexPath: CYLIndexPath) = toggles[indexPath.item].title
                override fun menuSubtitleForItemAtIndexPath(indexPath: CYLIndexPath): String? = toggles[indexPath.item].let { it.unavailable ?: it.subtitle }
                override fun menuItemIsEnabledAtIndexPath(indexPath: CYLIndexPath) = toggles[indexPath.item].unavailable == null
            }
            menuDelegate = object : CYLMenuDelegate {
                override fun menuDidChangeSelectedItems(menu: Any, indexPaths: List<CYLIndexPath>) = switchesChanged(indexPaths)
            }
            reloadMenuData()
        }
        val scenarioList = cylExampleTagList(context).apply {
            menuDataSource = object : CYLMenuDataSource {
                override fun numberOfSectionsInMenu() = 1
                override fun menuNumberOfItemsInSection(section: Int) = scenarios.size
                override fun menuTitleForSection(section: Int) = "Scenarios (a tap runs one)"
                override fun menuTitleForItemAtIndexPath(indexPath: CYLIndexPath) = scenarios[indexPath.item].title
                override fun menuSubtitleForItemAtIndexPath(indexPath: CYLIndexPath): String? = scenarios[indexPath.item].let { it.todo ?: "runs with: " + it.runWith.joinToString() }
                override fun menuItemIsEnabledAtIndexPath(indexPath: CYLIndexPath) = scenarios[indexPath.item].todo == null
            }
            menuDelegate = object : CYLMenuDelegate {
                override fun menuDidSelectItemAtIndexPath(menu: Any, indexPath: CYLIndexPath) = runScenario(scenarios[indexPath.item])
            }
            reloadMenuData()
        }
        val localList = cylExampleTagList(context).apply {
            menuDataSource = object : CYLMenuDataSource {
                override fun numberOfSectionsInMenu() = 1
                override fun menuNumberOfItemsInSection(section: Int) = localScenarios.size
                override fun menuTitleForSection(section: Int) = "Local server (a tap starts the app's own web server and runs one)"
                override fun menuTitleForItemAtIndexPath(indexPath: CYLIndexPath) = localScenarios[indexPath.item].title
                override fun menuSubtitleForItemAtIndexPath(indexPath: CYLIndexPath): String? = "runs with: " + localScenarios[indexPath.item].runWith.joinToString().ifEmpty { "no switch" }
                override fun menuItemIsEnabledAtIndexPath(indexPath: CYLIndexPath) = true
            }
            menuDelegate = object : CYLMenuDelegate {
                override fun menuDidSelectItemAtIndexPath(menu: Any, indexPath: CYLIndexPath) = runScenario(localScenarios[indexPath.item])
            }
            reloadMenuData()
        }
        val body = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            addView(switchList, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            // [EN] One CYLSearch field per switch that is live and has an input. [CN] 每个可用且带输入的开关一个 CYLSearch 输入框。
            toggles.filter { it.unavailable == null && it.input != null }.forEach { toggle ->
                val field = CYLSearchBarView(context).apply {
                    applyPreset(CYLSearchBarPreset.NavigationField)
                    placeholder = toggle.title + ": " + toggle.input
                    delegate = object : CYLSearchBarViewDelegate {
                        // [EN] Go applies the mappings to a running proxy. [CN] “前往”把映射应用到正在运行的代理。
                        override fun searchBarViewSearchButtonClicked(searchBarView: CYLSearchBarView) {
                            searchBarView.hideKeyboard()
                            if (stateOf(toggle.id)) CYLExampleScenarios.hostMappings(searchBarView.text)?.let { CYLWebViewHttpDns.setHostMappings(it) }
                        }
                    }
                }
                fields[toggle.id] = field
                addView(field, LinearLayout.LayoutParams(MATCH_PARENT, dp(48)).apply { setMargins(dp(8), dp(4), dp(8), dp(4)) })
            }
            // [EN] The switches this platform cannot serve, with the reason (the same text is the long press of the tag). [CN] 本平台无法提供的开关及原因（同一文字也是标签的长按提示）。
            addView(TextView(context).apply {
                text = "Not available on Android:\n" + toggles.filter { it.unavailable != null }.joinToString("\n") { "- ${it.title}: ${it.unavailable}" }
                textSize = 12f
                setPadding(dp(16), dp(8), dp(16), dp(8))
            })
            addView(status.apply { textSize = 12f; setPadding(dp(16), dp(4), dp(16), dp(4)) })
            addView(scenarioList, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            addView(localList, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            addView(results.apply { textSize = 11f; setPadding(dp(16), dp(8), dp(16), dp(24)); setTextIsSelectable(true) })
        }
        return LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(background)
            isClickable = true
            addView(toolbar, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            addView(ScrollView(context).apply { addView(body) }, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
        }
    }

    // endregion
}
