package com.cyl.webview.example

import android.content.Context
import com.cyl.webview.CYLLocalResponse
import com.cyl.webview.CYLLocalServer
import com.cyl.webview.asLocalAssets
import java.net.URLEncoder
import org.json.JSONObject

/**
 * [EN] The example's own web server on the phone (the core's [CYLLocalServer], docs/Local-Server.md), started the first time a "Local server"
 *      scenario of the Test panel runs. It serves the pages of Example-Shared/web from the assets under `/web/` and the endpoints that build
 *      the scenarios offline: `/echo`, `/sso/start` -> `/sso/hop` -> `/sso/final`, `/status/<n>`, `/slow?ms=`, `/cookie`, `/dns`.
 *      The server dies with the process; [start] starts it again.
 * [CN] 示例自己的手机端 Web 服务（核心的 [CYLLocalServer]，docs/Local-Server.md），在测试面板的“Local server”场景第一次运行时启动。
 *      它从 assets 的 `/web/` 提供 Example-Shared/web 的页面，并提供让场景离线可测的接口：`/echo`、`/sso/start` -> `/sso/hop` -> `/sso/final`、
 *      `/status/<n>`、`/slow?ms=`、`/cookie`、`/dns`。服务随进程消失；[start] 可再次启动。
 */
object CYLExampleLocalServer {
    // [EN] Loopback is open to every app on the phone, so the server wants a random token on every request (docs/Local-Server.md). [CN] 回环地址对手机上的所有 App 开放，所以服务要求每个请求都带随机令牌（docs/Local-Server.md）。
    val token: String = CYLLocalServer.randomToken()
    private val server = CYLLocalServer(token)

    val port: Int get() = server.port

    /** [EN] Starts the server if it is not running; returns the port. [CN] 未运行则启动；返回端口。 */
    @Synchronized
    fun start(context: Context): Int {
        if (server.isRunning) return server.port
        server.assetRoute("/web/", context.applicationContext.assets.asLocalAssets(), root = "web")
        addRoutes(server)
        return server.start()
    }

    /** [EN] The endpoints (everything but the pages), on any server so a test can run them. [CN] 各接口（页面除外），可装到任意服务上，便于测试。 */
    internal fun addRoutes(server: CYLLocalServer) {
        server.route("/echo", ::echo)
        server.route("/status/") { CYLLocalResponse("status ${it.path.substringAfterLast('/')}", it.path.substringAfterLast('/').toIntOrNull() ?: 400, "text/plain; charset=utf-8") }
        server.route("/slow") {
            val ms = (it.param("ms")?.toLongOrNull() ?: 1000).coerceIn(0, 10_000)
            Thread.sleep(ms)
            CYLLocalResponse("slow done after $ms ms", contentType = "text/plain; charset=utf-8")
        }
        server.route("/cookie") {
            CYLLocalResponse("Cookie header the server got: ${it.headers["cookie"] ?: "(none)"}", contentType = "text/plain; charset=utf-8",
                headers = listOf("Set-Cookie" to "cylLocal=1; Path=/"))
        }
        server.route("/dns") { CYLLocalResponse("host ${it.host}", contentType = "text/plain; charset=utf-8") }
        // [EN] The single sign-on style chain over two hosts of one server; each hop passes on the Cookie header it received. [CN] 同一服务两个主机之间的单点登录式重定向链；每一跳把收到的 Cookie 头传下去。
        server.route("/sso/start") {
            CYLLocalResponse.redirect(withToken(server.origin("localhost") + "/sso/hop?start=" + enc(it.headers["cookie"]), it.param("token")), listOf("Set-Cookie" to "sid=chain; Path=/"))
        }
        server.route("/sso/hop") {
            CYLLocalResponse.redirect(withToken(server.origin("127.0.0.1") + "/sso/final?start=" + enc(it.param("start")) + "&hop=" + enc(it.headers["cookie"]), it.param("token")), listOf("Set-Cookie" to "hop=chain; Path=/"))
        }
        server.route("/sso/final") {
            CYLLocalResponse.redirect(withToken("/web/local/sso.html?start=" + enc(it.param("start")) + "&hop=" + enc(it.param("hop")) + "&final=" + enc(it.headers["cookie"]), it.param("token")))
        }
    }

    /** [EN] Replaces `{port}` and `{token}` of a catalog URL with the running port and this run's token. [CN] 把目录 URL 中的 `{port}`、`{token}` 换成运行中的端口和本次的令牌。 */
    fun resolve(url: String) = resolve(url, port, token)

    /** [EN] The pure part of [resolve]. [CN] [resolve] 的纯逻辑部分。 */
    fun resolve(url: String, port: Int, token: String) = url.replace("{port}", port.toString()).replace("{token}", token)

    /**
     * [EN] Adds `token=<token>` to [url] (a redirect cannot carry a header, so the redirect handlers pass the token on in the query); [url] is unchanged when
     *      [token] is null, so a request that came without one stays without one.
     * [CN] 给 [url] 加上 `token=<令牌>`（重定向不能带头，所以重定向处理器把令牌放在查询参数里传下去）；[token] 为 null 时原样返回。
     */
    fun withToken(url: String, token: String?): String =
        if (token == null) url else url + (if ('?' in url) "&" else "?") + "token=" + URLEncoder.encode(token, "UTF-8")

    private fun enc(text: String?) = URLEncoder.encode(text ?: "(none)", "UTF-8")

    private fun echo(request: com.cyl.webview.CYLLocalRequest) = CYLLocalResponse(
        JSONObject().put("method", request.method).put("contentType", request.headers["content-type"] ?: JSONObject.NULL)
            .put("body", request.bodyText).put("length", request.body.size)
            // [EN] Who sent it: a web view adds `X-Requested-With` and `Sec-Fetch-*`, the app's own connection (the Ajax hook) does not. [CN] 谁发的：WebView 会加 `X-Requested-With` 与 `Sec-Fetch-*`，App 自己的连接（Ajax hook）不会。
            .put("sentBy", if (request.headers.containsKey("x-requested-with") || request.headers.containsKey("sec-fetch-mode")) "web view" else "app").toString().replace("\\/", "/"),
        contentType = "application/json; charset=utf-8",
    )
}
