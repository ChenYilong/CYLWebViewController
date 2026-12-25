package com.cyl.webview

import java.net.HttpURLConnection
import java.net.ServerSocket
import java.net.URL
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

// [EN] The one server of a wrapper (Flutter, React Native): start, stop and what a second start gets.
// [CN] 封装层（Flutter、React Native）唯一的服务：启动、停止，以及第二次启动得到什么。
class CYLLocalServerHostTest {
    private val host = CYLLocalServerHost { path -> if (path == "web/page.html") "hello".byteInputStream() else null }

    @After
    fun stop() = host.stop()

    private fun refused(block: () -> Unit) = assertTrue(runCatching(block).exceptionOrNull() is IllegalStateException)

    private fun status(port: Int, path: String): Int {
        val connection = URL("http://127.0.0.1:$port$path").openConnection() as HttpURLConnection
        connection.instanceFollowRedirects = false
        return try { connection.responseCode } finally { connection.disconnect() }
    }

    @Test
    fun aSecondStartWithTheSameOptionsGetsTheSameServer() {
        val first = host.start(null, true)
        assertEquals(first, host.start(null, true))
        // [EN] So does a start that names the token the first one made. [CN] 带上第一次生成的令牌再启动，结果相同。
        assertEquals(first, host.start(first.token, true))
        assertTrue(host.isRunning)
    }

    // [EN] A caller that asks for a token must not get a server that is open, or one that wants another token. [CN] 要求令牌的调用方不能拿到开放的服务，或要求另一个令牌的服务。
    @Test
    fun aSecondStartWithOtherOptionsIsAnError() {
        val first = host.start(null, true)
        refused { host.start("secret", true) }
        refused { host.start(null, false) }
        refused { host.start(null, true, listOf("api.cyl.test")) }
        assertEquals(200, status(first.port, "/status/200?token=${first.token}"))
    }

    @Test
    fun theBuiltInRoutesAreThereOnlyWhenAskedFor() {
        val port = host.start("t", true).port
        assertEquals(200, status(port, "/web/page.html?token=t"))
        assertEquals(204, status(port, "/status/204?token=t"))
        assertEquals(302, status(port, "/sso/start?token=t"))
        assertEquals(403, status(port, "/status/204"))
        host.stop()
        val bare = host.start(null, false).port
        assertEquals(404, status(bare, "/status/204"))
        assertEquals(404, status(bare, "/web/page.html"))
    }

    // [EN] A start still queued when the wrapper's instance ends must not leave a server behind. [CN] 封装实例结束时仍在排队的启动不能留下服务。
    // [EN] Nothing reads a wrapper's request log, so none is kept. [CN] 封装层的请求日志没有读取者，因此不保存。
    @Test
    fun aWrappersServerKeepsNoRequests() {
        val started = host.start(null, true)
        assertEquals(200, status(started.port, "/status/200?token=${started.token}"))
        assertEquals(0, host.loggedRequests)
    }

    // [EN] The example routes are never open: without a token of the app's, one is made and returned. [CN] 示例路由从不开放：应用未给令牌时生成一个并返回。
    @Test
    fun theExampleRoutesAlwaysWantAToken() {
        val started = host.start(null, true)
        assertEquals(32, started.token?.length)
        assertEquals(403, status(started.port, "/status/200"))
        assertEquals(200, status(started.port, "/status/200?token=${started.token}"))
        host.stop()
        assertTrue(host.start(null, true).token != started.token)
        host.stop()
        assertEquals(null, host.start(null, false).token)
    }

    @Test
    fun anEmptyTokenStartsNothing() {
        assertTrue(runCatching { host.start("", true) }.exceptionOrNull() is IllegalArgumentException)
        assertFalse(host.isRunning)
    }

    @Test
    fun aClosedHostStartsNothing() {
        val port = host.start(null, true).port
        host.close()
        ServerSocket(port).close()
        refused { host.start(null, true) }
        assertFalse(host.isRunning)
    }

    @Test
    fun stopFreesThePortAndAStartAfterItWorks() {
        host.stop()
        val port = host.start(null, true).port
        host.stop()
        host.stop()
        assertFalse(host.isRunning)
        ServerSocket(port).close()
        assertEquals(200, status(host.start("other", true).port, "/status/200?token=other"))
    }
}
