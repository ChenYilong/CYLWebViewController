package com.cyl.webview.example

import org.json.JSONArray
import org.json.JSONObject

/**
 * [EN] One switch of the Test panel (Example-Shared/catalog/cyl_webview_scenarios.json, `toggles`). [unavailable] is the reason this
 *      platform cannot serve it (its `notReady` text, or the `todo` text); null means [api] names a real call.
 * [CN] 测试面板的一个开关（Example-Shared/catalog/cyl_webview_scenarios.json 的 `toggles`）。[unavailable] 是本平台无法提供它的原因
 *      （`notReady` 或 `todo` 文字）；为 null 表示 [api] 指向一个真实的调用。
 */
class CYLExampleToggle(val id: String, val title: String, val subtitle: String, val input: String?, val api: String?, val unavailable: String?)

/** [EN] One check of a scenario: `where` is `page` (JavaScript [js]) or `native` (the app's cookie store, [host]). [CN] 场景中的一项检查：`page`（JavaScript [js]）或 `native`（App 的 cookie 存储，[host]）。 */
class CYLExampleProbe(val id: String, val where: String, val js: String?, val host: String?, val op: String, val expected: Any?)

/** [EN] One scenario: [url] loaded with exactly the [runWith] switches on. [todo] is set when it cannot run yet. [CN] 一个场景：以恰好开启 [runWith] 中的开关加载 [url]。尚不能运行时设置 [todo]。 */
class CYLExampleScenario(
    val id: String, val title: String, val url: String, val runWith: List<String>, val probes: List<CYLExampleProbe>, val todo: String?,
    // [EN] Only "Local server" scenarios: a url with {port} runs on the app's own server; [mapping] is the host to IP map of the run; [expectLoadFail] makes a failed load the pass; [notes] is the plain text shown with the result.
    // [CN] 仅“Local server”场景：带 {port} 的 url 在 App 自己的服务上运行；[mapping] 是本次运行的域名到 IP 映射；[expectLoadFail] 表示加载失败即通过；[notes] 是随结果显示的说明文字。
    val mapping: Map<String, String> = emptyMap(), val expectLoadFail: Boolean = false, val notes: String = "",
    // [EN] The switch the panel's Compare button turns off (`compareSwitch` of the file); null: the panel picks one. [CN] 面板“对比”按钮关闭的开关（文件的 `compareSwitch`）；null 表示由面板选择。
    val compareSwitch: String? = null,
    // [EN] The `fallbackToSystemDns` of a DNS case: set before the run, the value from before the run is restored after; null: the run sets true ([cylRunFallback]). [CN] DNS 用例的 `fallbackToSystemDns`：运行前设置，运行后恢复运行前的值；null 表示本次运行设为 true。
    val fallbackToSystemDns: Boolean? = null,
    // [EN] The text the expected failure has (`loadErrorContains`); null: any failure passes. [CN] 期望失败的文字（`loadErrorContains`）；null 表示任何失败都通过。
    val loadErrorContains: String? = null,
) {
    val isLocal: Boolean get() = "{port}" in url
}

/**
 * [EN] The pure part of the Test panel (no Android classes): reads the shared JSON and decides pass or fail of a probe.
 * [CN] 测试面板的纯逻辑部分（不使用 Android 类）：读取共用的 JSON，并判断一项检查通过与否。
 */
object CYLExampleScenarios {
    const val PLATFORM = "android"

    fun toggles(json: JSONObject): List<CYLExampleToggle> = json.getJSONArray("toggles").objects().map {
        val api = it.optJSONObject("api")?.optString(PLATFORM)?.takeIf { text -> text.isNotEmpty() }
        val todo = it.optString("todo").takeIf { text -> it.optString("status") == "todo" && text.isNotEmpty() }
        val reason = it.optJSONObject("notReady")?.optString(PLATFORM)?.takeIf { text -> text.isNotEmpty() }
        // [EN] A `todo` switch or one without an api for this platform is unavailable, whatever else the file says. [CN] `todo` 开关或本平台没有 api 的开关一律不可用。
        val unavailable = if (it.optString("status") == "todo" || api == null) (reason ?: todo ?: "no API on $PLATFORM") else null
        CYLExampleToggle(it.getString("id"), it.getString("title"), it.optString("subtitle"), it.optString("input").takeIf { text -> text.isNotEmpty() }, api, unavailable)
    }

    fun scenarios(json: JSONObject): List<CYLExampleScenario> = json.getJSONArray("scenarios").objects().map { scenario ->
        val probes = scenario.getJSONArray("probes").objects().map {
            val expect = it.getJSONObject("expect")
            CYLExampleProbe(it.getString("id"), it.getString("where"), it.optString("js").takeIf { text -> text.isNotEmpty() },
                it.optString("host").takeIf { text -> text.isNotEmpty() }, expect.getString("op"), expect.get("value"))
        }
        val runWith = scenario.getJSONArray("runWith").let { array -> (0 until array.length()).map { array.getString(it) } }
        val url = scenario.getString("url")
        CYLExampleScenario(scenario.getString("id"), scenario.getString("title"), if ("://" in url) url else "file:///android_asset/$url", runWith, probes,
            if (scenario.optString("status") == "todo") scenario.optString("verified", "TODO") else null,
            compareSwitch = scenario.optString("compareSwitch").takeIf { it.isNotEmpty() })
    }

    /** [EN] The URL of a `path` scenario: the path on the local server, with the token (`{token}`). [CN] `path` 场景的 URL：本地服务上的路径，并带令牌（`{token}`）。 */
    fun pathUrl(path: String) = "http://127.0.0.1:{port}" + path + (if ('?' in path) "&" else "?") + "token={token}"

