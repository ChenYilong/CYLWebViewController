package com.cyl.webview.example

import org.json.JSONArray
import org.json.JSONObject

/**
 * [EN] One demo of the Showcase (`showcase.demos` of Example-Shared/catalog/cyl_webview_scenarios.json): a page a person can look at and tap,
 *      with the component on and off. [url] holds `{port}` and `{token}` when the page is on the app's own server ([isLocal]).
 *      [switches] are the switches the demo sets when it opens (true: on, false: off); every other live switch is put off.
 *      [compare]: `sideBySide` = two web views at once (the switch is per web view), `sequential` = one after the other with a
 *      button (the switch is process wide), `none` = nothing to compare on this platform.
 * [CN] 展示（Showcase）的一个示例（共用文件 `showcase.demos`）：人可以看、可以点的页面，组件开启与关闭各看一次。页面在 App 自带的服务上
 *      （[isLocal]）时，[url] 含 `{port}` 与 `{token}`。[switches] 是示例打开时设置的开关（true 开、false 关），其余可用开关一律关闭。
 *      [compare]：`sideBySide` = 同时两个 WebView（开关属于单个 WebView），`sequential` = 先后各一次并配一个按钮（开关作用于整个进程），
 *      `none` = 本平台没有可对比之处。
 */
class CYLShowcaseDemo(
    val id: String, val title: CYLPanelText, val promise: CYLPanelText, val caption: CYLPanelText, val url: String, val isLocal: Boolean,
    val switches: Map<String, Boolean>, val mapping: Map<String, String>, val compare: String, val compareSwitch: String?,
) {
    /** [EN] The switches the demo turns on. [CN] 示例开启的开关。 */
    val switchesOn: List<String> get() = switches.filter { it.value }.keys.toList()

    val isSideBySide: Boolean get() = compare == "sideBySide"
    val isSequential: Boolean get() = compare == "sequential" && compareSwitch != null
}

/**
 * [EN] The pure logic of the Showcase (no Android classes, JVM unit tested): the demo list of this platform from the shared file, the URL of a
 *      demo, and the plain words of the banner and the cards.
 * [CN] 展示的纯逻辑（不使用 Android 类，有 JVM 单元测试）：从共用文件读取本平台的示例列表、示例的 URL，以及横幅与卡片上的白话文字。
 */
object CYLShowcase {
    const val PLATFORM = CYLExampleScenarios.PLATFORM

    /** [EN] The demos of [PLATFORM], in file order. [CN] 本平台的示例，按文件顺序。 */
    fun parse(json: JSONObject): List<CYLShowcaseDemo> = (json.optJSONObject("showcase")?.optJSONArray("demos") ?: JSONArray()).let { array ->
        (0 until array.length()).map { array.getJSONObject(it) }.filter { demo -> demo.getJSONArray("platforms").let { p -> (0 until p.length()).any { p.getString(it) == PLATFORM } } }.map { demo ->
            val switches = demo.getJSONObject("switches")
            val mapping = demo.optJSONObject("mapping")
            val url = demo.getString("url")
            CYLShowcaseDemo(demo.getString("id"), CYLPanelText.of(demo, "title"), CYLPanelText.of(demo, "promise"), CYLPanelText.of(demo, "caption"), url, "{port}" in url,
                switches.keys().asSequence().associateWith { switches.getBoolean(it) }, mapping?.keys()?.asSequence()?.associateWith { mapping.getString(it) }.orEmpty(),
                demo.optString("compare", "none"), demo.optString("compareSwitch").takeIf { it.isNotEmpty() })
        }
    }

    /** [EN] The address to load: `{port}` and `{token}` of a local demo are replaced, a real site is unchanged. [CN] 要加载的地址：本地示例的 `{port}`、`{token}` 被替换，真实网站不变。 */
    fun urlFor(demo: CYLShowcaseDemo, port: Int, token: String): String = if (demo.isLocal) CYLExampleLocalServer.resolve(demo.url, port, token) else demo.url

    /** [EN] The mapping as the `host=ip` text of the CYLSearch field. [CN] 映射，写成 CYLSearch 输入框中的 `host=ip` 文字。 */
    fun mappingText(demo: CYLShowcaseDemo): String = demo.mapping.entries.joinToString(",") { it.key + "=" + it.value }

    /** [EN] One line on how the ON and OFF states are compared, in plain words. [CN] 一行白话：开与关如何对比。 */
    fun compareLine(demo: CYLShowcaseDemo, language: String): String = CYLPanelText(
        when {
            demo.isSideBySide -> "Compare: side by side, ON above and OFF below, at the same time."
            demo.isSequential -> "Compare: one after the other, with a button that flips the switch and reloads."
            else -> "Compare: none here, the page shows its own result."
        },
        when {
            demo.isSideBySide -> "对比：并排，上面开启、下面关闭，同时显示。"
            demo.isSequential -> "对比：先后各一次，用按钮切换开关并刷新。"
            else -> "对比：这里没有，页面自己显示结果。"
        },
    ).pick(language)

    /** [EN] The label of the banner button that flips the switch, given whether it is on now (the state line names the switch). [CN] 横幅上切换开关的按钮文字（参数为开关当前是否开启；开关名在状态行里）。 */
    fun flipLabel(on: Boolean, language: String): String =
        if (language == "zh") (if (on) "关闭并刷新" else "开启并刷新") else (if (on) "Turn OFF and reload" else "Turn ON and reload")

    /** [EN] The state line of the banner, e.g. `Ajax hook: ON`. [CN] 横幅上的状态行，如 `Ajax hook：开启`。 */
    fun stateLine(switchTitle: String, on: Boolean, language: String): String =
        if (language == "zh") "$switchTitle：${if (on) "开启" else "关闭"}" else "$switchTitle: ${if (on) "ON" else "OFF"}"

    /** [EN] The address a half of a side by side demo loads: the page in its compact form that runs by itself (`compact=1&auto=1`). [CN] 并排示例中每一半加载的地址：页面的紧凑形式，并自动运行（`compact=1&auto=1`）。 */
    fun halfUrl(url: String): String = url + (if ('?' in url) "&" else "?") + "compact=1&auto=1"

    /** [EN] The titles above the two halves of a side by side demo. [CN] 并排示例两半屏上方的标题。 */
    fun halfTitles(switchTitle: String): Pair<String, String> = "$switchTitle ON" to "$switchTitle OFF"
}
