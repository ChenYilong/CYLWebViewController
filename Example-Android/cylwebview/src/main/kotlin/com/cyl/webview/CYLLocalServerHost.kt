package com.cyl.webview

/**
 * [EN] The one [CYLLocalServer] a wrapper (the Flutter and React Native packages) gives its app. A start while it runs returns its port when the
 *      token and the routes asked for are the same, and fails otherwise: a caller that asks for a token must not get a server without it.
 * [CN] 封装层（Flutter、React Native 包）提供给 App 的唯一 [CYLLocalServer]。运行中再次启动时，若令牌与路由要求相同则返回其端口，否则失败：
 *      要求令牌的调用方不能拿到没有令牌的服务。
 */
internal class CYLLocalServerHost(private val assets: CYLLocalAssets) {
    private var server: CYLLocalServer? = null
    private var options: Pair<String?, Boolean>? = null

    val isRunning: Boolean @Synchronized get() = server?.isRunning == true

    @Synchronized
    fun start(token: String?, exampleRoutes: Boolean): Int {
        server?.let {
            check(options == token to exampleRoutes) { "the local server is already running with another token or other routes; stop it first" }
            return it.port
        }
        val fresh = CYLLocalServer(token)
        if (exampleRoutes) {
            fresh.assetRoute("/web/", assets, root = "web")
            CYLLocalServerExampleRoutes.addTo(fresh)
        }
        val port = fresh.start()
        server = fresh
        options = token to exampleRoutes
        return port
    }

    @Synchronized
    fun stop() {
        server?.stop()
        server = null
    }
}
