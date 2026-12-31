package com.cyl.webview

import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.HttpStatusCode
import io.ktor.http.content.OutgoingContent
import io.ktor.server.application.ApplicationCall
import io.ktor.server.application.ApplicationCallPipeline
import io.ktor.server.application.call
import io.ktor.server.cio.CIO
import io.ktor.server.engine.EmbeddedServer
import io.ktor.server.engine.applicationEnvironment
import io.ktor.server.engine.connector
import io.ktor.server.engine.embeddedServer
import io.ktor.server.request.contentLength
import io.ktor.server.request.httpMethod
import io.ktor.server.request.receiveChannel
import io.ktor.server.request.uri
import io.ktor.server.response.header
import io.ktor.server.response.respond
import io.ktor.server.response.respondBytes
import io.ktor.utils.io.readAvailable
import java.io.InputStream
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.URLDecoder
import java.security.SecureRandom
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import kotlin.concurrent.thread
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout

/**
 * [EN] One request of [CYLLocalServer]. Header names are lower case; [host] is the Host header (so a handler can tell `127.0.0.1` from `localhost`).
 * [CN] [CYLLocalServer] 收到的一个请求。请求头名称为小写；[host] 是 Host 头（处理器据此区分 `127.0.0.1` 与 `localhost`）。
 *
 * [EN] [bodyCut] is true in [CYLLocalServer.requests] when only the first 4 KiB of a longer body were kept; a handler gets the whole body.
 * [CN] [CYLLocalServer.requests] 中只保留了较长请求体的前 4 KiB 时 [bodyCut] 为 true；处理器拿到的是完整请求体。
 */
class CYLLocalRequest(val method: String, val path: String, val query: String, val headers: Map<String, String>, val body: ByteArray, val bodyCut: Boolean = false) {
    val host: String get() = headers["host"].orEmpty()
    val bodyText: String get() = String(body, Charsets.UTF_8)

    /** [EN] The decoded value of a query parameter, or null. [CN] 查询参数解码后的值，没有则为 null。 */
    fun param(name: String): String? = query.split("&").firstOrNull { it.substringBefore("=") == name }
        ?.substringAfter("=", "")?.let { URLDecoder.decode(it, "UTF-8") }
}

/**
 * [EN] The answer of a handler. [headers] are (name, value) pairs, so `Set-Cookie` can repeat. `Content-Length` and `Connection: close` are added by the server (a `Content-Length` in [headers] is ignored); a `Content-Type` in [headers] overrides [contentType].
 * [CN] 处理器的应答。[headers] 是（名称，值）对，因此 `Set-Cookie` 可以重复。`Content-Length` 与 `Connection: close` 由服务器添加（[headers] 中的 `Content-Length` 被忽略）；[headers] 中的 `Content-Type` 覆盖 [contentType]。
 */
class CYLLocalResponse(
    val status: Int = 200,
    val body: ByteArray = ByteArray(0),
    val contentType: String = "text/html; charset=utf-8",
    val headers: List<Pair<String, String>> = emptyList(),
) {
    constructor(text: String, status: Int = 200, contentType: String = "text/html; charset=utf-8", headers: List<Pair<String, String>> = emptyList()) :
        this(status, text.toByteArray(Charsets.UTF_8), contentType, headers)

    companion object {
        /** [EN] A 302 to [location]. [CN] 指向 [location] 的 302。 */
        fun redirect(location: String, headers: List<Pair<String, String>> = emptyList()) = CYLLocalResponse(302, ByteArray(0), headers = listOf("Location" to location) + headers)
    }
}

/** [EN] Where [CYLLocalServer.assetRoute] reads files from; `CYLLocalServerAssets.kt` has the Android one. [CN] [CYLLocalServer.assetRoute] 读取文件的来源；Android 的实现在 `CYLLocalServerAssets.kt`。 */
fun interface CYLLocalAssets {
    /** [EN] The file at [path] (relative, no leading slash), or null. The server closes the stream. [CN] [path]（相对路径，无前导斜杠）处的文件，没有则为 null。流由服务器关闭。 */
    fun open(path: String): InputStream?
}

private val HOST_HEADER = Regex("(\\[[^\\]]*]|[^:\\[\\]]+)(?::\\d*)?")
private const val MAX_BODY = 8 * 1024 * 1024

