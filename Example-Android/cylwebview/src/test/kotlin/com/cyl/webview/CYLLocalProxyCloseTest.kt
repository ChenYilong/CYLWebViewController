package com.cyl.webview

import com.chenyilong.cyllocalproxy.CYLLocalProxy
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * [EN] The proxy behind `CYLWebViewHttpDns` when clients reset their connection in the middle of a CONNECT: no exception
 *      may leave a proxy thread (on Android that ends the app), and the next request works.
 * [CN] `CYLWebViewHttpDns` 背后的代理在客户端于 CONNECT 中途重置连接时：异常不得离开代理线程（在 Android 上会结束 App），且下一个请求可用。
 */
class CYLLocalProxyCloseTest {
    private val loopback = InetAddress.getByName("127.0.0.1")
    private val origin = ServerSocket(0, 500, loopback)
    private val accepted = CopyOnWriteArrayList<Socket>()
    private val uncaught = CopyOnWriteArrayList<Throwable>()
    private val previous = Thread.getDefaultUncaughtExceptionHandler()
    private val proxy = CYLLocalProxy()

    @After
    fun tearDown() {
        proxy.stop()
        origin.close()
        accepted.forEach { runCatching { it.close() } }
        Thread.setDefaultUncaughtExceptionHandler(previous)
    }

    @Test
    fun aClientThatResetsDuringAConnectLeavesTheProxyRunning() {
        Thread.setDefaultUncaughtExceptionHandler { _, error -> uncaught.add(error) }
        thread(isDaemon = true) {
            while (!origin.isClosed) accepted.add(runCatching { origin.accept() }.getOrNull() ?: break)
        }
        val port = proxy.start()
        val head = "CONNECT 127.0.0.1:${origin.localPort} HTTP/1.1\r\n\r\n".toByteArray()
        val clients = Executors.newFixedThreadPool(8)
        // [EN] The reset must arrive before the second relay direction starts, so it is tried many times.
        // [CN] 重置须在第二个转发方向开始之前到达，因此重复多次。
        repeat(3000) {
            clients.execute {
                runCatching {
                    Socket(loopback, port).use { client ->
                        client.soTimeout = 5_000
                        client.setSoLinger(true, 0)
                        client.getOutputStream().write(head)
                        client.getInputStream().read()
                    }
                }
            }
        }
        clients.shutdown()
        assertTrue(clients.awaitTermination(60, TimeUnit.SECONDS))
        Thread.sleep(500)
        assertEquals("${uncaught.size} exceptions left a proxy thread, the first: ${uncaught.firstOrNull()}", 0, uncaught.size)

        Socket(loopback, port).use { client ->
            client.soTimeout = 5_000
            client.getOutputStream().write(head)
            assertTrue(client.getInputStream().bufferedReader().readLine().startsWith("HTTP/1.1 200"))
        }
    }
}
