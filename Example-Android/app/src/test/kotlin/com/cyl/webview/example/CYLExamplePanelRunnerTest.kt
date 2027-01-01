package com.cyl.webview.example

import org.junit.Assert.assertEquals
import org.junit.Test

/** [EN] The run rules of the Test panel with a fake clock: queue, restore, timeout, stale events. [CN] 用假时钟测试面板的运行规则：队列、恢复、超时、过期事件。 */
class CYLExamplePanelRunnerTest {
    private class Clock {
        var now = 0L
        private val tasks = ArrayList<Pair<Long, () -> Unit>>()
        val post: (Long, () -> Unit) -> Unit = { delay, action -> tasks.add(now + delay to action) }
        fun advance(ms: Long) {
            val end = now + ms
            while (true) {
                val next = tasks.filter { it.first <= end }.minByOrNull { it.first } ?: break
                tasks.remove(next)
                now = next.first
                next.second()
            }
            now = end
        }
    }

    private val clock = Clock()
    private val loads = ArrayList<String>()
    private val events = ArrayList<String>()
    private val gate = CYLPanelLoadGate(clock.post) { loads.add(it) }

    private fun start(url: String) =
        gate.start(url, 30_000, 1_000, { events.add("loaded $url") }, { events.add("failed $url $it") }, { events.add("timeout $url") })

    @Test
    fun blankFirstThenTheTargetAndASettleDelay() {
        start("a")
        gate.pageFinished("old")
        gate.pageFailed("old", "cancelled")
        assertEquals(listOf(CYLPanelLoadGate.BLANK), loads)
        gate.pageFinished(CYLPanelLoadGate.BLANK)
        assertEquals(listOf(CYLPanelLoadGate.BLANK, "a"), loads)
        gate.pageFinished(CYLPanelLoadGate.BLANK)
        gate.pageFinished("a")
        gate.pageFinished("a")
        clock.advance(999)
        assertEquals(emptyList<String>(), events)
        clock.advance(60_000)
        assertEquals(listOf("loaded a"), events)
    }

    @Test
    fun aFailureEndsTheRunOnceAndItsTimeoutStaysQuiet() {
        start("a")
        gate.pageFinished(CYLPanelLoadGate.BLANK)
        gate.pageFailed("a", null)
        gate.pageFinished("a")
        clock.advance(60_000)
        assertEquals(listOf("failed a load failed"), events)
    }

    @Test
    fun aPageThatNeverEndsTimesOutAndLaterEventsAreIgnored() {
        start("a")
        clock.advance(29_999)
        assertEquals(emptyList<String>(), events)
        clock.advance(1)
        gate.pageFinished(CYLPanelLoadGate.BLANK)
        gate.pageFinished("a")
        clock.advance(5_000)
        assertEquals(listOf("timeout a"), events)
    }

    @Test
    fun theTimeoutOfAnEarlierRunDoesNotEndTheNextOne() {
        start("a")
        gate.pageFinished(CYLPanelLoadGate.BLANK)
        gate.pageFailed("a", "x")
        clock.advance(20_000)
        start("b")
        clock.advance(10_000)
        assertEquals(listOf("failed a x"), events)
        clock.advance(20_000)
        assertEquals(listOf("failed a x", "timeout b"), events)
    }

    @Test
    fun theCollectorFinishesOnceWhenFullOrExpired() {
        val results = ArrayList<List<String?>>()
        val full = CYLPanelCollector<String>(2) { results.add(it) }
        full.put(1, "b")
        full.put(1, "again")
        assertEquals(0, results.size)
        full.put(0, "a")
        full.expire()
        assertEquals(listOf(listOf<String?>("a", "b")), results)
        results.clear()
        val late = CYLPanelCollector<String>(2) { results.add(it) }
        late.put(0, "a")
        late.expire()
        late.put(1, "b")
        assertEquals(listOf(listOf<String?>("a", null)), results)
    }

