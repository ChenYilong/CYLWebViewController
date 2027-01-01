package com.cyl.webview.flutter_cylwebview

import android.content.Context
import android.view.ContextThemeWrapper
import com.cyl.webview.CYLJSBridgeEngine
import com.cyl.webview.CYLJSBridgeModule
import com.cyl.webview.CYLJSBridgeAjaxConnectionFactory
import com.cyl.webview.CYLJSBridgeConfig
import com.cyl.webview.CYLLocalServerHost
import com.cyl.webview.asLocalAssets
import com.cyl.webview.CYLWebViewHttpDns
import com.cyl.webview.CYLWebViewPreloader
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.common.StandardMethodCodec
import kotlin.concurrent.thread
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
 * [EN] Registers the platform view `com.cyl.webview/CYLWebView`: the container of the Android library
 *      (`CYLWebViewContainer`) with its `CYLWebView` and JSBridge engine. Modules registered in Dart are reached over a method channel; see [registerNativeModule] for
 *      the modules that must answer sync calls.
 * [CN] 注册平台视图 `com.cyl.webview/CYLWebView`：Android 库的容器（`CYLWebViewContainer`）及其 `CYLWebView` 与 JSBridge 引擎。Dart 中注册的模块通过
 *      method channel 调用；需要应答同步调用的模块见 [registerNativeModule]。
 */
