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
 *      request by `id`.
 * [CN] 原生 `ajax` 模块：开启 [CYLJSBridgeConfig.enableAjaxHook] 后，页面的 `XMLHttpRequest`（以及 hook 基于它实现的
 *      `fetch`）由原生代码发送。移植自 iOS 的 `CYLJSBridgeModuleXMLHttpRequestDispatcher`；JavaScript 侧为
 *      `TS/src/hook/CYLJSBridgeAjaxHook.ts`。方法：`create`、`open`、`setRequestHeader`、`overrideMimeType`、`send`、
 *      `abort`；每条消息用 `id` 指明请求。
 *
 *      The origin of a request is the one the web view reports for the calling frame; `href` of the message only resolves
 *      relative addresses. A call without a reported origin counts as an opaque origin, and only the origin that opened a
 *      request continues it. `file:` pages keep same-origin access. A sync call reports the frame's address, so a
 *      sandboxed frame counts there as the origin of its address.
 *      请求的源是 WebView 报告的调用 frame 的源；消息中的 `href` 只用于解析相对地址。未报告源的调用按不透明源处理，
 *      且只有打开请求的源能继续该请求。`file:` 页面保持同源访问。同步调用报告的是 frame 的地址，因此沙箱 frame 在此按其地址的源计算。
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
) : CYLJSBridgeModule, CYLJSBridgeXMLHttpRequest.Environment {
    private val requests = ConcurrentHashMap<String, CYLJSBridgeXMLHttpRequest>()

    override val moduleName = "ajax"

    // [EN] A synchronous XMLHttpRequest waits for the network: never on the main thread. Its own pool, so a bounded
    //      [networkExecutor] cannot deadlock with it.
    // [CN] 同步 XMLHttpRequest 要等待网络：不在主线程执行。使用独立线程池，避免与有界的 [networkExecutor] 互相等待。
    override val syncCallExecutor: Executor = Executors.newCachedThreadPool { runnable ->
        Thread(runnable, "CYLJSBridgeAjaxSync").apply { isDaemon = true }
    }

    override val methods: Map<String, CYLJSBridgeMethod> = mapOf(
        "create" to CYLJSBridgeCallerMethod { params, _, caller -> request(params, caller, create = true) },
        "open" to CYLJSBridgeCallerMethod { params, _, caller ->
            val url = params?.string("url")
            val href = params?.string("href")
            request(params, caller, create = true)?.open(
                params?.string("method"),
                absoluteUrl(url, href),
                params?.string("useragent"),
                params?.string("referer"),
                params?.opt("async") != false,
                caller,
                params?.optBoolean("withCredentials", false) == true,
            )
        },
        "setRequestHeader" to CYLJSBridgeCallerMethod { params, _, caller ->
            val name = params?.string("headerName")
            if (name != null) request(params, caller)?.setRequestHeader(name, params.opt("headerValue")?.takeIf { it != JSONObject.NULL }?.toString() ?: "")
        },
        "overrideMimeType" to CYLJSBridgeCallerMethod { params, _, caller ->
            params?.string("mimetype")?.let { request(params, caller)?.overrideMimeType(it) }
        },
        "send" to CYLJSBridgeCallerMethod { params, callback, caller -> request(params, caller)?.send(params, callback) },
        "abort" to CYLJSBridgeCallerMethod { params, _, caller -> request(params, caller)?.abort() },
    )

    /**
     * [EN] A new page: its requests are over, and the ids start again. No message of an old request reaches the new
     *      page, which may use the same ids.
     * [CN] 新页面：旧页面的请求全部结束，id 重新开始。旧请求的消息不会到达可能使用相同 id 的新页面。
     */
    fun cancelAll() {
        val current = ArrayList(requests.values)
        requests.clear()
        current.forEach { it.cancel() }
    }

    override fun sendProperties(properties: JSONObject) {
        // [EN] A string, not an object: the page passes it on to its iframes with `postMessage`.
        // [CN] 传字符串而不是对象：页面会用 `postMessage` 把它转发给 iframe。
        evaluateJavaScript("window._CYLJSBridgeXHR&&window._CYLJSBridgeXHR.setProperties(" + JSONObject.quote(properties.toString()) + ")")
    }

    override fun requestFinished(request: CYLJSBridgeXMLHttpRequest) {
        val id = key(request.objectId) ?: return
        if (requests.values.remove(request)) {
            evaluateJavaScript("window._CYLJSBridgeXHR&&window._CYLJSBridgeXHR.deleteObject(" + JSONObject.quote(id) + ")")
        }
    }

    // [EN] Requests are kept by calling origin and id: the same id from another origin is another request.
    // [CN] 请求按调用源与 id 保存：其他源的相同 id 是另一个请求。
    private fun request(params: JSONObject?, caller: String?, create: Boolean = false): CYLJSBridgeXMLHttpRequest? {
        val id = params?.opt("id")?.takeIf { it != JSONObject.NULL } ?: return null
        val key = CYLJSBridgeXMLHttpRequest.callerKey(caller) + " " + (key(id) ?: return null)
        requests[key]?.let { return it }
        if (!create) return null
        return CYLJSBridgeXMLHttpRequest(id, this).also { requests[key] = it }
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
            val spec = url.trim()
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