    @Test
    fun theQueueStartsTheNextRunOnlyWhenTheLastOneEnded() {
        val log = ArrayList<String>()
        val pending = ArrayList<() -> Unit>()
        cylRunQueue(listOf("a", "b"), { i, item -> log.add("$i $item") }, { _, done -> pending.add(done) }, { log.add("finished") })
        assertEquals(listOf("0 a"), log)
        pending.removeAt(0)()
        assertEquals(listOf("0 a", "1 b"), log)
        pending.removeAt(0)()
        assertEquals(listOf("0 a", "1 b", "finished"), log)
    }

    @Test
    fun restoringPutsBackTheValueFromBeforeTheRun() {
        var setting = false
        val seen = ArrayList<Boolean>()
        val done = cylRestoring<Boolean, String, String>({ setting }, { setting = it }) { _, _ -> seen.add(setting) }
        setting = true
        done("run", "")
        assertEquals(listOf(false), seen)
    }

    // [EN] Review of PR 73 (rn-4). [CN] PR 73 评审（rn-4）。
    @Test
    fun aRunSendsTheCaseValueOrTrueAndPutsTheAppValueBack() {
        for ((case, sent) in listOf<Pair<Boolean?, Boolean>>(null to true, false to false)) {
            var setting = !sent
            val done = cylRestoring<Boolean, String, String>({ setting }, { setting = it }) { _, _ -> }
            setting = cylRunFallback(case)
            assertEquals(sent, setting)
            done("run", "")
            assertEquals(!sent, setting)
        }
    }

    private fun checks(answer: (index: Int, asked: Int) -> String?): Pair<IntArray, ArrayList<List<String?>?>> {
        val asked = IntArray(2)
        val results = ArrayList<List<String?>?>()
        val checks = CYLPanelChecks(2,
            ask = { index, answered -> answer(index, asked[index]++)?.let(answered) },
            passes = { _, raw -> raw == "right" })
        cylAskChecks(checks, 10_000, clock.post,
            done = { answers -> results.add(answers.map { it?.raw }) })
        return asked to results
    }

    @Test
    fun aCheckThatIsRightOnTheThirdAskPasses() {
        val (asked, results) = checks { index, times -> if (index == 0 || times >= 2) "right" else "early" }
        clock.advance(999)
        assertEquals(0, results.size)
        clock.advance(1)
        assertEquals(listOf(listOf("right", "right")), results)
        clock.advance(60_000)
        assertEquals(listOf(1, 3), asked.toList())
        assertEquals(1, results.size)
    }

    @Test
    fun aCheckThatStaysWrongEndsWithItsValue() {
        val (asked, results) = checks { index, _ -> if (index == 0) "right" else "wrong" }
        clock.advance(10_000)
        assertEquals(listOf(listOf("right", "wrong")), results)
        assertEquals(listOf(1, 1 + CYLPanelLogic.ASK_AGAIN_TIMES), asked.toList())
    }

    @Test
    fun atTheLimitASlowWrongCheckShowsItsValueAndASilentOneNothing() {
        val (asked, results) = checks { index, times -> if (index == 0 && times == 0) "wrong" else null }
        clock.advance(9_999)
        assertEquals(0, results.size)
        clock.advance(1)
        assertEquals(listOf(listOf("wrong", null)), results)
        assertEquals(listOf(2, 1), asked.toList())
    }

    @Test
    fun theEndLineCountsTheCardsThatRanAndListsTheOthers() {
        assertEquals("ran 5", cylEndLine({ "ran $it" }, 5, emptyList()))
        assertEquals("ran 3\nA: no proxy\nB: no server", cylEndLine({ "ran $it" }, 5, listOf("A: no proxy", "B: no server")))
    }

    // [EN] The view is destroyed while "Run all" loads a card: nothing loads, runs or reports afterwards. [CN] “全部运行”加载某张卡片时视图被销毁：之后不再加载、运行或上报。
    private fun scopedRunAll(scope: CYLPanelRunScope, gate: CYLPanelLoadGate, settings: ArrayList<String>) {
        cylRunQueue(listOf("a", "b"), { _, item -> events.add("start $item") }, { item, next ->
            val done = scope.open<String, String>({ settings.add("restored $item") }) { result, _ -> events.add("$result $item"); next() }
            gate.start(item, 30_000, 1_000, { done("loaded", "") }, { done("failed", "") }, { done("timeout", "") })
        }, { events.add("finished") })
    }

