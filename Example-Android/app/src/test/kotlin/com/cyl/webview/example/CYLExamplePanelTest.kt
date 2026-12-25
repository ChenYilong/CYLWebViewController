package com.cyl.webview.example

import java.io.File
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** [EN] Test panel v2: verdict wording, ON / OFF comparison, status model, locale pick, cards of the real shared file. [CN] 测试面板 v2：结论文字、开 / 关对比、状态模型、语言选择、真实共用文件的卡片。 */
class CYLExamplePanelTest {
    private val json = JSONObject(File("../../Example-Shared/catalog/cyl_webview_scenarios.json").readText())
    private val cards = CYLPanelCard.parse(json).associateBy { it.id }

    private fun row(id: String, ok: Boolean, value: String = "") = CYLPanelRow(id, CYLPanelLogic.probeLabel(id), ok, value)

    @Test
    fun localePick() {
        val text = CYLPanelText("Hello", "你好")
        assertEquals("你好", text.pick("zh"))
        assertEquals("Hello", text.pick("en"))
        assertEquals("Hello", text.pick("fr"))
        assertEquals("Hello", CYLPanelText("Hello", "").pick("zh"))
        assertEquals("你好", CYLPanelText("", "你好").pick("en"))
    }

    @Test
    fun probeLabelsArePlainWords() {
        assertEquals("CSRF token", CYLPanelLogic.probeLabel("csrfToken"))
        assertEquals("Form", CYLPanelLogic.probeLabel("form"))
        assertEquals("HTTP only hidden", CYLPanelLogic.probeLabel("httpOnlyHidden"))
        assertEquals("App store has session", CYLPanelLogic.probeLabel("appStoreHasSession"))
        assertEquals("HTTPS", CYLPanelLogic.probeLabel("https"))
        assertEquals("Fetch body", CYLPanelLogic.probeLabel("fetchBody"))
    }

    @Test
    fun verdictOfOneRun() {
        val good = CYLPanelLogic.run(false, true, null, listOf(row("form", true, "true"), row("fields", true, "true")))
        assertEquals("3/3", good.score)
        assertTrue(good.passed)
        assertEquals("3/3 checks passed", CYLPanelLogic.single(good, false).summary)
        // [EN] The load is the first row; when it fails the checks cannot run and count as failed. [CN] 加载是第一行；失败时检查无法运行，计为失败。
        val notLoaded = CYLPanelLogic.run(false, false, "net::ERR_NAME_NOT_RESOLVED", listOf(row("host", true)))
        assertEquals("0/2", notLoaded.score)
        assertEquals("page did not load", notLoaded.rows[1].value)
        assertEquals("net::ERR_NAME_NOT_RESOLVED", notLoaded.rows[0].value)
        assertEquals("0/2 checks passed, failed: page loads, host", CYLPanelLogic.single(notLoaded, false).summary)
    }

    @Test
    fun expectLoadFailMeansNotLoadingIsThePass() {
        val failed = CYLPanelLogic.run(true, false, "503", emptyList())
        assertTrue(failed.passed)
        assertEquals("Page did not load: expected", CYLPanelLogic.single(failed, true).summary)
        val loaded = CYLPanelLogic.run(true, true, null, emptyList())
        assertFalse(loaded.passed)
        assertEquals("Page loaded, but this scenario expects it not to load", CYLPanelLogic.single(loaded, true).summary)
    }

    /**
     * [EN] A run that timed out is its own result: not loaded and not refused, so it is never a pass, not even when the case expects the load to fail.
     * [CN] 超时的运行是单独的结果：既没有加载也没有被拒绝，因此绝不算通过，即使用例期望加载失败。
     */
    @Test
    fun aTimeoutIsNotARefusal() {
        val expectFail = CYLPanelLogic.run(true, false, "did not finish loading in 30 s", emptyList(), timedOut = true)
        assertTrue(expectFail.timedOut)
        assertFalse(expectFail.passed)
        assertEquals("timed out: neither loaded nor refused", expectFail.rows[0].value)
        assertEquals("Timed out after 30 s: the page neither loaded nor was refused, so this is not a pass", CYLPanelLogic.single(expectFail, true).summary)
        assertEquals(CYLPanelStatus.Failed, CYLPanelLogic.statusOf(expectFail))
        val plain = CYLPanelLogic.run(false, false, "x", listOf(row("host", true)), timedOut = true)
        assertEquals("0/2", plain.score)
        assertEquals("page did not load", plain.rows[1].value)
        // [EN] A refusal still passes a case that expects it. [CN] 被拒绝仍然让期望被拒绝的用例通过。
        assertTrue(CYLPanelLogic.run(true, false, "net::ERR_TUNNEL_CONNECTION_FAILED", emptyList()).passed)
        assertFalse(CYLPanelLogic.run(true, false, "x", emptyList()).timedOut)
    }

