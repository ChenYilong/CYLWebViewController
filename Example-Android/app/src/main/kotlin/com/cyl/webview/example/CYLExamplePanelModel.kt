package com.cyl.webview.example

import org.json.JSONArray
import org.json.JSONObject

/**
 * [EN] The pure logic of Test panel v2 (no Android classes, JVM unit tested): the status of a scenario, the pick of English or Chinese text, plain
 *      words for a probe id, the verdict of one run and the comparison of a run with a switch ON against the same run with it OFF.
 * [CN] 测试面板 v2 的纯逻辑（不使用 Android 类，有 JVM 单元测试）：场景的状态、中英文文字的选择、检查项 id 的白话名称、一次运行的结论，
 *      以及“开关开启”与“关闭该开关”两次运行的对比。
 */
/**
 * [EN] The panel's words for results, statuses and messages. English is built in; the app sets [source] to its string resources (`cyl_word_<key>`), so
 *      the model stays free of Android classes.
 * [CN] 面板的结果、状态与提示文字。内置英文；App 把 [source] 指向字符串资源（`cyl_word_<key>`），模型因此不依赖 Android 类。
 */
object CYLPanelWords {
    var source: (String) -> String? = { null }

    val english: Map<String, String> = mapOf(
        "not_run" to "Not run",
        "passed" to "Passed",
        "failed" to "Failed",
        "manual" to "Manual",
        "not_ported" to "Not ported",
        "summary_line" to "Passed %1\$d   Failed %2\$d   Not run %3\$d",
        "page_ended" to "Page ended within %1\$d s",
        "neither" to "timed out: neither loaded nor refused",
        "not_loaded_expected" to "Page did not load: expected",
        "it_loaded" to "it loaded",
        "did_not_load" to "did not load",
        "page_loads" to "Page loads",
        "loaded" to "loaded",
        "page_did_not_load" to "page did not load",
        "timed_out_after" to "Timed out after %1\$d s: the page neither loaded nor was refused, so this is not a pass",
        "loaded_unexpectedly" to "Page loaded, but this scenario expects it not to load",
        "failed_otherwise" to "Page did not load, but not with the error this scenario expects",
        "checks_passed" to "%1\$s checks passed",
        "checks_failed" to "%1\$s checks passed, failed: %2\$s",
        "column_result" to "Result",
        "column_on" to "ON",
        "column_off" to "OFF",
        "same_result" to "Same result (ON %1\$s, OFF %2\$s): this switch does not matter here",
        "switch_matters" to "ON %1\$s, OFF %2\$s: the switch matters (changed: %3\$s)",
        "timed_out" to "timed out",
        "load_failed" to "load failed",
        "load_limit" to "did not finish loading in %1\$d s",
        "no_web_view" to "the Browser tab has no web view",
        "type_pairs" to "type host=ip pairs, separated by commas",
        "type_rule" to "type an origin rule, for example https://github.com",
        "no_host" to "the mapping has no entry for %1\$s",
        "mapping_not_applied" to "host mapping not applied, no mapping typed",
        "no_proxy" to "this WebView has no proxy override",
        "no_switch" to "no switch for %1\$s",
        "side_by_side" to "a side by side demo needs a compareSwitch",
        "switch_on" to "%1\$s: on, %2\$s",
        "switch_off" to "%1\$s: off, %2\$s",
        "effect_ajax" to "holds from the next page load",
        "effect_mapping" to "holds from the next load",
        "effect_pool" to "holds for the next Browser view that is created, not this one",
        "effect_events" to "failed and finished hooked requests are listed under the switches",
        "not_available_list" to "Not available on Android:",
    )

    fun of(key: String, vararg args: Any): String {
        val text = source(key) ?: english.getValue(key)
        return if (args.isEmpty()) text else String.format(text, *args)
    }

    /** [EN] Why a switch is unavailable: the app's translation of [reason], else [reason] itself. [CN] 开关不可用的原因：App 对 [reason] 的译文，否则为原文。 */
    fun reason(toggleId: String, reason: String): String = source("why_$toggleId") ?: reason
}

enum class CYLPanelStatus(private val word: String) {
    NotRun("not_run"), Passed("passed"), Failed("failed"), Manual("manual"), NotPorted("not_ported");

    val label: String get() = CYLPanelWords.of(word)
}

/** [EN] Text in two languages. [CN] 双语文字。 */
class CYLPanelText(val en: String, val cn: String) {
    /** [EN] The text for [language] (`zh` is Chinese, anything else English); an empty one falls back to the other. [CN] 按 [language] 选择（`zh` 为中文，其他为英文）；为空则退回另一种。 */
    fun pick(language: String): String = (if (language == "zh") cn.ifBlank { en } else en.ifBlank { cn })

