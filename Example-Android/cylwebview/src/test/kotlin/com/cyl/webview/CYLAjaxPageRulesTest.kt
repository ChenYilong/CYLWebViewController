package com.cyl.webview

import org.json.JSONArray
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

// [EN] The pages the Ajax hook works for (`ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules`), over the case table
//      the script and HarmonyOS tests read too. [CN] Ajax hook 生效的页面，用例表与脚本测试、HarmonyOS 测试共用。
class CYLAjaxPageRulesTest {
    private val cases = JSONArray(File("../../CrossPlatform/bridge-js/test/cyl_ajax_page_rules_cases.json").readText())

    private fun strings(array: JSONArray): Set<String> = (0 until array.length()).map { array.getString(it) }.toSet()

    @Test
    fun theDefaultsAreThoseOfIos() {
        assertEquals(setOf("*"), CYLJSBridgeConfig.ajaxHookIncludedPageRules)
        assertEquals(emptySet<String>(), CYLJSBridgeConfig.ajaxHookExcludedPageRules)
    }

    @Test
    fun theSharedCases() {
        for (i in 0 until cases.length()) {
            val case = cases.getJSONObject(i)
            assertEquals(case.getString("name"), case.getBoolean("hooked"),
                // [EN] Android gives the origin: for a blob: page that of the address inside. [CN] Android 传入源：blob: 页面为其内部地址的源。
                cylAjaxHookApplies(strings(case.getJSONArray("included")), strings(case.getJSONArray("excluded")), case.getString("address").removePrefix("blob:")))
        }
    }

    @Test
    fun theScriptGetsTheRulesOnlyWhenTheyAreNotTheDefault() {
        assertEquals("", cylAjaxPageRulesScript(setOf("*"), emptySet()))
        val script = cylAjaxPageRulesScript(setOf("https://a.example"), setOf("https://b.example\"</script>"))
        assertTrue(script, script.startsWith("window.__CYLAjaxPageRules={") && script.endsWith("};\n"))
        assertTrue(script, script.contains("https://a.example") || script.contains("https:\\/\\/a.example"))
    }
}
