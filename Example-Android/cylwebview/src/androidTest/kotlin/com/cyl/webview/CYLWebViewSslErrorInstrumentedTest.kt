package com.cyl.webview

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.view.View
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
                // [EN] The WebView refuses the certificate, so the handshake fails here. [CN] WebView 拒绝该证书，握手在此失败。
                thread(isDaemon = true) { runCatching { (client as SSLSocket).use { it.startHandshake() } } }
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

    @Test
    fun aFormPostEndedByACertificateErrorShowsTheError() {
        val failures = CopyOnWriteArrayList<String>()
        val finished = CopyOnWriteArrayList<String>()
        val container = onMain {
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
        }
        assertTrue("the form page did not load", waitUntil { finished.any { it.endsWith("/form") } })
        onMain { container.webView.evaluateJavascript("document.forms[0].submit()", null) }
        assertTrue("no error was shown", waitUntil { failures.any { it.startsWith("https://127.0.0.1:${tls.localPort}/next SSL:") } })
        onMain { container.destroy() }
    }
}