    companion object {
        fun of(json: JSONObject?, key: String): CYLPanelText = json?.optJSONObject(key)?.let { CYLPanelText(it.optString("en"), it.optString("cn")) } ?: CYLPanelText("", "")
    }
}

/** [EN] One scenario as a card: the run data is [scenario], everything else is what the person reads. [CN] 以卡片呈现的一个场景：运行数据在 [scenario]，其余是给人看的文字。 */
class CYLPanelCard(
    val group: String, val scenario: CYLExampleScenario, val title: CYLPanelText, val summary: CYLPanelText,
    val situation: CYLPanelText, val expect: CYLPanelText, val proves: CYLPanelText,
    val manual: Boolean, val notPorted: Boolean, val automatedBy: String?,
) {
    val id: String get() = scenario.id

    /** [EN] The switch the Compare button turns off: the file's `compareSwitch`, else `hostMapping` when the scenario brings its own mapping, else `ajaxHook`; null: nothing to compare. [CN] “对比”按钮关闭的开关：文件的 `compareSwitch`；否则场景自带映射时为 `hostMapping`，再否则 `ajaxHook`；null 表示无可对比。 */
    val compareSwitch: String?
        get() = scenario.compareSwitch?.takeIf { it in scenario.runWith }
            ?: if ("hostMapping" in scenario.runWith && scenario.mapping.isNotEmpty()) "hostMapping" else if ("ajaxHook" in scenario.runWith) "ajaxHook" else null

    /** [EN] The real IP of the person's network is needed (`<real IP>` in the mapping or the url). [CN] 需要使用者自己网络的真实 IP（映射或 url 中有 `<real IP>`）。 */
    val needsRealIp: Boolean get() = PLACEHOLDER in scenario.url || scenario.mapping.values.any { PLACEHOLDER in it }

    val status0: CYLPanelStatus get() = if (notPorted) CYLPanelStatus.NotPorted else if (manual) CYLPanelStatus.Manual else CYLPanelStatus.NotRun

    /** [EN] A button can run it on its own: not manual, not ported, no TODO, not covered by a JVM test instead. [CN] 可由按钮自行运行：非手动、已移植、无 TODO、不是改由 JVM 测试覆盖。 */
    val automated: Boolean get() = !manual && !notPorted && scenario.todo == null && automatedBy == null

    companion object {
        const val PLACEHOLDER = "<real IP>"

        /** [EN] The cards of the three lists of the shared file, in file order: scenarios, local server, DNS pollution. [CN] 共用文件三个列表的卡片，按文件顺序：scenarios、本地服务、DNS 污染。 */
        fun parse(json: JSONObject): List<CYLPanelCard> {
            val result = ArrayList<CYLPanelCard>()
            fun byId(array: JSONArray?) = (0 until (array?.length() ?: 0)).associate { array!!.getJSONObject(it).let { o -> o.getString("id") to o } }
            val groups = listOf(
                Triple("scenarios", "Real page", CYLExampleScenarios.scenarios(json)),
                Triple("localServerScenarios", "Local server", CYLExampleScenarios.localScenarios(json)),
                Triple("dnsPollutionCases", "DNS pollution", CYLExampleScenarios.dnsCases(json)),
            )
            for ((key, group, scenarios) in groups) {
                val raw = byId(json.optJSONArray(key))
                for (scenario in scenarios) {
                    val o = raw.getValue(scenario.id)
                    val title = o.opt("title").let { if (it is JSONObject) CYLPanelText(it.optString("en"), it.optString("cn")) else CYLPanelText(it.toString(), "") }
                    val situation = CYLPanelText.of(o, "situation").takeIf { it.en.isNotBlank() } ?: CYLPanelText(o.optString("why"), "")
                    val expect = CYLPanelText.of(o, "expect")
                    result += CYLPanelCard(group, scenario, title, CYLPanelCard.firstSentence(situation), situation, expect, CYLPanelText.of(o, "proves"),
                        o.optBoolean("manual"), o.optBoolean("notPorted"), o.optString("automated").takeIf { it.isNotEmpty() })
                }
            }
            return result
        }

        /** [EN] The first sentence, the one line a card shows. [CN] 第一句，卡片上显示的那一行。 */
        fun firstSentence(text: CYLPanelText) = CYLPanelText(firstSentence(text.en), firstSentence(text.cn))

        fun firstSentence(text: String): String {
            val end = Regex("[。！？]|[.!?](\\s|$)").find(text)
            return (if (end == null) text.trim() else text.substring(0, end.range.first + 1).trim()).replaceFirstChar { it.uppercase() }
        }
    }
}