private fun cylBindable(address: String, port: Int) =
    runCatching { ServerSocket().use { it.bind(InetSocketAddress(address, port)) } }.isSuccess

private fun cylMatches(path: String, prefix: String) =
    if (prefix.endsWith("/")) path.startsWith(prefix) else path == prefix || path.startsWith("$prefix/")

private fun cylAllowsHost(header: String, hosts: Set<String>) = HOST_HEADER.matchEntire(header)?.let { it.groupValues[1].lowercase() in hosts } == true

// [EN] The whole body, or null when it is longer than [MAX_BODY]. [CN] 完整请求体；超过 [MAX_BODY] 时为 null。
private suspend fun cylReadBody(call: ApplicationCall): ByteArray? {
    val channel = call.receiveChannel()
    val out = java.io.ByteArrayOutputStream()
    val buffer = ByteArray(8192)
    while (true) {
        val count = channel.readAvailable(buffer)
        if (count < 0) return out.toByteArray()
        out.write(buffer, 0, count)
        if (out.size() > MAX_BODY) return null
    }
}

/**
 * [EN] A small HTTP/1.1 server on the loopback address, for test pages and scenarios and for pages that need a `http://localhost` origin
 *      (docs/Local-Server.md). Since 2026-12-18 it runs on the Ktor server with the CIO engine (pure Kotlin, no Netty), by the owner's decision; the
 *      public shape did not change and no Ktor type appears in it. It binds the loopback addresses only (`127.0.0.1` and, where the device has it, `::1`, on one port, which [start] returns),
 *      answers one request per connection (`Connection: close`), runs the route handlers on a pool of at most [maxConnections] threads (more
 *      requests wait), and routes by path prefix (the longest prefix wins; no route is a 404). It answers only a request whose Host is `127.0.0.1`, `localhost`, `[::1]` or a name of `allowedHosts`, others get a 403. With a [token], a request must carry it as the
 *      `token` query parameter or the `x-cyl-token` header, else it gets a 403. The server dies with the process: start it again after a
 *      restart. An app that loads it needs a Network Security Config allowing cleartext to `127.0.0.1` / `localhost`; the library cannot set it for the app.
 *      Ktor, kotlinx-coroutines and slf4j are `implementation` dependencies of the core, so they reach the app's APK.
 *      **Security:** loopback is not private. Any other app on the same phone can connect to `127.0.0.1:<port>` (port numbers are easy to scan); only the [token]
 *      (off by default) keeps them out. Use [randomToken] unless the pages cannot send it, and never serve anything secret from an open server.
 * [CN] 回环地址上的小型 HTTP/1.1 服务，用于测试页面与场景，以及需要 `http://localhost` 来源的页面（docs/Local-Server.md）。自 2026-12-18 起按负责人的决定
 *      运行在 Ktor server 的 CIO 引擎上（纯 Kotlin，不用 Netty）；公开形态没有变化，公开 API 中没有 Ktor 类型。只绑定回环地址（`127.0.0.1`，设备支持时还有 `::1`，两者同一端口，
 *      由 [start] 返回），每个连接只处理一个请求（`Connection: close`），路由处理器在最多 [maxConnections] 个线程的线程池上运行（更多请求排队），
 *      按路径前缀路由（最长前缀优先；无匹配返回 404）。只应答 Host 为 `127.0.0.1`、`localhost`、`[::1]` 或 `allowedHosts` 中名称的请求，其他返回 403。设置了 [token] 时，请求必须以 `token` 查询参数或 `x-cyl-token` 头带上它，否则返回 403。
 *      服务随进程消失：重启后需再次启动。加载它的 App 需要 Network Security Config 允许对 `127.0.0.1` / `localhost` 的明文流量，库无法替 App 设置。
 *      Ktor、kotlinx-coroutines 与 slf4j 是核心的 `implementation` 依赖，会进入 App 的 APK。
 *      **安全：**回环地址并不私密。同一手机上的其他 App 都能连接 `127.0.0.1:<端口>`（端口很容易被扫描）；只有 [token]（默认关闭）能把它们挡在外面。
 *      页面能带令牌时请使用 [randomToken]；不要在没有令牌的服务里提供任何机密内容。
 */
