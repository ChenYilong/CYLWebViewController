package com.cyl.webview.flutter_cylwebview

import android.content.Context
import com.cyl.webview.CYLJSBridgeEngine
import com.cyl.webview.CYLJSBridgeModule
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/**
 * [EN] Makes the native module of one web view. Called once for every `CYLWebView` widget, before its first page loads.
 * [CN] 为一个 WebView 创建原生模块。每个 `CYLWebView` 组件调用一次，在其第一个页面加载之前。
 */
fun interface CYLFlutterNativeModuleFactory {
    fun create(engine: CYLJSBridgeEngine): CYLJSBridgeModule
}

/**
 * [EN] Registers the platform view `com.cyl.webview/CYLWebView`: the `CYLWebView` of the Android library with its
 *      JSBridge engine. Modules registered in Dart are reached over a method channel; see [registerNativeModule] for
 *      the modules that must answer sync calls.
 * [CN] 注册平台视图 `com.cyl.webview/CYLWebView`：Android 库的 `CYLWebView` 及其 JSBridge 引擎。Dart 中注册的模块通过
 *      method channel 调用；需要应答同步调用的模块见 [registerNativeModule]。
 */
class CYLFlutterWebViewPlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        binding.platformViewRegistry.registerViewFactory(VIEW_TYPE, object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
                CYLFlutterWebView(context, viewId, args as? Map<*, *> ?: emptyMap<String, Any?>(), binding.binaryMessenger)
        })
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) = Unit

    companion object {
        const val VIEW_TYPE = "com.cyl.webview/CYLWebView"

        private val nativeModuleFactories = LinkedHashMap<String, CYLFlutterNativeModuleFactory>()

        /**
         * [EN] Registers a module written in Kotlin or Java for every `CYLWebView` widget created afterwards. Only such
         *      a module can answer a sync call (`window.CYLJSBridge.syncCall`): the library answers `window.prompt`
         *      inside the call, and a method channel answers later. Call it from the host app, for example in
         *      `FlutterActivity.configureFlutterEngine`. Registering [moduleName] again replaces the factory; a Dart
         *      module of the same name replaces the native module in its web view.
         * [CN] 为之后创建的每个 `CYLWebView` 组件注册一个用 Kotlin 或 Java 编写的模块。只有这样的模块才能应答同步调用
         *      （`window.CYLJSBridge.syncCall`）：库在 `window.prompt` 调用之内应答，而 method channel 只能稍后应答。
         *      由宿主 App 调用，例如在 `FlutterActivity.configureFlutterEngine` 中。同名 [moduleName] 再次注册会替换工厂；
         *      同名的 Dart 模块会在其 WebView 中替换原生模块。
         */
        @JvmStatic
        @Synchronized
        fun registerNativeModule(moduleName: String, factory: CYLFlutterNativeModuleFactory) {
            nativeModuleFactories[moduleName] = factory
        }

        @Synchronized
        internal fun nativeModuleFactories(): List<CYLFlutterNativeModuleFactory> = nativeModuleFactories.values.toList()
    }
}
