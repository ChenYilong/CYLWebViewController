package com.cyl.webview

import java.net.URLEncoder
import org.json.JSONObject

/**
 * [EN] The built-in endpoints of the "Local server" scenarios (docs/Local-Server.md), for any [CYLLocalServer]: `/echo`, `/sso/start` ->
 *      `/sso/hop` -> `/sso/final`, `/status/<n>`, `/slow?ms=`, `/cookie`, `/dns`. The pages under `/web/` are not included: they come from the
 *      app's assets ([CYLLocalServer.assetRoute]).
 * [CN] “Local server”场景的内置接口（docs/Local-Server.md），可装到任意 [CYLLocalServer] 上：`/echo`、`/sso/start` -> `/sso/hop` -> `/sso/final`、
 *      `/status/<n>`、`/slow?ms=`、`/cookie`、`/dns`。不包含 `/web/` 下的页面：它们来自 App 的 assets（[CYLLocalServer.assetRoute]）。
 */
object CYLLocalServerExampleRoutes {
    fun addTo(server: CYLLocalServer) {
        server.route("/echo", ::echo)
        // [EN] The burst page asks it from another origin. [CN] 并发页面从另一个源请求它。
        server.route("/status/") {
            CYLLocalResponse("status ${it.path.substringAfterLast('/')}", it.path.substringAfterLast('/').toIntOrNull() ?: 400, "text/plain; charset=utf-8",
                headers = listOf("Access-Control-Allow-Origin" to "*"))
        }
        server.route("/slow") {
            val ms = (it.param("ms")?.toLongOrNull() ?: 1000).coerceIn(0, 10_000)
            Thread.sleep(ms)
            CYLLocalResponse("slow done after $ms ms", contentType = "text/plain; charset=utf-8")
        }
        // [EN] `/cookies` is an alias of `/cookie`; no page asks for it. [CN] `/cookies` 是 `/cookie` 的别名；没有页面请求它。
        for (path in listOf("/cookie", "/cookies")) server.route(path) {
            CYLLocalResponse("Cookie header the server got: ${it.headers["cookie"] ?: "(none)"}", contentType = "text/plain; charset=utf-8",
                headers = listOf("Set-Cookie" to "cylLocal=1; Path=/; Max-Age=60"))
        }
        server.route("/dns") { CYLLocalResponse("host ${it.host}", contentType = "text/plain; charset=utf-8") }
        // [EN] The single sign-on style chain over two hosts of one server; each hop passes on the Cookie header it received. [CN] 同一服务两个主机之间的单点登录式重定向链；每一跳把收到的 Cookie 头传下去。
        server.route("/sso/start") {
            redirectWithToken(it, server.origin("localhost") + "/sso/hop?start=" + enc(it.headers["cookie"]), listOf("Set-Cookie" to "sid=chain; Path=/; Max-Age=60"))
        }
        server.route("/sso/hop") {
            redirectWithToken(it, server.origin("127.0.0.1") + "/sso/final?start=" + enc(it.param("start")) + "&hop=" + enc(it.headers["cookie"]), listOf("Set-Cookie" to "hop=chain; Path=/; Max-Age=60"))
        }
        server.route("/sso/final") {
            // [EN] The page is the example app's; another app gets the three values as text. [CN] 该页面属于示例应用；其他应用得到文本形式的三个值。
            if (server.answers("/web/local/sso.html")) {
                redirectWithToken(it, "/web/local/sso.html?start=" + enc(it.param("start")) + "&hop=" + enc(it.param("hop")) + "&final=" + enc(it.headers["cookie"]))
            } else {
                CYLLocalResponse("start: ${it.param("start") ?: "(none)"}\nhop: ${it.param("hop") ?: "(none)"}\nfinal: ${it.headers["cookie"] ?: "(none)"}",
                    contentType = "text/plain; charset=utf-8")
            }
        }
    }

    /**
     * [EN] Adds `token=<token>` to [url] (a redirect cannot carry a header, so the redirect handlers pass the token on in the query); [url] is unchanged when
     *      [token] is null, so a request that came without one stays without one.
     * [CN] 给 [url] 加上 `token=<令牌>`（重定向不能带头，所以重定向处理器把令牌放在查询参数里传下去）；[token] 为 null 时原样返回。
     */
    fun withToken(url: String, token: String?): String =
        if (token == null) url else url + (if ('?' in url) "&" else "?") + "token=" + URLEncoder.encode(token, "UTF-8")

    /**
     * [EN] One place for the redirect handlers: the redirect to [url] carries the token of [request] (none: unchanged), with the given headers.
     * [CN] 重定向处理器的统一入口：重定向到 [url]，并带上 [request] 的令牌（没有则不变），可附加响应头。
     */
    fun redirectWithToken(request: CYLLocalRequest, url: String, headers: List<Pair<String, String>> = emptyList()) =
        CYLLocalResponse.redirect(withToken(url, request.param("token")), headers)

    private fun enc(text: String?) = URLEncoder.encode(text ?: "(none)", "UTF-8")

    private fun echo(request: CYLLocalRequest) = CYLLocalResponse(
        JSONObject().put("method", request.method).put("contentType", request.headers["content-type"] ?: JSONObject.NULL)
            .put("body", request.bodyText).put("length", request.body.size)
            // [EN] Who sent it: a web view adds `X-Requested-With` and `Sec-Fetch-*`, the app's own connection (the Ajax hook) does not. [CN] 谁发的：WebView 会加 `X-Requested-With` 与 `Sec-Fetch-*`，App 自己的连接（Ajax hook）不会。
            .put("sentBy", if (request.headers.containsKey("x-requested-with") || request.headers.containsKey("sec-fetch-mode")) "web view" else "app").toString().replace("\\/", "/"),
        contentType = "application/json; charset=utf-8",
    )
}