    @Test
    fun cancelStopsTheTimersAndTheQueueAndRestoresOnce() {
        val scope = CYLPanelRunScope(clock.post)
        val scopedGate = scope.gate { loads.add(it) }
        val settings = ArrayList<String>()
        scopedRunAll(scope, scopedGate, settings)
        scopedGate.pageFinished(CYLPanelLoadGate.BLANK)
        scope.cancel()
        scope.cancel()
        assertEquals(listOf("restored a"), settings)
        scopedGate.pageFinished("a")
        clock.advance(120_000)
        assertEquals(listOf("start a"), events)
        assertEquals(listOf(CYLPanelLoadGate.BLANK, "a"), loads)
    }

    // [EN] The end of the blank page arrives after the cancel: the target is not loaded. [CN] 取消之后空白页才结束：不再加载目标页。
    @Test
    fun aLateEndOfTheBlankPageLoadsNothingAfterCancel() {
        val scope = CYLPanelRunScope(clock.post)
        val scopedGate = scope.gate { loads.add(it) }
        scopedRunAll(scope, scopedGate, ArrayList())
        scope.cancel()
        scopedGate.pageFinished(CYLPanelLoadGate.BLANK)
        assertEquals(listOf(CYLPanelLoadGate.BLANK), loads)
    }

    // [EN] A script answer that arrives after the cancel ends no run. [CN] 取消之后才到的脚本应答不结束任何运行。
    @Test
    fun aLateAnswerAfterCancelReportsNothing() {
        val scope = CYLPanelRunScope(clock.post)
        val done = scope.open<String, String>({ events.add("restored") }) { result, _ -> events.add(result) }
        var answer: ((String?) -> Unit)? = null
        cylAskChecks(CYLPanelChecks(1, { _, answered -> answer = answered }, { _, _ -> true }), 10_000, scope.post) { done("checked", "") }
        scope.cancel()
        answer!!("late")
        clock.advance(60_000)
        assertEquals(listOf("restored"), events)
    }

    @Test
    fun aRunThatEndsNormallyRestoresThenReports() {
        val scope = CYLPanelRunScope(clock.post)
        val done = scope.open<String, String>({ events.add("restored") }) { result, _ -> events.add(result) }
        done("ran", "")
        done("again", "")
        scope.cancel()
        assertEquals(listOf("restored", "ran"), events)
    }

    private var proxy: Map<String, String>? = null
    private var field = ""
    private val mapping = CYLPanelMapping({ proxy != null }, { proxy = it; true }, { proxy = it }, { proxy = null })

    // [EN] After a case the field and the running proxy hold what they held before it. [CN] 用例结束后，输入框与运行中的代理恢复为运行前的内容。
    @Test
    fun aCaseLeavesTheMappingFromBeforeInTheFieldAndTheProxy() {
        mapping.enable(mapOf("a" to "1.1.1.1"))
        field = "typed, not applied"
        val restore = mapping.remember({ field }, { field = it })
        field = "b=2.2.2.2"
        mapping.replace(mapOf("b" to "2.2.2.2"))
        restore()
        assertEquals("typed, not applied", field)
        assertEquals(mapOf("a" to "1.1.1.1"), proxy)
        assertEquals(mapOf("a" to "1.1.1.1"), mapping.applied)
    }

    @Test
    fun aProxyThatWasOffBeforeTheCaseIsOffAfterIt() {
        val restore = mapping.remember({ field }, { field = it })
        field = "b=2.2.2.2"
        mapping.enable(mapOf("b" to "2.2.2.2"))
        restore()
        assertEquals("", field)
        assertEquals(null, proxy)
    }

    // [EN] A case that switched the mapping off (the OFF half of a comparison) gets it back. [CN] 关闭过映射的用例（对比的 OFF 半程）结束后映射恢复。
    @Test
    fun aCaseThatStoppedTheProxyStartsItAgainWithTheOldMapping() {
        mapping.enable(mapOf("a" to "1.1.1.1"))
        val restore = mapping.remember({ field }, { field = it })
        proxy = null
        restore()
        assertEquals(mapOf("a" to "1.1.1.1"), proxy)
    }

