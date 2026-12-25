package com.cyl.webview.example

import com.cyl.webview.CYLLocalRequest
import com.cyl.webview.CYLLocalServer
import java.net.HttpURLConnection
import java.net.URL
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * [EN] The example server's token wiring: the placeholder resolution, the redirect handlers that copy the token, and the 403 of a request without it.
 *      The routes run on a real loopback server (no Android); the page route needs assets, so it is not part of it.
 * [CN] 示例服务的令牌接线：占位符解析、复制令牌的重定向处理器，以及不带令牌的请求得到 403。路由在真实回环服务上运行（不需要 Android）；页面路由需要 assets，所以不在其中。
 */
class CYLExampleLocalServerTest {
    private val token = "abc123"
    private val server = CYLLocalServer(token).also { CYLExampleLocalServer.addRoutes(it); it.start() }

    @After
    fun stop() = server.stop()

    private fun get(url: String, headers: Map<String, String> = emptyMap()): HttpURLConnection {
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.instanceFollowRedirects = false
        headers.forEach { connection.setRequestProperty(it.key, it.value) }
        connection.responseCode
        return connection
    }

    // [EN] The host mapping cards load the server under this name. [CN] 主机映射卡片以该域名访问服务。
    @Test
    fun theMappedNameOfTheExamplesIsAnswered() {
        val port = CYLExampleLocalServer.startWithoutPages()
        try {
            java.net.Socket("127.0.0.1", port).use { socket ->
                socket.soTimeout = 3000
                socket.getOutputStream().apply { write("GET /status/200?token=${CYLExampleLocalServer.token} HTTP/1.1\r\nHost: api.cyl.test:$port\r\nConnection: close\r\n\r\n".toByteArray()); flush() }
                assertEquals("HTTP/1.1 200", socket.getInputStream().bufferedReader().readLine().take(12))
            }
        } finally {
            CYLExampleLocalServer.stopForTest()
        }
    }

    @Test
    fun resolveFillsPortAndToken() {
        assertEquals("http://127.0.0.1:8080/cookie?token=t0", CYLExampleLocalServer.resolve("http://127.0.0.1:{port}/cookie?token={token}", 8080, "t0"))
        assertEquals("http://api.cyl.test:9/web/dns/burst.html?n=50&token=t0", CYLExampleLocalServer.resolve("http://api.cyl.test:{port}/web/dns/burst.html?n=50&token={token}", 9, "t0"))
    }

    @Test
    fun pathScenariosGetTheTokenPlaceholder() {
        assertEquals("http://127.0.0.1:{port}/sso/start?token={token}", CYLExampleScenarios.pathUrl("/sso/start"))
        assertEquals("http://127.0.0.1:{port}/slow?ms=1500&token={token}", CYLExampleScenarios.pathUrl("/slow?ms=1500"))
    }

    @Test
    fun withTokenAppendsOnlyWhenThereIsOne() {
        assertEquals("/x?a=1&token=a%2Bb", CYLExampleLocalServer.withToken("/x?a=1", "a+b"))
        assertEquals("/x?token=t", CYLExampleLocalServer.withToken("/x", "t"))
        assertEquals("/x?a=1", CYLExampleLocalServer.withToken("/x?a=1", null))
    }

    @Test
    fun requestWithoutTheTokenIs403() {
        for (path in listOf("/echo", "/status/200", "/cookie", "/dns", "/slow?ms=0", "/sso/start", "/sso/hop", "/sso/final")) {
            assertEquals(path, 403, get(server.origin() + path).responseCode)
        }
        assertEquals(403, get(server.origin() + "/status/200?token=wrong").responseCode)
        assertEquals(200, get(server.origin() + "/status/200?token=$token").responseCode)
        // [EN] The burst page asks it from another origin. [CN] 并发页面从另一个源请求它。
        assertEquals("*", get(server.origin() + "/status/200?token=$token").getHeaderField("Access-Control-Allow-Origin"))
        assertEquals(200, get(server.origin() + "/status/200", mapOf("x-cyl-token" to token)).responseCode)
    }

    // [EN] `/cookies` is an alias of `/cookie`; a route matches whole path parts, so it is registered on its own. [CN] `/cookies` 是 `/cookie` 的别名；路由按完整路径段匹配，因此单独注册。
    @Test
    fun cookiesIsAnAliasOfCookie() {
        for (path in listOf("/cookie", "/cookies")) {
            val connection = get(server.origin() + "$path?token=$token", mapOf("Cookie" to "cylJs=1"))
            assertEquals(path, 200, connection.responseCode)
            assertTrue(path, connection.inputStream.bufferedReader().readText().contains("cylJs=1"))
        }
    }

