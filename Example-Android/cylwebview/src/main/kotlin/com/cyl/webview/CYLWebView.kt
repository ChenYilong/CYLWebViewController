package com.cyl.webview

import android.content.Context
import android.app.Activity
import android.graphics.Bitmap
import android.net.Uri
import android.util.AttributeSet
import android.os.Build
import android.webkit.JsPromptResult
import android.webkit.PermissionRequest
import android.webkit.RenderProcessGoneDetail
import android.webkit.ValueCallback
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

    /**
     * [EN] Called when the render process of this web view is gone (a white page). The web view can no longer be
     *      used: remove it from its parent, destroy it and create a new one. `didCrash` is false when the system
     *      ended the process to free memory. Without a listener the web view is removed from its parent only.
     * [CN] 当本 WebView 的渲染进程消失（白屏）时调用。该 WebView 已不可再用：请从父视图移除、销毁并新建。
     *      系统为回收内存而结束进程时 `didCrash` 为 false。未设置监听时只把 WebView 从父视图移除。
     */
    var onRenderProcessGone: ((webView: CYLWebView, didCrash: Boolean) -> Unit)? = null

    /**
     * [EN] True once the render process of this web view is gone (crashed, or ended by the system to free memory).
     *      Such a web view shows nothing and cannot load a page: make a new one. [CYLWebViewPool] drops it.
     * [CN] 本 WebView 的渲染进程退出（崩溃，或被系统回收内存）后为 true。此时它不再显示内容，也无法加载页面：
     *      需要新建。[CYLWebViewPool] 会丢弃它。
     */
    var isRenderProcessGone: Boolean = false
        internal set

    // [EN] Fed by CYLWebViewPool and CYLWebViewClient: the history is cleared when the first page of the next use is
    //      committed (`clearHistory` keeps the current entry, so it must not run on the blank page).
    // [CN] 由 CYLWebViewPool 与 CYLWebViewClient 驱动：下一次使用的第一个页面提交时清空历史
    //      （`clearHistory` 会保留当前条目，因此不能在空白页上执行）。
    internal val pooledHistory = CYLPooledHistory()
    internal val clearsHistoryOnNextPage: Boolean get() = pooledHistory.pending

    override fun loadDataWithBaseURL(baseUrl: String?, data: String, mimeType: String?, encoding: String?, historyUrl: String?) {
        if (baseUrl == null || baseUrl == "about:blank") pooledHistory.appPageComing()
        super.loadDataWithBaseURL(baseUrl, data, mimeType, encoding, historyUrl)
    }

    // [EN] The open `<input type="file">` request of the page, answered once (CYLFileChooser).
    // [CN] 页面当前未完成的 `<input type="file">` 请求，只应答一次（CYLFileChooser）。
    internal val fileRequest = CYLPendingAnswer<List<Uri>>()

    /**
     * [EN] The activity this web view is in, for a host whose views do not have the activity as their context (the
     *      React Native package sets it). It also helps a web view that is kept when its activity is made again. Not needed
     *      otherwise.
     * [CN] 本 WebView 所在的 Activity，供视图的 context 不是 Activity 的宿主使用（React Native 包会设置它）。Activity 重建而 WebView 被保留时
     *      它也有用。其他情况无需设置。
     */
    var activityProvider: (() -> Activity?)? = null

    // [EN] Set by a package that hosts the web view (the Flutter plugin); the app's `CYLFileChooser.openerWithoutActivity` is asked before it.
    // [CN] 由承载 WebView 的宿主包（Flutter 插件）设置；App 的 `CYLFileChooser.openerWithoutActivity` 先于它被询问。
    internal var hostFileChooserOpener: CYLFileChooserOpener? = null

    override fun destroy() {
        fileRequest.cancel()
        super.destroy()
    }

    // [EN] The modules the engine registered itself; a pooled web view keeps only these between uses.
    // [CN] 引擎自己注册的模块；池中的 WebView 在两次使用之间只保留这些。
    internal val builtInModuleNames: Set<String> = engine.moduleRegister.moduleNames()

    init {
        settings.domStorageEnabled = true
        webViewClient = CYLWebViewClient()
        webChromeClient = CYLWebChromeClient()
    }
}

/**
 * [EN] What to do when a render process is gone. No Android class in it, so it is tested on the JVM.
 * [CN] 渲染进程消失时的处理决定。不含 Android 类，可在 JVM 上测试。
 */