    @Test
    fun compareOnVersusOff() {
        val on = CYLPanelLogic.run(false, true, null, listOf(row("form", true), row("fields", true), row("title", true)))
        val off = CYLPanelLogic.run(false, true, null, listOf(row("form", false), row("fields", false), row("title", true)))
        val matters = CYLPanelLogic.compare(on, off)
        assertEquals("ON 4/4, OFF 2/4: the switch matters (changed: form, fields)", matters.summary)
        assertEquals(listOf("ON", "OFF"), matters.columns.map { it.first })
        assertEquals(true, matters.good)
        val same = CYLPanelLogic.compare(on, on)
        assertEquals("Same result (ON 4/4, OFF 4/4): this switch does not matter here", same.summary)
        // [EN] ON loads, OFF does not (the offline api.cyl.test case). [CN] 开启时加载，关闭时不加载（离线 api.cyl.test 用例）。
        val offFails = CYLPanelLogic.run(false, false, "net::ERR_NAME_NOT_RESOLVED", listOf(row("host", true)))
        val onOk = CYLPanelLogic.run(false, true, null, listOf(row("host", true)))
        assertEquals("ON 2/2, OFF 0/2: the switch matters (changed: page loads, host)", CYLPanelLogic.compare(onOk, offFails).summary)
    }

    @Test
    fun statusModel() {
        assertEquals(CYLPanelStatus.Passed, CYLPanelLogic.statusOf(CYLPanelLogic.run(false, true, null, emptyList())))
        assertEquals(CYLPanelStatus.Failed, CYLPanelLogic.statusOf(CYLPanelLogic.run(false, false, "x", emptyList())))
        val all = cards.values.map { it.status0 }
        assertEquals("Passed 0   Failed 0   Not run ${all.count { it == CYLPanelStatus.NotRun }}", CYLPanelLogic.summaryLine(all))
        assertEquals("Passed 1   Failed 1   Not run 0", CYLPanelLogic.summaryLine(listOf(CYLPanelStatus.Passed, CYLPanelStatus.Failed, CYLPanelStatus.Manual)))
        assertEquals(setOf("Not run", "Passed", "Failed", "Manual", "Not ported"), CYLPanelStatus.values().map { it.label }.toSet())
    }

    @Test
    fun thePageRuleSwitchesAreLiveAndTakeARule() {
        val toggles = CYLExampleScenarios.toggles(JSONObject(java.io.File("../../Example-Shared/catalog/cyl_webview_scenarios.json").readText()))
        for (id in listOf("hookIncludedPages", "hookExcludedPages")) {
            val toggle = toggles.first { it.id == id }
            assertEquals(null, toggle.unavailable)
            assertEquals("origin rule", toggle.input)
        }
    }