    /**
     * [EN] `localServerScenarios`: `path` is read against `http://127.0.0.1:{port}`; `switches` is a map, the `true` ones are `runWith`.
     * [CN] `localServerScenarios`：`path` 相对 `http://127.0.0.1:{port}`；`switches` 是映射，值为 `true` 的是 `runWith`。
     */
    fun localScenarios(json: JSONObject): List<CYLExampleScenario> = (json.optJSONArray("localServerScenarios") ?: JSONArray()).objects().map { scenario ->
        val probes = scenario.getJSONArray("probes").objects().map {
            val expect = it.getJSONObject("expect")
            CYLExampleProbe(it.getString("id"), "page", it.getString("js"), null, expect.getString("op"), expect.get("value"))
        }
        val switches = scenario.getJSONObject("switches")
        val mapping = scenario.optJSONObject("mapping")?.let { m -> m.keys().asSequence().associateWith { m.getString(it) } }.orEmpty()
        fun text(key: String) = scenario.getJSONObject(key).let { it.getString("en") + "\n" + it.getString("cn") }
        CYLExampleScenario(scenario.getString("id"), scenario.getJSONObject("title").getString("en"),
            scenario.optString("url").ifEmpty { pathUrl(scenario.getString("path")) },
            switches.keys().asSequence().filter { switches.getBoolean(it) }.toList(), probes, null, mapping, scenario.optBoolean("expectLoadFail"),
            "Situation: ${text("situation")}\nExpect: ${text("expect")}\nProves: ${text("proves")}", scenario.optString("compareSwitch").takeIf { it.isNotEmpty() },
            loadErrorContains = scenario.optString("loadErrorContains").takeIf { it.isNotEmpty() })
    }

    /**
     * [EN] `dnsPollutionCases`: like the local ones, but `probes` may be missing (the load itself is the check) and `url` may hold `{port}` or `<real IP>`.
     * [CN] `dnsPollutionCases`：与本地场景相似，但可以没有 `probes`（加载本身就是检查），`url` 可含 `{port}` 或 `<real IP>`。
     */
    fun dnsCases(json: JSONObject): List<CYLExampleScenario> = (json.optJSONArray("dnsPollutionCases") ?: JSONArray()).objects().map { case ->
        val probes = (case.optJSONArray("probes") ?: JSONArray()).objects().map {
            val expect = it.getJSONObject("expect")
            CYLExampleProbe(it.getString("id"), "page", it.getString("js"), null, expect.getString("op"), expect.get("value"))
        }
        val switches = case.getJSONObject("switches")
        val mapping = case.optJSONObject("mapping")?.let { m -> m.keys().asSequence().associateWith { m.getString(it) } }.orEmpty()
        CYLExampleScenario(case.getString("id"), case.getJSONObject("title").getString("en"), case.getString("url"),
            switches.keys().asSequence().filter { switches.getBoolean(it) }.toList(), probes, null, mapping, case.optBoolean("expectLoadFail"), "",
            case.optString("compareSwitch").takeIf { it.isNotEmpty() }, if (case.has("fallbackToSystemDns")) case.getBoolean("fallbackToSystemDns") else null,
            case.optString("loadErrorContains").takeIf { it.isNotEmpty() })
    }

    /**
     * [EN] Whether a probe passes. [rawActual] is what `evaluateJavascript` returns (JSON text: `"text"`, `true`, `88`, `null`).
     *      Operators: equals, contains, greaterThan, containsAll (every expected entry is one of the actual array's entries, or of the
     *      actual text split at commas).
     * [CN] 一项检查是否通过。[rawActual] 是 `evaluateJavascript` 的返回值（JSON 文本：`"text"`、`true`、`88`、`null`）。
     *      运算符：equals、contains、greaterThan、containsAll（期望的每一项都在实际数组中，或在按逗号拆分的实际文本中）。
     */
    fun passes(op: String, expected: Any?, rawActual: String?): Boolean {
        val actual = decode(rawActual)
        return when (op) {
            "equals" -> text(actual) == text(expected)
            "contains" -> text(actual).contains(text(expected))
            "greaterThan" -> (text(actual).toDoubleOrNull() ?: return false) > (text(expected).toDoubleOrNull() ?: return false)
            "containsAll" -> {
                val have = if (actual is JSONArray) actual.items().map(::text) else text(actual).split(",").map { it.trim() }
                (expected as? JSONArray)?.items()?.map(::text)?.all { it in have } ?: false
            }
            else -> false
        }
    }

    /**
     * [EN] Parses `host=ip` pairs separated by commas; null when a pair is malformed. Empty text is no mapping. [CN] 解析以逗号分隔的 `host=ip`；格式错误返回 null；空文本表示没有映射。
     */
    fun hostMappings(text: String?): Map<String, String>? {
        val pairs = text.orEmpty().split(",").map { it.trim() }.filter { it.isNotEmpty() }
        val result = LinkedHashMap<String, String>()
        for (pair in pairs) {
            val host = pair.substringBefore("=", "").trim()
            val ip = pair.substringAfter("=", "").trim()
            if (host.isEmpty() || ip.isEmpty()) return null
            result[host] = ip
        }
        return result
    }

    private fun decode(raw: String?): Any? = try { JSONArray("[" + (raw ?: "null") + "]").get(0) } catch (e: Exception) { raw }

    private fun text(value: Any?): String = when {
        value == null || value == JSONObject.NULL -> "null"
        value is Number && value.toDouble() == Math.floor(value.toDouble()) && !value.toDouble().isInfinite() -> value.toLong().toString()
        else -> value.toString()
    }

    private fun JSONArray.objects(): List<JSONObject> = (0 until length()).map { getJSONObject(it) }
    private fun JSONArray.items(): List<Any?> = (0 until length()).map { get(it) }
}
