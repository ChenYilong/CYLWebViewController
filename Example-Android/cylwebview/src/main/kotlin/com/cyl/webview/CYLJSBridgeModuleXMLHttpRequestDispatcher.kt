package com.cyl.webview

import org.json.JSONObject
import java.net.URL
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executor
import java.util.concurrent.Executors

/**
 * [EN] The native `ajax` module: with [CYLJSBridgeConfig.enableAjaxHook] the page's `XMLHttpRequest` (and `fetch`,
 *      which the hook builds on it) is sent by native code. Port of the iOS
 *      `CYLJSBridgeModuleXMLHttpRequestDispatcher`; the JavaScript side is `TS/src/hook/CYLJSBridgeAjaxHook.ts`.
 *      Methods: `create`, `open`, `setRequestHeader`, `overrideMimeType`, `send`, `abort`; every message names its
 *      request by `id`. HTTP/2 stays out of this module: it takes the
 *      `HttpURLConnection` of [connectionFactory] and adds no protocol of its own (Android's own one speaks HTTP/1.1).
 * [CN] 原生 `ajax` 模块：开启 [CYLJSBridgeConfig.enableAjaxHook] 后，页面的 `XMLHttpRequest`（以及 hook 基于它实现的
 *      `fetch`）由原生代码发送。移植自 iOS 的 `CYLJSBridgeModuleXMLHttpRequestDispatcher`；JavaScript 侧为
 *      `TS/src/hook/CYLJSBridgeAjaxHook.ts`。方法：`create`、`open`、`setRequestHeader`、`overrideMimeType`、`send`、
 *      `abort`；每条消息用 `id` 指明请求。本模块不包含 HTTP/2：使用 [connectionFactory] 返回的 `HttpURLConnection`，
 *      不自行实现协议（Android 自带的实现使用 HTTP/1.1）。
 *
 *      The origin of a request is the one the web view reports for the calling frame; `href` of the message only resolves
 *      relative addresses. A page's call without a reported origin counts as an opaque origin, and only the origin that opened a
 *      request continues it within its frame (by `window.prompt` only `send` is accepted,
 *      for the newest synchronous request with that id). Calls of the app (`dispatchCall`)
 *      keep same-origin access. Of the page's headers, those a browser forbids to scripts are dropped. `file:` pages keep same-origin access. A sync call reports the frame's address, so a
 *      sandboxed frame counts there as the origin of its address.
 *      请求的源是 WebView 报告的调用 frame 的源；消息中的 `href` 只用于解析相对地址。页面中未报告源的调用按不透明源处理，
 *      且只有打开请求的源能继续该请求（且限于同一 frame；经 `window.prompt` 只接受 `send`，取该 id 的最新同步请求）。App 的调用（`dispatchCall`）保持同源访问。页面请求头中
 *      浏览器禁止脚本设置的会被丢弃。`file:` 页面保持同源访问。同步调用报告的是 frame 的地址，因此沙箱 frame 在此按其地址的源计算。
 *
 * @param evaluateJavaScript [EN] runs a script in the page, on any thread. [CN] 在页面中执行脚本，可在任意线程调用。
 * @param connectionFactory [EN] opens the connection of every hop and of each OPTIONS preflight; the entry point for HTTPDNS
 *   ([CYLJSBridgeAjaxConnectionFactory]). [CN] 为每一跳与每次 OPTIONS 预检打开连接；HTTPDNS 的接入点（[CYLJSBridgeAjaxConnectionFactory]）。
 */