/** [EN] One line of a result: a check, its plain-words label, whether it holds and the value found. [CN] 结果中的一行：检查项、白话名称、是否成立、找到的值。 */
class CYLPanelRow(val id: String, val label: String, val ok: Boolean, val value: String)

/** [EN] The outcome of one run: whether the page loaded, and one row per check (the first row is the load itself). [CN] 一次运行的结果：页面是否加载，以及每项检查一行（第一行是加载本身）。 */
class CYLPanelRun(val rows: List<CYLPanelRow>, val timedOut: Boolean = false, val notes: List<String> = emptyList(), val otherError: Boolean = false) {
    val passedCount: Int get() = rows.count { it.ok }
    val passed: Boolean get() = rows.all { it.ok }
    val score: String get() = "$passedCount/${rows.size}"
}

/** [EN] Result shown to the person: a summary line, whether it is good news (null: neutral) and one column per run. [CN] 展示给使用者的结果：一行总结、是否是好消息（null 为中性）、每次运行一列。 */
class CYLPanelOutcome(val summary: String, val good: Boolean?, val columns: List<Pair<String, CYLPanelRun>>)

/**
 * [EN] The rows of a run whose page neither finished nor failed in `CYLPanelLogic.LIMIT_SECONDS` s. That is its own result, never a pass: "timed out" is not "refused",
 *      so even with [expectLoadFail] it fails (a hanging page proves nothing about the mapping).
 * [CN] 页面在 `CYLPanelLogic.LIMIT_SECONDS` 秒内既没有结束也没有失败时的各行。这是单独的结果，绝不算通过：“超时”不等于“被拒绝”，因此即使有 [expectLoadFail]
 *      也算失败（一直挂起的页面什么也证明不了）。
 */
fun cylTimedOutRun(expectLoadFail: Boolean, probes: List<CYLPanelRow>): CYLPanelRun {
    val first = CYLPanelRow("load", CYLPanelWords.of("page_ended", CYLPanelLogic.LIMIT_SECONDS), false, CYLPanelWords.of("neither"))
    return CYLPanelRun(listOf(first) + if (expectLoadFail) emptyList() else probes.map { CYLPanelRow(it.id, it.label, false, CYLPanelWords.of("page_did_not_load")) }, timedOut = true)
}

object CYLPanelLogic {
    /** [EN] Seconds a run may take before it counts as timed out. [CN] 一次运行超过多少秒算超时。 */
    const val LIMIT_SECONDS = 30

    // [EN] A probe asked right after the load can be early: a failed one is asked again, within the probes' time limit.
    // [CN] 刚加载完就执行的检查可能过早：失败的检查在检查时限内再次执行。
    const val ASK_AGAIN_TIMES = 16
    const val ASK_AGAIN_MS = 500L

    fun asksAgain(passed: Boolean, askedAgain: Int): Boolean = !passed && askedAgain < ASK_AGAIN_TIMES

    // [EN] A run with a host mapping starts from a new proxy: a tunnel the last run left open still reaches its address.
    // [CN] 带主机映射的运行使用新的代理：上一次运行遗留的隧道仍通向其旧地址。
    fun restartsProxy(runWith: Collection<String>, off: String?): Boolean = "hostMapping" in runWith && off != "hostMapping"

    private val WORDS = mapOf("csrf" to "CSRF", "https" to "HTTPS", "http" to "HTTP", "url" to "URL", "dns" to "DNS", "xhr" to "XHR", "sso" to "SSO", "id" to "ID", "ip" to "IP", "js" to "JS", "sid" to "sid")

    /** [EN] `csrfToken` becomes "CSRF token", `httpOnlyHidden` "HTTP only hidden". [CN] 把 `csrfToken` 变成 “CSRF token”。 */
    fun probeLabel(id: String): String {
        val words = id.replace(Regex("([a-z0-9])([A-Z])"), "$1 $2").split(" ").filter { it.isNotEmpty() }
            .map { word -> WORDS[word.lowercase()] ?: word.replaceFirstChar { it.lowercase() } }
        return words.joinToString(" ").replaceFirstChar { it.uppercase() }
    }