class CYLLocalServer(private val token: String? = null, private val maxConnections: Int = 16, allowedHosts: List<String> = emptyList()) {
    // [EN] 0: any free port. A test names the ports. [CN] 0：任意空闲端口。测试可指定端口。
    internal var choosePort: () -> Int = { 0 }
    internal var logsRequests = true
    private val hosts = (LOOPBACK_HOSTS + allowedHosts).map { it.lowercase() }.toSet()

    init {
        require(token == null || token.isNotEmpty()) { "an empty token is refused: pass null for a server without a token" }
    }

    private class Route(val prefix: String, val handler: (CYLLocalRequest) -> CYLLocalResponse)

    private val routes = CopyOnWriteArrayList<Route>()
    private var engine: EmbeddedServer<*, *>? = null
    private var pool: ExecutorService? = null
    @Volatile private var boundPort = 0

    /** [EN] The last [MAX_LOGGED] requests received, each with at most 4 KiB of its body, for tests and for the example's pages (older ones are dropped). [CN] 最近收到的 [MAX_LOGGED] 个请求（请求体最多保留 4 KiB），供测试与示例页面使用（更早的会被丢弃）。 */
    val requests = CopyOnWriteArrayList<CYLLocalRequest>()

    val isRunning: Boolean get() = boundPort != 0

    /** [EN] The port, 0 while stopped. [CN] 端口；停止时为 0。 */
    val port: Int get() = boundPort

    /** [EN] "http://<host>:<port>"; `127.0.0.1` and `localhost` are two origins of one server. [CN] "http://<host>:<port>"；`127.0.0.1` 与 `localhost` 是同一服务的两个来源。 */
    fun origin(host: String = "127.0.0.1") = "http://$host:$port"

    /** [EN] Answers [prefix] and the paths below it (whole path parts). [CN] 处理 [prefix] 及其下的路径（按完整路径段）。 */
    fun route(prefix: String, handler: (CYLLocalRequest) -> CYLLocalResponse) {
        routes.removeAll { it.prefix == prefix }
        routes.add(Route(prefix, handler))
    }

    // [EN] Whether a route answers [path] with 200: asks its handler with an empty request. [CN] 是否有路由以 200 应答 [path]：用空请求询问其处理器。
    internal fun answers(path: String): Boolean {
        val route = routes.filter { cylMatches(path, it.prefix) }.maxByOrNull { it.prefix.length } ?: return false
        return runCatching { route.handler(CYLLocalRequest("GET", path, "", emptyMap(), ByteArray(0))).status == 200 }.getOrDefault(false)
    }

    /**
     * [EN] Serves the files below [prefix] from [assets] (`<prefix>index.html`, a path ending in `/` serves `index.html`). The path is
     *      percent-decoded once; a `..` part, a backslash, a NUL or a wrong encoding is a 404 (two dots inside a name are served). The MIME
     *      type comes from the extension ([mimeOf]).
     * [CN] 从 [assets] 提供 [prefix] 之下的文件（路径以 `/` 结尾时提供 `index.html`）。路径做一次百分号解码；`..` 路径段、反斜杠、NUL 或错误的
     *      编码返回 404（文件名内的两个点照常提供）。MIME 类型由扩展名决定（[mimeOf]）。
     */
    fun assetRoute(prefix: String, assets: CYLLocalAssets, root: String = "") {
        route(prefix) { request ->
            // [EN] `+` is a plus sign in a path, not a space as in a query. [CN] 路径中的 `+` 就是加号，不像查询串中表示空格。
            val decoded = runCatching { URLDecoder.decode(request.path.removePrefix(prefix).replace("+", "%2B"), "UTF-8") }.getOrNull()
            // [EN] A prefix without its closing slash leaves one here. [CN] 不带末尾斜杠的前缀会在此留下一个斜杠。
            var rel = decoded.orEmpty().trimStart('/')
            if (rel.isEmpty() || rel.endsWith("/")) rel += "index.html"
            val file = (root.trimEnd('/') + "/" + rel).trimStart('/')
            val refused = decoded == null || rel.split('/').any { it == ".." } || '\\' in rel || '\u0000' in rel
            val stream = if (refused) null else runCatching { assets.open(file) }.getOrNull()
            if (stream == null) CYLLocalResponse("not found: $file", 404, "text/plain; charset=utf-8")
            else CYLLocalResponse(200, stream.use { it.readBytes() }, mimeOf(file))
        }
    }

