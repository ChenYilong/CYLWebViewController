package com.cyl.webview

import android.content.Context
import android.graphics.Bitmap
import android.util.AttributeSet
import android.webkit.JsPromptResult
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient

/**
 * [EN] A WebView with its JSBridge engine (iOS: `CYLWebView`). Subclass [CYLWebViewClient] and [CYLWebChromeClient] for
 *      your own clients; with other client classes, forward `onPageStarted`, `onPageFinished` and `onJsPrompt` to the
 *      engine yourself.
 * [CN] 自带 JSBridge 引擎的 WebView（iOS：`CYLWebView`）。自定义 client 请继承 [CYLWebViewClient] 与 [CYLWebChromeClient]；
 *      使用其他 client 类时，需自行把 `onPageStarted`、`onPageFinished` 与 `onJsPrompt` 转给引擎。
 */
open class CYLWebView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    config: CYLJSBridgeConfig = CYLJSBridgeConfig(),
) : WebView(context, attrs) {
    val engine: CYLJSBridgeEngine = CYLJSBridgeEngine.bridgeForWebView(this, config)

    init {
        settings.domStorageEnabled = true
        webViewClient = CYLWebViewClient()
        webChromeClient = CYLWebChromeClient()
    }
}

open class CYLWebViewClient : WebViewClient() {
    override fun onPageStarted(view: WebView, url: String?, favicon: Bitmap?) {
        super.onPageStarted(view, url, favicon)
        CYLJSBridgeEngine.engineOf(view)?.onPageStarted()
    }

    override fun onPageFinished(view: WebView, url: String?) {
        super.onPageFinished(view, url)
        CYLJSBridgeEngine.engineOf(view)?.onPageFinished()
    }
}

open class CYLWebChromeClient : WebChromeClient() {
    override fun onJsPrompt(view: WebView, url: String?, message: String?, defaultValue: String?, result: JsPromptResult): Boolean {
        if (CYLJSBridgeEngine.engineOf(view)?.handleJsPrompt(url, message, defaultValue, result) == true) return true
        return super.onJsPrompt(view, url, message, defaultValue, result)
    }
}
