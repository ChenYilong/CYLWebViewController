package com.cyl.webview.example

import org.json.JSONArray
import org.json.JSONObject

/**
 * [EN] The pure logic of Test panel v2 (no Android classes, JVM unit tested): the status of a scenario, the pick of English or Chinese text, plain
 *      words for a probe id, the verdict of one run and the comparison of a run with a switch ON against the same run with it OFF.
 * [CN] 测试面板 v2 的纯逻辑（不使用 Android 类，有 JVM 单元测试）：场景的状态、中英文文字的选择、检查项 id 的白话名称、一次运行的结论，
 *      以及“开关开启”与“关闭该开关”两次运行的对比。
 */
enum class CYLPanelStatus(val label: String) {
    NotRun("Not run"), Passed("Passed"), Failed("Failed"), Manual("Manual"), NotPorted("Not ported");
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
class CYLPanelRun(val rows: List<CYLPanelRow>, val timedOut: Boolean = false) {
    val passedCount: Int get() = rows.count { it.ok }
    val passed: Boolean get() = rows.all { it.ok }
    val score: String get() = "$passedCount/${rows.size}"
}

/** [EN] Result shown to the person: a summary line, whether it is good news (null: neutral) and one column per run. [CN] 展示给使用者的结果：一行总结、是否是好消息（null 为中性）、每次运行一列。 */
class CYLPanelOutcome(val summary: String, val good: Boolean?, val columns: List<Pair<String, CYLPanelRun>>)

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
     *      [timedOut]: the page neither finished nor failed in [LIMIT_SECONDS] s. That is its own result, never a pass: "timed out" is not "refused", so even with
     *      [expectLoadFail] it fails (a hanging page proves nothing about the mapping). [timedOut]：页面在 [LIMIT_SECONDS] 秒内既没有结束也没有失败。这是单独的结果，
     *      绝不算通过：“超时”不等于“被拒绝”，因此即使有 [expectLoadFail] 也算失败（一直挂起的页面什么也证明不了）。
     */
    fun run(expectLoadFail: Boolean, loaded: Boolean, loadError: String?, probes: List<CYLPanelRow>, timedOut: Boolean = false): CYLPanelRun {
        if (timedOut) {
            val first = CYLPanelRow("load", "Page ended within $LIMIT_SECONDS s", false, "timed out: neither loaded nor refused")
            return CYLPanelRun(listOf(first) + if (expectLoadFail) emptyList() else probes.map { CYLPanelRow(it.id, it.label, false, "page did not load") }, timedOut = true)
        }
        val first = if (expectLoadFail) {
            CYLPanelRow("load", "Page did not load: expected", !loaded, if (loaded) "it loaded" else loadError ?: "did not load")
        } else {
            CYLPanelRow("load", "Page loads", loaded, if (loaded) "loaded" else loadError ?: "did not load")
        }
        return CYLPanelRun(listOf(first) + if (expectLoadFail) emptyList() else probes.map { if (loaded) it else CYLPanelRow(it.id, it.label, false, "page did not load") })
    }

    /** [EN] The summary of a single run. [CN] 单次运行的总结。 */
    fun single(run: CYLPanelRun, expectLoadFail: Boolean): CYLPanelOutcome {
        val text = when {
            run.timedOut -> "Timed out after $LIMIT_SECONDS s: the page neither loaded nor was refused, so this is not a pass"
            expectLoadFail && run.passed -> "Page did not load: expected"
            expectLoadFail -> "Page loaded, but this scenario expects it not to load"
            run.passed -> "${run.score} checks passed"
            else -> "${run.score} checks passed, failed: ${names(run.rows.filter { !it.ok })}"
        }
        return CYLPanelOutcome(text, run.passed, listOf("Result" to run))
    }

    /** [EN] ON versus OFF: which checks changed, and whether the switch matters here. [CN] 开启与关闭的对比：哪些检查变了，这个开关在这里是否重要。 */
    fun compare(on: CYLPanelRun, off: CYLPanelRun): CYLPanelOutcome {
        val offById = off.rows.associateBy { it.id }
        val changed = on.rows.filter { row -> offById[row.id]?.ok != row.ok }
        val text = if (changed.isEmpty()) "Same result (ON ${on.score}, OFF ${off.score}): this switch does not matter here"
        else "ON ${on.score}, OFF ${off.score}: the switch matters (changed: ${names(changed)})"
        return CYLPanelOutcome(text, on.passed, listOf("ON" to on, "OFF" to off))
    }

    private fun names(rows: List<CYLPanelRow>): String = rows.take(4).joinToString(", ") { it.label.lowercase() } + if (rows.size > 4) ", ..." else ""

    /** [EN] The status after a run: [CYLPanelStatus.Passed] when the declared (ON) run passed. [CN] 运行后的状态：按声明（开启）运行通过则为 Passed。 */
    fun statusOf(declared: CYLPanelRun) = if (declared.passed) CYLPanelStatus.Passed else CYLPanelStatus.Failed

    /** [EN] Counts per status over the cards (the summary strip). [CN] 各状态的数量（顶部汇总条）。 */
    fun counts(statuses: Collection<CYLPanelStatus>): Map<CYLPanelStatus, Int> = CYLPanelStatus.values().associateWith { s -> statuses.count { it == s } }

    fun summaryLine(statuses: Collection<CYLPanelStatus>): String = counts(statuses).let {
        "Passed ${it.getValue(CYLPanelStatus.Passed)}   Failed ${it.getValue(CYLPanelStatus.Failed)}   Not run ${it.getValue(CYLPanelStatus.NotRun)}"
    }

    /** [EN] What "Run all automated" runs, in order: automated, and no real IP needed. [CN] “全部自动运行”按顺序运行的场景：可自动运行且不需要真实 IP。 */
    fun runAll(cards: List<CYLPanelCard>): List<CYLPanelCard> = cards.filter { it.automated && !it.needsRealIp }
}