    // [EN] A tunnel the case opened still reaches the case's address, so the proxy is new when its mapping changed. [CN] 用例打开的隧道仍通向用例的地址，因此映射变化时使用新的代理。
    @Test
    fun puttingBackAChangedMappingStartsANewProxy() {
        val calls = ArrayList<String>()
        var on = false
        val logged = CYLPanelMapping({ on }, { on = true; calls.add("start $it"); true }, { calls.add("replace $it") }, { on = false; calls.add("stop") })
        logged.enable(mapOf("a" to "1"))
        val unchanged = logged.remember({ "" }, {})
        calls.clear()
        unchanged()
        assertEquals(listOf("start {a=1}"), calls)
        val changed = logged.remember({ "" }, {})
        logged.replace(mapOf("a" to "2"))
        calls.clear()
        changed()
        assertEquals(listOf("stop", "start {a=1}"), calls)
    }

    @Test
    fun aRefusedStartAndAReplaceWhileOffAreNotRemembered() {
        val refusing = CYLPanelMapping({ false }, { false }, { proxy = it }, {})
        assertEquals(false, refusing.enable(mapOf("a" to "1.1.1.1")))
        refusing.replace(mapOf("b" to "2.2.2.2"))
        assertEquals(emptyMap<String, String>(), refusing.applied)
        assertEquals(null, proxy)
    }

    // [EN] A blanked mapping field would let the case pass over the normal DNS. [CN] 映射输入框被清空时，用例可能经普通 DNS 误判通过。
    @Test
    fun aCaseWithItsOwnMappingIsRefusedWhenTheMappingIsBlank() {
        val own = mapOf("github.com" to "127.0.0.1")
        for (blank in listOf(null, "", "   ", ",", " , ")) assertEquals("\"$blank\"", true, cylRefusesMapping(own, true, blank))
        assertEquals(true, cylRefusesMapping(own, true, "github.com"))
        // [EN] A typed mapping that leaves the card's host out, or names no IP, would be answered by the normal DNS. [CN] 输入的映射缺少卡片的主机，或值不是 IP 时，会由普通 DNS 应答。
        assertEquals(true, cylRefusesMapping(own, true, "a.b=1.2.3.4"))
        assertEquals(true, cylRefusesMapping(own, true, "github.com=<real IP>"))
        assertEquals(true, cylRefusesMapping(own, true, "github.com=example.com"))
        assertEquals(false, cylRefusesMapping(own, true, "github.com=1.2.3.4"))
        assertEquals(false, cylRefusesMapping(own, true, "a.b=1.2.3.4, github.com=::1"))
        assertEquals(null, cylUsableMapping(" "))
    }

    @Test
    fun aCaseWithoutAMappingOfItsOwnOrWithTheMappingOffRunsWithABlankOne() {
        assertEquals(false, cylRefusesMapping(emptyMap(), true, ""))
        assertEquals(false, cylRefusesMapping(emptyMap(), true, "1.2.3.4"))
        assertEquals(false, cylRefusesMapping(mapOf("a" to "1"), false, ""))
    }

    // [EN] Over the shared file: exactly the cards that bring a mapping and turn the mapping on are refused with a blank field. [CN] 对共用文件：只有自带映射且开启映射的卡片在输入框空白时被拒绝。
    @Test
    fun ofTheSharedCardsThoseWithAMappingOfTheirOwnNeedOne() {
        val cards = CYLPanelCard.parse(org.json.JSONObject(java.io.File("../../Example-Shared/catalog/cyl_webview_scenarios.json").readText()))
        val refused = cards.filter { cylRefusesMapping(it.scenario.mapping, "hostMapping" in it.scenario.runWith, "") }.map { it.id }.toSet()
        assertEquals(setOf("localDnsMapped", "dnsPollutedLoopback", "dnsCorrectIp", "dnsBadIpFallsBack", "dnsInvalidSystemDns", "dnsFailoverNextIp", "dnsBurst"), refused)
    }

