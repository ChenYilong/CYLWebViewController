package com.cyl.webview

import android.annotation.SuppressLint
import android.os.Handler
import android.os.Looper
import android.webkit.JavascriptInterface
import android.webkit.JsPromptResult
import android.webkit.WebView
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import org.json.JSONObject
import java.util.concurrent.Executor

/**
 * [EN] Settings of one engine.
 * [CN] 引擎的设置。
 *
 * @property allowedOriginRules [EN] the origins whose frames get the bridge (`androidx.webkit` origin rules, for example
 *   `"https://example.com"`, or the same with a wildcard subdomain). The default `"*"` is every frame of every page, as on iOS; an app that shows pages it does
 *   not own should name its origins. Only used where the WebView supports document-start scripts and message listeners
 *   ([CYLJSBridgeEngine.isOriginScoped]); on older WebViews every frame gets the bridge.
 *   [CN] 可以使用桥的来源（`androidx.webkit` 的来源规则）。默认 `"*"` 与 iOS 相同，即所有页面的所有 frame；展示非自有页面的 App 应指定来源。
 *   仅在 WebView 支持文档开始脚本与消息监听时生效；较旧的 WebView 上所有 frame 都能使用桥。
 */
class CYLJSBridgeConfig(
    val allowedOriginRules: Set<String> = setOf("*"),
)

/**
 * [EN] The JSBridge engine of one WebView: injects the bridge script, receives the page's messages, owns the modules.
 *      The same pages as on iOS run on it: `window.KKJSBridge` (alias `window.CYLJSBridge`), event `KKJSBridgeReady`.
 * [CN] 一个 WebView 的 JSBridge 引擎：注入桥接脚本、接收页面消息、管理模块。与 iOS 运行相同的页面。
 */
class CYLJSBridgeEngine private constructor(val webView: WebView, val config: CYLJSBridgeConfig) {
    val moduleRegister = CYLJSBridgeModuleRegister()

    /** [EN] True after the page's first message. [CN] 收到页面第一条消息后为 true。 */
    var isBridgeReady = false
        private set

    var bridgeReadyCallback: ((CYLJSBridgeEngine) -> Unit)? = null

    /**
     * [EN] True when the bridge is limited to [CYLJSBridgeConfig.allowedOriginRules] and injected before the page's scripts.
     *      False on a WebView without the two features: then the script is evaluated in [onPageStarted] (main frame only,
     *      possibly after the page's first scripts) and every frame can post messages.
     * [CN] 为 true 时，桥受来源规则限制，并在页面脚本之前注入。WebView 不支持这两项特性时为 false：脚本在 [onPageStarted] 中执行
     *      （仅主 frame，可能晚于页面最早的脚本），且所有 frame 都可以发消息。
     */
    val isOriginScoped: Boolean

    private val mainHandler = Handler(Looper.getMainLooper())
    private val mainExecutor = Executor { command ->
        if (Looper.myLooper() == Looper.getMainLooper()) command.run() else mainHandler.post(command)
    }
    private val dispatcher = CYLJSBridgeMessageDispatcher(moduleRegister, mainExecutor) { script ->
        mainExecutor.execute { webView.evaluateJavascript(script, null) }
    }
    private val bridgeScript: String =
        webView.context.assets.open("cylwebview/CYLJSBridge.js").bufferedReader().use { it.readText() }

    init {
        dispatcher.onFirstMessage = {
            isBridgeReady = true
            bridgeReadyCallback?.invoke(this)
        }
        @SuppressLint("SetJavaScriptEnabled")
        webView.settings.javaScriptEnabled = true
        isOriginScoped = WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT) &&
            WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)
        if (isOriginScoped) {
            WebViewCompat.addWebMessageListener(webView, NATIVE_OBJECT_NAME, config.allowedOriginRules) { _, message, _, _, _ ->
                message.data?.let { dispatcher.dispatchMessageFromJS(it) }
            }
            WebViewCompat.addDocumentStartJavaScript(webView, bridgeScript, config.allowedOriginRules)
        } else {
            @SuppressLint("JavascriptInterface", "AddJavascriptInterface")
            webView.addJavascriptInterface(object {
                @JavascriptInterface
                fun postMessage(message: String) {
                    mainHandler.post { dispatcher.dispatchMessageFromJS(message) }
                }
            }, NATIVE_OBJECT_NAME)
        }
        webView.setTag(R.id.cyl_jsbridge_engine, this)
    }

    /** [EN] Sends an event to the page. [CN] 向页面发送事件。 */
    fun dispatchEvent(eventName: String, data: JSONObject? = null) = dispatcher.dispatchEvent(eventName, data)

    /** [EN] Calls a module method from native code. [CN] 从原生代码调用模块方法。 */
    fun dispatchCall(module: String, method: String, data: JSONObject?, callback: CYLJSBridgeResponseCallback?) =
        dispatcher.dispatchCall(module, method, data, callback)

    /**
     * [EN] For a custom `WebViewClient`: call it from `onPageStarted`. [CYLWebViewClient] does.
     * [CN] 自定义 `WebViewClient` 时，在 `onPageStarted` 中调用。[CYLWebViewClient] 已调用。
     */
    fun onPageStarted() {
        if (!isOriginScoped) webView.evaluateJavascript(bridgeScript, null)
    }

    /**
     * [EN] For a custom `WebChromeClient`: call it from `onJsPrompt` and return true when it does. It answers the sync
     *      calls of the page (`window.KKJSBridge.syncCall`). [CYLWebChromeClient] does.
     * [CN] 自定义 `WebChromeClient` 时，在 `onJsPrompt` 中调用，返回 true 时直接返回 true。用于应答页面的同步调用。
     */
    fun handleJsPrompt(message: String?, defaultValue: String?, result: JsPromptResult): Boolean {
        if (message != SYNC_CALL_PROMPT) return false
        result.confirm(dispatcher.handleSyncCall(defaultValue) ?: "")
        return true
    }

    companion object {
        private const val NATIVE_OBJECT_NAME = "CYLJSBridgeNative"
        private const val SYNC_CALL_PROMPT = "KKJSBridge"

        /** [EN] Creates the engine of a WebView. Call it before the first page is loaded. [CN] 为 WebView 创建引擎。须在加载第一个页面之前调用。 */
        @JvmStatic
        @JvmOverloads
        fun bridgeForWebView(webView: WebView, config: CYLJSBridgeConfig = CYLJSBridgeConfig()): CYLJSBridgeEngine =
            CYLJSBridgeEngine(webView, config)

        /** [EN] The engine created for this WebView, if any. [CN] 该 WebView 已创建的引擎（如有）。 */
        @JvmStatic
        fun engineOf(webView: WebView): CYLJSBridgeEngine? = webView.getTag(R.id.cyl_jsbridge_engine) as? CYLJSBridgeEngine
    }
}