class CYLFlutterWebViewPlugin : FlutterPlugin, ActivityAware {
    private val fileChooser = CYLFlutterFileChooser()
    private var preloaderChannel: MethodChannel? = null
    private var httpDnsChannel: MethodChannel? = null
    private var configChannel: MethodChannel? = null
    // [EN] What this engine gave the core as `ajaxHookEventHandler`. [CN] 本引擎交给核心的 `ajaxHookEventHandler`。
    private var eventHandler: ((String, Map<String, Any>) -> Unit)? = null
    private var localServerChannel: MethodChannel? = null
    private var localServer: CYLLocalServerHost? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        // [EN] `CYLWebViewPreloader` of Dart: `prerender {url}` and `discardPrerenderedPages` of the core's preloader.
        // [CN] Dart 的 `CYLWebViewPreloader`：核心预加载器的 `prerender {url}` 与 `discardPrerenderedPages`。
        val applicationContext = binding.applicationContext
        preloaderChannel = MethodChannel(binding.binaryMessenger, PRELOADER_CHANNEL).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "prerender" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrEmpty()) result.error("argument", "prerender needs a url", null)
                        else result.success(CYLWebViewPreloader.prerender(applicationContext, url))
                    }
                    "hasFinishedPrerendering" -> result.success(CYLWebViewPreloader.hasFinishedPrerendering(call.argument<String>("url").orEmpty()))
                    "discardPrerenderedPages" -> {
                        CYLWebViewPreloader.discardPrerenderedPages()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        // [EN] `CYLWebViewHttpDns` of Dart. A method channel handler runs on the platform (main) thread, which the core requires.
        // [CN] Dart 的 `CYLWebViewHttpDns`。method channel 的处理器运行在平台（主）线程，正是核心所要求的。
        httpDnsChannel = MethodChannel(binding.binaryMessenger, HTTPDNS_CHANNEL).also { channel ->
            channel.setMethodCallHandler(::onHttpDnsCall)
        }
        // [EN] `CYLJSBridgeConfig` of Dart: the core's settings for all web views. [CN] Dart 的 `CYLJSBridgeConfig`：核心对所有 WebView 的设置。
        configChannel = MethodChannel(binding.binaryMessenger, CONFIG_CHANNEL).also { channel ->
            // [EN] The core calls this on the main thread, where a channel is used. [CN] 核心在主线程调用，channel 正需在主线程使用。
            val send: (String, Map<String, Any>) -> Unit = { event, info ->
                channel.invokeMethod("ajaxHookEvent", mapOf("event" to event, "info" to info))
            }
            eventHandler = send
            channel.setMethodCallHandler { call, result -> onConfigCall(call, result, send) }
        }
        // [EN] `CYLLocalServer` of Dart: one server per engine, stopped with it. [CN] Dart 的 `CYLLocalServer`：每个引擎一个服务，随引擎停止。
        val server = CYLLocalServerHost(applicationContext.assets.asLocalAssets())
        localServer = server
        // [EN] On a background queue: starting and stopping a server must not block the main thread. [CN] 在后台队列上处理：启停服务不得阻塞主线程。
        val queue = binding.binaryMessenger.makeBackgroundTaskQueue()
        localServerChannel = MethodChannel(binding.binaryMessenger, LOCAL_SERVER_CHANNEL, StandardMethodCodec.INSTANCE, queue).also { channel ->
            channel.setMethodCallHandler { call, result -> onLocalServerCall(server, call, result) }
        }
        binding.platformViewRegistry.registerViewFactory(VIEW_TYPE, object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
                // [EN] The container's address field, HUD and error page are AppCompat views; Flutter's context has no AppCompat
                //      theme (CYLSearchViewController's flutter_cylsearch wraps its context the same way). DayNight follows the system setting.
                // [CN] 容器的地址栏、HUD 与错误页是 AppCompat 视图；Flutter 的 context 没有 AppCompat 主题
                //      （CYLSearchViewController 的 flutter_cylsearch 以同样方式包装 context）。DayNight 跟随系统设置。
                val themed = ContextThemeWrapper(context, androidx.appcompat.R.style.Theme_AppCompat_DayNight_NoActionBar)
                return CYLFlutterWebView(themed, viewId, args as? Map<*, *> ?: emptyMap<String, Any?>(), binding.binaryMessenger, fileChooser)
            }
        })
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) = fileChooser.attach(binding)

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) = fileChooser.attach(binding)

    override fun onDetachedFromActivityForConfigChanges() = fileChooser.detach()

    override fun onDetachedFromActivity() = fileChooser.detach()

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        preloaderChannel?.setMethodCallHandler(null)
        preloaderChannel = null
        httpDnsChannel?.setMethodCallHandler(null)
        httpDnsChannel = null
        configChannel?.setMethodCallHandler(null)
        configChannel = null
        // [EN] Another engine may have set its own since. [CN] 此后可能已由另一个引擎设置了它自己的处理器。
        if (CYLJSBridgeConfig.ajaxHookEventHandler === eventHandler) CYLJSBridgeConfig.ajaxHookEventHandler = null
        eventHandler = null
        localServerChannel?.setMethodCallHandler(null)
        localServerChannel = null
        // [EN] `close` also refuses a start that is still queued. [CN] `close` 同时拒绝仍在排队的启动。
        localServer?.let { server -> thread(name = "CYLLocalServer-close") { server.close() } }
        localServer = null
    }

    companion object {
        const val VIEW_TYPE = "com.cyl.webview/CYLWebView"
        const val PRELOADER_CHANNEL = "com.cyl.webview/CYLWebViewPreloader"
        const val HTTPDNS_CHANNEL = "com.cyl.webview/CYLWebViewHttpDns"
        const val CONFIG_CHANNEL = "com.cyl.webview/CYLJSBridgeConfig"
        const val LOCAL_SERVER_CHANNEL = "com.cyl.webview/CYLLocalServer"

        // [EN] The local server channel. The handler runs on one serial background queue, so a stop sent after a start runs after it; internal for the unit test.
        // [CN] 本地服务器 channel。处理器运行在一个串行后台队列上，因此在启动之后发出的停止一定在启动之后执行；internal 供单元测试使用。
        internal fun onLocalServerCall(host: CYLLocalServerHost, call: MethodCall, result: MethodChannel.Result) {
            when (call.method) {
                "start" -> {
                    val token = call.argument<Any?>("token")
                    val exampleRoutes = call.argument<Any?>("exampleRoutes")
                    val names = call.argument<Any?>("allowedHosts") ?: emptyList<String>()
                    fun badArgs() = result.error("bad_args", "token must be null or a string, exampleRoutes a boolean, allowedHosts a list of strings", null)
                    if (token != null && token !is String || exampleRoutes !is Boolean) return badArgs()
                    if (names !is List<*> || names.any { it !is String }) return badArgs()
                    val started = runCatching { host.start(token as String?, exampleRoutes, names.filterIsInstance<String>()) }
                        .getOrElse { return result.error("start_failed", it.message, null) }
                    result.success(mapOf("port" to started.port, "token" to started.token))
                }
                "stop" -> {
                    host.stop()
                    result.success(null)
                }
                "isRunning" -> result.success(host.isRunning)
                else -> result.notImplemented()
            }
        }

        // [EN] The settings channel; internal for the unit test. [CN] 设置 channel；internal 供单元测试使用。
        internal fun onConfigCall(call: MethodCall, result: MethodChannel.Result, send: (String, Map<String, Any>) -> Unit = { _, _ -> }) {
            if (call.method == "setAjaxHookEventHandlerEnabled") {
                val enabled = call.argument<Any?>("enabled") as? Boolean ?: return result.error("bad_args", "enabled must be a boolean", null)
                CYLJSBridgeConfig.ajaxHookEventHandler = if (enabled) send else null
                return result.success(null)
            }
            if (call.method != "setAjaxHookIncludedPageRules" && call.method != "setAjaxHookExcludedPageRules") return result.notImplemented()
            val rules = call.argument<List<*>>("rules")?.filterIsInstance<String>()?.toSet()
                ?: return result.error("bad_args", "rules must be a list", null)
            if (call.method == "setAjaxHookIncludedPageRules") CYLJSBridgeConfig.ajaxHookIncludedPageRules = rules
            else CYLJSBridgeConfig.ajaxHookExcludedPageRules = rules
            result.success(null)
        }

        // [EN] Keeps the entries whose key and value are both strings. [CN] 只保留键和值都是字符串的条目。
        private fun hostMappings(raw: Map<*, *>?): Map<String, String> =
            raw.orEmpty().entries.mapNotNull { (k, v) -> if (k is String && v is String) k to v else null }.toMap()

        // [EN] Keeps string hosts with the strings of their list; internal for the unit test. [CN] 保留键为字符串的域名及其列表中的字符串；internal 供单元测试使用。
        internal fun hostAddresses(raw: Map<*, *>?): Map<String, List<String>> =
            raw.orEmpty().entries.mapNotNull { (k, v) -> if (k is String && v is List<*>) k to v.filterIsInstance<String>() else null }.toMap()

        // [EN] The HTTPDNS channel; internal for the unit test. [CN] HTTPDNS channel；internal 供单元测试使用。
        internal fun onHttpDnsCall(call: MethodCall, result: MethodChannel.Result) {
            when (call.method) {
                "enable" -> {
                    // [EN] The flag is applied for this call only when `enable` succeeds; a failed `enable` leaves the previous value (review of #64). [CN] 仅当 `enable` 成功时才应用该开关；`enable` 失败则保持原值（#64 评审）。
                    val previous = CYLWebViewHttpDns.fallbackToSystemDns
                    call.argument<Boolean>("fallbackToSystemDns")?.let { CYLWebViewHttpDns.fallbackToSystemDns = it }
                    val started = try {
                        CYLWebViewHttpDns.enable(hostMappings(call.argument<Map<*, *>>("hostMappings")))
                    } catch (error: Throwable) {
                        CYLWebViewHttpDns.fallbackToSystemDns = previous
                        return result.error("enable_failed", error.message, null)
                    }
                    if (!started) CYLWebViewHttpDns.fallbackToSystemDns = previous
                    result.success(started)
                }
                "getFallbackToSystemDns" -> result.success(CYLWebViewHttpDns.fallbackToSystemDns)
                "setFallbackToSystemDns" -> {
                    // [EN] A missing or non-boolean argument is an error, not a silent `true`. [CN] 缺少参数或类型不是布尔值是错误，而不是悄悄变成 `true`。
                    val value = call.argument<Boolean>("fallbackToSystemDns")
                    if (value == null) result.error("bad_args", "fallbackToSystemDns must be a boolean", null)
                    else {
                        CYLWebViewHttpDns.fallbackToSystemDns = value
                        result.success(null)
                    }
                }
                "setHostMappings" -> {
                    CYLWebViewHttpDns.setHostMappings(hostMappings(call.argument<Map<*, *>>("hostMappings")))
                    result.success(null)
                }
                "setHostAddresses" -> {
                    CYLWebViewHttpDns.setHostAddresses(hostAddresses(call.argument<Map<*, *>>("hostAddresses")))
                    result.success(null)
                }
                "setConnectTimeoutMillis" -> {
                    // [EN] Null is the default of the core; a missing argument or another type is an error. [CN] null 为核心默认值；缺少参数或其他类型是错误。
                    val value = call.argument<Any?>("connectTimeoutMillis")
                    val usable = value == null || value is Int && value >= 1
                    if (!call.hasArgument("connectTimeoutMillis") || !usable) {
                        result.error("bad_args", "connectTimeoutMillis must be null or a whole number from 1 to 2147483647", null)
                    } else {
                        CYLWebViewHttpDns.connectTimeoutMillis = value as Int?
                        result.success(null)
                    }
                }
                "disable" -> {
                    CYLWebViewHttpDns.disable()
                    result.success(null)
                }
                "isEnabled" -> result.success(CYLWebViewHttpDns.isEnabled)
                else -> result.notImplemented()
            }
        }

        /**
         * [EN] The transport of hooked requests (`fetch` and `XMLHttpRequest` with `enableAjaxHook`) of every `CYLWebView`
         *      widget created afterwards: `CYLJSBridgeConfig.ajaxConnectionFactory` of the Android library. Set it from the
         *      host app before the first widget, for example in `FlutterActivity.configureFlutterEngine`. Web views of the
         *      pool and prerendered pages have the settings of `CYLWebViewPool.config`: they are used only when that names the
         *      same factory instance.
         * [CN] 之后创建的每个 `CYLWebView` 组件中被接管请求（开启 `enableAjaxHook` 时的 `fetch` 与 `XMLHttpRequest`）的传输层：
         *      即 Android 库的 `CYLJSBridgeConfig.ajaxConnectionFactory`。由宿主 App 在第一个组件之前设置，例如在
         *      `FlutterActivity.configureFlutterEngine` 中。复用池与预渲染的 WebView 使用 `CYLWebViewPool.config` 的设置：
         *      仅当其指定同一个工厂实例时才会被使用。
         */
        @JvmStatic
        @Volatile
        var ajaxConnectionFactory: CYLJSBridgeAjaxConnectionFactory = CYLJSBridgeAjaxConnectionFactory.Default

        // [EN] The engine settings for the creation parameters of one widget; internal for the unit test. [CN] 按单个组件的创建参数生成引擎设置；internal 供单元测试使用。
        internal fun bridgeConfig(params: Map<*, *>): CYLJSBridgeConfig {
            val rules = (params["allowedOriginRules"] as? List<*>)?.filterIsInstance<String>()?.toSet()
            val enableAjaxHook = params["enableAjaxHook"] as? Boolean ?: false
            // [EN] A small Dart number arrives as Int, a large one as Long. [CN] 小的 Dart 整数到达时为 Int，大的为 Long。
            val maxBytes = (params["ajaxMaxResponseBytes"] as? Number)?.toLong() ?: 0L
            val sameSiteHosts = (params["ajaxSameSiteHosts"] as? List<*>)?.filterIsInstance<String>()?.toSet().orEmpty()
            val factory = ajaxConnectionFactory
            return if (rules == null) {
                CYLJSBridgeConfig(enableAjaxHook = enableAjaxHook, ajaxConnectionFactory = factory, ajaxMaxResponseBytes = maxBytes, ajaxSameSiteHosts = sameSiteHosts)
            } else {
                CYLJSBridgeConfig(rules, enableAjaxHook = enableAjaxHook, ajaxConnectionFactory = factory, ajaxMaxResponseBytes = maxBytes, ajaxSameSiteHosts = sameSiteHosts)
            }
        }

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
