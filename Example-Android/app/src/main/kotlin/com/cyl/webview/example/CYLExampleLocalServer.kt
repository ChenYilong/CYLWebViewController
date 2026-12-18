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
    private val server = CYLLocalServer()

    val port: Int get() = server.port

    /** [EN] Starts the server if it is not running; returns the port. [CN] 未运行则启动；返回端口。 */
    @Synchronized
    fun start(context: Context): Int {
        if (server.isRunning) return server.port
        server.assetRoute("/web/", context.applicationContext.assets.asLocalAssets(), root = "web")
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
            CYLLocalResponse.redirect(server.origin("localhost") + "/sso/hop?start=" + enc(it.headers["cookie"]), listOf("Set-Cookie" to "sid=chain; Path=/"))
        }
        server.route("/sso/hop") {
            CYLLocalResponse.redirect(server.origin("127.0.0.1") + "/sso/final?start=" + enc(it.param("start")) + "&hop=" + enc(it.headers["cookie"]), listOf("Set-Cookie" to "hop=chain; Path=/"))
        }
        server.route("/sso/final") {
            CYLLocalResponse.redirect("/web/local/sso.html?start=" + enc(it.param("start")) + "&hop=" + enc(it.param("hop")) + "&final=" + enc(it.headers["cookie"]))
        }
        return server.start()
    }

    /** [EN] Replaces `{port}` of a catalog URL with the running port. [CN] 把目录 URL 中的 `{port}` 换成运行中的端口。 */
    fun resolve(url: String) = url.replace("{port}", port.toString())

    private fun enc(text: String?) = URLEncoder.encode(text ?: "(none)", "UTF-8")

    private fun echo(request: com.cyl.webview.CYLLocalRequest) = CYLLocalResponse(
        JSONObject().put("method", request.method).put("contentType", request.headers["content-type"] ?: JSONObject.NULL)
            .put("body", request.bodyText).put("length", request.body.size).toString().replace("\\/", "/"),
        contentType = "application/json; charset=utf-8",
    )
}