object CYLRenderProcessGonePolicy {
    /**
     * [EN] True when the callback is handled and the app must not be ended by the system: the gone process belonged
     *      to a [CYLWebView] (it is told, or removed from its parent). False for any other WebView: its owner decides.
     * [CN] 返回 true 表示已处理，系统不应结束 App：消失的进程属于某个 [CYLWebView]（通知它，或把它从父视图移除）。
     *      其他 WebView 返回 false，由其所有者决定。
     */
    fun handles(isCYLWebView: Boolean): Boolean = isCYLWebView
}

/**
 * [EN] The client of a [CYLWebView]. A subclass calls `super` in `onPageStarted` and `doUpdateVisitedHistory`: without
 *      both, a pooled web view keeps the history of the screen before.
 * [CN] [CYLWebView] 的 client。子类须在 `onPageStarted` 与 `doUpdateVisitedHistory` 中调用 `super`：缺少任一个，
 *      复用池中的 WebView 会保留上一个页面的历史。
 */
open class CYLWebViewClient : WebViewClient() {
    override fun onPageStarted(view: WebView, url: String?, favicon: Bitmap?) {
        super.onPageStarted(view, url, favicon)
        (view as? CYLWebView)?.pooledHistory?.started(url)
        CYLJSBridgeEngine.engineOf(view)?.onPageStarted(url)
    }

    override fun onPageFinished(view: WebView, url: String?) {
        super.onPageFinished(view, url)
        CYLJSBridgeEngine.engineOf(view)?.onPageFinished()
    }

    // [EN] The history of the screen before goes away when the first page of the next use is committed. [CN] 下一次使用的首个页面提交时，清除上一个页面的历史。
    override fun doUpdateVisitedHistory(view: WebView, url: String?, isReload: Boolean) {
        super.doUpdateVisitedHistory(view, url, isReload)
        if (view is CYLWebView && view.pooledHistory.clearsNow(url)) view.clearHistory()
    }

    // [EN] Without this override a gone render process ends the whole app (API 26 and later).
    // [CN] 不重写该方法时，渲染进程消失会使整个 App 被结束（API 26 及以上）。
    override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
        if (!CYLRenderProcessGonePolicy.handles(view is CYLWebView)) return super.onRenderProcessGone(view, detail)
        val webView = view as CYLWebView
        webView.isRenderProcessGone = true
        webView.fileRequest.cancel()
        val didCrash = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && detail.didCrash()
        val listener = webView.onRenderProcessGone
        if (listener != null) {
            listener(webView, didCrash)
        } else {
            (webView.parent as? android.view.ViewGroup)?.removeView(webView)
        }
        return true
    }
}

/**
 * [EN] The `WebChromeClient` of a [CYLWebView]: answers the sync calls of the page. A page that asks for the camera or
 *      the microphone (`getUserMedia`) is refused, which is also what the system does without a client; override
 *      [onPermissionRequest] to ask the user and call `request.grant(request.resources)` (the app then needs the
 *      Android permission itself, `CAMERA` / `RECORD_AUDIO`). The iOS counterpart is
 *      `webView(_:requestMediaCapturePermissionFor:initiatedByFrame:type:decisionHandler:)` of the host's `uiDelegate`.
 * [CN] [CYLWebView] 的 `WebChromeClient`：应答页面的同步调用。页面请求摄像头或麦克风（`getUserMedia`）时一律拒绝，这也是没有 client 时
 *      系统的做法；重写 [onPermissionRequest] 以询问用户并调用 `request.grant(request.resources)`（App 自身还需要 Android 权限
 *      `CAMERA` / `RECORD_AUDIO`）。iOS 的对应位置是宿主 `uiDelegate` 的
 *      `webView(_:requestMediaCapturePermissionFor:initiatedByFrame:type:decisionHandler:)`。
 */
open class CYLWebChromeClient : WebChromeClient() {
    override fun onPermissionRequest(request: PermissionRequest) = request.deny()

    // [EN] `<input type="file">` (CYLFileChooser). True: the callback is answered here, now or later.
    // [CN] `<input type="file">`（CYLFileChooser）。返回 true：回调由这里应答，可能是现在或稍后。
    override fun onShowFileChooser(
        webView: WebView,
        filePathCallback: ValueCallback<Array<Uri>>,
        fileChooserParams: FileChooserParams,
    ): Boolean {
        if (webView !is CYLWebView) return super.onShowFileChooser(webView, filePathCallback, fileChooserParams)
        CYLFileChooser.open(webView, filePathCallback, fileChooserParams)
        return true
    }

    override fun onJsPrompt(view: WebView, url: String?, message: String?, defaultValue: String?, result: JsPromptResult): Boolean {
        if (CYLJSBridgeEngine.engineOf(view)?.handleJsPrompt(url, message, defaultValue, result) == true) return true
        return super.onJsPrompt(view, url, message, defaultValue, result)
    }
}