    /**
     * [EN] Starts listening on the loopback addresses and returns the port; a running server just returns its port. Ktor reports the real port only through a
     *      suspend call, so this blocks the calling thread until the port is bound (a few milliseconds; at most 3 s, then it throws; use [startAsync] to not block at all). That is safe on
     *      the main thread: the server runs on its own threads and never waits for the caller's.
     * [CN] 开始监听回环地址并返回端口；已运行则直接返回端口。Ktor 只能通过 suspend 调用得到真实端口，所以这里会阻塞调用线程直到端口绑定
     *      （几毫秒；最长 3 秒，超时抛出异常；完全不想阻塞请用 [startAsync]）。在主线程调用是安全的：服务运行在自己的线程上，不会等待调用者的线程。
     */
    @Synchronized
    fun start(): Int {
        if (isRunning) return port
        val began = System.nanoTime()
        // [EN] `localhost` names both loopback addresses and a browser asks `::1` first: both are held, or the port is not used.
        // [CN] `localhost` 同时指向两个回环地址，浏览器先访问 `::1`：两者都占住，否则不使用该端口。
        val addresses = if (cylBindable("::1", 0)) listOf("127.0.0.1", "::1") else listOf("127.0.0.1")
        var failure: Throwable? = null
        repeat(PORT_ATTEMPTS) {
            val wanted = choosePort().takeIf { it != 0 } ?: ServerSocket(0, 1, InetAddress.getByName("127.0.0.1")).use { it.localPort }
            if (addresses.all { cylBindable(it, wanted) }) {
                // [EN] An `Exception` tries the next port; an `Error` is thrown on. [CN] `Exception` 换下一个端口重试；`Error` 继续抛出。
                runCatching { listen(addresses, wanted) }
                    .onSuccess {
                        // [EN] The start cost, for the numbers in docs/Local-Server.md; android.util.Log is a stub that throws in JVM tests. [CN] 启动耗时，供 docs/Local-Server.md 的数字使用；JVM 测试中 android.util.Log 是会抛异常的桩。
                        runCatching { android.util.Log.i("CYLLocalServer", "started on port $boundPort in ${(System.nanoTime() - began) / 1_000_000} ms") }
                        return boundPort
                    }
                    .onFailure { failure = it as? Exception ?: throw it }
            }
        }
        throw IllegalStateException("no port is free on ${addresses.joinToString()}", failure)
    }

    private fun listen(addresses: List<String>, wanted: Int) {
        val executor = Executors.newFixedThreadPool(maxConnections) { runnable -> Thread(runnable, "CYLLocalServer").apply { isDaemon = true } }
        val dispatcher = executor.asCoroutineDispatcher()
        val server = embeddedServer(CIO, applicationEnvironment { }, configure = {
            addresses.forEach { address -> connector { host = address; port = wanted } }
            connectionIdleTimeoutSeconds = 15
        }) {
            intercept(ApplicationCallPipeline.Call) { withContext(dispatcher) { serve(call) } }
        }
        try {
            server.start(wait = false)
            boundPort = runBlocking { withTimeout(START_TIMEOUT_MS) { server.engine.resolvedConnectors().first().port } }
        } catch (error: Throwable) {
            runCatching { server.stop(0, STOP_TIMEOUT_MS) }
            executor.shutdownNow()
            throw error
        }
        engine = server
        pool = executor
    }

    /**
     * [EN] [start] on a background thread; [callback] gets the port or the failure, on that background thread (post to the main thread if it touches views).
     * [CN] 在后台线程上执行 [start]；[callback] 在该后台线程上收到端口或失败（若要操作视图，请自行切到主线程）。
     */
    fun startAsync(callback: (Result<Int>) -> Unit) {
        thread(isDaemon = true, name = "CYLLocalServer-start") { callback(runCatching { start() }) }
    }

    /** [EN] Stops listening and frees the port; requests in flight may fail. [CN] 停止监听并释放端口；进行中的请求可能失败。 */
    @Synchronized
    fun stop() {
        boundPort = 0
        // [EN] First the handlers are interrupted: the engine would wait for a running one. [CN] 先中断处理器：否则引擎会等待正在运行的处理器。
        pool?.shutdownNow()
        runCatching { engine?.stop(0, STOP_TIMEOUT_MS) }
        engine = null
        pool = null
    }

