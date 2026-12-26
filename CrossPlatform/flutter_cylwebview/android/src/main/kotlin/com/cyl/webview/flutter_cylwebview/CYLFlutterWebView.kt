package com.cyl.webview.flutter_cylwebview

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.View
import android.webkit.JsPromptResult
import android.webkit.PermissionRequest
import android.webkit.WebView
import com.cyl.webview.CYLJSBridgeConfig
import com.cyl.webview.CYLJSBridgeMessageDispatcher
import com.cyl.webview.CYLJSBridgeMethod
import com.cyl.webview.CYLJSBridgeModule
import com.cyl.webview.CYLJSBridgeResponseCallback
import com.cyl.refresh.layout.CYLRefreshLayout
import com.cyl.search.CYLSearchBarView
import com.cyl.webview.CYLWebChromeClient
import com.cyl.webview.CYLWebView
import com.cyl.webview.CYLWebViewContainer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.platform.PlatformView
import org.json.JSONObject
import org.json.JSONTokener
import java.util.concurrent.Executor

/**
 * [EN] One `CYLWebView` widget: the library's container ([CYLWebViewContainer]: the web view with the address field, the
 *      progress HUD, the error page, pull to refresh and the page lifecycle of docs/instructions/lifecycle.md) and the
 *      method channel `com.cyl.webview/CYLWebView/<viewId>`.
 *      When the render process of the web view is lost, the container makes a new web view and loads the page again
 *      (the core's recovery); the native modules and the modules Dart registered are put on the new engine, so Dart
 *      needs to do nothing. With the creation parameter `useWebViewPool` the web view comes from the core's
 *      `CYLWebViewPool` and goes back to it when the widget is disposed.
 *      Dart to native: `registerModule {name, methods, mapper}`, `loadUrl {url}`, `dispatchEvent {eventName, data}`,
 *      `setAddressBarVisible {visible}`, `setRefreshEnabled {enabled}`, `submitAddress {text}`, `goBack`, `reload`, `stopLoading`,
 *      `evaluateJavascript {script}`.
 *      Native to Dart: `call {module, method, data}` (answered with JSON text, or null when Dart has no such method),
 *      `pageStarted` and `bridgeReady` (each once per page), `addressChanged {url}`,
 *      `loadStateChanged {state, url, progress, description}`, `historyChanged {canGoBack, canGoForward}`, `addressBarTapped` (only with the creation parameter
 *      `addressBarOpensPage`). `data` is JSON text or null in both directions.
 * [CN] 一个 `CYLWebView` 组件：库的容器（[CYLWebViewContainer]：WebView 加上 docs/instructions/lifecycle.md 规定的地址栏、进度 HUD、
 *      错误页、下拉刷新与页面生命周期）与 method channel `com.cyl.webview/CYLWebView/<viewId>`。
 *      WebView 的渲染进程丢失时，容器新建 WebView 并重新加载页面（核心的恢复逻辑）；原生模块与 Dart 注册的模块会放到新的引擎上，
 *      Dart 侧无需处理。创建参数 `useWebViewPool` 为 true 时，WebView 取自核心的 `CYLWebViewPool`，组件销毁时归还。
 *      Dart 到原生：`registerModule`、`loadUrl`、`dispatchEvent`、`setAddressBarVisible`、`setRefreshEnabled`、`submitAddress`、`goBack`、
 *      `reload`、`stopLoading`、`evaluateJavascript`。
 *      原生到 Dart：`call`（以 JSON 文本应答；Dart 没有该方法时为 null）、`pageStarted` 与 `bridgeReady`（每个页面各一次）、
 *      `addressChanged`、`loadStateChanged`、`historyChanged`、`addressBarTapped`（仅在创建参数 `addressBarOpensPage` 为 true 时）。
 *      两个方向的 `data` 均为 JSON 文本或 null。
 */