class CYLJSBridgeModuleXMLHttpRequestDispatcher @JvmOverloads constructor(
    private val evaluateJavaScript: (String) -> Unit,
    override val cookieStore: CYLJSBridgeAjaxCookieStore,
    override val base64Decoder: CYLJSBridgeBase64Decoder,
    override val networkExecutor: Executor = Executors.newCachedThreadPool { runnable ->
        Thread(runnable, "CYLJSBridgeAjax").apply { isDaemon = true }
    },
    override val connectionFactory: CYLJSBridgeAjaxConnectionFactory = CYLJSBridgeAjaxConnectionFactory.Default,
    override val eventExecutor: Executor = Executor { it.run() },
    // [EN] The page the web view shows, for `pageSwitchedHook`; read on [eventExecutor]. [CN] WebView 显示的页面，用于 `pageSwitchedHook`；在 [eventExecutor] 上读取。
    private val pageAddress: () -> String? = { null },
) : CYLJSBridgeModule, CYLJSBridgeXMLHttpRequest.Environment {
    private val requests = ConcurrentHashMap<Key, CYLJSBridgeXMLHttpRequest>()

    override val moduleName = "ajax"

    /** [EN] Set from `CYLJSBridgeConfig.ajaxSameSiteHosts`. [CN] 由 `CYLJSBridgeConfig.ajaxSameSiteHosts` 设置。 */
    override var sameSiteHosts: Set<String> = emptySet()

    /** [EN] Set from `CYLJSBridgeConfig.ajaxMaxResponseBytes`. [CN] 由 `CYLJSBridgeConfig.ajaxMaxResponseBytes` 设置。 */
    override var maxResponseBytes: Long = super<CYLJSBridgeXMLHttpRequest.Environment>.maxResponseBytes

    // [EN] A synchronous XMLHttpRequest waits for the network: never on the main thread. Its own pool, so a bounded
    //      [networkExecutor] cannot deadlock with it.
    // [CN] 同步 XMLHttpRequest 要等待网络：不在主线程执行。使用独立线程池，避免与有界的 [networkExecutor] 互相等待。
    override val syncCallExecutor: Executor = Executors.newCachedThreadPool { runnable ->
        Thread(runnable, "CYLJSBridgeAjaxSync").apply { isDaemon = true }
    }

    override val methods: Map<String, CYLJSBridgeMethod> = mapOf(
        "create" to CYLJSBridgeCallerMethod { params, _, caller, sync, reply -> if (!sync) request(params, caller, reply, create = true) },
        "open" to CYLJSBridgeCallerMethod open@{ params, _, caller, sync, reply ->
            if (sync) return@open
            val url = params?.string("url")
            val href = params?.string("href")
            val target = request(params, caller, reply, create = true)
            // [EN] The page rules, by the frame's address: what the script does is not asked. The app's calls (no caller) pass.
            // [CN] 页面规则按 frame 地址决定，不以脚本行为为准。App 的调用（无 caller）不受限。
            if (caller != null && !pageRulesAllow(caller)) {
                if (params?.opt("async") == false) params.opt("id")?.let { key(it) }?.let { refusedSynchronous.add(it) }
                target?.refuse(caller, reply, absoluteUrl(url, href))
                return@open
            }
            val method = params?.string("method")
            val absolute = absoluteUrl(url, href)
            val userAgent = params?.string("useragent")
            val referer = params?.string("referer")
            val async = params?.opt("async") != false
            val withCredentials = params?.optBoolean("withCredentials", false) == true
            if (caller == null) target?.open(method, absolute, userAgent, referer, async, null, withCredentials)
            else target?.openFromPage(method, absolute, userAgent, referer, async, caller, withCredentials, reply)
            target?.isKeepalive = params?.opt("keepalive") == true
        },
        "setRequestHeader" to CYLJSBridgeCallerMethod header@{ params, _, caller, sync, reply ->
            if (sync) return@header
            val name = params?.string("headerName")
            if (name != null) {
                val value = CYLJSBridgeXMLHttpRequest.headerValue(params.opt("headerValue")?.takeIf { it != JSONObject.NULL }?.toString() ?: "")
                if (caller == null || !CYLJSBridgeXMLHttpRequest.isForbiddenHeader(name, value)) request(params, caller, reply)?.setRequestHeader(name, value)
            }
        },
        "overrideMimeType" to CYLJSBridgeCallerMethod { params, _, caller, sync, reply ->
            if (!sync) params?.string("mimetype")?.let { request(params, caller, reply)?.overrideMimeType(it) }
        },
        "send" to CYLJSBridgeCallerMethod { params, callback, caller, sync, reply ->
            val request = if (sync) takeSynchronousRequest(params) else request(params, caller, reply)
            if (request != null) request.send(params, callback, waits = sync)
            // [EN] The `send` of a refused synchronous request: the page waits inside `prompt()` and is told. [CN] 被拒绝的同步请求的 `send`：页面阻塞在 `prompt()` 中，须告知它。
            else if (sync) key(params?.opt("id"))?.takeIf { refusedSynchronous.remove(it) }?.let { id ->
                callback?.invoke(JSONObject().put("id", id).put("readyState", 4).put("status", 0)
                    .put("statusText", "blocked: the Ajax hook is off for this page").put("ajaxType", 1).put("errorType", "error"))
            }
        },
        // [EN] The page switched its own hook (`enableAjaxHook(0 / 1)`): nothing changes here, the app is told. [CN] 页面切换了自己的 hook：原生端无需改变，只告知 App。
        "setAjaxHookEnabled" to CYLJSBridgeCallerMethod switch@{ params, callback, caller, sync, _ ->
            if (sync) return@switch
            val accepted = caller != null && pageRulesAllow(caller)
            val value = params?.opt("enable")
            val enabled = accepted && (value == true || (value as? Number)?.toInt() == 1)
            val handler = CYLJSBridgeConfig.ajaxHookEventHandler
            if (accepted && handler != null) eventExecutor.execute {
                runCatching { handler("pageSwitchedHook", mapOf("enabled" to enabled, "url" to CYLJSBridgeXMLHttpRequest.loggable(pageAddress().orEmpty()))) }
            }
            callback?.invoke(JSONObject().put("enabled", enabled))
        },
        "abort" to CYLJSBridgeCallerMethod abort@{ params, _, caller, sync, reply ->
            if (sync) return@abort
            val target = request(params, caller, reply)
            if (params?.opt("timedOut") == true) target?.timeOut() else target?.abort()
        },
    )

    /**
     * [EN] A new page: its requests are over, and the ids start again. No message of an old request reaches the new
     *      page, which may use the same ids.
     * [CN] 新页面：旧页面的请求全部结束，id 重新开始。旧请求的消息不会到达可能使用相同 id 的新页面。
     *      [EN] Keepalive requests of pages that were already left are not ended.
     *      [CN] 已离开页面的 keepalive 请求不会被结束。
     */
    fun cancelAll() {
        forgetOldPageRules()
        refusedSynchronous.clear()
        val current = ArrayList(requests.values)
        requests.clear()
        current.forEach { it.cancel() }
    }

    // [EN] A page was left: as [cancelAll], but keepalive requests that were sent go on.
    // [CN] 页面已离开：同 [cancelAll]，但已发送的 keepalive 请求继续执行。
    internal fun cancelForNewPage() {
        forgetOldPageRules()
        refusedSynchronous.clear()
        val current = ArrayList(requests.values)
        requests.clear()
        current.forEach { it.leavePage() }
    }

    // [EN] Every page rule set in force since the page started: its script has the one of then, a new iframe the newest.
    // [CN] 页面开始以来生效过的每一套页面规则：页面脚本带当时的规则，新的 iframe 带最新的。
    private val rulesSincePageStart = linkedSetOf(presentPageRules())

    private fun presentPageRules() = CYLJSBridgeConfig.ajaxHookIncludedPageRules to CYLJSBridgeConfig.ajaxHookExcludedPageRules

    internal fun pageRulesChanged() {
        rulesSincePageStart.add(presentPageRules())
    }

    private fun forgetOldPageRules() {
        rulesSincePageStart.clear()
        rulesSincePageStart.add(presentPageRules())
    }

    private fun pageRulesAllow(caller: String): Boolean {
        pageRulesChanged()
        return rulesSincePageStart.any { (included, excluded) -> cylAjaxHookApplies(included, excluded, caller) }
    }

    // [EN] The ids of refused synchronous requests whose `send` has not arrived. [CN] 被拒绝且 `send` 尚未到达的同步请求 id。
    private val refusedSynchronous = java.util.Collections.newSetFromMap(java.util.concurrent.ConcurrentHashMap<String, Boolean>())

    override fun sendProperties(properties: JSONObject) {
        // [EN] A string, not an object: the page passes it on to its iframes with `postMessage`.
        // [CN] 传字符串而不是对象：页面会用 `postMessage` 把它转发给 iframe。
        evaluateJavaScript("window._CYLJSBridgeXHR&&window._CYLJSBridgeXHR.setProperties(" + JSONObject.quote(properties.toString()) + ")")
    }

    override fun requestFinished(request: CYLJSBridgeXMLHttpRequest) {
        val id = key(request.objectId) ?: return
        // [EN] A directly answered frame forgets the request itself; this script would reach the top page, whose request
        //      can have the same id. [CN] 直接应答的 frame 自行清除请求；此脚本会到达顶层页面，而它的请求可能用相同 id。
        if (requests.values.remove(request) && !request.isAnsweredDirectly) {
            evaluateJavaScript("window._CYLJSBridgeXHR&&window._CYLJSBridgeXHR.deleteObject(" + JSONObject.quote(id) + ")")
        }
    }

    // [EN] A synchronous `send` comes by prompt, which tells nothing sure about the frame: it takes the newest synchronous
    //      request with this id that a page opened by message, once. The request keeps the origin of its `open`.
    // [CN] 同步 `send` 经 prompt 到达，prompt 无法可靠说明 frame：取页面以消息打开的、该 id 的最新同步请求，且只取一次。
    //      请求沿用其 `open` 时的源。
    private fun takeSynchronousRequest(params: JSONObject?): CYLJSBridgeXMLHttpRequest? {
        val id = key(params?.opt("id")) ?: return null
        val newest = requests.entries.filter { it.key.id == id && !it.value.isAsynchronous && it.value.openedByPage > 0 && !it.value.sentByPrompt.get() }
            .maxByOrNull { it.value.openedByPage } ?: return null
        return newest.value.takeIf { it.sentByPrompt.compareAndSet(false, true) }
    }

    // [EN] Requests are kept by calling origin, frame and id: the same id from elsewhere is another request.
    // [CN] 请求按调用源、frame 与 id 保存：别处的相同 id 是另一个请求。
    private data class Key(val origin: String, val frame: Any?, val id: String)

    private fun request(params: JSONObject?, caller: String?, frame: Any?, create: Boolean = false): CYLJSBridgeXMLHttpRequest? {
        val value = params?.opt("id")?.takeIf { it != JSONObject.NULL } ?: return null
        val key = Key(if (caller == null) "app" else CYLJSBridgeXMLHttpRequest.callerKey(caller), frame, key(value) ?: return null)
        requests[key]?.let { return it }
        if (!create) return null
        return CYLJSBridgeXMLHttpRequest(value, this).also { requests[key] = it }
    }

    private fun key(id: Any?): String? = id?.takeIf { it != JSONObject.NULL }?.toString()

    companion object {
        // [EN] A string of the message; null for a missing key and for JSON null.
        // [CN] 消息中的字符串；key 不存在或为 JSON null 时返回 null。
        private fun JSONObject.string(name: String): String? = if (isNull(name)) null else optString(name)

        /**
         * [EN] The URL the page gave to `open`, made absolute against the page's own URL as a browser does.
         * [CN] 页面传给 `open` 的 URL，按浏览器的规则相对于页面自身的 URL 转为绝对地址。
         */
        @JvmStatic
        fun absoluteUrl(url: String?, href: String?): String? {
            if (url == null) return href
            if (href == null) return url
            // [EN] `java.net.URL` rather than `URI`: it takes `|`, braces and a lone `%`, which browsers accept. A query or fragment alone keeps the file
            //      name of the page. [CN] 用 `java.net.URL` 而非 `URI`：它接受浏览器允许的 `|`、花括号与单独的 `%`。只有查询或片段时保留页面的文件名。
            val spec = CYLJSBridgeXMLHttpRequest.cleanUrl(url)
            return try {
                when {
                    spec.isEmpty() -> href.substringBefore('#')
                    spec.startsWith("?") -> URL(href.substringBefore('#').substringBefore('?') + spec).toString()
                    spec.startsWith("#") -> URL(href.substringBefore('#') + spec).toString()
                    else -> URL(URL(href), spec).toString()
                }
            } catch (e: Exception) {
                url
            }
        }
    }
}
