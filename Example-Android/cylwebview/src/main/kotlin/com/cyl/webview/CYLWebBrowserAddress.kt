package com.cyl.webview

import com.cyl.search.CYLSearchURLCompletion
import java.net.URLEncoder

/**
 * [EN] What the browser loads for the text of its address field, as iOS `CYLWebBrowserViewController`: a web address is completed
 *      (`CYLSearchURLCompletion.completedURL`, https unless the host is local), anything else is a search for the text on the search
 *      engine. A text is an address when it has a scheme, or has no space and its host is `localhost`, an IP literal or has a dot
 *      (`example.com`, `10.0.2.2:8080/x`); "swift concurrency" and "kotlin" are searches. Plain text logic, no view and no network.
 * [CN] 浏览器根据地址栏文本加载什么，与 iOS `CYLWebBrowserViewController` 一致：网址会被补全（`CYLSearchURLCompletion.completedURL`，
 *      本地主机以外使用 https），其余内容在搜索引擎中搜索。带协议的文本、或不含空格且主机为 `localhost`、IP 字面量或带点号
 *      （`example.com`、`10.0.2.2:8080/x`）的文本是网址；“swift concurrency”与“kotlin”是搜索。纯文本逻辑，不涉及视图与网络。
 */
object CYLWebBrowserAddress {
    /** [EN] The default search engine: `{query}` is the encoded text. [CN] 默认搜索引擎：`{query}` 为编码后的文本。 */
    const val DEFAULT_SEARCH_ENGINE_URL_TEMPLATE = "https://www.google.com/search?q={query}"

    private val ipv4 = Regex("^[0-9]{1,3}(\\.[0-9]{1,3}){3}$")

    /** [EN] Whether `text` is a web address rather than a search term. [CN] `text` 是网址而不是搜索词。 */
    @JvmStatic
    fun isAddress(text: String): Boolean {
        val trimmed = text.trim()
        if (trimmed.isEmpty()) return false
        if (CYLSearchURLCompletion.hasScheme(trimmed)) return true
        if (trimmed.any { it.isWhitespace() }) return false
        val authority = trimmed.removePrefix("//").takeWhile { it != '/' && it != '?' && it != '#' }.substringAfterLast('@')
        val host = (if (authority.startsWith("[")) authority.substringBefore(']') + "]" else authority.substringBefore(':')).lowercase()
        return host == "localhost" || host.endsWith(".localhost") || ipv4.matches(host) || host.startsWith("[") || host.contains('.')
    }

    /** [EN] The address to load for `text`; empty for an empty text. [CN] 要加载的地址；文本为空时为空。 */
    @JvmStatic
    @JvmOverloads
    fun urlFor(text: String, searchEngineURLTemplate: String = DEFAULT_SEARCH_ENGINE_URL_TEMPLATE): String {
        val trimmed = text.trim()
        if (trimmed.isEmpty()) return ""
        if (isAddress(trimmed)) return CYLSearchURLCompletion.completedURL(trimmed)
        return searchEngineURLTemplate.replace("{query}", URLEncoder.encode(trimmed, "UTF-8"))
    }
}