    // [EN] Turning the switch on by hand with a blank field is refused as Go is. [CN] 手动开启开关时输入框空白，与“前往”一样被拒绝。
    @Test
    fun switchingTheMappingOnByHandNeedsAMapping() {
        assertEquals(true, cylRefusesTap("hostMapping", true, " "))
        assertEquals(false, cylRefusesTap("hostMapping", true, "a=1.2.3.4"))
        assertEquals(false, cylRefusesTap("hostMapping", false, ""))
        assertEquals(false, cylRefusesTap("ajaxHook", true, ""))
    }

    // [EN] A switch is judged by its own field: a page rule switch never by the host mapping's. [CN] 开关按自己的输入框判断：页面规则开关不看主机映射输入框。
    @Test
    fun aTapReadsTheFieldOfTheSwitchItTurnsOn() {
        val fields = mapOf("hostMapping" to "", "hookIncludedPages" to "https://a.example", "hookExcludedPages" to " ")
        val read = ArrayList<String>()
        val lookup: (String) -> String? = { read.add(it); fields[it] }
        assertEquals(null, cylTapRefusal("hookIncludedPages", true, lookup))
        assertEquals("type_rule", cylTapRefusal("hookExcludedPages", true, lookup))
        assertEquals("type_pairs", cylTapRefusal("hostMapping", true, lookup))
        assertEquals(listOf("hookIncludedPages", "hookExcludedPages", "hostMapping"), read)
    }

    // [EN] What the proxy accepts is not refused: a host in any case, an IPv6 address in one pair of brackets. [CN] 代理接受的写法不应被拒绝：任意大小写的主机名、带一对方括号的 IPv6 地址。
    @Test
    fun aMappingIsReadAsTheProxyReadsIt() {
        val own = mapOf("github.com" to "127.0.0.1")
        assertEquals(null, cylMappingRefusal(own, true, "GitHub.com=1.2.3.4"))
        assertEquals(null, cylMappingRefusal(own, true, "github.com=[2001:db8::1]"))
        assertEquals(null, cylMappingRefusal(mapOf("GitHub.com" to "x"), true, "github.com=1.2.3.4"))
        assertEquals("type_pairs", cylMappingRefusal(own, true, "github.com=[[::1]]"))
        assertEquals("type_pairs", cylMappingRefusal(own, true, "github.com=[]"))
        // [EN] Brackets are IPv6 syntax only. [CN] 方括号只用于 IPv6。
        assertEquals("type_pairs", cylMappingRefusal(own, true, "github.com=[1.2.3.4]"))
        assertEquals(listOf("c.d"), cylMissingHosts(mapOf("GitHub.com" to "x", "c.d" to "x"), "github.com=1.2.3.4"))
        assertEquals("type_pairs", cylMappingRefusal(own, true, ""))
        assertEquals("no_host", cylMappingRefusal(own, true, "a.b=1.2.3.4"))
        assertEquals(null, cylMappingRefusal(own, false, ""))
    }

    @Test
    fun aBracketedIpv6AddressGetsNoSecondPair() {
        val url = "https://<real IP>/login"
        assertEquals(false, cylRefusesUrlIp(url, " [2001:db8::1] "))
        assertEquals(true, cylRefusesUrlIp(url, "[]"))
        assertEquals(true, cylRefusesUrlIp(url, "[1.2.3.4]"))
        assertEquals("https://[2001:db8::1]/login", cylUrlWithIp(url, "[2001:db8::1]"))
    }

    private class Rules {
        var included = setOf("*")
        var excluded = emptySet<String>()
        val panel = CYLPanelPageRules({ included }, { included = it }, { excluded }, { excluded = it })
    }