    @Test
    fun cardsOfTheSharedFile() {
        // [EN] The count comes from the file: a new scenario does not break this test. [CN] 数量取自文件：新增场景不会让本测试失败。
        assertEquals(json.getJSONArray("scenarios").length() + json.getJSONArray("localServerScenarios").length() + json.getJSONArray("dnsPollutionCases").length(), cards.size)
        assertEquals(CYLPanelStatus.NotPorted, cards.getValue("dnsIspSpecific").status0)
        assertEquals(CYLPanelStatus.NotPorted, cards.getValue("dnsSpeedRanking").status0)
        assertEquals(CYLPanelStatus.Manual, cards.getValue("dnsInvalidSystemDns").status0)
        assertEquals(CYLPanelStatus.NotRun, cards.getValue("githubLogin").status0)
        // [EN] Which switch Compare turns off. [CN] “对比”关闭哪个开关。
        assertEquals("ajaxHook", cards.getValue("githubLogin").compareSwitch)
        assertEquals("ajaxHook", cards.getValue("localEcho").compareSwitch)
        assertEquals("hostMapping", cards.getValue("localDnsMapped").compareSwitch)
        assertEquals("hostMapping", cards.getValue("dnsPollutedLoopback").compareSwitch)
        assertNull(cards.getValue("localDnsUnmapped").compareSwitch)
        assertTrue(cards.getValue("dnsPollutedLoopback").scenario.expectLoadFail)
        // [EN] Case B runs with the system-DNS fallback off; every other case leaves the default (null). [CN] 用例 B 关闭系统 DNS 回退运行；其余用例保持默认（null）。
        assertEquals(false, cards.getValue("dnsPollutedLoopback").scenario.fallbackToSystemDns)
        assertNull(cards.getValue("dnsBadIpFallsBack").scenario.fallbackToSystemDns)
        assertEquals(listOf("dnsPollutedLoopback"), cards.values.filter { it.scenario.fallbackToSystemDns == false }.map { it.id })
        // [EN] Run all: automated, no real IP, not manual, not ported, no TODO. [CN] 全部运行：可自动、无需真实 IP、非手动、已移植、无 TODO。
        val queue = CYLPanelLogic.runAll(cards.values.toList()).map { it.id }
        assertFalse("dnsCorrectIp" in queue)
        assertFalse("dnsIpInUrl" in queue)
        assertFalse("dnsInvalidSystemDns" in queue)
        assertFalse("dnsIspSpecific" in queue)
        assertFalse("githubLoginPost" in queue)
        assertFalse("dnsFailoverNextIp" in queue)
        assertTrue(listOf("githubLogin", "localEcho", "localDnsMapped", "dnsBaseline", "dnsBurst").all { it in queue })
        assertTrue(cards.getValue("dnsCorrectIp").needsRealIp)
        assertTrue(cards.getValue("dnsIpInUrl").needsRealIp)
        // [EN] Chinese title and the first sentence of the situation. [CN] 中文标题与 situation 的第一句。
        assertTrue(cards.getValue("localDnsMapped").title.pick("zh").startsWith("G."))
        assertEquals("Nothing is changed.", cards.getValue("dnsBaseline").summary.en)
        assertEquals("什么都不改。", cards.getValue("dnsBaseline").summary.cn)
        assertEquals("Hello world.", CYLPanelCard.firstSentence("Hello world. And more."))
        assertEquals("No full stop", CYLPanelCard.firstSentence("No full stop"))
    }

    @Test
    fun aFailedProbeIsAskedAgainForAWhileAndAWrongResultStillFails() {
        assertFalse(CYLPanelLogic.asksAgain(passed = true, askedAgain = 0))
        assertTrue(CYLPanelLogic.asksAgain(passed = false, askedAgain = 0))
        assertFalse(CYLPanelLogic.asksAgain(passed = false, askedAgain = CYLPanelLogic.ASK_AGAIN_TIMES))
        assertTrue(CYLPanelLogic.ASK_AGAIN_TIMES * CYLPanelLogic.ASK_AGAIN_MS <= 10_000)
    }

    @Test
    fun aRunWithAHostMappingStartsFromANewProxy() {
        assertTrue(CYLPanelLogic.restartsProxy(listOf("hostMapping"), off = null))
        assertFalse(CYLPanelLogic.restartsProxy(listOf("hostMapping"), off = "hostMapping"))
        assertFalse(CYLPanelLogic.restartsProxy(listOf("ajaxHook"), off = null))
    }

    @Test
    fun anExpectedFailureWithAnotherTextDoesNotPass() {
        assertTrue(CYLPanelLogic.run(true, false, "HTTP 503", emptyList(), loadErrorContains = "HTTP 503").passed)
        assertFalse(CYLPanelLogic.run(true, false, "net::ERR_CONNECTION_REFUSED", emptyList(), loadErrorContains = "HTTP 503").passed)
        assertFalse(CYLPanelLogic.run(true, false, null, emptyList(), loadErrorContains = "HTTP 503").passed)
        assertTrue(CYLPanelLogic.run(true, false, "anything", emptyList()).passed)
    }

    // [EN] A part with a leading zero is read as another number, or as no address. [CN] 带前导零的部分会被读成别的数，或根本不是地址。
    @Test
    fun anIpPartWithALeadingZeroIsRefused() {
        for (text in listOf("08.8.8.8", "01.2.3.4", "010.0.0.1", "::1.2.3.04")) assertFalse(text, cylIsIpLiteral(text))
        for (text in listOf("0.0.0.0", "10.0.0.1", "::1.2.3.4", "2001:0db8::1")) assertTrue(text, cylIsIpLiteral(text))
    }

    @Test
    fun aFailureWithAnotherTextIsNotCalledALoad() {
        val run = CYLPanelLogic.run(true, false, "net::ERR_CONNECTION_REFUSED", emptyList(), loadErrorContains = "HTTP 503")
        assertEquals("Page did not load, but not with the error this scenario expects", CYLPanelLogic.single(run, true).summary)
        assertEquals("Page loaded, but this scenario expects it not to load", CYLPanelLogic.single(CYLPanelLogic.run(true, true, null, emptyList()), true).summary)
    }
}
