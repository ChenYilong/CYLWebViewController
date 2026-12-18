package com.cyl.webview

import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.net.URLDecoder
import java.security.SecureRandom
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import kotlin.concurrent.thread

/**
 * [EN] One request of [CYLLocalServer]. Header names are lower case; [host] is the Host header (so a handler can tell `127.0.0.1` from `localhost`).
 * [CN] [CYLLocalServer] 收到的一个请求。请求头名称为小写；[host] 是 Host 头（处理器据此区分 `127.0.0.1` 与 `localhost`）。
 */
class CYLLocalRequest(val method: String, val path: String, val query: String, val headers: Map<String, String>, val body: ByteArray) {
    val host: String get() = headers["host"].orEmpty()
    val bodyText: String get() = String(body, Charsets.UTF_8)

    /** [EN] The decoded value of a query parameter, or null. [CN] 查询参数解码后的值，没有则为 null。 */
    fun param(name: String): String? = query.split("&").firstOrNull { it.substringBefore("=") == name }
        ?.substringAfter("=", "")?.let { URLDecoder.decode(it, "UTF-8") }
}

/**
 * [EN] The answer of a handler. [headers] are (name, value) pairs, so `Set-Cookie` can repeat. `Content-Length` and `Connection: close` are added by the server.
 * [CN] 处理器的应答。[headers] 是（名称，值）对，因此 `Set-Cookie` 可以重复。`Content-Length` 与 `Connection: close` 由服务器添加。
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

/**
 * [EN] A small HTTP/1.1 server on the loopback address, for test pages and scenarios and for pages that need a `http://localhost` origin
 *      (docs/Local-Server.md). Dependency free, on JDK sockets. It binds `127.0.0.1` only, with a port the system assigns ([start] returns it),
 *      answers one request per connection (`Connection: close`) on a thread of a pool of at most [maxConnections], and routes by path prefix
 *      (the longest prefix wins; no route is a 404). With a [token], a request must carry it as the `token` query parameter or the
 *      `x-cyl-token` header, else it gets a 403. The server dies with the process: start it again after a restart. An app that loads it
 *      needs a Network Security Config allowing cleartext to `127.0.0.1` / `localhost`; the library cannot set it for the app.
 * [CN] 回环地址上的小型 HTTP/1.1 服务，用于测试页面与场景，以及需要 `http://localhost` 来源的页面（docs/Local-Server.md）。无依赖，基于 JDK socket。
 *      只绑定 `127.0.0.1`，端口由系统分配（[start] 返回），每个连接只处理一个请求（`Connection: close`），线程池最多 [maxConnections] 个线程，
 *      按路径前缀路由（最长前缀优先；无匹配返回 404）。设置了 [token] 时，请求必须以 `token` 查询参数或 `x-cyl-token` 头带上它，否则返回 403。
 *      服务随进程消失：重启后需再次启动。加载它的 App 需要 Network Security Config 允许对 `127.0.0.1` / `localhost` 的明文流量，库无法替 App 设置。
 */
class CYLLocalServer(private val token: String? = null, private val maxConnections: Int = 16) {
    private class Route(val prefix: String, val handler: (CYLLocalRequest) -> CYLLocalResponse)

    private val routes = CopyOnWriteArrayList<Route>()
    @Volatile private var socket: ServerSocket? = null
    private var pool: ExecutorService? = null
    private var acceptor: Thread? = null

    /** [EN] Every request received since [start], for tests and for the example's pages. [CN] 自 [start] 起收到的所有请求，供测试与示例页面使用。 */
    val requests = CopyOnWriteArrayList<CYLLocalRequest>()

    val isRunning: Boolean get() = socket?.isClosed == false

    /** [EN] The port, 0 while stopped. [CN] 端口；停止时为 0。 */
    val port: Int get() = if (isRunning) socket!!.localPort else 0

    /** [EN] "http://<host>:<port>"; `127.0.0.1` and `localhost` are two origins of one server. [CN] "http://<host>:<port>"；`127.0.0.1` 与 `localhost` 是同一服务的两个来源。 */
    fun origin(host: String = "127.0.0.1") = "http://$host:$port"

    /** [EN] Answers every path that starts with [prefix]. [CN] 处理所有以 [prefix] 开头的路径。 */
    fun route(prefix: String, handler: (CYLLocalRequest) -> CYLLocalResponse) {
        routes.removeAll { it.prefix == prefix }
        routes.add(Route(prefix, handler))
    }

    /**
     * [EN] Serves the files below [prefix] from [assets] (`<prefix>index.html`, a path ending in `/` serves `index.html`); `..` is refused.
     *      The MIME type comes from the extension ([mimeOf]).
     * [CN] 从 [assets] 提供 [prefix] 之下的文件（路径以 `/` 结尾时提供 `index.html`）；拒绝 `..`。MIME 类型由扩展名决定（[mimeOf]）。
     */
    fun assetRoute(prefix: String, assets: CYLLocalAssets, root: String = "") {
        route(prefix) { request ->
            var rel = request.path.removePrefix(prefix)
            if (rel.isEmpty() || rel.endsWith("/")) rel += "index.html"
            val file = (root.trimEnd('/') + "/" + rel).trimStart('/')
            val stream = if (".." in rel) null else runCatching { assets.open(file) }.getOrNull()
            if (stream == null) CYLLocalResponse("not found: $file", 404, "text/plain; charset=utf-8")
            else CYLLocalResponse(200, stream.use { it.readBytes() }, mimeOf(file))
        }
    }