    /**
     * [EN] Builds the rows of a run. [loaded] false means the page did not load ([loadError] says why); the checks cannot run then and count as failed.
     *      With [expectLoadFail] the scenario passes only when the page did NOT load.
     * [CN] 生成一次运行的各行。[loaded] 为 false 表示页面未加载（原因见 [loadError]）；此时检查无法运行，计为失败。
     *      有 [expectLoadFail] 时，只有页面“没有加载”才算通过。
     */
    fun run(expectLoadFail: Boolean, loaded: Boolean, loadError: String?, probes: List<CYLPanelRow>, loadErrorContains: String? = null): CYLPanelRun {
        val first = if (expectLoadFail) {
            CYLPanelRow("load", CYLPanelWords.of("not_loaded_expected"), !loaded && (loadErrorContains == null || loadError.orEmpty().contains(loadErrorContains)), if (loaded) CYLPanelWords.of("it_loaded") else loadError ?: CYLPanelWords.of("did_not_load"))
        } else {
            CYLPanelRow("load", CYLPanelWords.of("page_loads"), loaded, if (loaded) CYLPanelWords.of("loaded") else loadError ?: CYLPanelWords.of("did_not_load"))
        }
        return CYLPanelRun(listOf(first) + if (expectLoadFail) emptyList() else probes.map { if (loaded) it else CYLPanelRow(it.id, it.label, false, CYLPanelWords.of("page_did_not_load")) },
            otherError = expectLoadFail && !loaded && !first.ok)
    }

    /** [EN] [run] with the line that says the mapping was not used; it is no row, so it counts neither as passed nor as failed. [CN] 给 [run] 加一行说明映射未被使用；它不是检查行，因此既不算通过也不算失败。 */
    fun mappingNotApplied(run: CYLPanelRun): CYLPanelRun = CYLPanelRun(run.rows, run.timedOut, run.notes + CYLPanelWords.of("mapping_not_applied"), run.otherError)

    /** [EN] The summary of a single run. [CN] 单次运行的总结。 */
    fun single(run: CYLPanelRun, expectLoadFail: Boolean): CYLPanelOutcome {
        val text = when {
            run.timedOut -> CYLPanelWords.of("timed_out_after", LIMIT_SECONDS)
            expectLoadFail && run.passed -> CYLPanelWords.of("not_loaded_expected")
            expectLoadFail && run.otherError -> CYLPanelWords.of("failed_otherwise")
            expectLoadFail -> CYLPanelWords.of("loaded_unexpectedly")
            run.passed -> CYLPanelWords.of("checks_passed", run.score)
            else -> CYLPanelWords.of("checks_failed", run.score, names(run.rows.filter { !it.ok }))
        }
        return CYLPanelOutcome(text, run.passed, listOf(CYLPanelWords.of("column_result") to run))
    }

    /** [EN] ON versus OFF: which checks changed, and whether the switch matters here. [CN] 开启与关闭的对比：哪些检查变了，这个开关在这里是否重要。 */
    fun compare(on: CYLPanelRun, off: CYLPanelRun): CYLPanelOutcome {
        val offById = off.rows.associateBy { it.id }
        val changed = on.rows.filter { row -> offById[row.id]?.ok != row.ok }
        val text = if (changed.isEmpty()) CYLPanelWords.of("same_result", on.score, off.score)
        else CYLPanelWords.of("switch_matters", on.score, off.score, names(changed))
        return CYLPanelOutcome(text, on.passed, listOf(CYLPanelWords.of("column_on") to on, CYLPanelWords.of("column_off") to off))
    }

    private fun names(rows: List<CYLPanelRow>): String = rows.take(4).joinToString(", ") { it.label.lowercase() } + if (rows.size > 4) ", ..." else ""

    /** [EN] The status after a run: [CYLPanelStatus.Passed] when the declared (ON) run passed. [CN] 运行后的状态：按声明（开启）运行通过则为 Passed。 */
    fun statusOf(declared: CYLPanelRun) = if (declared.passed) CYLPanelStatus.Passed else CYLPanelStatus.Failed

    /** [EN] Counts per status over the cards (the summary strip). [CN] 各状态的数量（顶部汇总条）。 */
    fun counts(statuses: Collection<CYLPanelStatus>): Map<CYLPanelStatus, Int> = CYLPanelStatus.values().associateWith { s -> statuses.count { it == s } }

    fun summaryLine(statuses: Collection<CYLPanelStatus>): String = counts(statuses).let {
        CYLPanelWords.of("summary_line", it.getValue(CYLPanelStatus.Passed), it.getValue(CYLPanelStatus.Failed), it.getValue(CYLPanelStatus.NotRun))
    }

    /** [EN] What "Run all automated" runs, in order: automated, and no real IP needed. [CN] “全部自动运行”按顺序运行的场景：可自动运行且不需要真实 IP。 */
    fun runAll(cards: List<CYLPanelCard>): List<CYLPanelCard> = cards.filter { it.automated && !it.needsRealIp }
}
