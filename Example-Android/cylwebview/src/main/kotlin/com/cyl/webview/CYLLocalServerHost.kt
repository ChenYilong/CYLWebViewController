package com.cyl.webview

/** [EN] What a start of a wrapper's server gives back: its port and the token it wants, if any. [CN] 封装层启动服务的返回值：端口，以及服务要求的令牌（如有）。 */
internal data class CYLLocalServerStarted(val port: Int, val token: String?)

/**
 * [EN] The one [CYLLocalServer] a wrapper (the Flutter and React Native packages) gives its app. The example routes always want a token: without
 *      one from the app a random one is made and returned. A start while it runs returns the same server when the token, the routes and the host
 *      names asked for are the same, and fails otherwise: a caller that asks for a token must not get a server without it. After a hot restart the
 *      old server still runs; call stop() first when the token is made anew.
 * [CN] 封装层（Flutter、React Native 包）提供给 App 的唯一 [CYLLocalServer]。示例路由总是需要令牌：应用未给出时生成一个随机令牌并返回。运行中
 *      再次启动时，若令牌、路由与域名要求相同则返回同一服务，否则失败：要求令牌的调用方不能拿到没有令牌的服务。热重启后旧服务仍在运行；
 *      重新生成令牌时请先调用 stop()。
 */
internal class CYLLocalServerHost(private val assets: CYLLocalAssets) {
    private var server: CYLLocalServer? = null
    private var options: Triple<String?, Boolean, List<String>>? = null
    private var effectiveToken: String? = null
    private var closed = false

    internal val loggedRequests: Int @Synchronized get() = server?.requests?.size ?: 0

    val isRunning: Boolean @Synchronized get() = server?.isRunning == true

    @Synchronized
    fun start(token: String?, exampleRoutes: Boolean, allowedHosts: List<String> = emptyList()): CYLLocalServerStarted {
        check(!closed) { "the local server's host has ended" }
        server?.let {
            val (asked, routes, hosts) = checkNotNull(options)
            check(routes == exampleRoutes && hosts == allowedHosts && (token == asked || token != null && token == effectiveToken)) {
                "the local server is already running with another token, other routes or other host names; stop it first"
            }
            return CYLLocalServerStarted(it.port, effectiveToken)
        }
        val used = token ?: if (exampleRoutes) CYLLocalServer.randomToken() else null
        val fresh = CYLLocalServer(used, allowedHosts = allowedHosts)
        fresh.logsRequests = false
        if (exampleRoutes) {
            fresh.assetRoute("/web/", assets, root = "web")
            CYLLocalServerExampleRoutes.addTo(fresh)
        }
        val port = fresh.start()
        server = fresh
        options = Triple(token, exampleRoutes, allowedHosts)
        effectiveToken = used
        return CYLLocalServerStarted(port, used)
    }

    // [EN] The wrapper's instance ends: stop, and start nothing afterwards. [CN] 封装实例结束：停止，并且之后不再启动。
    @Synchronized
    fun close() {
        closed = true
        stop()
    }

    @Synchronized
    fun stop() {
        server?.stop()
        server = null
    }
}