    // [EN] At most [maxConnections] request bodies are read at once, so slow senders cannot make the server buffer 8 MiB each without a bound; the others wait.
    // [CN] 同时最多读取 [maxConnections] 个请求体，慢速发送者无法让服务无限制地各缓存 8 MiB；其余请求等待。
    private val bodyPermits = kotlinx.coroutines.sync.Semaphore(maxConnections)

    private suspend fun serve(call: ApplicationCall) {
        val uri = call.request.uri
        val headers = HashMap<String, String>()
        // [EN] Repeated lines of one header are joined with ", " (RFC 9110), except `Cookie`: its lines are one list joined with "; " (RFC 6265, HTTP/2 splits it). [CN] 同名头的多行用 ", " 合并（RFC 9110），但 `Cookie` 例外：它的多行是一个以 "; " 连接的列表（RFC 6265，HTTP/2 会拆分它）。
        // [EN] `entries()` of the CIO engine gave only the last line of a repeated header, so every name is asked with `getAll`. [CN] CIO 引擎的 `entries()` 对重复的头只给出最后一行，因此对每个名称用 `getAll` 取全部。
        call.request.headers.names().forEach { name ->
            headers[name.lowercase()] = call.request.headers.getAll(name).orEmpty().joinToString(if (name.equals("Cookie", ignoreCase = true)) "; " else ", ")
        }
        val method = call.request.httpMethod.value
        val path = uri.substringBefore("?")
        val query = uri.substringAfter("?", "")
        // [EN] The token is checked before the body is read, so a caller without it cannot make the server buffer up to 8 MiB.
        // [CN] 先检查令牌再读取请求体，没有令牌的调用方无法让服务缓存最多 8 MiB 的数据。
        val withoutBody = CYLLocalRequest(method, path, query, headers, ByteArray(0))
        // [EN] FIX: a query token that cannot be decoded (`%zz`) is a wrong one (403), not a failure of the server (500). [CN] FIX: 无法解码的查询令牌（`%zz`）按错误令牌处理（403），而不是服务器故障（500）。
        val response = if (!cylAllowsHost(headers["host"].orEmpty(), hosts)) {
            log(withoutBody)
            CYLLocalResponse("forbidden: host not allowed", 403, "text/plain; charset=utf-8")
        } else if (token != null && runCatching { withoutBody.param("token") }.getOrNull() != token && headers["x-cyl-token"] != token) {
            log(withoutBody)
            CYLLocalResponse("forbidden: token missing or wrong", 403, "text/plain; charset=utf-8")
        } else {
            // [EN] A chunked body has no Content-Length, so it is counted while it is read. [CN] 分块请求体没有 Content-Length，所以边读边计数。
            val body = if ((call.request.contentLength() ?: 0L) > MAX_BODY) null else bodyPermits.withPermit { cylReadBody(call) }
            if (body == null) CYLLocalResponse("body too large", 413, "text/plain; charset=utf-8")
            else {
                val request = CYLLocalRequest(method, path, query, headers, body)
                log(request)
                // [EN] A prefix matches whole path parts, as on iOS: `/echo` answers `/echo` and `/echo/x`, never `/echoes`; a prefix ending in `/` answers what is below it. [CN] 前缀按完整路径段匹配，与 iOS 一致：`/echo` 匹配 `/echo` 与 `/echo/x`，不匹配 `/echoes`；以 `/` 结尾的前缀匹配其下的路径。
                val route = routes.filter { cylMatches(request.path, it.prefix) }.maxByOrNull { it.prefix.length }
                if (route == null) CYLLocalResponse("no route for ${request.path}", 404, "text/plain; charset=utf-8")
                else runCatching { route.handler(request) }.getOrElse { CYLLocalResponse("handler failed: $it", 500, "text/plain; charset=utf-8") }
            }
        }
        // [EN] Every answer, 403 and 413 included, closes the connection. [CN] 每个应答（包括 403 与 413）都关闭连接。
        call.response.header(HttpHeaders.Connection, "close")
        if (response.headers.none { it.first.equals("Cache-Control", ignoreCase = true) }) call.response.header(HttpHeaders.CacheControl, "no-store")
        // [EN] Ktor owns Content-Length (always the body size, a plain header would be refused). A Content-Type in `headers` overrides `contentType`.
        // [CN] Content-Length 由 Ktor 管理（总是响应体大小，作为普通头会被拒绝）。`headers` 中的 Content-Type 会覆盖 `contentType`。
        response.headers.filterNot { it.first.equals("Content-Type", true) || it.first.equals("Content-Length", true) }.forEach { call.response.header(it.first, it.second) }
        val type = response.headers.lastOrNull { it.first.equals("Content-Type", true) }?.second ?: response.contentType
        val mime = runCatching { ContentType.parse(type) }.getOrDefault(ContentType.Application.OctetStream)
        val httpStatus = HttpStatusCode(response.status, reason(response.status))
        if (call.request.httpMethod == HttpMethod.Head) {
            // [EN] HEAD: the headers of the answer and its length, no body (Ktor sends the body unless told otherwise; AutoHeadResponse is not installed).
            // [CN] HEAD：发送应答的头与长度，不发送响应体（不这样做 Ktor 会发送响应体；未安装 AutoHeadResponse）。
            val size = response.body.size.toLong()
            val headOnly: OutgoingContent = object : OutgoingContent.NoContent() {
                override val status: HttpStatusCode = httpStatus
                override val contentType: ContentType = mime
                override val contentLength: Long = size
            }
            call.respond(headOnly)
        } else {
            call.respondBytes(response.body, mime, httpStatus)
        }
    }

