package com.cyl.webview.example

import android.view.View
import android.webkit.CookieManager
import com.cyl.webview.CYLWebViewHttpDns
import org.json.JSONArray

// [EN] Running a card of the Test panel: once, compared, or all in turn (split from CYLExampleTestPanel.kt, review of #61).
// [CN] 测试面板运行卡片：单次、对比或依次全部运行（从 CYLExampleTestPanel.kt 拆出，#61 评审）。

internal val CYLExampleTestPanel.language: String get() = java.util.Locale.getDefault().language

/** [EN] The text of the host mapping field of the open detail view, else the file's mapping. [CN] 打开的详情页中映射输入框的文字，否则为文件中的映射。 */
internal fun CYLExampleTestPanel.mappingText(card: CYLPanelCard): String =
    if (card === detailCard && detailField != null) detailField!!.text.orEmpty() else defaultFieldText(card)

internal fun CYLExampleTestPanel.defaultFieldText(card: CYLPanelCard): String =
    if (card.scenario.mapping.isNotEmpty()) card.scenario.mapping.entries.joinToString(",") { it.key + "=" + it.value }
    else if (CYLPanelCard.PLACEHOLDER in card.scenario.url) CYLPanelCard.PLACEHOLDER else ""

internal fun CYLExampleTestPanel.hasField(card: CYLPanelCard) = card.scenario.mapping.isNotEmpty() || CYLPanelCard.PLACEHOLDER in card.scenario.url

internal fun CYLExampleTestPanel.failedRun(card: CYLPanelCard, why: String, timedOut: Boolean = false): CYLPanelRun {
    val rows = card.scenario.probes.map { CYLPanelRow(it.id, CYLPanelLogic.probeLabel(it.id), false, "") }
    return if (timedOut) cylTimedOutRun(card.scenario.expectLoadFail, rows)
    else CYLPanelLogic.run(card.scenario.expectLoadFail, false, why, rows, card.scenario.loadErrorContains)
}

/**
 * [EN] Runs [card] once: exactly its `runWith` switches on, except [off] (the Compare button turns one off), loads its URL, waits for the end of
 *      the load (30 s at most), evaluates the probes and calls [done] on the main thread. A message in [done]'s second argument means it could not start.
 * [CN] 运行 [card] 一次：恰好开启其 `runWith` 开关，但 [off] 除外（“对比”按钮关闭其中一个），加载 URL，等待加载结束（最多 30 秒），执行检查，
 *      并在主线程调用 [done]。[done] 的第二个参数有内容表示无法开始。
 */
internal fun CYLExampleTestPanel.execute(card: CYLPanelCard, off: String?, text: String, onDone: (CYLPanelRun?, String?) -> Unit) {
    val scenario = card.scenario
    showcase.hideBanner()
    // [EN] The case's system-DNS setting holds for this run only: every way out puts back the value the app had before (not a fixed true; review of #63). [CN] 用例的系统 DNS 设置只在本次运行有效：任何出口都恢复运行前 App 已有的值（不是固定的 true；#63 评审）。
    val restore = cylRestoring<Boolean, Unit, Unit>({ CYLWebViewHttpDns.fallbackToSystemDns }, { CYLWebViewHttpDns.fallbackToSystemDns = it }) { _, _ -> }
    // [EN] So do the mapping field and the proxy's mapping: after the case they hold what they held before it. [CN] 映射输入框与代理的映射同样：用例结束后恢复为运行前的内容。
    val restoreMapping = cylExampleMapping.remember({ fields["hostMapping"]?.text }, { fields["hostMapping"]?.text = it })
    // [EN] And the page rules of the Ajax hook, which a case turns off. [CN] 以及会被用例关闭的 Ajax hook 页面规则。
    val restorePageRules = cylExamplePageRules.remember()
    // [EN] And the pool switch, which the next web view reads. [CN] 以及下一个 WebView 会读取的复用池开关。
    val pooled = CYLExampleTestSettings.usesWebViewPool
    val done = runs.open({ restoreMapping(); restorePageRules(); restore(Unit, Unit); CYLExampleTestSettings.usesWebViewPool = pooled; syncSwitches() }, onDone)
    val turnsMappingOn = "hostMapping" in scenario.runWith && off != "hostMapping"
    refusal(card, turnsMappingOn, text)?.let { return done(null, it) }
    // [EN] Nothing typed for a case without a mapping of its own: it runs with the mapping off, and its result says so. [CN] 自身不带映射的用例且未输入内容：在映射关闭状态下运行，结果中注明。
    val mappingOff = cylLeavesMappingOff(scenario.mapping, turnsMappingOn, fields["hostMapping"]?.text)
    val end: (CYLPanelRun?, String?) -> Unit = { run, problem -> done(if (mappingOff) run?.let { CYLPanelLogic.mappingNotApplied(it) } else run, problem) }
    val url = runUrl(scenario, text)
    if (scenario.mapping.isNotEmpty()) fields["hostMapping"]?.text = text
    CYLWebViewHttpDns.fallbackToSystemDns = cylRunFallback(scenario.fallbackToSystemDns)
    if (CYLPanelLogic.restartsProxy(scenario.runWith, off)) CYLWebViewHttpDns.disable()
    val errors = applySwitches(scenario.runWith, off, mappingOff)
    if (scenario.mapping.isNotEmpty() && CYLWebViewHttpDns.isEnabled) CYLExampleScenarios.hostMappings(text)?.let { cylExampleMapping.replace(it) }
    syncSwitches()
    if (errors.isNotEmpty()) return done(null, errors.joinToString("; "))
    // [EN] Not finished in 30 seconds is a timed out run (never a pass, not even for a case that expects the load to fail), so a page that never ends cannot block the panel. [CN] 30 秒内未完成是“超时”的运行（绝不算通过，即使用例期望加载失败），因此永不结束的页面不会卡住面板。
    gate.start(url, CYLPanelLogic.LIMIT_SECONDS * 1000L, if (scenario.probes.isEmpty()) 300L else 1000L,
        onLoaded = { probe(card) { end(it, null) } },
        onFailed = { end(failedRun(card, if (it == "load failed") CYLPanelWords.of("load_failed") else it), null) },
        onTimeout = { end(failedRun(card, CYLPanelWords.of("load_limit", CYLPanelLogic.LIMIT_SECONDS), timedOut = true), null) })
}

