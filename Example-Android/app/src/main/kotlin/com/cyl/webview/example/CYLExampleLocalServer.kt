package com.cyl.webview.example

import android.content.Context
import com.cyl.webview.CYLLocalResponse
import com.cyl.webview.CYLLocalServer
import com.cyl.webview.CYLLocalServerExampleRoutes
import com.cyl.webview.asLocalAssets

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
    // [EN] The host mapping cards reach the server as api.cyl.test. [CN] 主机映射卡片以 api.cyl.test 访问服务。
    private val server = CYLLocalServer(token, allowedHosts = listOf("api.cyl.test"))

    val port: Int get() = server.port

    /** [EN] Starts the server if it is not running; returns the port. [CN] 未运行则启动；返回端口。 */
    @Synchronized
    fun start(context: Context): Int {
        if (server.isRunning) return server.port
        server.assetRoute("/web/", context.applicationContext.assets.asLocalAssets(), root = "web")
        return begin()
    }

    /** [EN] The same server without the page route (it needs Android assets), so a JVM test can reach the real object, its token included. [CN] 同一个服务，但没有页面路由（它需要 Android assets），使 JVM 测试能访问真实对象（含其令牌）。 */
    @Synchronized
    internal fun startWithoutPages(): Int = if (server.isRunning) server.port else begin()

    internal fun stopForTest() = server.stop()

    private fun begin(): Int {
        addRoutes(server)
        return server.start()
    }

    /** [EN] The endpoints (everything but the pages), on any server so a test can run them. [CN] 各接口（页面除外），可装到任意服务上，便于测试。 */
    internal fun addRoutes(server: CYLLocalServer) = CYLLocalServerExampleRoutes.addTo(server)

    /** [EN] Replaces `{port}` and `{token}` of a catalog URL with the running port and this run's token. [CN] 把目录 URL 中的 `{port}`、`{token}` 换成运行中的端口和本次的令牌。 */
    fun resolve(url: String) = resolve(url, port, token)

    /** [EN] The pure part of [resolve]. [CN] [resolve] 的纯逻辑部分。 */
    fun resolve(url: String, port: Int, token: String) = url.replace("{port}", port.toString()).replace("{token}", token)

    /** [EN] The core's [CYLLocalServerExampleRoutes.withToken]. [CN] 核心的 [CYLLocalServerExampleRoutes.withToken]。 */
    fun withToken(url: String, token: String?): String = CYLLocalServerExampleRoutes.withToken(url, token)

    /** [EN] The core's [CYLLocalServerExampleRoutes.redirectWithToken]. [CN] 核心的 [CYLLocalServerExampleRoutes.redirectWithToken]。 */
    fun redirectWithToken(request: com.cyl.webview.CYLLocalRequest, url: String, headers: List<Pair<String, String>> = emptyList()) =
        CYLLocalServerExampleRoutes.redirectWithToken(request, url, headers)
}
