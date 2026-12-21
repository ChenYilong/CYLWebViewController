package com.cyl.webview.example

import java.io.File
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** [EN] The Showcase logic against the real shared file. [CN] 用真实共用文件检查展示（Showcase）的逻辑。 */
class CYLExampleShowcaseTest {
    private val json = JSONObject(File("../../Example-Shared/catalog/cyl_webview_scenarios.json").readText())
    private val demos = CYLShowcase.parse(json).associateBy { it.id }

    @Test
    fun theAndroidDemosAreRead() {
        assertTrue("dns, ajax and the real pages are Android demos: " + demos.keys, demos.keys.containsAll(listOf("dns", "ajax", "bridge", "cookies", "sso", "network", "githubLogin")))
        assertEquals("dns first, the file's order is the card order", "dns", demos.keys.first())
    }

    @Test
    fun everyDemoHasTwoLanguagesAndAKnownCompareMode() {
        val known = (0 until json.getJSONArray("toggles").length()).map { json.getJSONArray("toggles").getJSONObject(it).getString("id") }.toSet()
        for (demo in demos.values) {
            for (text in listOf(demo.title, demo.promise, demo.caption)) assertTrue("${demo.id}: text in both languages", text.en.isNotBlank() && text.cn.isNotBlank())
            assertTrue("${demo.id}: compare ${demo.compare}", demo.compare in listOf("sideBySide", "sequential", "none"))
            assertTrue("${demo.id}: unknown switch", known.containsAll(demo.switches.keys))
            if (demo.compare != "none") assertNotNull("${demo.id}: a compare mode needs a compareSwitch", demo.compareSwitch)
            demo.compareSwitch?.let { assertTrue("${demo.id}: the compare switch is a switch the demo turns on", it in demo.switchesOn) }
        }
    }

    @Test
    fun aLocalDemoGetsThePortAndTheTokenARealOneIsUnchanged() {
        val local = demos.getValue("dns")
        assertTrue(local.isLocal)
        assertEquals("http://127.0.0.1:8123/web/showcase/dns.html?token=abc", CYLShowcase.urlFor(local, 8123, "abc"))
        val real = demos.getValue("githubLogin")
        assertFalse(real.isLocal)
        assertEquals("https://github.com/login", CYLShowcase.urlFor(real, 8123, "abc"))
    }

    @Test
    fun aHalfLoadsTheCompactPageThatRunsByItself() {
        assertEquals("http://127.0.0.1:1/web/showcase/ajax.html?token=t&compact=1&auto=1", CYLShowcase.halfUrl("http://127.0.0.1:1/web/showcase/ajax.html?token=t"))
        assertEquals("http://x/a.html?compact=1&auto=1", CYLShowcase.halfUrl("http://x/a.html"))
    }

    @Test
    fun theMappingBecomesTheTextOfTheField() {
        assertEquals("api.cyl.test=127.0.0.1", CYLShowcase.mappingText(demos.getValue("dns")))
        assertEquals(mapOf("api.cyl.test" to "127.0.0.1"), CYLExampleScenarios.hostMappings(CYLShowcase.mappingText(demos.getValue("dns"))))
        assertEquals("", CYLShowcase.mappingText(demos.getValue("bridge")))
    }

    @Test
    fun compareModesAreSaidPlainly() {
        assertTrue(demos.getValue("ajax").isSideBySide)
        assertFalse(demos.getValue("ajax").isSequential)
        assertTrue(demos.getValue("dns").isSequential)
        assertTrue(CYLShowcase.compareLine(demos.getValue("ajax"), "en").contains("side by side"))
        assertTrue(CYLShowcase.compareLine(demos.getValue("dns"), "en").contains("one after the other"))
        assertTrue(CYLShowcase.compareLine(demos.getValue("bridge"), "zh").contains("没有"))
    }

    @Test
    fun theBannerWordsFollowTheState() {
        assertEquals("Turn OFF and reload", CYLShowcase.flipLabel(true, "en"))
        assertEquals("Turn ON and reload", CYLShowcase.flipLabel(false, "fr"))
        assertEquals("关闭并刷新", CYLShowcase.flipLabel(true, "zh"))
        assertEquals("Ajax hook: ON", CYLShowcase.stateLine("Ajax hook", true, "en"))
        assertEquals("Ajax hook：关闭", CYLShowcase.stateLine("Ajax hook", false, "zh"))
        assertEquals("Ajax hook ON" to "Ajax hook OFF", CYLShowcase.halfTitles("Ajax hook"))
    }
}