    private fun log(request: CYLLocalRequest) {
        if (!logsRequests) return
        val kept = if (request.body.size <= MAX_LOGGED_BODY) request else request.run {
            CYLLocalRequest(method, path, query, headers, body.copyOf(MAX_LOGGED_BODY), bodyCut = true)
        }
        // [EN] One lock for add and trim: from several handler threads, trimming without it could drop more than the oldest. [CN] 添加与裁剪用同一把锁：多个处理线程下，不加锁的裁剪可能丢掉不止最旧的那条。
        synchronized(requests) {
            requests.add(kept)
            while (requests.size > MAX_LOGGED) requests.removeAt(0)
        }
    }

    companion object {
        private const val MAX_LOGGED = 200
        private const val MAX_LOGGED_BODY = 4 * 1024
        private const val PORT_ATTEMPTS = 5
        private val LOOPBACK_HOSTS = listOf("127.0.0.1", "localhost", "[::1]")
        private const val START_TIMEOUT_MS = 3_000L
        private const val STOP_TIMEOUT_MS = 1_000L

        /** [EN] A random token (hex) for the constructor's `token`. [CN] 供构造参数 `token` 使用的随机令牌（十六进制）。 */
        fun randomToken(): String = ByteArray(16).also { SecureRandom().nextBytes(it) }.joinToString("") { "%02x".format(it) }

        /** [EN] The MIME type of a file name by extension (`.wasm` is `application/wasm`, which `instantiateStreaming` needs). [CN] 按扩展名得到 MIME 类型（`.wasm` 为 `application/wasm`，`instantiateStreaming` 需要）。 */
        fun mimeOf(name: String): String = when (name.substringAfterLast('.', "").lowercase()) {
            "html", "htm" -> "text/html; charset=utf-8"
            "js", "mjs" -> "text/javascript; charset=utf-8"
            "css" -> "text/css; charset=utf-8"
            "json" -> "application/json; charset=utf-8"
            "wasm" -> "application/wasm"
            "txt" -> "text/plain; charset=utf-8"
            "svg" -> "image/svg+xml"
            "png" -> "image/png"
            "jpg", "jpeg" -> "image/jpeg"
            "gif" -> "image/gif"
            "webp" -> "image/webp"
            "mp4" -> "video/mp4"
            "mp3" -> "audio/mpeg"
            else -> "application/octet-stream"
        }

        private fun reason(status: Int) = when (status) {
            200 -> "OK"; 204 -> "No Content"; 301 -> "Moved Permanently"; 302 -> "Found"; 304 -> "Not Modified"
            400 -> "Bad Request"; 401 -> "Unauthorized"; 403 -> "Forbidden"; 404 -> "Not Found"; 413 -> "Payload Too Large"; 418 -> "I'm a teapot"
            500 -> "Internal Server Error"; 503 -> "Service Unavailable"
            else -> "Status"
        }
    }
}
