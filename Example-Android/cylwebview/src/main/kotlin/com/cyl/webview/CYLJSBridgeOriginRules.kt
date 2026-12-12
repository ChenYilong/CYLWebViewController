package com.cyl.webview

/**
 * [EN] Matches a URL against origin rules written as `androidx.webkit` writes them: `"*"` (everything),
 *      `"https://example.com"`, `"https://example.com:8443"`, a host that starts with a star and a dot for subdomains
 *      (the star stands for one or more labels, so `example.com` itself is not matched; the rule is not spelled out here
 *      because a slash followed by a star would open a nested Kotlin comment), or a scheme alone for schemes without a
 *      host, `"file://"`. A rule without a port means the default port
 *      of its scheme. The WebView applies the rules itself to the message listener and the document-start script; this
 *      class applies the same rules where the WebView does not: the sync calls that arrive through `onJsPrompt`.
 *      It has no Android class in it, so it is tested on the JVM.
 * [CN] 按 `androidx.webkit` 的写法匹配来源规则：`"*"`（全部）、`"https://example.com"`、带端口、主机以“星号加点”开头表示子域名
 *      （不含 `example.com` 本身；此处不写出该规则，因为“斜杠加星号”会开启嵌套的 Kotlin 注释），或无主机的协议，如 `"file://"`。规则未写端口时为该协议的默认端口。
 *      消息监听与文档开始脚本由 WebView 自行应用规则；本类把同样的规则用于 WebView 不处理的地方：经 `onJsPrompt` 到达的同步调用。
 *      不依赖任何 Android 类，可在 JVM 上测试。
 */
object CYLJSBridgeOriginRules {
    private class Origin(val scheme: String, val host: String, val port: Int)

    @JvmStatic
    fun matches(rules: Set<String>, url: String?): Boolean {
        if (rules.contains("*")) return true
        val origin = parse(url ?: return false) ?: return false
        return rules.any { rule -> matchesRule(rule, origin) }
    }

    private fun matchesRule(rule: String, origin: Origin): Boolean {
        val pattern = parse(rule) ?: return false
        if (pattern.scheme != origin.scheme) return false
        // [EN] A scheme alone: every URL of that scheme. For `"file://"` that includes every HTML file the app ever downloads or
        //      caches, not only the bundled pages: serve bundled pages through `WebViewAssetLoader` (`https://appassets.androidplatform.net`)
        //      and name that origin (or an exact path-less host) instead.
        // [CN] 只有协议：该协议的所有 URL。对 `"file://"` 而言包括应用下载或缓存的任何 HTML 文件，而不只是内置页面：
        //      请通过 `WebViewAssetLoader`（`https://appassets.androidplatform.net`）提供内置页面，并指定该来源。
        if (pattern.host.isEmpty()) return true
        if (pattern.port != origin.port) return false
        return if (pattern.host.startsWith("*.")) {
            origin.host.endsWith(pattern.host.substring(1)) && origin.host.length > pattern.host.length - 1
        } else {
            pattern.host == origin.host
        }
    }

    /** [EN] Scheme, host and port of a URL or of a rule; null without `://`. [CN] URL 或规则的协议、主机与端口；不含 `://` 时为 null。 */
    private fun parse(text: String): Origin? {
        val separator = text.indexOf("://")
        if (separator <= 0) return null
        val scheme = text.substring(0, separator).lowercase()
        var authority = text.substring(separator + 3)
        val end = authority.indexOfFirst { it == '/' || it == '?' || it == '#' }
        if (end >= 0) authority = authority.substring(0, end)
        authority = authority.substringAfterLast('@')
        var host = authority
        var port = defaultPort(scheme)
        // [EN] An IPv6 host is in brackets and has colons of its own. [CN] IPv6 主机写在方括号内，自身含冒号。
        val portColon = if (authority.startsWith("[")) authority.indexOf("]:").let { if (it < 0) -1 else it + 1 } else authority.lastIndexOf(':')
        if (portColon >= 0) {
            host = authority.substring(0, portColon)
            port = authority.substring(portColon + 1).toIntOrNull() ?: return null
        }
        return Origin(scheme, host.lowercase(), port)
    }

    private fun defaultPort(scheme: String): Int = when (scheme) {
        "http", "ws" -> 80
        "https", "wss" -> 443
        else -> -1
    }
}
