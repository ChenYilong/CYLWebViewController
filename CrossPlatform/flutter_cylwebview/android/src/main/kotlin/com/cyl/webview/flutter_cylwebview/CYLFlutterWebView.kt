package com.cyl.webview.flutter_cylwebview

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.View
import android.webkit.JsPromptResult
import android.webkit.WebView
import com.cyl.webview.CYLJSBridgeConfig
import com.cyl.webview.CYLJSBridgeMessageDispatcher
import com.cyl.webview.CYLJSBridgeMethod
import com.cyl.webview.CYLJSBridgeModule
import com.cyl.webview.CYLJSBridgeResponseCallback
import com.cyl.webview.CYLWebChromeClient
import com.cyl.webview.CYLWebView
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.platform.PlatformView
import org.json.JSONObject
import org.json.JSONTokener
import java.util.concurrent.Executor

/**
 * [EN] One `CYLWebView` widget: the library's web view and the method channel `com.cyl.webview/CYLWebView/<viewId>`.
 *      Dart to native: `registerModule {name, methods, mapper}`, `loadUrl {url}`, `dispatchEvent {eventName, data}`.
 *      Native to Dart: `call {module, method, data}` (answered with JSON text, or null when Dart has no such method),
 *      `pageStarted` and `bridgeReady` (each once per page). `data` is JSON text or null in both directions.
 * [CN] 一个 `CYLWebView` 组件：库的 WebView 与 method channel `com.cyl.webview/CYLWebView/<viewId>`。
 *      Dart 到原生：`registerModule`、`loadUrl`、`dispatchEvent`。原生到 Dart：`call`（以 JSON 文本应答；Dart 没有该方法时为 null）
 *      、`pageStarted` 与 `bridgeReady`（每个页面各一次）。两个方向的 `data` 均为 JSON 文本或 null。
 */
internal class CYLFlutterWebView(
    context: Context,
    viewId: Int,
    params: Map<*, *>,
    messenger: BinaryMessenger,
) : PlatformView, MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, CYLFlutterWebViewPlugin.VIEW_TYPE + "/" + viewId)
    private val webView: CYLWebView

    // [EN] True while the engine answers a window.prompt: a sync call in progress (main thread only). [CN] 引擎应答 window.prompt 期间为 true：同步调用进行中（仅主线程）。
    private var inJsPrompt = false
    private val mainHandler = Handler(Looper.getMainLooper())

    init {
        val rules = (params["allowedOriginRules"] as? List<*>)?.filterIsInstance<String>()?.toSet()
        webView = CYLWebView(context, null, if (rules == null) CYLJSBridgeConfig() else CYLJSBridgeConfig(rules))
        webView.webChromeClient = object : CYLWebChromeClient() {
            override fun onJsPrompt(view: WebView, url: String?, message: String?, defaultValue: String?, result: JsPromptResult): Boolean {
                inJsPrompt = true
                try {
                    return super.onJsPrompt(view, url, message, defaultValue, result)
                } finally {
                    inJsPrompt = false
                }
            }
        }
        val engine = webView.engine
        for (factory in CYLFlutterWebViewPlugin.nativeModuleFactories()) {
            engine.moduleRegister.registerModule(factory.create(engine))
        }
        engine.pageStartedCallback = { channel.invokeMethod("pageStarted", null) }
        engine.bridgeReadyCallback = { channel.invokeMethod("bridgeReady", null) }
        channel.setMethodCallHandler(this)
    }

    override fun getView(): View = webView

    override fun dispose() {
        channel.setMethodCallHandler(null)
        webView.destroy()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "registerModule" -> {
                val name = call.argument<String>("name")
                if (name.isNullOrEmpty()) return result.error("argument", "registerModule needs a name", null)
                val methods = call.argument<List<*>>("methods")?.filterIsInstance<String>() ?: emptyList()
                val mapper = HashMap<String, String>()
                call.argument<Map<*, *>>("mapper")?.forEach { (key, value) -> if (key is String && value is String) mapper[key] = value }
                // [EN] A module the host registered natively under the same name keeps its methods, as in the React Native package.
                // [CN] 宿主以同名注册的原生模块保留其方法，与 React Native 包一致。
                val registered = webView.engine.moduleRegister.getModule(name)
                val nativeModule = if (registered is DartModule) registered.nativeModule else registered
                webView.engine.moduleRegister.registerModule(DartModule(name, nativeModule, methods, mapper))
                result.success(null)
            }
            "loadUrl" -> {
                val url = call.argument<String>("url") ?: return result.error("argument", "loadUrl needs a url", null)
                webView.loadUrl(url)
                result.success(null)
            }
            "dispatchEvent" -> {
                val eventName = call.argument<String>("eventName") ?: return result.error("argument", "dispatchEvent needs an eventName", null)
                webView.engine.dispatchEvent(eventName, parseObject(call.argument<String>("data")))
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