    @Test
    fun redirectChainKeepsTheTokenOverBothHosts() {
        // [EN] The app serves the chain's last page from its assets. [CN] 应用从 assets 提供链末页面。
        server.assetRoute("/web/", { java.io.ByteArrayInputStream(ByteArray(0)) }, root = "web")
        val hop = location(get(server.origin() + "/sso/start?token=$token"))
        assertTrue(hop, hop.startsWith("http://localhost:${server.port}/sso/hop?") && hop.endsWith("&token=$token"))
        val final = location(get(hop))
        assertTrue(final, final.startsWith("http://127.0.0.1:${server.port}/sso/final?") && final.endsWith("&token=$token"))
        val page = location(get(final))
        assertTrue(page, page.startsWith("/web/local/sso.html?") && page.endsWith("&token=$token"))
    }

    @Test
    fun echoSaysWhoSentTheRequest() {
        fun sentBy(headers: Map<String, String>): String {
            val connection = get(server.origin() + "/echo?token=$token", headers)
            return org.json.JSONObject(connection.inputStream.bufferedReader().readText()).getString("sentBy")
        }
        assertEquals("app", sentBy(emptyMap()))
        assertEquals("web view", sentBy(mapOf("X-Requested-With" to "com.cyl.webview.example")))
    }

    // [EN] Review of #68: a wrong token stops every step of the chain, and the helper adds the token of the request (none: unchanged).
    // [CN] #68 评审：错误的令牌会挡住链上每一步；辅助函数带上请求的令牌（没有则不变）。
    @Test
    fun wrongTokenStopsEveryStepOfTheChain() {
        for (path in listOf("/sso/start", "/sso/hop?start=x", "/sso/final?start=x&hop=y")) {
            assertEquals(path, 403, get(server.origin() + path + (if ('?' in path) "&" else "?") + "token=wrong").responseCode)
        }
    }

    @Test
    fun redirectWithTokenCarriesTheTokenOfTheRequest() {
        val with = CYLExampleLocalServer.redirectWithToken(CYLLocalRequest("GET", "/x", "token=$token", emptyMap(), ByteArray(0)), "/web/x?a=1")
        assertEquals("/web/x?a=1&token=$token", with.headers.first { it.first == "Location" }.second)
    }

    @Test
    fun thePagePrefixNeedsTheTokenToo() {
        // [EN] `/web/` is served by the core's assetRoute (the real one needs Android assets): the token check is the same for every route. [CN] `/web/` 由核心的 assetRoute 提供（真实的需要 Android assets）：令牌检查对所有路由相同。
        val pages = CYLLocalServer(token).also { it.assetRoute("/web/", com.cyl.webview.CYLLocalAssets { java.io.ByteArrayInputStream("page".toByteArray()) }, root = "web"); it.start() }
        try {
            assertEquals(403, get(pages.origin() + "/web/local/index.html").responseCode)
            assertEquals(403, get(pages.origin() + "/web/local/index.html?token=wrong").responseCode)
            assertEquals(200, get(pages.origin() + "/web/local/index.html?token=$token").responseCode)
        } finally {
            pages.stop()
        }
    }

    private fun location(connection: HttpURLConnection): String {
        assertEquals(302, connection.responseCode)
        return connection.getHeaderField("Location")
    }
}

/**
 * [EN] The real [CYLExampleLocalServer] object (its own token, its own routes), without the page route that needs Android assets: removing the token from the object fails here.
 * [CN] 真实的 [CYLExampleLocalServer] 对象（它自己的令牌和路由），不含需要 Android assets 的页面路由：从对象中去掉令牌会在这里失败。
 */
class CYLExampleLocalServerObjectTest {
    @After
    fun stop() = CYLExampleLocalServer.stopForTest()

    private fun code(url: String): Int = (URL(url).openConnection() as HttpURLConnection).apply { instanceFollowRedirects = false }.responseCode

    @Test
    fun theRealServerRunsWithItsOwnToken() {
        assertTrue("the token is a random hex string", CYLExampleLocalServer.token.matches(Regex("[0-9a-f]{32}")))
        val base = "http://127.0.0.1:${CYLExampleLocalServer.startWithoutPages()}"
        for (path in listOf("/echo", "/status/200", "/cookie", "/dns", "/sso/start", "/sso/hop", "/sso/final")) {
            assertEquals(path, 403, code(base + path))
        }
        assertEquals(200, code(base + "/status/200?token=" + CYLExampleLocalServer.token))
    }
}
