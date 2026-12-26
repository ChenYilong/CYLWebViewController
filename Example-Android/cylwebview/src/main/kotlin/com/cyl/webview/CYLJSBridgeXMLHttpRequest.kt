package com.cyl.webview

import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.net.IDN
import java.net.HttpURLConnection
import java.net.ProtocolException
import java.net.SocketTimeoutException
import java.net.URL
import java.nio.charset.Charset
import java.util.Locale
import java.util.concurrent.Executor
import java.util.concurrent.FutureTask
import java.util.concurrent.TimeUnit

/**
 * [EN] Opens the `HttpURLConnection` of a request the native `ajax` module sends. The place for an app's own name
 *      lookup (HTTPDNS): open the connection to the address the app resolved and set the `Host` header, or open it
 *      through a proxy or the app's own HTTP stack. The module still sets the method, the headers, the cookies and the
 *      body, follows redirects itself (so [open] is called once per hop, with the URL of that hop, and once more for each OPTIONS preflight of a non-simple cross-origin request) and saves cookies
 *      under the URL the page asked for, not under the one the factory connected to. Called on a worker thread.
 *      Null means "not an HTTP URL": the request ends with an error. For `https` to an IP address the app also has to
 *      give the connection a host name verifier and an SNI socket factory for the real host; the module does not.
 * [CN] 为原生 `ajax` 模块发送的请求打开 `HttpURLConnection`。这是接入 App 自有域名解析（HTTPDNS）的位置：连接到 App 解析出的地址并设置
 *      `Host` 请求头，或经由代理 / App 自己的 HTTP 栈打开。方法、请求头、Cookie 与 body 仍由模块设置；重定向由模块自己跟随
 *      （因此每一跳调用一次 [open]，参数为该跳的 URL；非简单跨源请求的每次 OPTIONS 预检还会再调用一次）；Cookie 按页面请求的 URL 保存，而不是按工厂实际连接的地址。在工作线程调用。
 *      返回 null 表示“不是 HTTP URL”：请求以错误结束。对 IP 地址发起 `https` 时，App 还需为连接设置针对真实主机的主机名校验与 SNI
 *      socket 工厂；模块不做这一步。
 */
fun interface CYLJSBridgeAjaxConnectionFactory {
    fun open(url: String): HttpURLConnection?

    companion object {
        /** [EN] `URL(url).openConnection()`, through the local proxy with `CYLWebViewHttpDns.proxiesAjax`. [CN] 即 `URL(url).openConnection()`；开启 `CYLWebViewHttpDns.proxiesAjax` 时经由本地代理。 */
        @JvmField
        val Default = CYLJSBridgeAjaxConnectionFactory { url ->
            val proxy = CYLWebViewHttpDns.ajaxProxy(url)
            (if (proxy == null) URL(url).openConnection() else URL(url).openConnection(proxy)) as? HttpURLConnection
        }
    }
}

/**
 * [EN] One XMLHttpRequest of the page, sent by native code (`HttpURLConnection`). Port of the iOS
 *      `CYLJSBridgeXMLHttpRequest`; the messages are the same on both platforms (docs/AjaxHook.md):
 *      every state goes to the page as `{id, readyState, status, statusText, ajaxType: 1}`, with `headers` from
 *      HEADERS_RECEIVED on, `responseText` at DONE, and `errorType` (`error`, `timeout`, `abort`) for a failure.
 * [CN] 页面的一个 XMLHttpRequest，由原生代码（`HttpURLConnection`）发送。移植自 iOS 的 `CYLJSBridgeXMLHttpRequest`；
 *      两个平台的消息相同（docs/AjaxHook.md）：每个状态以 `{id, readyState, status, statusText, ajaxType: 1}` 发给页面，
 *      HEADERS_RECEIVED 起带 `headers`，DONE 时带 `responseText`，失败时带 `errorType`（`error`、`timeout`、`abort`）。
 */
