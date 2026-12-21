package com.cyl.webview.example

import android.content.Context
import android.content.res.Configuration
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.webkit.CookieManager
import android.view.Gravity
import android.widget.Button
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
    internal val data = JSONObject(context.assets.open("catalog/cyl_webview_scenarios.json").bufferedReader().use { it.readText() })
    private val toggles = CYLExampleScenarios.toggles(data)
    private val cards = CYLPanelCard.parse(data)
    private val handler = Handler(Looper.getMainLooper())
    private val fields = HashMap<String, CYLSearchBarView>()
    private val status = TextView(context)
    private val statuses = LinkedHashMap<String, CYLPanelStatus>().apply { cards.forEach { put(it.id, it.status0) } }
    private val outcomes = HashMap<String, CYLPanelOutcome>()
    private val chips = HashMap<String, StatusTag>()
    private val buttons = ArrayList<Button>()
    private val night = (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
    private lateinit var switchList: CYLTagListView
    private lateinit var listBody: LinearLayout
    private lateinit var detailBody: LinearLayout
    private lateinit var summaryText: TextView
    private lateinit var runAllButton: Button
    private var detailCard: CYLPanelCard? = null
    private var detailField: CYLSearchBarView? = null

    // [EN] The Showcase group (CYLExampleShowcase.kt); lazy, so it is made after the fields above and before [view] is built. [CN] 展示组（CYLExampleShowcase.kt）；惰性创建，在上面的字段之后、构建 [view] 之前生成。
    private val showcase by lazy { CYLExampleShowcase(context, this, container) }

    /** [EN] The panel's view, hidden until [show]. [CN] 面板的视图，[show] 之前隐藏。 */
    val view: View = build().apply { visibility = View.GONE }

    fun show() {
        syncSwitches()
        refresh()
        view.visibility = View.VISIBLE
        scroller.scrollTo(0, 0)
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

    // region for the Showcase group: the same switches, the same rules (CYLExampleShowcase.kt)

    internal fun toggleTitle(id: String): String = toggles.firstOrNull { it.id == id }?.title ?: id

    internal fun isOn(id: String): Boolean = stateOf(id)

    internal fun say(text: String?) = message(text)

    /** [EN] Switches one switch and shows the result in the panel's switch tags; returns why it failed, or null. [CN] 切换一个开关并同步面板中的开关标签；失败返回原因，否则返回 null。 */
    internal fun applyOne(id: String, on: Boolean): String? = apply(id, on).also { syncSwitches() }

    /**
     * [EN] Puts exactly [wanted] on (true) or off (false) and every other live switch off; [mappingText] is the `host=ip` text for the host mapping field. Returns why
     *      it failed, or null.
     * [CN] 恰好开启（true）或关闭（false）[wanted] 中的开关，其他可用开关一律关闭；[mappingText] 是主机映射输入框的 `host=ip` 文字。失败返回原因，否则返回 null。
     */
    internal fun applyForShowcase(wanted: Map<String, Boolean>, mappingText: String): String? {
        if (mappingText.isNotEmpty()) fields["hostMapping"]?.text = mappingText
        val errors = live().mapNotNull { toggle ->
            val want = wanted[toggle.id] ?: false
            if (stateOf(toggle.id) == want) null else apply(toggle.id, want)?.let { "${toggle.title}: $it" }
        }
        if (wanted["hostMapping"] == true && CYLWebViewHttpDns.isEnabled) CYLExampleScenarios.hostMappings(mappingText)?.let { CYLWebViewHttpDns.setHostMappings(it) }
        syncSwitches()
        return errors.joinToString("; ").ifEmpty { null }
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
        message(messages.joinToString("\n"))
        syncSwitches()
    }

    // region running a scenario

    private val language: String get() = java.util.Locale.getDefault().language
    private var runId = 0
    private var waitingRun = 0
    private var waitingCard: CYLPanelCard? = null
    private var waitingDone: ((CYLPanelRun) -> Unit)? = null
    private var busy = false

    /** [EN] The text of the host mapping field of the open detail view, else the file's mapping. [CN] 打开的详情页中映射输入框的文字，否则为文件中的映射。 */
    private fun mappingText(card: CYLPanelCard): String =
        if (card === detailCard && detailField != null) detailField!!.text.orEmpty() else defaultFieldText(card)

    private fun defaultFieldText(card: CYLPanelCard): String =
        if (card.scenario.mapping.isNotEmpty()) card.scenario.mapping.entries.joinToString(",") { it.key + "=" + it.value }
        else if (CYLPanelCard.PLACEHOLDER in card.scenario.url) CYLPanelCard.PLACEHOLDER else ""

    private fun hasField(card: CYLPanelCard) = card.scenario.mapping.isNotEmpty() || CYLPanelCard.PLACEHOLDER in card.scenario.url

    private fun failedRun(card: CYLPanelCard, why: String, timedOut: Boolean = false) =
        CYLPanelLogic.run(card.scenario.expectLoadFail, false, why, card.scenario.probes.map { CYLPanelRow(it.id, CYLPanelLogic.probeLabel(it.id), false, "") }, timedOut)

    /**
     * [EN] Runs [card] once: exactly its `runWith` switches on, except [off] (the Compare button turns one off), loads its URL, waits for the end of
     *      the load (30 s at most), evaluates the probes and calls [done] on the main thread. A message in [done]'s second argument means it could not start.
     * [CN] 运行 [card] 一次：恰好开启其 `runWith` 开关，但 [off] 除外（“对比”按钮关闭其中一个），加载 URL，等待加载结束（最多 30 秒），执行检查，
     *      并在主线程调用 [done]。[done] 的第二个参数有内容表示无法开始。
     */
    private fun execute(card: CYLPanelCard, off: String?, onDone: (CYLPanelRun?, String?) -> Unit) {
        val scenario = card.scenario
        showcase.hideBanner()
        // [EN] The case's system-DNS setting holds for this run only: every way out puts back the value the app had before (not a fixed true; review of #63). [CN] 用例的系统 DNS 设置只在本次运行有效：任何出口都恢复运行前 App 已有的值（不是固定的 true；#63 评审）。
        val previousFallback = CYLWebViewHttpDns.fallbackToSystemDns
        val done = { run: CYLPanelRun?, problem: String? -> CYLWebViewHttpDns.fallbackToSystemDns = previousFallback; onDone(run, problem) }
        val web = container()?.webView ?: return done(null, "the Browser tab has no web view")
        val text = mappingText(card)
        if (CYLPanelCard.PLACEHOLDER in text && hasField(card)) return done(null, "Type the real IP in the field first (replace ${CYLPanelCard.PLACEHOLDER})")
        // [EN] A "Local server" scenario starts the app's own server first (the port is only known then). [CN] “Local server”场景先启动 App 自己的服务（此时才知道端口）。
        var url = if (scenario.isLocal) { CYLExampleLocalServer.start(context); CYLExampleLocalServer.resolve(scenario.url) } else scenario.url
        if (CYLPanelCard.PLACEHOLDER in url) url = url.replace(CYLPanelCard.PLACEHOLDER, text.trim())
        if (scenario.mapping.isNotEmpty()) fields["hostMapping"]?.text = text
        scenario.fallbackToSystemDns?.let { CYLWebViewHttpDns.fallbackToSystemDns = it }
        val errors = live().mapNotNull { toggle ->
            val want = toggle.id in scenario.runWith && toggle.id != off
            if (stateOf(toggle.id) == want) null else apply(toggle.id, want)?.let { "${toggle.title}: $it" }
        }
        if (scenario.mapping.isNotEmpty() && CYLWebViewHttpDns.isEnabled) CYLExampleScenarios.hostMappings(text)?.let { CYLWebViewHttpDns.setHostMappings(it) }
        syncSwitches()
        if (errors.isNotEmpty()) return done(null, errors.joinToString("; "))
        val id = ++runId
        waitingRun = id
        waitingCard = card
        waitingDone = { run -> done(run, null) }
        // [EN] Not finished in 30 seconds is a timed out run (never a pass, not even for a case that expects the load to fail), so a page that never ends cannot block the panel. [CN] 30 秒内未完成是“超时”的运行（绝不算通过，即使用例期望加载失败），因此永不结束的页面不会卡住面板。
        handler.postDelayed({ if (waitingRun == id) finishWaiting(failedRun(card, "did not finish loading in ${CYLPanelLogic.LIMIT_SECONDS} s", timedOut = true)) }, CYLPanelLogic.LIMIT_SECONDS * 1000L)
        // [EN] about:blank first: the end of the previous page (or its late events) is over before the target loads, so a stale event cannot end this run. [CN] 先加载 about:blank：上一个页面（及其迟到的事件）在目标加载前已结束，因此过期事件不会结束本次运行。
        pendingUrl = url
        blankFirst = true
        web.loadUrl(BLANK)
    }

    private val BLANK = "about:blank"
    private val PROBE_SECONDS = 10
    private var pendingUrl = ""
    private var blankFirst = false

    private fun finishWaiting(run: CYLPanelRun) {
        waitingRun = 0
        blankFirst = false
        val callback = waitingDone
        waitingDone = null
        waitingCard = null
        callback?.invoke(run)
    }

    /** [EN] The container reports the end of a load. [CN] 容器上报加载结束。 */
    fun pageFinished(url: String?) {
        val id = waitingRun.takeIf { it != 0 } ?: return
        val card = waitingCard ?: return
        if (blankFirst) {
            if (url == BLANK) { blankFirst = false; container()?.webView?.loadUrl(pendingUrl) }
            return
        }
        if (url == BLANK) return
        waitingRun = 0
        // [EN] A second for scripts that build the page after the load event. [CN] 留一秒给 load 事件之后才构建页面的脚本。
        handler.postDelayed({ if (runId == id) probe(card) }, if (card.scenario.probes.isEmpty()) 300 else 1000)
    }

    /** [EN] The container reports a failed load. [CN] 容器上报加载失败。 */
    fun pageFailed(url: String?, description: String?) {
        if (waitingRun == 0 || blankFirst || url == BLANK) return
        val card = waitingCard ?: return
        finishWaiting(failedRun(card, description ?: "load failed"))
    }

    private fun probe(card: CYLPanelCard) {
        val scenario = card.scenario
        val callback = waitingDone
        waitingDone = null
        waitingCard = null
        val web = container()?.webView
        if (callback == null) return
        // [EN] The run is already off the timeout (waitingRun was cleared): end it here, else the panel stays busy. [CN] 本次运行已脱离超时（waitingRun 已清零）：必须在此结束，否则面板一直处于忙碌状态。
        if (web == null) return callback(failedRun(card, "the Browser tab has no web view"))
        if (scenario.expectLoadFail || scenario.probes.isEmpty()) return callback(CYLPanelLogic.run(scenario.expectLoadFail, true, null, emptyList()))
        val rows = arrayOfNulls<CYLPanelRow>(scenario.probes.size)
        var left = scenario.probes.size
        var finished = false
        fun finish() {
            if (finished) return
            finished = true
            callback(CYLPanelLogic.run(false, true, null, rows.mapIndexed { i, row -> row ?: scenario.probes[i].let { CYLPanelRow(it.id, CYLPanelLogic.probeLabel(it.id), false, "timed out") } }))
        }
        fun done(index: Int, probe: CYLExampleProbe, raw: String?) {
            if (finished) return
            rows[index] = CYLPanelRow(probe.id, CYLPanelLogic.probeLabel(probe.id), CYLExampleScenarios.passes(probe.op, probe.expected, raw), shorten(raw))
            if (--left == 0) finish()
        }
        // [EN] A script that never answers (a page that navigated away, a web view being destroyed) must not keep the run busy: after PROBE_SECONDS the missing rows fail with "timed out" (review of #61).
        // [CN] 永不应答的脚本（页面已跳走、WebView 正在销毁）不能让运行一直忙碌：PROBE_SECONDS 秒后，缺少结果的行以“timed out”判为失败（#61 评审）。
        handler.postDelayed({ finish() }, PROBE_SECONDS * 1000L)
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

    private fun shorten(raw: String?): String = (raw ?: "null").removeSurrounding("\"").replace("\\\"", "\"").let { if (it.length > 60) it.take(57) + "..." else it }

    /** [EN] Run once, as declared. [CN] 按声明运行一次。 */
    private fun runOnce(card: CYLPanelCard, finished: () -> Unit = {}) {
        execute(card, null) { run, problem ->
            if (run == null) message(problem) else {
                outcomes[card.id] = CYLPanelLogic.single(run, card.scenario.expectLoadFail)
                statuses[card.id] = CYLPanelLogic.statusOf(run)
            }
            finished()
        }
    }

    /** [EN] Run with the key switch as declared, then with it off; the switches are put back as declared afterwards. [CN] 先按声明运行，再关闭关键开关运行；之后把开关恢复为声明的状态。 */
    private fun runCompare(card: CYLPanelCard, finished: () -> Unit = {}) {
        val switch = card.compareSwitch ?: return finished()
        execute(card, null) { on, problem ->
            if (on == null) { message(problem); return@execute finished() }
            execute(card, switch) { off, problem2 ->
                if (off == null) message(problem2) else {
                    outcomes[card.id] = CYLPanelLogic.compare(on, off)
                    statuses[card.id] = CYLPanelLogic.statusOf(on)
                }
                if (stateOf(switch) != (switch in card.scenario.runWith)) apply(switch, true)
                syncSwitches()
                finished()
            }
        }
    }

    private fun message(text: String?) {
        status.text = text.orEmpty()
        status.visibility = if (text.isNullOrEmpty()) View.GONE else View.VISIBLE
    }

    /** [EN] Runs every automated card in turn; each one is bounded by the 30 s of [execute], so the queue always ends. [CN] 依次运行所有可自动运行的卡片；每张最多 30 秒，因此队列一定会结束。 */
    private fun runAll() {
        if (busy) return
        val queue = CYLPanelLogic.runAll(cards)
        setBusy(true)
        fun next(index: Int) {
            if (index >= queue.size) { setBusy(false); message("Run all finished: ${queue.size} scenarios run"); return refresh() }
            message("Running ${index + 1} of ${queue.size}: ${queue[index].title.pick(language)}")
            runOnce(queue[index]) { refresh(); next(index + 1) }
        }
        next(0)
    }

    private fun setBusy(value: Boolean) {
        busy = value
        buttons.forEach { it.isEnabled = !value }
        runAllButton.isEnabled = !value
    }

    // endregion

    // region view

    private fun dp(value: Int) = (value * context.resources.displayMetrics.density).toInt()

    private val ink: Int get() = if (night) 0xFFE8EAED.toInt() else 0xFF1B1F23.toInt()
    private val good: Int get() = if (night) 0xFF81C784.toInt() else 0xFF2E7D32.toInt()
    private val bad: Int get() = if (night) 0xFFEF9A9A.toInt() else 0xFFC62828.toInt()
    private val dim: Int get() = if (night) 0xFFB0B7BD.toInt() else 0xFF5F6B73.toInt()

    private fun rounded(fill: Int, stroke: Int?, radius: Int) = GradientDrawable().apply {
        setColor(fill)
        cornerRadius = dp(radius).toFloat()
        if (stroke != null) setStroke(dp(1), stroke)
    }

    private fun text(value: String, size: Float, color: Int? = null, bold: Boolean = false) = TextView(context).apply {
        text = value
        textSize = size
        setTextColor(color ?: ink)
        if (bold) typeface = Typeface.DEFAULT_BOLD
    }

    /**
     * [EN] The status of a scenario is one CVCM tag (rule 16: a state is a tag, never a chip of my own); its title carries the tick or the cross.
     * [CN] 场景的状态是一个 CVCM 标签（规则 16：状态就是标签，不自己画 chip）；标题带对勾或叉号。
     */
    private inner class StatusTag(var status: CYLPanelStatus) {
        fun title() = when (status) { CYLPanelStatus.Passed -> "✓ Passed"; CYLPanelStatus.Failed -> "✗ Failed"; else -> status.label }
        val view: CYLTagListView = compactTagList().apply {
            menuDataSource = object : CYLMenuDataSource {
                override fun numberOfSectionsInMenu() = 1
                override fun menuNumberOfItemsInSection(section: Int) = 1
                override fun menuTitleForSection(section: Int) = ""
                override fun menuTitleForItemAtIndexPath(indexPath: CYLIndexPath) = title()
            }
            reloadMenuData()
        }
        fun set(value: CYLPanelStatus) { if (value != status) { status = value; view.reloadMenuData() } }
    }

    private fun button(label: String, primary: Boolean, action: () -> Unit) = Button(context).apply {
        text = label
        isAllCaps = false
        if (primary) typeface = Typeface.DEFAULT_BOLD
        setOnClickListener { action() }
        buttons += this
    }

    /**
     * [EN] The example's tag list with CVCM's own plain section style and no header: a row of tags without the board, for tags inside a card.
     * [CN] 示例的标签列表，使用 CVCM 自带的 plain 分组样式且无标题：只有一行标签、没有底板，用于卡片内的标签。
     */
    private fun compactTagList(): CYLTagListView = cylExampleTagList(context).apply {
        // [EN] Only the structure (no section header); the look is CVCM's default, set nowhere here (rule 18, review of #61). [CN] 只改结构（无分组标题）；外观用 CVCM 默认值，这里不设置（规则 18，#61 评审）。
        showsSectionHeaders = false
    }

    private fun section(title: String) = text(title, 15f, bold = true).apply { setPadding(dp(16), dp(16), dp(16), dp(6)) }

    /** [EN] Updates every chip and the summary strip from [statuses]. [CN] 按 [statuses] 更新所有状态标签与顶部汇总条。 */
    private fun refresh() {
        chips.forEach { (id, tag) -> tag.set(statuses.getValue(id)) }
        summaryText.text = CYLPanelLogic.summaryLine(statuses.values)
        detailCard?.let { showDetail(it) }
    }

    private fun card(card: CYLPanelCard): View = LinearLayout(context).apply {
        orientation = LinearLayout.VERTICAL
        background = rounded(if (night) 0xFF1E2226.toInt() else 0xFFFFFFFF.toInt(), if (night) 0xFF3A4046.toInt() else 0xFFD0D5DA.toInt(), 14)
        setPadding(dp(14), dp(12), dp(14), dp(12))
        addView(text(card.title.pick(language), 15f, bold = true))
        addView(text(card.summary.pick(language), 13f, dim).apply { setPadding(0, dp(4), 0, 0); maxLines = 3; ellipsize = android.text.TextUtils.TruncateAt.END })
        addView(StatusTag(statuses.getValue(card.id)).also { chips[card.id] = it }.view, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { topMargin = dp(4) })
        isClickable = true
        setOnClickListener { showDetail(card) }
    }

    /** [EN] The detail view of one scenario replaces the list. [CN] 一个场景的详情页替换列表。 */
    private fun showDetail(card: CYLPanelCard) {
        // [EN] A refresh after a run rebuilds the view; what the person typed in the field stays. [CN] 运行后的刷新会重建视图；使用者在输入框中填的内容保留。
        val typed = if (card === detailCard) detailField?.text else null
        detailCard = card
        listBody.visibility = View.GONE
        detailBody.visibility = View.VISIBLE
        detailBody.removeAllViews()
        buttons.clear()
        detailField = null
        val pad = dp(16)
        detailBody.addView(button("< Back", false) { closeDetail() }.also { buttons.remove(it) }, LinearLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT).apply { setMargins(dp(8), dp(4), 0, 0) })
        detailBody.addView(text(card.title.pick(language), 18f, bold = true).apply { setPadding(pad, dp(4), pad, 0) })
        detailBody.addView(StatusTag(statuses.getValue(card.id)).also { chips[card.id] = it }.view, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        fun block(title: String, body: CYLPanelText) {
            val value = body.pick(language)
            if (value.isBlank()) return
            detailBody.addView(text(title, 13f, dim, bold = true).apply { setPadding(pad, dp(14), pad, dp(2)) })
            detailBody.addView(text(value, 15f).apply { setPadding(pad, 0, pad, 0) })
        }
        if (card.manual && !card.notPorted) {
            // [EN] A manual case is a checklist: do this, then look for that. [CN] 手动用例是清单：先做这些，再看那些。
            fun checklist(title: String, body: CYLPanelText) {
                detailBody.addView(text(title, 13f, dim, bold = true).apply { setPadding(pad, dp(14), pad, dp(2)) })
                sentences(body.pick(language)).forEach { detailBody.addView(text("\u2610  $it", 15f).apply { setPadding(pad, dp(2), pad, dp(2)) }) }
            }
            checklist("Do", card.situation)
            checklist("You should see", card.expect)
            block("What it proves", card.proves)
        } else {
            block("What happens", card.situation)
            block("What you should see", card.expect)
            block("What it proves", card.proves)
        }
        card.automatedBy?.let {
            // [EN] This case needs two addresses with the first dead; the phone page cannot show that, the JVM test does. [CN] 该用例需要两个地址且第一个已失效；手机上的页面无法体现，由 JVM 测试覆盖。
            detailBody.addView(text("Checked by the JVM test $it, not on the phone: nothing to run here.", 13f, dim, bold = true).apply { setPadding(pad, dp(14), pad, 0) })
            return
        }
        if (card.notPorted) {
            detailBody.addView(text("Not ported: there is nothing to run on this platform.", 13f, dim, bold = true).apply { setPadding(pad, dp(14), pad, 0) })
            return
        }
        if (card.manual) {
            val row = LinearLayout(context).apply { setPadding(pad, dp(14), pad, 0) }
            row.addView(button("I saw it", true) { statuses[card.id] = CYLPanelStatus.Passed; refresh() }, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
            row.addView(button("I did not", false) { statuses[card.id] = CYLPanelStatus.Failed; refresh() }, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f).apply { marginStart = dp(8) })
            detailBody.addView(row)
            return
        }
        if (card.scenario.todo != null) {
            detailBody.addView(text("Cannot run yet: ${card.scenario.todo}", 13f, dim).apply { setPadding(pad, dp(14), pad, 0) })
            return
        }
        // [EN] The switches this scenario uses, as the library's on / off tags (read only: a tap does not change them). [CN] 场景用到的开关，用库的开 / 关标签显示（只读：点击不会改变）。
        val usedAll = (card.scenario.runWith + listOfNotNull(card.compareSwitch)).distinct().mapNotNull { id -> toggles.firstOrNull { it.id == id } }
        // [EN] A switch this platform cannot serve is not shown as on: it is listed below as not available. [CN] 本平台无法提供的开关不显示为开启，而是在下面列为不可用。
        val used = usedAll.filter { it.unavailable == null }
        val unavailable = usedAll.filter { it.unavailable != null }
        detailBody.addView(text("Switches it uses (on = highlighted)", 13f, dim, bold = true).apply { setPadding(pad, dp(14), pad, 0) })
        if (used.isEmpty()) detailBody.addView(text("None: every switch is off for this scenario.", 14f).apply { setPadding(pad, dp(4), pad, 0) })
        else detailBody.addView(readOnlyTags(used.map { it.title }, used.indices.filter { used[it].id in card.scenario.runWith }), LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        if (unavailable.isNotEmpty()) detailBody.addView(text("Not available on Android: " + unavailable.joinToString { it.title }, 12f, dim).apply { setPadding(pad, dp(4), pad, 0) })
        card.compareSwitch?.let { id -> detailBody.addView(text("Compare turns off: ${toggles.firstOrNull { it.id == id }?.title ?: id}", 13f, dim).apply { setPadding(pad, dp(4), pad, 0) }) }
        if (hasField(card)) {
            // [EN] The mapping (or the IP of the URL) is typed in the example's CYLSearch field, prefilled from the file; keep `<real IP>` until you type yours. [CN] 映射（或 URL 中的 IP）填在示例的 CYLSearch 输入框，预填文件中的值；填入你自己的 IP 之前保留 `<real IP>`。
            detailBody.addView(text(if (card.scenario.mapping.isNotEmpty()) "Host mapping (host=ip)" else "IP for the URL", 13f, dim, bold = true).apply { setPadding(pad, dp(14), pad, dp(2)) })
            val field = CYLSearchBarView(context).apply {
                applyPreset(CYLSearchBarPreset.NavigationField)
                text = typed ?: defaultFieldText(card)
                placeholder = "host=ip"
            }
            detailField = field
            detailBody.addView(field, LinearLayout.LayoutParams(MATCH_PARENT, dp(48)).apply { setMargins(dp(8), dp(2), dp(8), dp(4)) })
        }
        val row = LinearLayout(context).apply { setPadding(pad, dp(14), pad, 0) }
        row.addView(button("Run", card.compareSwitch == null) { startRun(card, false) }, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
        if (card.compareSwitch != null) row.addView(button("Compare ON vs OFF", true) { startRun(card, true) }, LinearLayout.LayoutParams(0, WRAP_CONTENT, 2f).apply { marginStart = dp(8) })
        detailBody.addView(row)
        outcomes[card.id]?.let { detailBody.addView(outcomeView(it)) }
        busy.let { setBusy(it) }
    }

    private fun startRun(card: CYLPanelCard, compare: Boolean) {
        if (busy) return
        setBusy(true)
        message(if (compare) "Running ${card.title.pick(language)} with the switch ON, then OFF..." else "Running ${card.title.pick(language)}...")
        val finished = { setBusy(false); if (status.text.startsWith("Running")) message(""); refresh() }
        if (compare) runCompare(card, finished) else runOnce(card, finished)
    }

    private fun closeDetail() {
        detailCard = null
        detailField = null
        detailBody.visibility = View.GONE
        listBody.visibility = View.VISIBLE
        chips.clear()
        buildCardChips()
        refresh()
    }

    /** [EN] Sentences of a text, one per line of a checklist. [CN] 把文字拆成句子，清单每行一句。 */
    private fun sentences(value: String): List<String> = value.split(Regex("(?<=[。！？])|(?<=[.!?])\\s+")).map { it.trim() }.filter { it.isNotEmpty() }

    /** [EN] CVCM tags that show a state and cannot be changed: a tap puts the selection back. [CN] 只显示状态、不可更改的 CVCM 标签：点击后选中状态会被恢复。 */
    private fun readOnlyTags(titles: List<String>, on: List<Int>): View {
        val wanted = on.map { CYLIndexPath(it, 0) }
        return compactTagList().apply {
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

    /** [EN] A result: one summary line and one column per run, a tick or a cross per check with the value found. [CN] 一个结果：一行总结，每次运行一列，每项检查一个对勾或叉号及找到的值。 */
    private fun outcomeView(outcome: CYLPanelOutcome): View = LinearLayout(context).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(16), dp(16), dp(16), dp(24))
        addView(text(outcome.summary, 16f, if (outcome.good == true) good else if (outcome.good == false) bad else null, bold = true))
        val columns = LinearLayout(context).apply { setPadding(0, dp(10), 0, 0) }
        outcome.columns.forEachIndexed { index, (header, run) ->
            val column = LinearLayout(context).apply {
                orientation = LinearLayout.VERTICAL
                background = rounded(if (night) 0xFF1E2226.toInt() else 0xFFFFFFFF.toInt(), if (night) 0xFF3A4046.toInt() else 0xFFD0D5DA.toInt(), 12)
                setPadding(dp(10), dp(8), dp(10), dp(8))
            }
            column.addView(text("$header  ${run.score}", 14f, bold = true))
            run.rows.forEach { row ->
                val line = LinearLayout(context).apply { setPadding(0, dp(6), 0, 0) }
                line.addView(text(if (row.ok) "\u2713" else "\u2717", 16f, if (row.ok) good else bad, bold = true), LinearLayout.LayoutParams(dp(22), WRAP_CONTENT))
                val words = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
                words.addView(text(row.label, 13f))
                if (row.value.isNotEmpty()) words.addView(text(row.value, 11f, dim).apply { maxLines = 2; ellipsize = android.text.TextUtils.TruncateAt.END })
                line.addView(words, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
                column.addView(line)
            }
            columns.addView(column, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f).apply { if (index > 0) marginStart = dp(8) })
        }
        addView(columns)
    }

    private fun buildCardChips() {
        listBody.removeAllViews()
        listBody.addView(section("Showcase: see what the component does (${showcase.demos.size})"))
        listBody.addView(showcase.view())
        listBody.addView(summaryStrip())
        listOf("Real page" to "Real pages", "Local server" to "Local server (the app's own web server, offline)", "DNS pollution" to "DNS pollution cases").forEach { (group, title) ->
            val inGroup = cards.filter { it.group == group }
            listBody.addView(section("$title (${inGroup.size})"))
            inGroup.forEach { listBody.addView(card(it), LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { setMargins(dp(12), dp(4), dp(12), dp(4)) }) }
        }
        listBody.addView(section("Switches"))
        listBody.addView(switchBlock)
    }

    private fun summaryStrip(): View = LinearLayout(context).apply {
        gravity = Gravity.CENTER_VERTICAL
        background = rounded(if (night) 0xFF1E2226.toInt() else 0xFFFFFFFF.toInt(), if (night) 0xFF3A4046.toInt() else 0xFFD0D5DA.toInt(), 14)
        setPadding(dp(14), dp(8), dp(8), dp(8))
        layoutParams = LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { setMargins(dp(12), dp(12), dp(12), dp(4)) }
        summaryText = text(CYLPanelLogic.summaryLine(statuses.values), 14f, bold = true)
        addView(summaryText, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
        runAllButton = button("Run all automated", true) { runAll() }.also { buttons.remove(it) }
        addView(runAllButton)
    }

    private lateinit var switchBlock: View
    private lateinit var scroller: ScrollView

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
        switchBlock = LinearLayout(context).apply {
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
            addView(text("Not available on Android:\n" + toggles.filter { it.unavailable != null }.joinToString("\n") { "- ${it.title}: ${it.unavailable}" }, 12f, dim).apply { setPadding(dp(16), dp(8), dp(16), dp(8)) })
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
