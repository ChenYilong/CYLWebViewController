package com.cyl.webview

import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.ProtocolException
import java.net.SocketTimeoutException
import java.net.URI
import java.net.URL
import java.nio.charset.Charset
import java.util.Locale
import java.util.concurrent.Executor
import java.util.concurrent.FutureTask
import java.util.concurrent.TimeUnit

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

        /** [EN] Sends one state to the page (`window._CYLJSBridgeXHR.setProperties`). [CN] 把一个状态发给页面。 */
        fun sendProperties(properties: JSONObject)

        /** [EN] The request is over, with a result or a failure. [CN] 请求已结束（成功或失败）。 */
        fun requestFinished(request: CYLJSBridgeXMLHttpRequest)
    }

    private var method: String? = null
    private var url: String? = null
    private var async = true
    private val headers = LinkedHashMap<String, String>()
    private var responseCharset: String? = null

    @Volatile
    private var aborted = false

    @Volatile
    private var done = false

    @Volatile
    private var connection: HttpURLConnection? = null

    /**
     * [EN] `xhr.open`: keeps the method and the URL. A method HTTP does not know ends the request with 405.
     * [CN] `xhr.open`：保存方法与 URL。HTTP 不认识的方法以 405 结束请求。
     */
    @Synchronized
    fun open(method: String?, url: String?, userAgent: String?, referer: String?, async: Boolean) {
        val upper = method?.uppercase(Locale.ROOT)
        this.async = async
        if (upper == null || upper !in METHODS || url == null) {
            finish(errorProperties(405, "Method Not Allowed", "error"), null)
            return
        }
        this.method = upper
        this.url = url
        done = false
        aborted = false
        headers.clear()
        if (!userAgent.isNullOrEmpty()) headers["User-Agent"] = userAgent
        if (!referer.isNullOrEmpty()) headers["Referer"] = referer
        if (async) environment.sendProperties(stateProperties(STATE_OPENED, 0, ""))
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
    fun send(body: JSONObject?, responseCallback: CYLJSBridgeResponseCallback?) {
        val method: String
        val url: String
        val requestHeaders: Map<String, String>
        val async: Boolean
        synchronized(this) {
            method = this.method ?: return
            url = this.url ?: return
            requestHeaders = LinkedHashMap(headers)
            async = this.async
            aborted = false
        }
        val timeout = body?.optLong("timeout", 0L) ?: 0L
        if (async || responseCallback == null) {
            environment.networkExecutor.execute { finish(perform(method, url, requestHeaders, body, timeout, true), null) }
            return
        }
        // [EN] A synchronous request: the page waits inside `window.prompt`, so the caller's thread waits for the
        //      worker (network on the main thread is not allowed on Android).
        // [CN] 同步请求：页面在 `window.prompt` 中等待，因此调用线程等待工作线程（Android 不允许在主线程访问网络）。
        val task = FutureTask { perform(method, url, requestHeaders, body, timeout, false) }
        environment.networkExecutor.execute(task)
        val properties = try {
            task.get(SYNC_WAIT_SECONDS, TimeUnit.SECONDS)
        } catch (e: Exception) {
            abort()
            errorProperties(0, e.toString(), "timeout")
        }
        finish(properties, responseCallback)
    }

    /**
     * [EN] `xhr.abort`: closes the connection. The page has already fired its own abort events.
     * [CN] `xhr.abort`：关闭连接。页面已自行触发 abort 相关事件。
     */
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
    private fun finish(properties: JSONObject, responseCallback: CYLJSBridgeResponseCallback?) {
        synchronized(this) {
            if (done) return
            done = true
        }
        if (responseCallback != null) responseCallback.invoke(properties) else environment.sendProperties(properties)
        environment.requestFinished(this)
    }

    // [EN] Runs on a worker thread; returns the DONE message. Redirects are followed here, not by HttpURLConnection:
    //      its rules differ between the JVM and Android, and cookies must be read and saved at every hop.
    // [CN] 在工作线程执行；返回 DONE 消息。重定向在这里处理而不交给 HttpURLConnection：其规则在 JVM 与 Android 上不同，
    //      且每一跳都要读取并保存 Cookie。
    private fun perform(method: String, url: String, requestHeaders: Map<String, String>, body: JSONObject?, timeout: Long, reportsProgress: Boolean): JSONObject {
        var currentMethod = method
        var currentUrl = url
        var currentBody = try {
            CYLJSBridgeAjaxBodyHelper.body(body, environment.base64Decoder)
        } catch (e: Exception) {
            return errorProperties(0, e.toString(), "error")
        }
        var statusCode = 0
        try {
            for (hop in 0..MAX_REDIRECTS) {
                if (aborted) return errorProperties(0, "aborted", "abort")
                val connection = URL(currentUrl).openConnection() as? HttpURLConnection
                    ?: return errorProperties(0, "not an HTTP URL: $currentUrl", "error")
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
                environment.cookieStore.cookieHeader(currentUrl)?.let { connection.setRequestProperty("Cookie", it) }
                if (sent != null) {
                    connection.doOutput = true
                    connection.setFixedLengthStreamingMode(sent.bytes.size)
                    connection.outputStream.use { it.write(sent.bytes) }
                }

                statusCode = connection.responseCode
                val responseHeaders = connection.headerFields
                for ((name, values) in responseHeaders) {
                    if (name != null && (name.equals("Set-Cookie", ignoreCase = true) || name.equals("Set-Cookie2", ignoreCase = true))) {
                        for (value in values) environment.cookieStore.setCookie(currentUrl, value)
                    }
                }

                val location = connection.getHeaderField("Location")
                if (statusCode in REDIRECTS && location != null && hop < MAX_REDIRECTS) {
                    drain(connection)
                    currentUrl = URI(currentUrl).resolve(location).toString()
                    // [EN] As a browser: 301 / 302 turn a POST into a GET, 303 turns everything but HEAD into a GET,
                    //      307 / 308 keep the method and the body.
                    // [CN] 与浏览器一致：301 / 302 把 POST 变为 GET，303 把 HEAD 以外的方法变为 GET，307 / 308 保留方法与 body。
                    if ((statusCode == 303 && currentMethod != "HEAD") || ((statusCode == 301 || statusCode == 302) && currentMethod == "POST")) {
                        currentMethod = "GET"
                        currentBody = null
                    }
                    continue
                }

                val pageHeaders = JSONObject()
                var contentType: String? = null
                for ((name, values) in responseHeaders) {
                    if (name == null || name.equals("Set-Cookie", ignoreCase = true) || name.equals("Set-Cookie2", ignoreCase = true)) continue
                    pageHeaders.put(name, values.joinToString(", "))
                    if (name.equals("Content-Type", ignoreCase = true)) contentType = values.firstOrNull()
                }
                val statusText = connection.responseMessage ?: ""
                if (aborted) return errorProperties(0, "aborted", "abort")
                if (reportsProgress) {
                    environment.sendProperties(stateProperties(STATE_HEADERS_RECEIVED, statusCode, statusText).put("headers", pageHeaders))
                    environment.sendProperties(stateProperties(STATE_LOADING, statusCode, statusText))
                }

                val stream: InputStream? = if (statusCode >= 400) connection.errorStream else connection.inputStream
                val bytes = stream?.use { readAll(it) } ?: ByteArray(0)
                if (aborted) return errorProperties(0, "aborted", "abort")
                val charset = synchronized(this) { responseCharset } ?: contentType?.let { charsetOf(it) }
                val text = String(bytes, charsetNamed(charset))
                return stateProperties(STATE_DONE, statusCode, statusText).put("headers", pageHeaders).put("responseText", text)
            }
            return errorProperties(statusCode, "too many redirects", "error")
        } catch (e: SocketTimeoutException) {
            return errorProperties(0, e.toString(), if (aborted) "abort" else "timeout")
        } catch (e: Exception) {
            return errorProperties(0, e.toString(), if (aborted) "abort" else "error")
        } finally {
            connection?.disconnect()
            connection = null
        }
    }

    private fun drain(connection: HttpURLConnection) {
        try {
            (connection.errorStream ?: connection.inputStream)?.use { readAll(it) }
        } catch (e: Exception) {
            // [EN] A redirect without a body. [CN] 没有 body 的重定向。
        }
        connection.disconnect()
    }

    private fun readAll(stream: InputStream): ByteArray {
        val out = ByteArrayOutputStream()
        val buffer = ByteArray(8192)
        while (true) {
            val count = stream.read(buffer)
            if (count < 0) break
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

    private fun errorProperties(status: Int, statusText: String, errorType: String): JSONObject =
        stateProperties(STATE_DONE, status, statusText).put("errorType", errorType)

    companion object {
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

        private fun charsetNamed(name: String?): Charset = try {
            if (name == null) Charsets.UTF_8 else Charset.forName(name)
        } catch (e: Exception) {
            Charsets.UTF_8
        }
    }
}