    /** [EN] Starts listening on 127.0.0.1 and returns the port; a running server just returns its port. [CN] 开始监听 127.0.0.1 并返回端口；已运行则直接返回端口。 */
    @Synchronized
    fun start(): Int {
        if (isRunning) return port
        val server = ServerSocket(0, 50, InetAddress.getByName("127.0.0.1"))
        val executor = Executors.newFixedThreadPool(maxConnections) { runnable -> Thread(runnable, "CYLLocalServer").apply { isDaemon = true } }
        socket = server
        pool = executor
        acceptor = thread(isDaemon = true, name = "CYLLocalServer-accept") {
            while (!server.isClosed) {
                val client = runCatching { server.accept() }.getOrNull() ?: break
                runCatching { executor.execute { runCatching { client.use { serve(it) } } } }.onFailure { runCatching { client.close() } }
            }
        }
        return server.localPort
    }

    /** [EN] Stops listening and frees the port; requests in flight may fail. [CN] 停止监听并释放端口；进行中的请求可能失败。 */
    @Synchronized
    fun stop() {
        runCatching { socket?.close() }
        // [EN] Closing a ServerSocket that another thread is blocked in `accept()` on may leave the listener open until that thread
        //      returns (seen on Linux: a connect right after `stop()` still succeeded). Wait for the accept loop, so that "stopped" means "port free".
        // [CN] 另一个线程正阻塞在 `accept()` 时关闭 ServerSocket，监听可能要等该线程返回才真正释放（Linux 上所见：`stop()` 之后立即连接仍然成功）。
        //      等待 accept 循环结束，这样“已停止”就意味着“端口已释放”。
        runCatching { acceptor?.join(2_000) }
        pool?.shutdownNow()
        socket = null
        pool = null
        acceptor = null
    }

    private fun serve(client: Socket) {
        client.soTimeout = 15_000
        val request = read(client.getInputStream()) ?: return
        requests.add(request)
        val response = when {
            token != null && request.param("token") != token && request.headers["x-cyl-token"] != token ->
                CYLLocalResponse("forbidden: token missing or wrong", 403, "text/plain; charset=utf-8")
            else -> {
                val route = routes.filter { request.path.startsWith(it.prefix) }.maxByOrNull { it.prefix.length }
                if (route == null) CYLLocalResponse("no route for ${request.path}", 404, "text/plain; charset=utf-8")
                else runCatching { route.handler(request) }.getOrElse { CYLLocalResponse("handler failed: $it", 500, "text/plain; charset=utf-8") }
            }
        }
        val head = StringBuilder("HTTP/1.1 ${response.status} ${reason(response.status)}\r\n")
        head.append("Content-Type: ${response.contentType}\r\nContent-Length: ${response.body.size}\r\nConnection: close\r\n")
        if (response.headers.none { it.first.equals("Cache-Control", ignoreCase = true) }) head.append("Cache-Control: no-store\r\n")
        response.headers.forEach { head.append("${it.first}: ${it.second}\r\n") }
        head.append("\r\n")
        client.getOutputStream().apply {
            write(head.toString().toByteArray(Charsets.ISO_8859_1))
            if (request.method != "HEAD") write(response.body)
            flush()
        }
    }

    private fun read(input: InputStream): CYLLocalRequest? {
        val head = ByteArrayOutputStream()
        var tail = 0
        while (tail != 0x0d0a0d0a) {
            val byte = input.read()
            if (byte < 0 || head.size() > 65_536) return null
            head.write(byte)
            tail = (tail shl 8) or byte
        }
        val lines = head.toString("ISO-8859-1").trim().split("\r\n")
        val parts = lines[0].split(" ")
        if (parts.size < 2) return null
        val headers = lines.drop(1).filter { ':' in it }.associate { it.substringBefore(":").lowercase() to it.substringAfter(":").trim() }
        val length = headers["content-length"]?.toIntOrNull() ?: 0
        if (length < 0 || length > MAX_BODY) return null
        val body = ByteArray(length)
        var done = 0
        while (done < length) {
            val count = input.read(body, done, length - done)
            if (count < 0) return null
            done += count
        }
        val target = parts[1]
        return CYLLocalRequest(parts[0], target.substringBefore("?"), target.substringAfter("?", ""), headers, body)
    }

    companion object {
        private const val MAX_BODY = 8 * 1024 * 1024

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
            400 -> "Bad Request"; 401 -> "Unauthorized"; 403 -> "Forbidden"; 404 -> "Not Found"; 418 -> "I'm a teapot"
            500 -> "Internal Server Error"; 503 -> "Service Unavailable"
            else -> "Status"
        }
    }
}