// [EN] Why [card] cannot run with [text], or null. [CN] [card] 无法以 [text] 运行的原因；可运行时为 null。
private fun CYLExampleTestPanel.refusal(card: CYLPanelCard, turnsMappingOn: Boolean, text: String): String? {
    val scenario = card.scenario
    if (container()?.webView == null) return CYLPanelWords.of("no_web_view")
    if ((CYLPanelCard.PLACEHOLDER in text && hasField(card)) || cylRefusesUrlIp(scenario.url, text)) return str(R.string.cyl_panel_type_ip, CYLPanelCard.PLACEHOLDER)
    return cylMappingRefusal(scenario.mapping, turnsMappingOn, text)?.let { CYLPanelWords.of(it, cylMissingHosts(scenario.mapping, text).joinToString(", ")) }
}

// [EN] The address to load. A "Local server" scenario starts the app's own server first (the port is only known then). [CN] 要加载的地址。“Local server”场景先启动 App 自己的服务（此时才知道端口）。
private fun CYLExampleTestPanel.runUrl(scenario: CYLExampleScenario, text: String): String {
    val url = if (scenario.isLocal) { CYLExampleLocalServer.start(context); CYLExampleLocalServer.resolve(scenario.url) } else scenario.url
    return if (CYLPanelCard.PLACEHOLDER in url) cylUrlWithIp(url, text) else url
}

// [EN] Sets every switch as the case declares it and returns the failures. [CN] 按用例声明设置各开关，返回失败信息。
private fun CYLExampleTestPanel.applySwitches(runWith: Collection<String>, off: String?, mappingOff: Boolean): List<String> =
    switchable().mapNotNull { toggle ->
        val want = toggle.id in runWith && toggle.id != off && !(mappingOff && toggle.id == "hostMapping")
        if (stateOf(toggle.id) == want) null else apply(toggle.id, want)?.let { "${toggle.title}: $it" }
    }

/** [EN] The container reports the end of a load. [CN] 容器上报加载结束。 */
internal fun CYLExampleTestPanel.pageFinished(url: String?) = gate.pageFinished(url)

/** [EN] The container reports a failed load. [CN] 容器上报加载失败。 */
internal fun CYLExampleTestPanel.pageFailed(url: String?, description: String?) = gate.pageFailed(url, description)

internal fun CYLExampleTestPanel.probe(card: CYLPanelCard, callback: (CYLPanelRun) -> Unit) {
    val scenario = card.scenario
    val web = container()?.webView
    // [EN] The load timeout no longer applies here: every way out calls `callback`, else the panel stays busy. [CN] 加载超时在此已不适用：任何出口都要调用 `callback`，否则面板一直处于忙碌状态。
    if (web == null) return callback(failedRun(card, CYLPanelWords.of("no_web_view")))
    if (scenario.expectLoadFail || scenario.probes.isEmpty()) return callback(CYLPanelLogic.run(scenario.expectLoadFail, true, null, emptyList()))
    // [EN] A script that never answers (a page that navigated away, a web view being destroyed) must not keep the run busy: after PROBE_SECONDS a check without any answer fails with "timed out" (review of #61), one still being asked again shows its last answer.
    // [CN] 永不应答的脚本（页面已跳走、WebView 正在销毁）不能让运行一直忙碌：PROBE_SECONDS 秒后，从未应答的检查以“timed out”判为失败（#61 评审），仍在重试的显示最后一次应答。
    fun passes(index: Int, raw: String?) = scenario.probes[index].let { CYLExampleScenarios.passes(it.op, it.expected, raw) }
    val checks = CYLPanelChecks(scenario.probes.size,
        ask = { index, answered ->
            val probe = scenario.probes[index]
            if (probe.where == "native") {
                // [EN] The cookie store of Android's WebView is the app's: names of the host's cookies, HttpOnly ones included. [CN] Android WebView 的 cookie 存储即 App 的存储：该主机的 cookie 名称（含 HttpOnly）。
                val names = CookieManager.getInstance().getCookie("https://" + probe.host)?.split(";")?.map { it.substringBefore("=").trim() }.orEmpty()
                answered(JSONArray(names).toString())
            } else {
                web.evaluateJavascript(probe.js ?: "null") { answered(it) }
            }
        },
        passes = ::passes)
    cylAskChecks(checks, PROBE_SECONDS * 1000L, runs.post,
        done = { answers ->
            callback(CYLPanelLogic.run(false, true, null, answers.mapIndexed { index, answer ->
                val probe = scenario.probes[index]
                CYLPanelRow(probe.id, CYLPanelLogic.probeLabel(probe.id), answer != null && passes(index, answer.raw), if (answer == null) CYLPanelWords.of("timed_out") else shorten(answer.raw))
            }))
        })
}

