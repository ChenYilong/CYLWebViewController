package com.cyl.webview.example

import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.w3c.dom.Element
import java.io.File
import javax.xml.parsers.DocumentBuilderFactory

/** [EN] The panel's results and status texts come from the string resources, in English and Chinese. [CN] 面板的结果与状态文字来自字符串资源，中英文都有。 */
class CYLExamplePanelWordsTest {
    @After
    fun english() {
        CYLPanelWords.source = { null }
    }

    /** [EN] A resource file as Android reads it: quotes keep the spaces, else they collapse. [CN] 按 Android 的读法读取资源文件：引号保留空格，否则合并。 */
    private fun resources(folder: String): Map<String, String> {
        val strings = DocumentBuilderFactory.newInstance().newDocumentBuilder().parse(File("src/main/res/$folder/cyl_panel_words.xml")).getElementsByTagName("string")
        return (0 until strings.length).map { strings.item(it) as Element }.associate { element ->
            val raw = element.textContent
            val text = if (raw.length > 1 && raw.startsWith("\"") && raw.endsWith("\"")) raw.substring(1, raw.length - 1) else raw.trim().replace(Regex("\\s+"), " ")
            element.getAttribute("name").removePrefix("cyl_word_") to text.replace("\\'", "'").replace("\\\"", "\"")
        }
    }

    private fun placeholders(text: String) = Regex("%\\d+\\$[sd]").findAll(text).map { it.value }.sorted().toList()

    private fun unavailable() = CYLExampleScenarios.toggles(JSONObject(File("../../Example-Shared/catalog/cyl_webview_scenarios.json").readText())).filter { it.unavailable != null }

    @Test
    fun theEnglishFileHoldsTheBuiltInWordsAndTheReasonsOfTheSharedFile() {
        val expected = CYLPanelWords.english + unavailable().associate { "why_${it.id}" to it.unavailable!! }
        assertEquals(expected.toSortedMap(), resources("values").toSortedMap())
    }

    @Test
    fun theChineseFileTranslatesEveryWordWithTheSamePlaceholders() {
        val english = resources("values")
        val chinese = resources("values-zh")
        assertEquals(english.keys.sorted(), chinese.keys.sorted())
        for ((key, value) in chinese) {
            assertEquals(key, placeholders(english.getValue(key)), placeholders(value))
            assertTrue("$key is not translated: $value", value.any { it in '\u4e00'..'\u9fff' })
        }
        assertTrue(chinese.isNotEmpty())
    }

    @Test
    fun everyWordOfTheEnglishFileHasItsStringResource() {
        assertEquals(resources("values").keys.sorted(), CYLExampleTestPanel.WORD_RESOURCES.keys.sorted())
    }

    @Test
    fun resultsStatusesAndReasonsUseTheSetWords() {
        CYLPanelWords.source = { key -> "<$key>" + if (key == "summary_line") " %1\$d %2\$d %3\$d" else "" }
        assertEquals("<passed>", CYLPanelStatus.Passed.label)
        assertEquals("<not_run>", CYLPanelStatus.NotRun.label)
        assertEquals("<summary_line> 1 0 0", CYLPanelLogic.summaryLine(listOf(CYLPanelStatus.Passed)))
        val loaded = CYLPanelLogic.run(false, true, null, emptyList())
        assertEquals("<page_loads>", loaded.rows.single().label)
        assertEquals("<loaded>", loaded.rows.single().value)
        assertEquals("<checks_passed>", CYLPanelLogic.single(loaded, false).summary)
        assertEquals("<column_result>", CYLPanelLogic.single(loaded, false).columns.single().first)
        assertEquals("<same_result>", CYLPanelLogic.compare(loaded, loaded).summary)
        assertEquals(listOf("<column_on>", "<column_off>"), CYLPanelLogic.compare(loaded, loaded).columns.map { it.first })
        assertEquals("<neither>", cylTimedOutRun(true, emptyList()).rows.single().value)
        assertEquals("<why_eventLog>", CYLPanelWords.reason("eventLog", "TODO"))
    }
}
