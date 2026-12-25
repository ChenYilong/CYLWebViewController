package com.cyl.webview

import android.annotation.SuppressLint
import android.net.http.SslError
import android.util.Log
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.view.View
import android.webkit.SslErrorHandler
import android.webkit.WebView
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.net.InetAddress
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.util.concurrent.CopyOnWriteArrayList
import javax.net.ssl.KeyManagerFactory
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLServerSocket
import javax.net.ssl.SSLSocket
import kotlin.concurrent.thread
import org.junit.After
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] A certificate error on a real Android WebView for a navigation that no `WebViewClient` callback announces: a form
 *      POST. The TLS server uses a key made in `AndroidKeyStore`, whose certificate is signed by nobody.
 * [CN] 真实 Android WebView 上，没有任何 `WebViewClient` 回调预告的导航（表单 POST）遇到证书错误。TLS 服务使用
 *      `AndroidKeyStore` 生成的密钥，其证书没有任何机构签名。
 */
@RunWith(AndroidJUnit4::class)
class CYLWebViewSslErrorInstrumentedTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val alias = "cylSslErrorTest"
    private lateinit var tls: SSLServerSocket
    private lateinit var server: CYLTestServer

    @Before
    fun setUp() {
        KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore").apply {
            initialize(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_SIGN)
                .setDigests(KeyProperties.DIGEST_NONE, KeyProperties.DIGEST_SHA256, KeyProperties.DIGEST_SHA384, KeyProperties.DIGEST_SHA512)
                .build())
            generateKeyPair()
        }
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val keys = KeyManagerFactory.getInstance(KeyManagerFactory.getDefaultAlgorithm()).apply { init(store, null) }
        val context = SSLContext.getInstance("TLS").apply { init(keys.keyManagers, null, null) }
        tls = context.serverSocketFactory.createServerSocket(0, 8, InetAddress.getByName("127.0.0.1")) as SSLServerSocket
        thread(isDaemon = true) {
            while (!tls.isClosed) {
                val client = runCatching { tls.accept() }.getOrNull() ?: break
                // [EN] Answers when the client accepts the certificate; else the handshake fails here.
                // [CN] 客户端接受证书时给出应答；否则握手在此失败。
                thread(isDaemon = true) {
                    runCatching {
                        (client as SSLSocket).use {
                            val input = it.inputStream.bufferedReader()
                            while (!input.readLine().isNullOrEmpty()) Unit
                            val body = "<html><body>secure</body></html>"
                            it.outputStream.write(("HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nContent-Length: ${body.length}\r\n" +
                                "Cache-Control: no-store\r\nConnection: close\r\n\r\n$body").toByteArray())
                        }
                    }
                }
            }
        }
        server = CYLTestServer {
            CYLTestResponse("<html><body>form<form method=\"post\" action=\"https://127.0.0.1:${tls.localPort}/next\">" +
                "<input name=\"a\" value=\"1\"></form></body></html>")
        }
    }

    @After
    fun tearDown() {
        server.close()
        tls.close()
        KeyStore.getInstance("AndroidKeyStore").apply { load(null) }.deleteEntry(alias)
    }

    private fun <T> onMain(block: () -> T): T {
        var value: T? = null
        instrumentation.runOnMainSync { value = block() }
        @Suppress("UNCHECKED_CAST")
        return value as T
    }

    private fun waitUntil(condition: () -> Boolean): Boolean {
        val deadline = System.currentTimeMillis() + 30_000
        while (System.currentTimeMillis() < deadline) {
            if (condition()) return true
            Thread.sleep(100)
        }
        return condition()
    }

    // [EN] The https page is first shown by a client that accepts its certificate; Back to it, with the container's own client,
    //      meets the error. [CN] 先由接受证书的 client 显示 https 页面；换回容器自己的 client 后后退到它时遇到证书错误。
    @Test
    fun aBackNavigationEndedByACertificateErrorShowsTheError() {
        val failures = CopyOnWriteArrayList<String>()
        val finished = CopyOnWriteArrayList<String>()
        val secure = "https://127.0.0.1:${tls.localPort}/secure"
        val container = onMain { containerOn(failures, finished) }
        assertTrue("the first page did not load", waitUntil { finished.any { it.endsWith("/form") } })
        val own = onMain { container.webView.webViewClient }
        onMain {
            container.webView.webViewClient = object : CYLWebViewClient() {
                @SuppressLint("WebViewClientOnReceivedSslError")
                override fun onReceivedSslError(view: WebView, handler: SslErrorHandler, error: SslError) = handler.proceed()

                override fun onPageFinished(view: WebView, url: String?) {
                    super.onPageFinished(view, url)
                    finished.add(url.orEmpty())
                }
            }
            container.webView.loadUrl(secure)
        }
        assertTrue("the https page did not load", waitUntil { finished.contains(secure) })
        onMain { container.webView.loadUrl(server.origin() + "/second") }
        assertTrue("the second page did not load", waitUntil { finished.any { it.endsWith("/second") } })
        onMain {
            container.webView.webViewClient = own
            container.webView.clearSslPreferences()
            assertTrue(container.goBack())
        }
        assertTrue("no error was shown: $failures", waitUntil { failures.any { it.startsWith("$secure SSL:") } })
        onMain { container.destroy() }
    }

    private fun containerOn(failures: MutableList<String>, finished: MutableList<String>): CYLWebViewContainer =
        object : CYLWebViewContainer(instrumentation.targetContext) {
            override fun onPageLoadFailed(url: String?, description: String?) {
                super.onPageLoadFailed(url, description)
                failures.add("$url $description")
            }

            override fun onPageFinished(url: String?) {
                super.onPageFinished(url)
                finished.add(url.orEmpty())
            }
        }.also {
            val view: View = it.createView()
            view.measure(View.MeasureSpec.makeMeasureSpec(1080, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(1920, View.MeasureSpec.EXACTLY))
            view.layout(0, 0, 1080, 1920)
            it.loadPage(server.origin() + "/form")
        }

    // [EN] 308: no callback names the target. The log tells which addresses `onPageFinished` carries. [CN] 308：没有回调预告目标地址。日志记录 `onPageFinished` 带的地址。
    @Test
    fun aRedirectedFormPostEndedByACertificateErrorShowsTheError() {
        val target = "https://127.0.0.1:${tls.localPort}/next"
        val redirecting = CYLTestServer { request ->
            if (request.method == "POST") CYLTestResponse("", "308 Permanent Redirect", listOf("Location: $target"))
            else CYLTestResponse("<html><body><form method=\"post\" action=\"/post\"><input name=\"a\" value=\"1\"></form></body></html>")
        }
        val failures = CopyOnWriteArrayList<String>()
        val finished = CopyOnWriteArrayList<String>()
        val container = onMain { containerOn(failures, finished) }
        assertTrue("the form page did not load", waitUntil { finished.any { it.endsWith("/form") } })
        onMain { container.loadPage(redirecting.origin() + "/form307") }
        assertTrue("the redirecting form did not load", waitUntil { finished.any { it.endsWith("/form307") } })
        finished.clear()
        onMain { container.webView.evaluateJavascript("document.forms[0].submit()", null) }
        val shown = waitUntil { failures.any { it.startsWith("$target SSL:") } }
        Log.i("CYLSslErrorTest", "finished=$finished failures=$failures view=${onMain { container.webView.url }}")
        assertTrue("no error was shown, finished=$finished", shown)
        onMain { container.destroy() }
        redirecting.close()
    }

    @Test
    fun aFormPostEndedByACertificateErrorShowsTheError() {
        val failures = CopyOnWriteArrayList<String>()
        val finished = CopyOnWriteArrayList<String>()
        val container = onMain { containerOn(failures, finished) }
        assertTrue("the form page did not load", waitUntil { finished.any { it.endsWith("/form") } })
        onMain { container.webView.evaluateJavascript("document.forms[0].submit()", null) }
        assertTrue("no error was shown", waitUntil { failures.any { it.startsWith("https://127.0.0.1:${tls.localPort}/next SSL:") } })
        onMain { container.destroy() }
    }
}
