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
        val port = host.start(null, true)
        assertEquals(port, host.start(null, true))
        assertTrue(host.isRunning)
    }

    // [EN] A caller that asks for a token must not get a server that is open, or one that wants another token. [CN] 要求令牌的调用方不能拿到开放的服务，或要求另一个令牌的服务。
    @Test
    fun aSecondStartWithOtherOptionsIsAnError() {
        val port = host.start(null, true)
        refused { host.start("secret", true) }
        refused { host.start(null, false) }
        assertEquals(200, status(port, "/status/200"))
    }

    @Test
    fun theBuiltInRoutesAreThereOnlyWhenAskedFor() {
        val port = host.start("t", true)
        assertEquals(200, status(port, "/web/page.html?token=t"))
        assertEquals(204, status(port, "/status/204?token=t"))
        assertEquals(302, status(port, "/sso/start?token=t"))
        assertEquals(403, status(port, "/status/204"))
        host.stop()
        val bare = host.start(null, false)
        assertEquals(404, status(bare, "/status/204"))
        assertEquals(404, status(bare, "/web/page.html"))
    }

    // [EN] A start still queued when the wrapper's instance ends must not leave a server behind. [CN] 封装实例结束时仍在排队的启动不能留下服务。
    // [EN] Nothing reads a wrapper's request log, so none is kept. [CN] 封装层的请求日志没有读取者，因此不保存。
    @Test
    fun aWrappersServerKeepsNoRequests() {
        val port = host.start(null, true)
        assertEquals(200, status(port, "/status/200"))
        assertEquals(0, host.loggedRequests)
    }

    @Test
    fun aClosedHostStartsNothing() {
        val port = host.start(null, true)
        host.close()
        ServerSocket(port).close()
        refused { host.start(null, true) }
        assertFalse(host.isRunning)
    }

    @Test
    fun stopFreesThePortAndAStartAfterItWorks() {
        host.stop()
        val port = host.start(null, true)
        host.stop()
        host.stop()
        assertFalse(host.isRunning)
        ServerSocket(port).close()
        assertEquals(200, status(host.start("other", true), "/status/200?token=other"))
    }
}