internal fun CYLExampleTestPanel.shorten(raw: String?): String = (raw ?: "null").removeSurrounding("\"").replace("\\\"", "\"").let { if (it.length > 60) it.take(57) + "..." else it }

/** [EN] The card could not start: the reason is shown and no older status stays. [CN] 卡片无法启动：显示原因，不保留旧状态。 */
private fun CYLExampleTestPanel.couldNotStart(card: CYLPanelCard, problem: String?) {
    cylForgetRun(statuses, outcomes, card.id, card.status0)
    message(problem)
}

/** [EN] Run once, as declared; [notRun] gets the reason when it could not start. [CN] 按声明运行一次；无法开始时 [notRun] 得到原因。 */
internal fun CYLExampleTestPanel.runOnce(card: CYLPanelCard, finished: () -> Unit = {}, notRun: (String) -> Unit = {}) {
    execute(card, null, mappingText(card)) { run, problem ->
        if (run == null) {
            couldNotStart(card, problem)
            notRun(problem.orEmpty())
        } else {
            outcomes[card.id] = CYLPanelLogic.single(run, card.scenario.expectLoadFail)
            statuses[card.id] = CYLPanelLogic.statusOf(run)
        }
        finished()
    }
}

/** [EN] Run with the key switch as declared, then with it off. Afterwards the mapping, the page rules and the pool switch are what they were before; another compared switch is left as declared. [CN] 先按声明运行，再关闭关键开关运行。之后映射、页面规则与复用池开关恢复为运行前的状态；其他参与对比的开关保持声明的状态。 */
internal fun CYLExampleTestPanel.runCompare(card: CYLPanelCard, finished: () -> Unit = {}) {
    val switch = card.compareSwitch ?: return finished()
    // [EN] Read once: closing the detail view during the first half must not change the second. [CN] 只读取一次：前半程中关闭详情页不能影响后半程。
    val text = mappingText(card)
    execute(card, null, text) { on, problem ->
        if (on == null) { couldNotStart(card, problem); return@execute finished() }
        execute(card, switch, text) { off, problem2 ->
            if (off == null) couldNotStart(card, problem2) else {
                outcomes[card.id] = CYLPanelLogic.compare(on, off)
                statuses[card.id] = CYLPanelLogic.statusOf(on)
            }
            // [EN] The host mapping is already back as it was before the case; another switch is put back as declared. [CN] 主机映射已恢复为用例前的状态；其他开关按声明恢复。
            val declared = switch in card.scenario.runWith
            if (switch != "hostMapping" && switch != "webViewPool" && stateOf(switch) != declared) apply(switch, declared)
            syncSwitches()
            finished()
        }
    }
}

internal fun CYLExampleTestPanel.message(text: String?) {
    status.text = text.orEmpty()
    status.visibility = if (text.isNullOrEmpty()) View.GONE else View.VISIBLE
}

/** [EN] Runs every automated card in turn; each one is bounded by the 30 s of [execute], so the queue always ends. [CN] 依次运行所有可自动运行的卡片；每张最多 30 秒，因此队列一定会结束。 */
internal fun CYLExampleTestPanel.runAll() {
    if (busy) return
    val queue = CYLPanelLogic.runAll(cards)
    setBusy(true)
    val others = ArrayList<String>()
    cylRunQueue(queue,
        progress = { index, card -> message(str(R.string.cyl_panel_running_of, index + 1, queue.size, card.title.pick(language))) },
        run = { card, next ->
            runOnce(card, finished = { refresh(); next() }, notRun = { others.add(str(R.string.cyl_panel_not_run, card.title.pick(language), it)) })
        },
        finished = { setBusy(false); message(cylEndLine({ str(R.string.cyl_panel_run_all_done, it) }, queue.size, others)); refresh() })
}

internal fun CYLExampleTestPanel.setBusy(value: Boolean) {
    locks.set(value)
    syncSwitches()
}