class CYLJSBridgeXMLHttpRequest(
    val objectId: Any?,
    private val environment: Environment,
) {
    /**
     * [EN] What a request needs from its owner, the `ajax` module.
     * [CN] 请求对其所有者（`ajax` 模块）的依赖。
     */
    interface Environment {
        /** [EN] Network work runs here, never on the main thread. [CN] 网络操作在此执行，不在主线程。 */
        val networkExecutor: Executor
        val cookieStore: CYLJSBridgeAjaxCookieStore
        val base64Decoder: CYLJSBridgeBase64Decoder

        /**
         * [EN] Opens the connection of every hop (the first URL and each redirect) and of each OPTIONS preflight. The default is `URL.openConnection`.
         * [CN] 为每一跳（首个 URL 与每次重定向）及每次 OPTIONS 预检打开连接。默认即 `URL.openConnection`。
         */
        val connectionFactory: CYLJSBridgeAjaxConnectionFactory get() = CYLJSBridgeAjaxConnectionFactory.Default

        /**
         * [EN] The largest answer body passed to the page; a longer one ends the request with status 0. It is held several
         *      times while it travels (bytes, text, JSON, script), so the default is a sixteenth of the app's largest heap.
         * [CN] 传给页面的应答 body 上限；超过则以状态 0 结束请求。传递途中它会同时存在多份（字节、文本、JSON、脚本），
         *      因此默认值为应用最大堆内存的十六分之一。
         */
        val maxResponseBytes: Long get() = Runtime.getRuntime().maxMemory() / 16

        /** [EN] Hosts that count as one site for cookies; both the page's and the target must be listed. [CN] 视为同一站点的主机；页面与目标主机都须在列表中。 */
        val sameSiteHosts: Set<String> get() = emptySet()

        /** [EN] Where the app's `ajaxHookEventHandler` is called: the main thread. [CN] 调用 App 的 `ajaxHookEventHandler` 之处：主线程。 */
        val eventExecutor: Executor get() = Executor { it.run() }

        /** [EN] Sends one state to the page (`window._CYLJSBridgeXHR.setProperties`). [CN] 把一个状态发给页面。 */
        fun sendProperties(properties: JSONObject)

        /** [EN] The request is over, with a result or a failure. [CN] 请求已结束（成功或失败）。 */
        fun requestFinished(request: CYLJSBridgeXMLHttpRequest)
    }

    // [EN] Bytes of the last answer body, for `requestFinished`. [CN] 最近一次应答 body 的字节数，供 `requestFinished` 使用。
    @Volatile
    private var responseBytes = 0L
    // [EN] The address of the hop being sent, and what went wrong in words for the app. [CN] 当前发送这一跳的地址，以及给 App 看的失败原因。
    @Volatile
    private var finalUrl = ""
    @Volatile
    private var failure: String? = null
    private var method: String? = null
    private var url: String? = null
    private var async = true
    private val headers = LinkedHashMap<String, String>()
    private var responseCharset: String? = null
    private var pageOrigin: String? = null
    // [EN] The page's origin as an `Origin` header (no default port). [CN] 作为 `Origin` 请求头的页面源（不写默认端口）。
    private var originHeader: String? = null
    private var withCredentials = false
    // [EN] Where the script may pass the answers on; null for a call of the app. [CN] 脚本可把应答转给哪个源；App 的调用为 null。
    private var frameOrigin: String? = null
    private var refererFromPage = false
    private var pageReferer: String? = null
    // [EN] Sends to the frame that opened the request; null: through the top page. [CN] 发给打开请求的 frame；null：经顶层页面转发。
    private var reply: ((String) -> Unit)? = null

    // [EN] A synchronous request is sent once; it stays listed so a new page can end it. [CN] 同步请求只发送一次；仍保留在列表中，新页面可结束它。
    internal val sentByPrompt = java.util.concurrent.atomic.AtomicBoolean()

    internal val isAnsweredDirectly: Boolean @Synchronized get() = reply != null

    internal val isAsynchronous: Boolean @Synchronized get() = async

    // [EN] The order in which pages opened requests; 0: not opened by a page. [CN] 页面打开请求的先后次序；0：并非页面打开。
    internal var openedByPage = 0L
        @Synchronized get
        private set

    /**
     * [EN] [open] for a page: its `Referer` value is only a candidate ([refererFor]).
     * [CN] 页面调用的 [open]：页面给出的 `Referer` 只是候选值（[refererFor]）。
     */
    @Synchronized
    internal fun openFromPage(method: String?, url: String?, userAgent: String?, referer: String?, async: Boolean, caller: String, withCredentials: Boolean,
        reply: ((String) -> Unit)? = null) {
        this.reply = reply
        val agent = userAgent?.takeIf { value -> value.none { it == '\r' || it == '\n' || it == '\u0000' } }
        open(method, url, agent, null, async, caller, withCredentials, keepReply = true)
        refererFromPage = true
        pageReferer = referer?.takeIf { value -> value.none { it == '\r' || it == '\n' || it == '\u0000' } }
        openedByPage = pageOpens.incrementAndGet()
    }

    // [EN] A frame outside the page rules: the request ends with an error, nothing is sent. [CN] 页面规则之外的 frame：请求以错误结束，不发送任何内容。
    @Synchronized
    internal fun refuse(caller: String, reply: ((String) -> Unit)?, url: String?) {
        this.reply = reply
        frameOrigin = if (reply != null) null else frameOriginOf(caller)
        val refusal = errorProperties(0, "blocked: the Ajax hook is off for this page", "error")
        if (finish(refusal, null)) tell("requestFailed", mapOf("url" to loggable(url.orEmpty()), "error" to refusal.getString("statusText")))
    }

    @Volatile
    private var aborted = false
    // [EN] The page's `xhr.timeout` ended this request. [CN] 页面的 `xhr.timeout` 结束了本请求。
    @Volatile
    private var timedOut = false

    // [EN] Cancelled by a new page: the old page is gone, so no message goes to the page any more.
    // [CN] 被新页面取消：旧页面已不存在，因此不再向页面发送任何消息。
    @Volatile
    private var silent = false

    // [EN] `fetch(…, {keepalive: true})`: goes on after the page is left. [CN] `fetch(…, {keepalive: true})`：页面离开后继续。
    @Volatile
    internal var isKeepalive = false

    @Volatile
    private var sent = false

    @Volatile
    private var done = false

    @Volatile
    private var connection: HttpURLConnection? = null

    /**
     * [EN] `xhr.open`: keeps the method and the URL. A method HTTP does not know ends the request with 405.
     *      [pageUrl] is the address or origin of the calling page as the web view reports it, never a value the page sends:
     *      a request to another origin carries no cookies unless
     *      [withCredentials] is set, and its answer reaches the page only when the server allows it by CORS. An address
     *      without an origin counts as an opaque origin; a `file:` address keeps same-origin access. Null is a caller in the
     *      app, not a page: same-origin, as before.
     * [CN] `xhr.open`：保存方法与 URL。HTTP 不认识的方法以 405 结束请求。[pageUrl] 为 WebView 报告的调用页面地址或源，绝不取自页面发来的值：
     *      发往其他源的请求只在 [withCredentials] 为 true 时携带 Cookie，且只有服务端以 CORS 允许时应答才会交给页面。
     *      没有源的地址按不透明源处理；`file:` 地址保持同源访问。null 表示 App 内的调用方而非页面：与之前一样按同源处理。
     */
    @Synchronized
    @JvmOverloads
    fun open(method: String?, url: String?, userAgent: String?, referer: String?, async: Boolean, pageUrl: String? = null, withCredentials: Boolean = false) {
        reply = null
        open(method, url, userAgent, referer, async, pageUrl, withCredentials, keepReply = true)
    }

    private fun open(method: String?, url: String?, userAgent: String?, referer: String?, async: Boolean, pageUrl: String?, withCredentials: Boolean,
        @Suppress("UNUSED_PARAMETER") keepReply: Boolean) {
        val upper = method?.uppercase(Locale.ROOT)
        this.async = async
        // [EN] A `blob:` address has the origin of the address inside it. No origin means opaque ("null", same as nothing),
        //      except for `file:` (null here: same-origin). [CN] `blob:` 地址的源是其内部地址的源。没有源即不透明源
        //      （"null"，与任何源都不同）；`file:` 除外（此处为 null：同源）。
        val page = pageOf(pageUrl)
        val trusted = pageUrl == null || isFile(page)
        this.pageOrigin = if (trusted) null else originOf(page) ?: "null"
        this.originHeader = if (trusted) null else originHeaderOf(page) ?: "null"
        this.frameOrigin = if (pageUrl == null || reply != null) null else frameOriginOf(pageUrl)
        this.refererFromPage = false
        this.withCredentials = withCredentials
        if (upper == null || upper !in METHODS || url == null) {
            val refusal = errorProperties(405, "Method Not Allowed", "error")
            if (finish(refusal, null)) tell("requestFailed", mapOf("url" to loggable(url.orEmpty()), "error" to refusal.getString("statusText")))
            return
        }
        this.method = upper
        this.url = url
        done = false
        aborted = false
        timedOut = false
        sent = false
        sentByPrompt.set(false)
        headers.clear()
        if (!userAgent.isNullOrEmpty()) headers["User-Agent"] = userAgent
        if (!referer.isNullOrEmpty()) headers["Referer"] = referer
        if (async) publish(stateProperties(STATE_OPENED, 0, ""))
    }

    /** [EN] `xhr.setRequestHeader`. [CN] `xhr.setRequestHeader`。 */
    @Synchronized
    fun setRequestHeader(name: String, value: String) {
        // [EN] One header, whatever the case of its name. [CN] 同名请求头（不区分大小写）只保留一个。
        headers.keys.firstOrNull { it.equals(name, ignoreCase = true) }?.let { headers.remove(it) }
        headers[name] = value
    }

    /**
     * [EN] `xhr.overrideMimeType`: only the charset is used, for example "gbk" of "text/html;charset=gbk".
     * [CN] `xhr.overrideMimeType`：只使用其中的 charset，例如 "text/html;charset=gbk" 中的 "gbk"。
     */
    @Synchronized
    fun overrideMimeType(mimeType: String) {
        charsetOf(mimeType)?.let { responseCharset = it }
    }

    /**
     * [EN] `xhr.send`. An asynchronous request answers through [Environment.sendProperties]; a synchronous one
     *      (`open(…, false)`, sent with `syncCall`) answers once, through [responseCallback], before this returns.
     * [CN] `xhr.send`。异步请求通过 [Environment.sendProperties] 应答；同步请求（`open(…, false)`，经 `syncCall` 发送）
     *      在本方法返回之前通过 [responseCallback] 应答一次。
     */
    fun send(body: JSONObject?, responseCallback: CYLJSBridgeResponseCallback?) = send(body, responseCallback, waits = true)

    // [EN] [waits] is true only for a call that came by prompt: a posted one runs on the main thread and must not block it.
    // [CN] 只有经 prompt 到达的调用 [waits] 为 true：以消息发来的调用在主线程执行，不得阻塞。
    internal fun send(body: JSONObject?, responseCallback: CYLJSBridgeResponseCallback?, waits: Boolean) {
        val method: String
        val url: String
        val requestHeaders: Map<String, String>
        val async: Boolean
        val responseType = body?.optString("responseType", "")?.lowercase(Locale.ROOT) ?: ""
        synchronized(this) {
            method = this.method ?: return
            url = this.url ?: return
            requestHeaders = LinkedHashMap(headers)
            async = this.async
            aborted = false
            timedOut = false
            sent = true
        }
        responseBytes = 0
        failure = null
        finalUrl = url
        val started = System.nanoTime()
        val report = { properties: JSONObject -> report(method, properties, started) }
        val timeout = body?.optLong("timeout", 0L) ?: 0L
        if (async || responseCallback == null) {
            environment.networkExecutor.execute { answer(null, report) { perform(method, url, requestHeaders, body, timeout, true, responseType) } }
            return
        }
        if (!waits) {
            environment.networkExecutor.execute { answer(responseCallback, report) { perform(method, url, requestHeaders, body, timeout, false, responseType) } }
            return
        }
        // [EN] A synchronous request: the page waits inside `window.prompt`, and the caller's thread waits for the
        //      worker. The engine runs this module's sync calls on [CYLJSBridgeModule.syncCallExecutor], not on the main
        //      thread, and answers the prompt later, so the app stays responsive while the page waits.
        // [CN] 同步请求：页面在 `window.prompt` 中等待，调用线程等待工作线程。引擎在 [CYLJSBridgeModule.syncCallExecutor]
        //      而不是主线程上执行本模块的同步调用，并稍后应答 prompt，因此页面等待期间 App 仍可响应。
        val task = FutureTask {
            try { perform(method, url, requestHeaders, body, timeout, false, responseType) } catch (e: OutOfMemoryError) { outOfMemory() }
        }
        environment.networkExecutor.execute(task)
        val properties = try {
            task.get(SYNC_WAIT_SECONDS, TimeUnit.SECONDS)
        } catch (e: Exception) {
            abort()
            failed(e, "timeout")
        }
        answer(responseCallback, report) { properties }
    }

    // [EN] Ends the request with [result]; building or passing on a large answer can run out of memory, and then a short
    //      error is sent instead, so the page is always answered.
    // [CN] 以 [result] 结束请求；构造或传递大应答可能内存不足，此时改发一个很小的错误，保证页面总能得到应答。
    private fun answer(responseCallback: CYLJSBridgeResponseCallback?, report: (JSONObject) -> Unit, result: () -> JSONObject) {
        try {
            val properties = result()
            if (finish(properties, responseCallback)) report(properties)
        } catch (e: OutOfMemoryError) {
            synchronized(this) { done = true }
            try {
                if (responseCallback != null) responseCallback.invoke(outOfMemory()) else if (!silent) publish(outOfMemory())
            } finally {
                environment.requestFinished(this)
                report(outOfMemory())
            }
        }
    }

    // [EN] The one event of a request that is over (`CYLJSBridgeConfig.ajaxHookEventHandler`). A sync request that waited too long is
    //      aborted by native code: that is a failure, not the page's abort.
    // [CN] 请求结束时的唯一事件（`CYLJSBridgeConfig.ajaxHookEventHandler`）。同步请求等待超时由原生中止：这算失败，而不是页面中止。
    private fun report(method: String, properties: JSONObject, started: Long) {
        val errorType = properties.optString("errorType")
        val tooLong = timedOut || errorType == "timeout"
        if (!tooLong && (errorType == "abort" || aborted)) return
        if (!tooLong && errorType.isEmpty()) {
            val time = TimeUnit.NANOSECONDS.toMillis(System.nanoTime() - started)
            tell("requestFinished", mapOf("method" to method, "url" to loggable(finalUrl), "status" to properties.optInt("status"), "size" to responseBytes, "time" to time))
        } else {
            // [EN] The text iOS reports for a timeout. [CN] 与 iOS 超时时上报的文字相同。
            val error = if (tooLong) "The request timed out." else failure ?: properties.optString("statusText")
            tell("requestFailed", mapOf("url" to loggable(finalUrl), "error" to error))
        }
    }

    private fun tell(event: String, info: Map<String, Any>) {
        val handler = CYLJSBridgeConfig.ajaxHookEventHandler ?: return
        environment.eventExecutor.execute { runCatching { handler(event, info) } }
    }

    private fun outOfMemory() = errorProperties(0, "out of memory", "error")

    /**
     * [EN] `xhr.abort`: closes the connection. The page has already fired its own abort events.
     * [CN] `xhr.abort`：关闭连接。页面已自行触发 abort 相关事件。
     */
    /**
     * [EN] A new page: ends the request without a message to the page (the ids of the new page may reuse its id).
     * [CN] 新页面：结束请求且不向页面发送消息（新页面的 id 可能与之相同）。
     */
    fun cancel() {
        silent = true
        abort()
    }

    // [EN] The page was left: as [cancel], but a keepalive request that was sent goes on, with no message to any page.
    // [CN] 页面已离开：同 [cancel]，但已发送的 keepalive 请求继续执行，且不向任何页面发消息。
    internal fun leavePage() {
        silent = true
        if (!(isKeepalive && async && sent)) abort()
    }

    // [EN] [abort] for the page's own `xhr.timeout`: the app is told it failed. [CN] 因页面自身的 `xhr.timeout` 而 [abort]：告知 App 请求失败。
    internal fun timeOut() {
        if (done || aborted) return
        timedOut = true
        // [EN] Opened and not sent yet (the page still reads a large body): nothing would report it, and a late `send` must not go out.
        // [CN] 已 open 但尚未发送（页面仍在读取大请求体）：没有任何调用会上报它，且迟到的 `send` 不得发出。
        val unsent = synchronized(this) {
            val address = url
            if (sent || method == null || address == null) {
                null
            } else {
                method = null
                aborted = true
                done = true
                address
            }
        }
        if (unsent == null) {
            abort()
            return
        }
        environment.requestFinished(this)
        tell("requestFailed", mapOf("url" to loggable(unsent), "error" to "The request timed out."))
    }

    fun abort() {
        if (done || aborted) return
        aborted = true
        val current = connection
        // [EN] `disconnect` may block on a socket: not on the caller's (main) thread.
        // [CN] `disconnect` 可能阻塞在 socket 上：不在调用方（主）线程执行。
        if (current != null) environment.networkExecutor.execute { current.disconnect() }
    }

    // [EN] The last message of a request: once, through the callback (synchronous) or the page message.
    // [CN] 请求的最后一条消息：只发一次，通过回调（同步）或页面消息。
    // [EN] False when the request had already been answered. [CN] 请求此前已应答时返回 false。
    private fun finish(properties: JSONObject, responseCallback: CYLJSBridgeResponseCallback?): Boolean {
        synchronized(this) {
            if (done) return false
            done = true
        }
        if (responseCallback != null) responseCallback.invoke(properties) else if (!silent) publish(properties)
        environment.requestFinished(this)
        return true
    }

    // [EN] Runs on a worker thread; returns the DONE message. Redirects are followed here, not by HttpURLConnection:
    //      its rules differ between the JVM and Android, and cookies must be read and saved at every hop.
    // [CN] 在工作线程执行；返回 DONE 消息。重定向在这里处理而不交给 HttpURLConnection：其规则在 JVM 与 Android 上不同，
    //      且每一跳都要读取并保存 Cookie。
    private fun perform(method: String, url: String, headers: Map<String, String>, body: JSONObject?, timeout: Long, reportsProgress: Boolean, responseType: String): JSONObject {
        var currentMethod = method
        // [EN] Parsed once: only this rebuilt address goes to the origin check, the cookie store, the preflight and the connection.
        // [CN] 只解析一次：来源判断、Cookie 存储、预检与连接都只使用重建后的地址。
        var currentUrl = canonicalUrl(url) ?: return errorProperties(0, "blocked: not a usable http or https address", "error")
        val requestHeaders = LinkedHashMap(headers)
        val origin = synchronized(this) { pageOrigin }
        val credentials = synchronized(this) { withCredentials }
        val originHeader = synchronized(this) { originHeader }
        var currentBody = try {
            CYLJSBridgeAjaxBodyHelper.body(body, environment.base64Decoder)
        } catch (e: Exception) {
            failure = "the request body could not be read"
            return errorProperties(0, e.toString(), "error")
        }
        var statusCode = 0
        // [EN] The redirect rules of the Fetch standard. `foreign`: a URL of the chain was not of the page's origin; from then
        //      on every answer needs CORS and cookies need `withCredentials`, also on the page's origin. `opaque`: a foreign
        //      origin redirected to a different one; `Origin` is "null" from then on. A null page origin is never foreign.
        // [CN] Fetch 标准的重定向规则。`foreign`：链条中有 URL 不属于页面的源；此后每个应答都需要 CORS，Cookie 需要
        //      `withCredentials`，回到页面的源也一样。`opaque`：其他源重定向到了另一个源；此后 `Origin` 为 "null"。
        //      页面源为 null 时永远不是 foreign。
        var foreign = !isSameOrigin(currentUrl, origin)
        var opaque = false
        try {
            // [EN] As a browser: a request to another origin that is not "simple" is first allowed by an OPTIONS preflight.
            // [CN] 与浏览器一致：发往其他源的非"简单"请求，先由 OPTIONS 预检允许。
            // [EN] Also run for every redirect target. [CN] 每个重定向目标同样执行。
            fun preflightIfNeeded(target: String): JSONObject? {
                if (!foreign) return null
                val bodyType = currentBody?.contentType?.takeIf { currentMethod != "GET" && currentMethod != "HEAD" }
                val contentType = if (currentBody?.overridesContentType == true) bodyType
                    else requestHeaders.entries.firstOrNull { it.key.equals("Content-Type", ignoreCase = true) }?.value ?: bodyType
                val unsafe = unsafeHeaderNames(requestHeaders, contentType)
                if (currentMethod in SIMPLE_METHODS && unsafe.isEmpty()) return null
                return preflight(target, currentMethod, unsafe, if (opaque) "null" else originHeader, if (opaque) "null" else origin, credentials, timeout)
            }
            preflightIfNeeded(currentUrl)?.let { return it }
            for (hop in 0..MAX_REDIRECTS) {
                if (aborted) return errorProperties(0, "aborted", "abort")
                finalUrl = currentUrl
                val connection = environment.connectionFactory.open(currentUrl)
                    ?: return blocked("not an HTTP URL", currentUrl)
                this.connection = connection
                connection.instanceFollowRedirects = false
                connection.useCaches = false
                // [EN] `xhr.timeout` of the page when set (the hook fires the event itself), else 30 seconds as on iOS.
                // [CN] 页面设置了 `xhr.timeout` 时使用该值（事件由 hook 自己触发），否则与 iOS 相同为 30 秒。
                val milliseconds = if (timeout > 0) timeout.coerceAtLeast(1000L).coerceAtMost(Int.MAX_VALUE.toLong()).toInt() else DEFAULT_TIMEOUT_MS
                connection.connectTimeout = milliseconds
                connection.readTimeout = milliseconds
                try {
                    connection.requestMethod = currentMethod
                } catch (e: ProtocolException) {
                    return errorProperties(405, "Method Not Allowed", "error")
                }
                val sent = currentBody?.takeIf { currentMethod != "GET" && currentMethod != "HEAD" }
                for ((name, value) in requestHeaders) {
                    if (name.equals("Cookie", ignoreCase = true)) continue
                    if (sent == null && name.equals("Content-Type", ignoreCase = true) && currentBody == null && hop > 0) continue
                    if (sent != null && sent.overridesContentType && name.equals("Content-Type", ignoreCase = true)) continue
                    connection.setRequestProperty(name, value)
                }
                if (sent?.contentType != null && (sent.overridesContentType || requestHeaders.keys.none { it.equals("Content-Type", ignoreCase = true) })) {
                    connection.setRequestProperty("Content-Type", sent.contentType)
                }
                // [EN] As a browser: cookies go with a same-origin request, and with another origin only for `withCredentials`.
                // [CN] 与浏览器一致：同源请求携带 Cookie，跨源请求仅在 `withCredentials` 时携带。
                val sendsCookies = credentials || !foreign
                val fromPage = synchronized(this) { if (refererFromPage) Pair(pageReferer, originHeader) else null }
                if (fromPage != null && requestHeaders.keys.none { it.equals("Referer", ignoreCase = true) }) {
                    refererFor(fromPage.first, fromPage.second, currentUrl)?.let { connection.setRequestProperty("Referer", it) }
                }
                // [EN] Another origin learns who asks. [CN] 让其他源知道请求来自哪个源。
                val sentOrigin = if (opaque) "null" else originHeader
                if (foreign && sentOrigin != null) connection.setRequestProperty("Origin", sentOrigin)
                // [EN] What the answer is checked against: the same value. [CN] 应答按同一个值检查。
                val corsOrigin = if (opaque) "null" else origin
                if (sendsCookies) {
                    // [EN] Another site gets no cookie that is SameSite Strict or Lax. [CN] 其他站点拿不到 SameSite 为 Strict 或 Lax 的 Cookie。
                    val pageHost = hostOf(origin)
                    val cookie = if (isSameOrigin(currentUrl, origin) || isOwnSite(pageHost, hostOf(currentUrl), environment.sameSiteHosts))
                        environment.cookieStore.cookieHeader(currentUrl) else environment.cookieStore.crossSiteCookieHeader(currentUrl, pageHost)
                    cookie?.let { connection.setRequestProperty("Cookie", it) }
                }
                if (sent != null) {
                    connection.doOutput = true
                    connection.setFixedLengthStreamingMode(sent.bytes.size)
                    connection.outputStream.use { it.write(sent.bytes) }
                }

                statusCode = connection.responseCode
                val responseHeaders = connection.headerFields
                for ((name, values) in responseHeaders) {
                    if (name != null && (name.equals("Set-Cookie", ignoreCase = true) || name.equals("Set-Cookie2", ignoreCase = true))) {
                        if (sendsCookies) for (value in values) environment.cookieStore.setCookie(currentUrl, value)
                    }
                }

                val location = connection.getHeaderField("Location")
                if (statusCode in REDIRECTS && location != null) {
                    // [EN] The body of a redirect is never read: it may be large or endless. [CN] 重定向的 body 一律不读：它可能很大或没有结尾。
                    connection.disconnect()
                    if (hop == MAX_REDIRECTS) return errorProperties(0, "too many redirects", "error")
                    // [EN] As a browser: a redirect answer of another origin needs CORS too. [CN] 与浏览器一致：其他源的重定向应答同样需要 CORS。
                    if (foreign && !corsAllows(responseHeaders, corsOrigin, credentials)) {
                        return blocked("blocked by CORS", currentUrl)
                    }
                    val previousUrl = currentUrl
                    currentUrl = CYLJSBridgeModuleXMLHttpRequestDispatcher.absoluteUrl(location, currentUrl)?.let { canonicalUrl(it) }
                        ?: return errorProperties(0, "blocked: redirect to an unusable address", "error")
                    // [EN] As a browser: `Authorization` is not sent on to another origin.
                    // [CN] 与浏览器一致：`Authorization` 不会被带到其他源。
                    if (originOf(previousUrl) != originOf(currentUrl)) {
                        opaque = opaque || !isSameOrigin(previousUrl, origin)
                        requestHeaders.keys.filter { it.equals("Authorization", ignoreCase = true) }.forEach { requestHeaders.remove(it) }
                    }
                    // [EN] As a browser: 301 / 302 turn a POST into a GET, 303 turns everything but HEAD into a GET,
                    //      307 / 308 keep the method and the body.
                    // [CN] 与浏览器一致：301 / 302 把 POST 变为 GET，303 把 HEAD 以外的方法变为 GET，307 / 308 保留方法与 body。
                    if ((statusCode == 303 && currentMethod != "HEAD") || ((statusCode == 301 || statusCode == 302) && currentMethod == "POST")) {
                        currentMethod = "GET"
                        currentBody = null
                        requestHeaders.keys.filter { it.lowercase(Locale.ROOT) in BODY_HEADERS }.forEach { requestHeaders.remove(it) }
                    }
                    foreign = foreign || !isSameOrigin(currentUrl, origin)
                    preflightIfNeeded(currentUrl)?.let { return it }
                    continue
                }

                val pageHeaders = JSONObject()
                var contentType: String? = null
                for ((name, values) in responseHeaders) {
                    if (name == null || name.equals("Set-Cookie", ignoreCase = true) || name.equals("Set-Cookie2", ignoreCase = true)) continue
                    if (name.equals("Content-Type", ignoreCase = true)) contentType = values.firstOrNull()
                    if (!foreign || isExposed(name, responseHeaders, credentials)) pageHeaders.put(name, values.joinToString(", "))
                }
                val statusText = connection.responseMessage ?: ""
                // [EN] A keepalive request of a left page: its cookies are saved, nobody takes the answer.
                // [CN] 已离开页面的 keepalive 请求：Cookie 已保存，应答无人接收。
                if (aborted) return errorProperties(0, "aborted", "abort")
                // [EN] Not published (the page is gone); the app's log still learns the status. [CN] 不会发给页面（页面已离开）；App 日志仍得到状态码。
                if (silent) return stateProperties(STATE_DONE, statusCode, statusText)
                // [EN] As a browser: the answer of another origin reaches the page only when its
                //      `Access-Control-Allow-Origin` allows the page (a non-simple request was already allowed by its preflight).
                // [CN] 与浏览器一致：其他源的应答只有在其 `Access-Control-Allow-Origin` 允许本页面时才交给页面（非简单请求已先通过预检）。
                if (foreign && !corsAllows(responseHeaders, corsOrigin, credentials)) {
                    return blocked("blocked by CORS", currentUrl)
                }
                if (reportsProgress) {
                    val answered = currentUrl.substringBefore('#')
                    publish(stateProperties(STATE_HEADERS_RECEIVED, statusCode, statusText).put("headers", pageHeaders).put("responseURL", answered))
                    publish(stateProperties(STATE_LOADING, statusCode, statusText).put("responseURL", answered))
                }

                val stream: InputStream? = if (statusCode >= 400) connection.errorStream else connection.inputStream
                val bytes = stream?.use { readAll(it, connection) } ?: ByteArray(0)
                if (aborted) return errorProperties(0, "aborted", "abort")
                if (silent) return stateProperties(STATE_DONE, statusCode, statusText)
                responseBytes = bytes.size.toLong()
                val result = stateProperties(STATE_DONE, statusCode, statusText).put("headers", pageHeaders)
                    // [EN] The address after the redirects, the page's `responseURL`; only for an answer that passed CORS.
                    // [CN] 重定向之后的地址，即页面的 `responseURL`；只给通过 CORS 检查的应答。
                    .put("responseURL", currentUrl.substringBefore('#'))
                // [EN] Binary answers stay bytes: the page turns `responseBase64` into an ArrayBuffer or a Blob.
                // [CN] 二进制应答保持为字节：页面把 `responseBase64` 转为 ArrayBuffer 或 Blob。
                if (responseType == "arraybuffer" || responseType == "blob") {
                    return result.put("responseText", "").put("responseBase64", encodeBase64(bytes))
                }
                val charset = synchronized(this) { responseCharset } ?: contentType?.let { charsetOf(it) }
                val text = String(bytes, charsetNamed(charset))
                return result.put("responseText", text)
            }
            return errorProperties(statusCode, "too many redirects", "error")
        } catch (e: SocketTimeoutException) {
            return failed(e, if (aborted) "abort" else "timeout")
        } catch (e: AnswerTooLargeException) {
            return errorProperties(0, e.toString(), if (aborted) "abort" else "error")
        } catch (e: Exception) {
            return failed(e, if (aborted) "abort" else "error")
        } finally {
            connection?.disconnect()
            connection = null
        }
    }

    // [EN] The OPTIONS preflight of [url]: null when the server allows the request, else the error message (`error`).
    // [CN] [url] 的 OPTIONS 预检：服务端允许时返回 null，否则返回错误消息（`error`）。
    private fun preflight(url: String, method: String, unsafeHeaders: List<String>, originHeader: String?, origin: String?, credentials: Boolean, timeout: Long): JSONObject? {
        // [EN] The same factory as the request (HTTPDNS). [CN] 与请求使用同一个工厂（HTTPDNS）。
        val connection = environment.connectionFactory.open(url) ?: return blocked("not an HTTP URL", url)
        this.connection = connection
        try {
            val milliseconds = if (timeout > 0) timeout.coerceAtLeast(1000L).coerceAtMost(Int.MAX_VALUE.toLong()).toInt() else DEFAULT_TIMEOUT_MS
            connection.connectTimeout = milliseconds
            connection.readTimeout = milliseconds
            connection.instanceFollowRedirects = false
            connection.useCaches = false
            connection.requestMethod = "OPTIONS"
            // [EN] No cookies and no page headers: only what the preflight asks for.
            // [CN] 不带 Cookie 和页面的请求头：只带预检所需的内容。
            if (originHeader != null) connection.setRequestProperty("Origin", originHeader)
            connection.setRequestProperty("Access-Control-Request-Method", method)
            if (unsafeHeaders.isNotEmpty()) connection.setRequestProperty("Access-Control-Request-Headers", unsafeHeaders.joinToString(","))
            val status = connection.responseCode
            val headers = connection.headerFields
            if (aborted) return errorProperties(0, "aborted", "abort")
            if (status !in 200..299 || !preflightAllows(headers, origin, credentials, method, unsafeHeaders)) {
                return blocked("blocked by CORS preflight", url)
            }
            return null
        } finally {
            connection.disconnect()
            this.connection = null
        }
    }

    // [EN] Disconnects before the stream is closed when the body is too long: closing alone may read the rest.
    // [CN] body 过长时先断开再关闭流：只关闭流可能会把剩余内容读完。
    private fun readAll(stream: InputStream, connection: HttpURLConnection): ByteArray {
        val limit = environment.maxResponseBytes
        val out = ByteArrayOutputStream()
        val buffer = ByteArray(8192)
        while (true) {
            val count = stream.read(buffer)
            if (count < 0) break
            // [EN] The page was left while the body arrived. [CN] body 接收期间页面已离开。
            if (silent) {
                connection.disconnect()
                break
            }
            if (out.size() + count.toLong() > limit) {
                connection.disconnect()
                throw AnswerTooLargeException("the answer is larger than $limit bytes")
            }
            out.write(buffer, 0, count)
        }
        return out.toByteArray()
    }

    private fun stateProperties(readyState: Int, status: Int, statusText: String): JSONObject = JSONObject()
        .put("id", objectId ?: JSONObject.NULL)
        .put("readyState", readyState)
        .put("status", status)
        .put("statusText", statusText)
        .put("ajaxType", 1)
        .putOpt("frameOrigin", synchronized(this) { frameOrigin })

    private fun publish(properties: JSONObject) {
        // [EN] Every message to the page: a cancelled or left request sends none. [CN] 所有发给页面的消息：已取消或已离开页面的请求一律不发。
        if (silent) return
        val direct = synchronized(this) { reply }
        if (direct != null) direct(properties.toString()) else environment.sendProperties(properties)
    }

    private fun errorProperties(status: Int, statusText: String, errorType: String): JSONObject =
        stateProperties(STATE_DONE, status, statusText).put("errorType", errorType)

    // [EN] The page's text carries no address: [address] and exception messages go to the native log only.
    // [CN] 交给页面的文本不含地址：[address] 与异常消息只写入原生日志。
    private fun blocked(text: String, address: String): JSONObject {
        log("$text: $address")
        return errorProperties(0, text, "error")
    }

    private fun failed(error: Exception, errorType: String): JSONObject {
        log(error.toString())
        // [EN] Only a network error's message: others may quote a header value. [CN] 只用网络错误的消息：其他异常的消息可能引用请求头值。
        failure = if (error is java.io.IOException) error.toString() else error.javaClass.simpleName
        return errorProperties(0, error.javaClass.simpleName, errorType)
    }

    // [EN] `android.util.Log` throws in JVM tests. [CN] `android.util.Log` 在 JVM 测试中会抛异常。
    private fun log(message: String) {
        runCatching { android.util.Log.w("CYLJSBridge", message) }
    }

    private class AnswerTooLargeException(message: String) : java.io.IOException(message) {
        override fun toString(): String = "java.io.IOException: $message"
    }

    companion object {
        private val pageOpens = java.util.concurrent.atomic.AtomicLong()

        private const val STATE_OPENED = 1
        private const val STATE_HEADERS_RECEIVED = 2
        private const val STATE_LOADING = 3
        private const val STATE_DONE = 4
        private const val DEFAULT_TIMEOUT_MS = 30_000
        private const val MAX_REDIRECTS = 20
        private const val SYNC_WAIT_SECONDS = 60L
        private val REDIRECTS = setOf(301, 302, 303, 307, 308)

        // [EN] The methods the iOS module accepts. [CN] iOS 模块接受的方法。
        private val METHODS = setOf("GET", "POST", "HEAD", "OPTIONS", "DELETE", "PUT", "PATCH", "LOCK", "PROPFIND", "PROPPATCH", "SEARCH")

        // [EN] "gbk" of "text/html;charset=gbk"; null when the value names no charset.
        // [CN] 取 "text/html;charset=gbk" 中的 "gbk"；没有 charset 时为 null。
        internal fun charsetOf(mimeType: String): String? {
            for (part in mimeType.split(";")) {
                val pair = part.split("=")
                if (pair.size == 2 && pair[0].trim().equals("charset", ignoreCase = true)) {
                    return pair[1].trim().trim('"').takeIf { it.isNotEmpty() }
                }
            }
            return null
        }

        private fun pageOf(address: String?): String? =
            if (address?.startsWith("blob:", ignoreCase = true) == true) address.substring("blob:".length) else address

        private fun isFile(page: String?) = page?.startsWith("file:", ignoreCase = true) == true

        // [EN] The `frameOrigin` of an answer: "null" (not passed on) without an origin and for `file:`.
        // [CN] 应答的 `frameOrigin`：没有源以及 `file:` 时为 "null"（不转发）。
        internal fun frameOriginOf(address: String?): String =
            pageOf(address).let { if (isFile(it)) "null" else originHeaderOf(it) ?: "null" }

        /**
         * [EN] The `Referer` of a page's request: the page's value when it is of the calling frame's origin, only the origin
         *      for another origin, nothing from https to http or without an origin.
         * [CN] 页面请求的 `Referer`：页面给出的值属于调用 frame 的源时使用；发往其他源时只发送源；https 到 http 或没有源时不发送。
         */
        internal fun refererFor(candidate: String?, frame: String?, target: String): String? {
            // [EN] An empty value: the page's referrer policy asks for none. [CN] 空值：页面的 referrer 策略要求不发送。
            if (candidate == "" || frame == null || frame == "null") return null
            if (frame.startsWith("https:") && !target.trim().startsWith("https:", ignoreCase = true)) return null
            val own = candidate?.takeIf { originHeaderOf(it) == frame }?.substringBefore('#')
            return if (own != null && originHeaderOf(target) == frame) own else "$frame/"
        }

        // [EN] The request headers the Fetch standard forbids to scripts. [CN] Fetch 标准禁止脚本设置的请求头。
        private val FORBIDDEN = setOf("accept-charset", "accept-encoding", "access-control-request-headers",
            "access-control-request-method", "connection", "content-length", "cookie", "cookie2", "date", "dnt", "expect", "host",
            "keep-alive", "origin", "referer", "set-cookie", "te", "trailer", "transfer-encoding", "upgrade", "via")

        // [EN] A header name is an HTTP token. [CN] 请求头名称必须是 HTTP token。
        private val HEADER_NAME = Regex("[!#$%&'*+\\-.^_`|~0-9A-Za-z]+")

        // [EN] As a browser: space, tab, CR and LF at both ends are not part of a value. [CN] 与浏览器一致：两端的空格、制表符、CR、LF 不属于值。
        internal fun headerValue(value: String): String = value.trim { it == ' ' || it == '\t' || it == '\r' || it == '\n' }

        internal fun isForbiddenHeader(name: String, given: String): Boolean {
            val value = headerValue(given)
            // [EN] A name with `:` or a line break would write another header. [CN] 含 `:` 或换行的名称会写出另一个请求头。
            if (!HEADER_NAME.matches(name) || value.any { it == '\r' || it == '\n' || it == '\u0000' }) return true
            val lower = name.lowercase(Locale.ROOT)
            if (lower in FORBIDDEN || lower.startsWith("proxy-") || lower.startsWith("sec-")) return true
            return lower in setOf("x-http-method", "x-http-method-override", "x-method-override") &&
                value.split(",").any { it.trim().uppercase(Locale.ROOT) in setOf("CONNECT", "TRACE", "TRACK") }
        }

        // [EN] What tells the calling origins apart. [CN] 用于区分调用源。
        internal fun callerKey(address: String?): String = pageOf(address).let { if (isFile(it)) "file" else originOf(it) ?: "null" }

        // [EN] As a browser: surrounding spaces and every tab and newline are dropped, and `\` counts as `/` before the query.
        // [CN] 与浏览器一致：去掉首尾空白与所有制表符、换行符；查询串之前的 `\` 视为 `/`。
        internal fun cleanUrl(url: String): String {
            val text = url.filter { it != '\t' && it != '\n' && it != '\r' }.trim { it <= ' ' }
            val end = text.indexOfAny(charArrayOf('?', '#')).let { if (it < 0) text.length else it }
            return text.substring(0, end).replace('\\', '/') + text.substring(end)
        }

        private val HTTP_ADDRESS = Regex("(https?)://([^/?#]*)(.*)", setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL))
        private val HOST_AND_PORT = Regex("(\\[[0-9A-Fa-f:.]+]|[^\\[\\]:]*)(?::([0-9]*))?")
        private val HOST_NAME = Regex("[a-z0-9._-]+")

        // [EN] Letters `java.net.IDN` (IDNA2003) maps to another host than a browser does. [CN] `java.net.IDN`（IDNA2003）与浏览器映射结果不同的字符。
        private const val DEVIATIONS = "\u00DF\u1E9E\u03C2\u200C\u200D"

        // [EN] An address for the app's log: no user name, no password, no fragment. [CN] 写入 App 日志的地址：不含用户名、密码与片段。
        internal fun loggable(url: String): String = (canonicalUrl(url) ?: url.replace(USER_INFO, "")).substringBefore('#')

        /**
         * [EN] [url] rebuilt as `scheme://host[:port]/…` without user info and with an ASCII host; null when it is not http or
         *      https, or its host has anything but letters, digits, `.`, `-`, `_` (or is not an IPv6 literal).
         * [CN] 把 [url] 重建为不含用户信息、主机为 ASCII 的 `scheme://host[:port]/…`；非 http / https，或主机含字母、数字、
         *      `.`、`-`、`_` 之外的字符（且不是 IPv6 字面量）时返回 null。
         */
        internal fun canonicalUrl(url: String): String? {
            val (scheme, authority, rest) = HTTP_ADDRESS.matchEntire(cleanUrl(url))?.destructured ?: return null
            val (given, port) = HOST_AND_PORT.matchEntire(authority.substringAfterLast('@'))?.destructured ?: return null
            if (port.isNotEmpty() && (port.toIntOrNull() ?: return null) > 65535) return null
            var host = when {
                given.startsWith("[") -> given.takeIf { ':' in it }?.lowercase(Locale.ROOT)
                given.any { it in DEVIATIONS } -> null
                else -> runCatching { IDN.toASCII(given).lowercase(Locale.ROOT) }.getOrNull()?.takeIf { HOST_NAME.matches(it) }
            } ?: return null
            if (!host.startsWith("[")) host = ipv4Host(host) ?: return null
            val suffix = if (rest.startsWith("/")) rest else "/$rest"
            val protocol = scheme.lowercase(Locale.ROOT)
            // [EN] As a browser: the default port is not written. [CN] 与浏览器一致：不写默认端口。
            val implied = port.isEmpty() || port.toInt() == (if (protocol == "https") 443 else 80)
            return "$protocol://$host" + (if (implied) "" else ":$port") + suffix
        }

        private val USER_INFO = Regex("(?<=//)[^/?#]*@")

        private val NUMBER = Regex("[0-9]+|0x[0-9a-f]*")

        /**
         * [EN] A host whose last label is a number is an IPv4 address, read as a browser does (1 to 4 parts, `0x` hex, a
         *      leading 0 octal) and written as four decimal numbers; null when that fails. Any other host is returned unchanged.
         * [CN] 最后一段为数字的主机是 IPv4 地址，按浏览器方式解析（1 至 4 段、`0x` 十六进制、前导 0 八进制）并写成四个十进制数；
         *      解析失败返回 null。其他主机原样返回。
         */
        private fun ipv4Host(host: String): String? {
            val labels = host.split('.').toMutableList()
            if (labels.size > 1 && labels.last().isEmpty()) labels.removeAt(labels.lastIndex)
            if (!NUMBER.matches(labels.last())) return host
            if (labels.size > 4) return null
            var address = 0L
            for ((i, label) in labels.withIndex()) {
                val value = when {
                    label.startsWith("0x") -> if (label.length == 2) 0L else label.substring(2).toLongOrNull(16)
                    label.length > 1 && label.startsWith("0") -> label.toLongOrNull(8)
                    else -> label.takeIf { NUMBER.matches(it) }?.toLongOrNull()
                } ?: return null
                val last = i == labels.lastIndex
                if (value < 0 || value >= (if (last) 1L shl (8 * (4 - i)) else 256L)) return null
                address += if (last) value else value shl (8 * (3 - i))
            }
            return (3 downTo 0).joinToString(".") { ((address shr (8 * it)) and 255).toString() }
        }

        private val AUTHORITY = Regex("^\\s*([A-Za-z][A-Za-z0-9+.-]*):[/\\\\]{2}([^/\\\\?#]*)")
        private val HOST_PORT = Regex("(\\[[0-9A-Fa-f:.%]+]|[^\\s<>\"\\[\\]{}|^`:@]+)(?::([0-9]{0,5}))?")

        // [EN] Scheme, host and port (-1: none) read from the "scheme://authority" prefix only, so `|`, braces or a lone `%` later in the URL do not matter.
        //      A backslash ends the authority, as in a browser. [CN] 只从 "scheme://authority" 前缀读取 scheme、主机与端口（-1 表示无），
        //      因此 URL 后部的 `|`、花括号或单独的 `%` 不影响结果。与浏览器一致，反斜杠结束 authority。
        private fun authorityOf(url: String?): Triple<String, String, Int>? {
            val match = AUTHORITY.find(url ?: return null) ?: return null
            val hostPort = HOST_PORT.matchEntire(match.groupValues[2].substringAfterLast('@')) ?: return null
            val port = hostPort.groupValues[2].toIntOrNull() ?: -1
            if (port > 65535) return null
            return Triple(match.groupValues[1].lowercase(Locale.ROOT), hostPort.groupValues[1].lowercase(Locale.ROOT), port)
        }

        private fun hostOf(url: String?): String = authorityOf(url)?.second ?: ""

        // [EN] The same host, one a subdomain of the other, or both named by the app; an IP address has no subdomains.
        // [CN] 主机相同、一方是另一方的子域、或两者都由 App 列出；IP 地址没有子域。
        internal fun isOwnSite(pageHost: String, targetHost: String, listed: Set<String>): Boolean {
            if (pageHost.isEmpty()) return false
            if (pageHost == targetHost) return true
            fun isAddress(host: String) = host.startsWith("[") || host.all { it == '.' || it in '0'..'9' }
            if (!isAddress(pageHost) && !isAddress(targetHost) && (pageHost.endsWith(".$targetHost") || targetHost.endsWith(".$pageHost"))) return true
            val own = listed.map { it.lowercase(Locale.ROOT) }
            return pageHost in own && targetHost in own
        }

        // [EN] "scheme://host:port" with the default port made explicit; null for a URL without a host.
        // [CN] "scheme://host:port"，默认端口写明；没有主机的 URL 返回 null。
        internal fun originOf(url: String?): String? = authorityOf(url)?.let { (scheme, host, given) ->
            val port = if (given >= 0) given else when (scheme) { "http" -> 80; "https" -> 443; else -> -1 }
            "$scheme://$host:$port"
        }

        // [EN] A null page origin is a `file:` page: same-origin. [CN] pageOrigin 为 null 即 `file:` 页面：按同源处理。
        internal fun isSameOrigin(url: String, pageOrigin: String?): Boolean = pageOrigin == null || originOf(url) == pageOrigin

        internal fun corsAllows(headers: Map<String?, List<String>>, pageOrigin: String?, withCredentials: Boolean): Boolean {
            fun header(name: String) = headers.entries.firstOrNull { it.key?.equals(name, ignoreCase = true) == true }?.value?.firstOrNull()?.trim()
            val allowed = header("Access-Control-Allow-Origin") ?: return false
            if (allowed == "*") return !withCredentials
            // [EN] A page without an origin ("null") is allowed by the text "null" only. [CN] 没有源（"null"）的页面只能由文本 "null" 允许。
            if (if (pageOrigin == "null") allowed != "null" else originOf(allowed) != pageOrigin) return false
            return !withCredentials || header("Access-Control-Allow-Credentials").equals("true", ignoreCase = true)
        }

        // [EN] Whether the page may read the header `name` of an answer that needs CORS: the safelisted response headers and
        //      those of `Access-Control-Expose-Headers`, where `*` counts only without credentials.
        // [CN] 页面能否读取需要 CORS 的应答中的响应头 `name`：CORS 安全名单内的响应头，以及 `Access-Control-Expose-Headers`
        //      列出的响应头；`*` 仅在不带凭据时有效。
        internal fun isExposed(name: String, headers: Map<String?, List<String>>, withCredentials: Boolean): Boolean {
            val lower = name.lowercase(Locale.ROOT)
            if (lower in SAFE_RESPONSE_HEADERS) return true
            val exposed = headers.entries.filter { it.key?.equals("Access-Control-Expose-Headers", ignoreCase = true) == true }
                .flatMap { it.value }.flatMap { it.split(",") }.map { it.trim().lowercase(Locale.ROOT) }
            return lower in exposed || (!withCredentials && "*" in exposed)
        }

        private val SAFE_RESPONSE_HEADERS = setOf("cache-control", "content-language", "content-length", "content-type", "expires", "last-modified", "pragma")

        // [EN] The origin as the `Origin` header writes it: "scheme://host" plus the port only when it is not the default.
        // [CN] `Origin` 请求头的写法："scheme://host"，端口仅在非默认时写出。
        internal fun originHeaderOf(url: String?): String? = authorityOf(url)?.let { (scheme, host, port) ->
            val default = (scheme == "http" && port == 80) || (scheme == "https" && port == 443)
            if (port >= 0 && !default) "$scheme://$host:$port" else "$scheme://$host"
        }

        // [EN] The lowercase names of the page's headers that are not CORS-safelisted, sorted, as a browser lists them
        //      in `Access-Control-Request-Headers`. `User-Agent` and `Referer` are set by the bridge, not the page
        //      (a page cannot set them), so they never ask for a preflight.
        // [CN] 页面请求头中不在 CORS 安全名单内的名称（小写、排序），与浏览器在 `Access-Control-Request-Headers` 中的写法一致。
        //      `User-Agent` 与 `Referer` 由桥设置而非页面设置（页面不能设置它们），因此不会触发预检。
        internal fun unsafeHeaderNames(headers: Map<String, String>, contentType: String?): List<String> {
            val names = sortedSetOf<String>()
            for ((name, value) in headers) {
                val lower = name.lowercase(Locale.ROOT)
                when (lower) {
                    "user-agent", "referer", "cookie", "origin", "host", "content-length", "connection" -> {}
                    "accept", "accept-language", "content-language" -> if (value.length > 128) names.add(lower)
                    "content-type" -> {}
                    else -> names.add(lower)
                }
            }
            if (contentType != null && contentType.substringBefore(";").trim().lowercase(Locale.ROOT) !in SIMPLE_CONTENT_TYPES) {
                names.add("content-type")
            }
            return names.toList()
        }

        // [EN] The answer of a preflight allows the origin (as [corsAllows]), the method and every header.
        // [CN] 预检的应答允许该源（同 [corsAllows]）、该方法和每一个请求头。
        internal fun preflightAllows(headers: Map<String?, List<String>>, pageOrigin: String?, withCredentials: Boolean, method: String, unsafeHeaders: List<String>): Boolean {
            if (!corsAllows(headers, pageOrigin, withCredentials)) return false
            fun list(name: String) = headers.entries.filter { it.key?.equals(name, ignoreCase = true) == true }
                .flatMap { it.value }.flatMap { it.split(",") }.map { it.trim() }.filter { it.isNotEmpty() }
            val methods = list("Access-Control-Allow-Methods")
            val methodAllowed = method in SIMPLE_METHODS || methods.contains(method) || (!withCredentials && "*" in methods)
            if (!methodAllowed) return false
            val allowedHeaders = list("Access-Control-Allow-Headers").map { it.lowercase(Locale.ROOT) }
            // [EN] `*` never covers `Authorization`. [CN] `*` 不包括 `Authorization`。
            return unsafeHeaders.all { it in allowedHeaders || (!withCredentials && "*" in allowedHeaders && it != "authorization") }
        }

        // [EN] The headers that describe a body: they go when a redirect drops it, as in the Fetch standard.
        // [CN] 描述请求体的请求头：重定向丢弃请求体时一并移除（同 Fetch 标准）。
        private val BODY_HEADERS = setOf("content-type", "content-encoding", "content-language", "content-location")
        private val SIMPLE_METHODS = setOf("GET", "HEAD", "POST")
        private val SIMPLE_CONTENT_TYPES = setOf("application/x-www-form-urlencoded", "multipart/form-data", "text/plain")

        private const val BASE64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

        // [EN] Plain Base64 with padding; `java.util.Base64` needs API 26. [CN] 标准 Base64（带填充）；`java.util.Base64` 需要 API 26。
        internal fun encodeBase64(bytes: ByteArray): String {
            val out = StringBuilder((bytes.size + 2) / 3 * 4)
            var i = 0
            while (i < bytes.size) {
                val b0 = bytes[i].toInt() and 0xff
                val b1 = if (i + 1 < bytes.size) bytes[i + 1].toInt() and 0xff else 0
                val b2 = if (i + 2 < bytes.size) bytes[i + 2].toInt() and 0xff else 0
                out.append(BASE64[b0 shr 2]).append(BASE64[((b0 and 3) shl 4) or (b1 shr 4)])
                out.append(if (i + 1 < bytes.size) BASE64[((b1 and 15) shl 2) or (b2 shr 6)] else '=')
                out.append(if (i + 2 < bytes.size) BASE64[b2 and 63] else '=')
                i += 3
            }
            return out.toString()
        }

        private fun charsetNamed(name: String?): Charset = try {
            if (name == null) Charsets.UTF_8 else Charset.forName(name)
        } catch (e: Exception) {
            Charsets.UTF_8
        }
    }
}
