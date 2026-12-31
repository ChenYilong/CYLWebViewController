package com.cyl.webview.example

import java.io.File
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** [EN] The Test panel's logic against the real shared file. [CN] 用真实的共用文件测试测试面板的逻辑。 */
class CYLExampleScenariosTest {
    private val json = JSONObject(File("../../Example-Shared/catalog/cyl_webview_scenarios.json").readText())

    @Test
    fun scenarioParsesTheSharedFile() {
        val toggles = CYLExampleScenarios.toggles(json).associateBy { it.id }
        assertEquals(13, toggles.size)
        // [EN] Exactly the five switches that name an Android API are live. [CN] 只有五个写明 Android API 的开关可用。
        assertEquals(setOf("ajaxHook", "hookIncludedPages", "hookExcludedPages", "hostMapping", "webViewPool", "eventLog"), toggles.values.filter { it.unavailable == null }.map { it.id }.toSet())
        assertEquals("host=ip", toggles.getValue("hostMapping").input)
        assertTrue(toggles.getValue("remoteBridgeScript").unavailable!!.startsWith("TODO"))
        assertEquals("n/a: one cookie store", toggles.getValue("cookieSetHook").unavailable)
        val scenarios = CYLExampleScenarios.scenarios(json).associateBy { it.id }
        assertEquals("https://github.com/login", scenarios.getValue("githubLogin").url)
        assertEquals(8, scenarios.getValue("githubLogin").probes.size)
        assertEquals("file:///android_asset/web/checks.html", scenarios.getValue("localSelfCheck").url)
        assertNotNull(scenarios.getValue("githubLoginPost").todo)
        assertNull(scenarios.getValue("githubLogin").todo)
    }

    @Test
    fun scenarioOperators() {
        assertTrue(CYLExampleScenarios.passes("equals", true, "true"))
        assertFalse(CYLExampleScenarios.passes("equals", true, "false"))
        assertTrue(CYLExampleScenarios.passes("equals", "github.com", "\"github.com\""))
        assertTrue(CYLExampleScenarios.passes("equals", 88, "88"))
        assertTrue(CYLExampleScenarios.passes("contains", "Sign in to GitHub", "\"Sign in to GitHub \\u00B7 GitHub\""))
        assertFalse(CYLExampleScenarios.passes("contains", "Sign in", "null"))
        assertTrue(CYLExampleScenarios.passes("greaterThan", 20, "88"))
        assertFalse(CYLExampleScenarios.passes("greaterThan", 20, "20"))
        assertFalse(CYLExampleScenarios.passes("greaterThan", 20, "\"abc\""))
        assertTrue(CYLExampleScenarios.passes("containsAll", JSONArray("[\"_gh_sess\",\"logged_in\"]"), "[\"_gh_sess\",\"logged_in\",\"_octo\"]"))
        assertFalse(CYLExampleScenarios.passes("containsAll", JSONArray("[\"_gh_sess\",\"logged_in\"]"), "[\"_gh_sess\"]"))
        assertTrue(CYLExampleScenarios.passes("containsAll", JSONArray("[\"a\",\"b\"]"), "\"a, b\""))
        assertFalse(CYLExampleScenarios.passes("unknown", 1, "1"))
        assertFalse(CYLExampleScenarios.passes("equals", true, null))
    }

    @Test
    fun scenarioHostMappings() {
        assertEquals(mapOf("github.com" to "140.82.121.4", "a.b" to "1.2.3.4"), CYLExampleScenarios.hostMappings("github.com=140.82.121.4, a.b=1.2.3.4"))
        assertEquals(emptyMap<String, String>(), CYLExampleScenarios.hostMappings("  "))
        assertNull(CYLExampleScenarios.hostMappings("github.com"))
        assertNull(CYLExampleScenarios.hostMappings("=1.2.3.4"))
    }

    @Test
    fun localServerScenariosParse() {
        val local = CYLExampleScenarios.localScenarios(json).associateBy { it.id }
        assertEquals(8, local.size)
        assertEquals("http://127.0.0.1:{port}/sso/start?token={token}", local.getValue("localSsoChain").url)
        assertEquals("http://api.cyl.test:{port}/dns?token={token}", local.getValue("localDnsMapped").url)
        assertEquals(listOf("hostMapping"), local.getValue("localDnsMapped").runWith)
        assertEquals(mapOf("api.cyl.test" to "127.0.0.1"), local.getValue("localDnsMapped").mapping)
        assertTrue(local.getValue("localDnsUnmapped").expectLoadFail)
        assertTrue(local.getValue("localEcho").isLocal)
        assertTrue(local.getValue("localEcho").notes.contains("Situation:"))
    }
}