internal class CYLFlutterWebView(
    context: Context,
    viewId: Int,
    params: Map<*, *>,
    messenger: BinaryMessenger,
    private val fileChooser: CYLFlutterFileChooser,
) : PlatformView, MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, CYLFlutterWebViewPlugin.VIEW_TYPE + "/" + viewId)
    private val container: Container
    private val webView: CYLWebView get() = container.webView

    // [EN] True while the engine answers a window.prompt: a sync call in progress (main thread only). [CN] 引擎应答 window.prompt 期间为 true：同步调用进行中（仅主线程）。
    private var inJsPrompt = false
    private val mainHandler = Handler(Looper.getMainLooper())

    // [EN] The creation parameter `addressBarOpensPage`: the address field is a button. It refuses editing and reports the
    //      tap to Dart (`addressBarTapped`), which opens a page of its own and answers with `submitAddress`
    //      (docs/instructions/examples.md, rule 4).
    // [CN] 创建参数 `addressBarOpensPage`：地址栏作为按钮使用。它拒绝编辑并把点击上报给 Dart（`addressBarTapped`），
    //      由 Dart 打开自己的页面，再以 `submitAddress` 应答（docs/instructions/examples.md 规则 4）。
    private val addressBarOpensPage = params["addressBarOpensPage"] as? Boolean ?: false
    // [EN] The modules Dart registered, by name: registered again on the web view the container makes after the render
    //      process of the old one was lost. [CN] Dart 注册的模块（按名称）：旧 WebView 的渲染进程丢失后，容器新建 WebView 时重新注册。
    private val dartModules = LinkedHashMap<String, Pair<List<String>, Map<String, String>>>()
    private var refreshEnabled = params["refreshEnabled"] as? Boolean ?: true
    private val usesWebViewPool = params["useWebViewPool"] as? Boolean ?: false
    private val usesPrerenderedPages = params["usePrerenderedPage"] as? Boolean ?: false

    init {
        container = Container(context, CYLFlutterWebViewPlugin.bridgeConfig(params))
        container.createView()
        (params["addressBarPlaceholder"] as? String)?.let { container.addressBar?.placeholder = it }
        setAddressBarVisible(params["addressBarVisible"] as? Boolean ?: true)
        container.keepsServerErrorPage = params["keepsServerErrorPage"] as? Boolean ?: false
        channel.setMethodCallHandler(this)
    }

    // [EN] Everything this widget puts on a web view and its engine. Called for the first web view and for each one the
    //      container makes after a lost render process, so the page that comes back finds its modules again.
    // [CN] 本组件放在 WebView 及其引擎上的全部内容。首个 WebView 以及渲染进程丢失后容器新建的每个 WebView 都会调用，
    //      因此恢复后的页面仍能找到它的模块。
    private fun wire(webView: CYLWebView) {
        // [EN] For `<input type="file">`: the activity, for its registry when the view's context does not lead to it, and the plugin's chooser.
        // [CN] 用于 `<input type="file">`：Activity（视图 context 通不到它时用其 registry）与插件的选择器。
        webView.activityProvider = { fileChooser.activity }
        webView.hostFileChooserOpener = fileChooser
        val engine = webView.engine
        for (factory in CYLFlutterWebViewPlugin.nativeModuleFactories()) {
            engine.moduleRegister.registerModule(factory.create(engine))
        }
        for ((name, module) in dartModules) registerDartModule(webView, name, module.first, module.second)
        engine.pageStartedCallback = { channel.invokeMethod("pageStarted", null) }
        engine.bridgeReadyCallback = { channel.invokeMethod("bridgeReady", null) }
        (webView.parent as? CYLRefreshLayout)?.setEnableRefresh(refreshEnabled)
    }

    private fun registerDartModule(webView: CYLWebView, name: String, methods: List<String>, mapper: Map<String, String>) {
        // [EN] A module the host registered natively under the same name keeps its methods, as in the React Native package.
        // [CN] 宿主以同名注册的原生模块保留其方法，与 React Native 包一致。
        val registered = webView.engine.moduleRegister.getModule(name)
        val nativeModule = if (registered is DartModule) registered.nativeModule else registered
        webView.engine.moduleRegister.registerModule(DartModule(name, nativeModule, methods, mapper))
    }

    override fun getView(): View = container.contentView

    override fun dispose() {
        channel.setMethodCallHandler(null)
        container.destroy()
    }

    // [EN] The field sits in a toolbar of its own at the top of the container (CYLWebViewContainer.embedAddressBar): hiding the toolbar gives its height to the page.
    // [CN] 地址栏位于容器顶部它自己的工具栏中（CYLWebViewContainer.embedAddressBar）：隐藏该工具栏后其高度归网页。
    private fun setAddressBarVisible(visible: Boolean) {
        (container.addressBar?.parent as? View)?.visibility = if (visible) View.VISIBLE else View.GONE
    }

    // [EN] CYLSearchView.setRefreshHandler (called by the container) put the web view into a CYLRefreshLayout. [CN] 容器调用的 CYLSearchView.setRefreshHandler 已把 WebView 放入 CYLRefreshLayout。
    private fun setRefreshEnabled(enabled: Boolean) {
        refreshEnabled = enabled
        (webView.parent as? CYLRefreshLayout)?.setEnableRefresh(enabled)
    }

    /**
     * [EN] The container of this widget: its hooks report the address and the load state to Dart.
     * [CN] 本组件的容器：通过各个钩子把地址与加载状态报告给 Dart。
     */
    private inner class Container(context: Context, private val bridgeConfig: CYLJSBridgeConfig) : CYLWebViewContainer(context) {
        override fun createBridgeConfig() = bridgeConfig

        // [EN] The creation parameter `useWebViewPool`: the web view comes from the core's `CYLWebViewPool`.
        // [CN] 创建参数 `useWebViewPool`：WebView 取自核心的 `CYLWebViewPool`。
        override val usesWebViewPool: Boolean get() = this@CYLFlutterWebView.usesWebViewPool

        // [EN] The creation parameter `usePrerenderedPage`: `loadUrl` shows the web view `CYLWebViewPreloader.prerender` holds for the address.
        // [CN] 创建参数 `usePrerenderedPage`：`loadUrl` 直接显示 `CYLWebViewPreloader.prerender` 为该地址保存的 WebView。
        override val usesPrerenderedPages: Boolean get() = this@CYLFlutterWebView.usesPrerenderedPages

        override fun onWebViewCreated(webView: CYLWebView) {
            wire(webView)
            // [EN] The container's WebChromeClient, with one addition: [inJsPrompt]. It forwards what the container's own
            //      client forwards (progress and title), to the same hooks.
            // [CN] 即容器的 WebChromeClient，只多了 [inJsPrompt]。它转发的内容与容器自己的 client 相同（进度与标题），目标也是同样的钩子。
            webView.webChromeClient = object : CYLWebChromeClient() {
                override fun onJsPrompt(view: WebView, url: String?, message: String?, defaultValue: String?, result: JsPromptResult): Boolean {
                    inJsPrompt = true
                    try {
                        return super.onJsPrompt(view, url, message, defaultValue, result)
                    } finally {
                        inJsPrompt = false
                    }
                }

                override fun onProgressChanged(view: WebView, newProgress: Int) = onLoadProgressChanged(newProgress)

                override fun onReceivedTitle(view: WebView, title: String?) = this@Container.onReceivedTitle(title)

                override fun onPermissionRequest(request: PermissionRequest) = this@Container.onPermissionRequest(request)
            }
        }

        override fun onAddressChanged(url: String?) {
            super.onAddressChanged(url)
            channel.invokeMethod("addressChanged", mapOf("url" to url))
        }

        override fun searchBarViewShouldBeginEditing(searchBarView: CYLSearchBarView): Boolean =
            !addressBarOpensPage && super.searchBarViewShouldBeginEditing(searchBarView)

        override fun searchBarViewDidTapWhileNotEditable(searchBarView: CYLSearchBarView) {
            if (addressBarOpensPage) channel.invokeMethod("addressBarTapped", null) else super.searchBarViewDidTapWhileNotEditable(searchBarView)
        }

        // [EN] The same path as Go in the field: scheme completion, the field's text, the load. Without a field: the completed address is loaded.
        // [CN] 与在地址栏中按“前往”相同的路径：补全协议、更新地址栏文本、加载。没有地址栏时：直接加载补全后的地址。
        fun submitAddress(text: String) {
            val bar = addressBar
            if (bar == null) {
                if (text.isNotBlank()) webView.loadUrl(addressForInput(text.trim()))
                return
            }
            bar.text = text
            searchBarViewSearchButtonClicked(bar)
        }

        override fun onHistoryChanged(canGoBack: Boolean, canGoForward: Boolean) {
            channel.invokeMethod("historyChanged", mapOf("canGoBack" to canGoBack, "canGoForward" to canGoForward))
        }

        override fun onPageStarted(url: String?) {
            super.onPageStarted(url)
            sendLoadState("started", url = url)
        }

        override fun onLoadProgressShown(progress: Int) {
            super.onLoadProgressShown(progress)
            sendLoadState("progress", progress = progress)
        }

        override fun onPageFinished(url: String?) {
            super.onPageFinished(url)
            sendLoadState("finished", url = url)
        }

        override fun onPageLoadFailed(url: String?, description: String?) {
            super.onPageLoadFailed(url, description)
            sendLoadState("failed", url = url, description = description)
        }

        private fun sendLoadState(state: String, url: String? = null, progress: Int? = null, description: String? = null) {
            channel.invokeMethod("loadStateChanged", mapOf("state" to state, "url" to url, "progress" to progress, "description" to description))
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "registerModule" -> {
                val name = call.argument<String>("name")
                if (name.isNullOrEmpty()) return result.error("argument", "registerModule needs a name", null)
                val methods = call.argument<List<*>>("methods")?.filterIsInstance<String>() ?: emptyList()
                val mapper = HashMap<String, String>()
                call.argument<Map<*, *>>("mapper")?.forEach { (key, value) -> if (key is String && value is String) mapper[key] = value }
                dartModules[name] = methods to mapper
                registerDartModule(webView, name, methods, mapper)
                result.success(null)
            }
            "loadUrl" -> {
                val url = call.argument<String>("url") ?: return result.error("argument", "loadUrl needs a url", null)
                container.loadPage(url)
                result.success(null)
            }
            "goBack" -> result.success(container.goBack())
            "reload" -> result.success(container.reload())
            "stopLoading" -> result.success(container.stopLoading())
            // [EN] Runs a script in the shown page; the answer is the JSON text `WebView.evaluateJavascript` gives ("null" when none).
            // [CN] 在当前页面中执行脚本；应答为 `WebView.evaluateJavascript` 给出的 JSON 文本（没有结果时为 "null"）。
            "evaluateJavascript" -> {
                val script = call.argument<String>("script") ?: return result.error("argument", "evaluateJavascript needs a script", null)
                webView.evaluateJavascript(script) { value -> result.success(value) }
            }
            "dispatchEvent" -> {
                val eventName = call.argument<String>("eventName") ?: return result.error("argument", "dispatchEvent needs an eventName", null)
                webView.engine.dispatchEvent(eventName, parseObject(call.argument<String>("data")))
                result.success(null)
            }
            "setAddressBarVisible" -> {
                setAddressBarVisible(call.argument<Boolean>("visible") ?: true)
                result.success(null)
            }
            "submitAddress" -> {
                val text = call.argument<String>("text") ?: return result.error("argument", "submitAddress needs a text", null)
                container.submitAddress(text)
                result.success(null)
            }
            "setKeepsServerErrorPage" -> {
                container.keepsServerErrorPage = call.argument<Boolean>("keeps") ?: false
                result.success(null)
            }
            "setRefreshEnabled" -> {
                setRefreshEnabled(call.argument<Boolean>("enabled") ?: true)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /**
     * [EN] The stand-in of a module registered in Dart. The library's dispatcher finds it by name, applies the method
     *      mapper (one level) and calls one of [methods], which sends the call to Dart. [nativeModule] is the module the
     *      host registered natively under the same name, if any: its methods and mapper entries win (they can answer
     *      sync calls), and its executor is kept.
     * [CN] Dart 中注册的模块在原生侧的替身。库的分发器按名称找到它，应用方法映射（一层），再调用 [methods] 中的方法，由其把调用发给 Dart。
     *      [nativeModule] 是宿主以同名注册的原生模块（如有）：其方法与映射优先（它们可以应答同步调用），其执行线程保持不变。
     */
    private inner class DartModule(
        override val moduleName: String,
        val nativeModule: CYLJSBridgeModule?,
        methodNames: List<String>,
        dartMapper: Map<String, String>,
    ) : CYLJSBridgeModule {
        override val methods: Map<String, CYLJSBridgeMethod> = methodNames.associateWith { method ->
            CYLJSBridgeMethod { params, callback -> callDart(moduleName, method, params, callback) }
        } + (nativeModule?.methods ?: emptyMap())
        override val methodInvokeMapper: Map<String, String> = dartMapper + (nativeModule?.methodInvokeMapper ?: emptyMap())
        override val methodInvokeExecutor: Executor? get() = nativeModule?.methodInvokeExecutor
    }

    private fun callDart(module: String, method: String, params: JSONObject?, callback: CYLJSBridgeResponseCallback?) {
        // [EN] CYLJSBridgeEngine.handleJsPrompt confirms the JsPromptResult of a sync call before it returns, and
        //      MethodChannel.invokeMethod answers later, so the Dart method is not run at all: the page gets null, as
        //      for a module that does not exist.
        // [CN] CYLJSBridgeEngine.handleJsPrompt 在返回前就确认同步调用的 JsPromptResult，而 MethodChannel.invokeMethod 稍后才应答，
        //      所以完全不执行 Dart 方法：页面得到 null，与模块不存在时相同。
        if (inJsPrompt) {
            Log.w(TAG, "sync call to the Dart method $module.$method ignored: only a module registered in Kotlin can answer a sync call")
            return
        }
        val arguments = mapOf("module" to module, "method" to method, "data" to params?.toString())
        // [EN] A native module's executor may run this off the main thread; a method channel is used on the main thread.
        // [CN] 原生模块的执行线程可能不是主线程；method channel 须在主线程使用。
        val send = Runnable {
            channel.invokeMethod("call", arguments, object : MethodChannel.Result {
                // [EN] JSON text: the answer ("null" is an answer without data). No text: Dart has no such method.
                //      A failure is answered too (the error data of the library's dispatcher), so the page never waits for ever.
                // [CN] JSON 文本即应答（"null" 表示无数据的应答）。无文本：Dart 没有该方法。失败同样会应答（库分发器的错误数据），页面不会一直等待。
                override fun success(result: Any?) {
                    if (result is String) callback?.invoke(parseObject(result)) else fail(CYLJSBridgeMessageDispatcher.ERROR_METHOD_NOT_FOUND, "$module.$method")
                }

                override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
                    Log.w(TAG, "$module.$method failed in Dart: $errorCode $errorMessage")
                    fail(CYLJSBridgeMessageDispatcher.ERROR_FAILED, "$module.$method: $errorCode $errorMessage")
                }

                override fun notImplemented() = fail(CYLJSBridgeMessageDispatcher.ERROR_METHOD_NOT_FOUND, "$module.$method")

                private fun fail(error: String, message: String) {
                    callback?.invoke(CYLJSBridgeMessageDispatcher.errorData(error, message))
                }
            })
        }
        if (Looper.myLooper() == Looper.getMainLooper()) send.run() else mainHandler.post(send)
    }

    private fun parseObject(text: String?): JSONObject? = try {
        text?.let { JSONTokener(it).nextValue() as? JSONObject }
    } catch (e: Exception) {
        null
    }

    private companion object {
        const val TAG = "CYLFlutterWebView"
    }
}