    // [EN] The page-rule switches, as on iOS: on sets the typed list, off puts the library's default back. [CN] 页面规则开关与 iOS 一致：开启时写入输入的列表，关闭时恢复库的默认值。
    @Test
    fun aPageRuleSwitchSetsTheTypedListAndOffPutsTheDefaultBack() {
        val rules = Rules()
        assertEquals(false, rules.panel.isOn("hookIncludedPages"))
        assertEquals(false, rules.panel.isOn("hookExcludedPages"))
        assertEquals(true, rules.panel.set("hookIncludedPages", true, " https://a.example, ,https://*.b.example "))
        assertEquals(setOf("https://a.example", "https://*.b.example"), rules.included)
        assertEquals(true, rules.panel.isOn("hookIncludedPages"))
        assertEquals(true, rules.panel.set("hookExcludedPages", true, "https://ads.example"))
        assertEquals(setOf("https://ads.example"), rules.excluded)
        assertEquals(true, rules.panel.isOn("hookExcludedPages"))
        assertEquals(true, rules.panel.set("hookIncludedPages", false, ""))
        assertEquals(true, rules.panel.set("hookExcludedPages", false, ""))
        assertEquals(setOf("*"), rules.included)
        assertEquals(emptySet<String>(), rules.excluded)
    }

    @Test
    fun aPageRuleSwitchNeedsARule() {
        val rules = Rules()
        assertEquals(false, rules.panel.set("hookIncludedPages", true, " , "))
        assertEquals(false, rules.panel.set("hookExcludedPages", true, null))
        assertEquals(setOf("*"), rules.included)
        assertEquals(true, cylRefusesTap("hookIncludedPages", true, " "))
        assertEquals(true, cylRefusesTap("hookExcludedPages", true, ""))
        assertEquals(false, cylRefusesTap("hookExcludedPages", true, "https://a.example"))
        assertEquals(false, cylRefusesTap("hookIncludedPages", false, ""))
        assertEquals("type_rule", cylRefusedTapWord("hookIncludedPages"))
        assertEquals("type_pairs", cylRefusedTapWord("hostMapping"))
    }

    // [EN] A run turns the switches its case does not name off: afterwards the rules are those from before. [CN] 运行会关闭用例未列出的开关：结束后规则恢复为运行前的值。
    @Test
    fun theRulesFromBeforeARunComeBack() {
        val rules = Rules()
        rules.panel.set("hookIncludedPages", true, "https://a.example")
        rules.panel.set("hookExcludedPages", true, "https://b.example")
        val restore = rules.panel.remember()
        rules.panel.set("hookIncludedPages", false, "")
        rules.panel.set("hookExcludedPages", false, "")
        restore()
        assertEquals(setOf("https://a.example"), rules.included)
        assertEquals(setOf("https://b.example"), rules.excluded)
    }

    @Test
    fun onlyAnIpLiteralIsAnAddressForTheUrl() {
        for (bad in listOf("", " ", "abc", "example.com", "1.2.3", "1.2.3.256", "1.2.3.4.5", "<real IP>", ":::", "1.2.3.4:80")) {
            assertEquals(bad, false, cylIsIpLiteral(bad))
        }
        for (good in listOf("1.2.3.4", "255.255.255.255", "::1", "2001:db8::1", "::ffff:1.2.3.4")) assertEquals(good, true, cylIsIpLiteral(good))
    }

    @Test
    fun aUrlThatNeedsAnIpRefusesAnythingElseAndBracketsIpv6() {
        val url = "https://<real IP>/login"
        for (bad in listOf("", " ", "abc")) assertEquals(bad, true, cylRefusesUrlIp(url, bad))
        assertEquals(false, cylRefusesUrlIp(url, " 1.2.3.4 "))
        assertEquals(false, cylRefusesUrlIp("https://a.example/", ""))
        assertEquals("https://1.2.3.4/login", cylUrlWithIp(url, " 1.2.3.4 "))
        assertEquals("https://[2001:db8::1]/login", cylUrlWithIp(url, "2001:db8::1"))
    }

    // [EN] Every card's own default mapping is accepted, except the ones the person has to complete. [CN] 每张卡片自带的默认映射都可接受，需使用者补全的除外。
    @Test
    fun theDefaultMappingsOfTheSharedFileAreAccepted() {
        val cards = CYLPanelCard.parse(org.json.JSONObject(java.io.File("../../Example-Shared/catalog/cyl_webview_scenarios.json").readText()))
        for (card in cards.filter { it.scenario.mapping.isNotEmpty() && !it.needsRealIp }) {
            val typed = card.scenario.mapping.entries.joinToString(",") { it.key + "=" + it.value }
            assertEquals(card.id, false, cylRefusesMapping(card.scenario.mapping, true, typed))
        }
    }

