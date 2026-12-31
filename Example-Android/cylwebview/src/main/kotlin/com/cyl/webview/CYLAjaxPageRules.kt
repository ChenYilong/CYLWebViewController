package com.cyl.webview

import org.json.JSONArray
import org.json.JSONObject

// [EN] Whether the Ajax hook works for a frame at [address] (its origin, or a file: page's address), as on iOS: inside
//      `included` and not inside `excluded`. The same matching runs in CYLJSBridgeAjaxHookTail.js.
// [CN] [address]（frame 的源，或 file: 页面的地址）处的 frame 是否使用 Ajax hook，与 iOS 一致：在 `included` 之内且不在
//      `excluded` 之内。CYLJSBridgeAjaxHookTail.js 中执行相同的匹配。
internal fun cylAjaxHookApplies(included: Set<String>, excluded: Set<String>, address: String?): Boolean =
    CYLJSBridgeOriginRules.matches(included, address) && !(excluded.isNotEmpty() && CYLJSBridgeOriginRules.matches(excluded, address))

// [EN] What goes in front of the Ajax hook script; nothing for the default rules. [CN] 放在 Ajax hook 脚本前面的内容；默认规则时为空。
internal fun cylAjaxPageRulesScript(included: Set<String>, excluded: Set<String>): String {
    if (included.contains("*") && excluded.isEmpty()) return ""
    val rules = JSONObject().put("included", JSONArray(included.toList())).put("excluded", JSONArray(excluded.toList()))
    return "window.__CYLAjaxPageRules=$rules;\n"
}