    // [EN] While the panel is open the system Back key closes the detail, else the panel; the web view does not move during a run. [CN] 面板打开时系统返回键先关闭详情，否则关闭面板；运行期间 WebView 不后退。
    @Test
    fun theBackKeyBelongsToThePanelWhileItIsOpenOrRunning() {
        assertEquals(CYLPanelBack.CloseDetail, cylPanelBack(panelShown = true, detailOpen = true, running = false))
        assertEquals(CYLPanelBack.CloseDetail, cylPanelBack(true, true, true))
        assertEquals(CYLPanelBack.HidePanel, cylPanelBack(true, false, false))
        assertEquals(CYLPanelBack.HidePanel, cylPanelBack(true, false, true))
        assertEquals(CYLPanelBack.Ignore, cylPanelBack(false, false, true))
        assertEquals(CYLPanelBack.Web, cylPanelBack(false, false, false))
        assertEquals(CYLPanelBack.Web, cylPanelBack(false, true, false))
    }

    // [EN] Closing the detail view during a run builds a new "Run all": it starts disabled. [CN] 运行中关闭详情页会新建“全部运行”：它一开始就是禁用的。
    @Test
    fun aControlMadeDuringARunStartsDisabled() {
        val busy = CYLPanelBusy()
        val seen = ArrayList<String>()
        busy.add("list") { seen.add("old $it") }
        busy.set(true)
        busy.clear("list")
        busy.add("list") { seen.add("new $it") }
        busy.set(false)
        assertEquals(listOf("old true", "old false", "new false", "new true"), seen)
    }

    @Test
    fun aPersonsActionDoesNothingDuringARun() {
        val busy = CYLPanelBusy()
        var count = 0
        busy.unlessBusy { count++ }
        busy.set(true)
        busy.unlessBusy { count++ }
        assertEquals(1, count)
        busy.set(false)
        busy.unlessBusy { count++ }
        assertEquals(2, count)
    }

    // [EN] The GitHub and self-check cards bring no mapping: with a blank field they run with it off. [CN] GitHub 与自检卡片不带映射：输入框空白时在映射关闭状态下运行。
    @Test
    fun aCaseWithoutItsOwnMappingAndABlankFieldRunsWithTheMappingOff() {
        for (blank in listOf(null, "", "  ", ",")) assertEquals("\"$blank\"", true, cylLeavesMappingOff(emptyMap(), true, blank))
        assertEquals(false, cylLeavesMappingOff(emptyMap(), true, "a=1.2.3.4"))
        // [EN] A broken text is refused with its message, not dropped. [CN] 格式错误的文字按提示拒绝，而不是忽略。
        assertEquals(false, cylLeavesMappingOff(emptyMap(), true, "github.com"))
        assertEquals(false, cylLeavesMappingOff(emptyMap(), false, ""))
        assertEquals(false, cylLeavesMappingOff(mapOf("a" to "1"), true, ""))
    }

    @Test
    fun theMappingNotAppliedLineCountsNeitherAsPassedNorAsFailed() {
        for (ok in listOf(true, false)) {
            val run = CYLPanelLogic.run(false, ok, null, emptyList())
            val noted = CYLPanelLogic.mappingNotApplied(run)
            assertEquals(listOf("host mapping not applied, no mapping typed"), noted.notes)
            assertEquals(run.score, noted.score)
            assertEquals(run.passed, noted.passed)
            assertEquals(run.rows, noted.rows)
        }
    }

    @Test
    fun aCardThatCouldNotStartLosesItsOlderStatus() {
        val statuses = linkedMapOf("a" to "Passed", "b" to "Failed")
        val outcomes = hashMapOf("a" to "ok", "b" to "no")
        cylForgetRun(statuses, outcomes, "a", "Not run")
        assertEquals(linkedMapOf("a" to "Not run", "b" to "Failed"), statuses)
        assertEquals(hashMapOf("b" to "no"), outcomes)
    }
}
