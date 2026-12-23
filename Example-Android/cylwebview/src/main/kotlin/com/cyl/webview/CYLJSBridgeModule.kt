package com.cyl.webview

import org.json.JSONObject
import java.util.concurrent.Executor

/**
 * [EN] Hands the result of a module method back to the caller (the page, or native code that called `dispatchCall`).
 * [CN] 把模块方法的结果交还调用方（页面，或调用 `dispatchCall` 的原生代码）。
 */
fun interface CYLJSBridgeResponseCallback {
    fun invoke(responseData: JSONObject?)
}

/**
 * [EN] One method of a module. On iOS this is `- (void)method:(CYLJSBridgeEngine *)engine params:responseCallback:`;
 *      here a module that needs the engine takes it in its constructor. `responseCallback` is null when the page gave none.
 * [CN] 模块的一个方法。iOS 上为 `method:params:responseCallback:`；此处需要引擎的模块在构造时取得。页面未传回调时 `responseCallback` 为 null。
 */
fun interface CYLJSBridgeMethod {
    fun invoke(params: JSONObject?, responseCallback: CYLJSBridgeResponseCallback?)
}

/**
 * [EN] A method that is also told which page called it. `caller` is the address or origin that the web view reports for
 *      the calling frame, never a value of the message: "null" when it reports none, and null only for a call of the app itself
 *      (`dispatchCall`). `sync`: the page waits in `window.prompt`. `reply`: sends a text to the calling frame
 *      itself, on any thread; null where the web view cannot do that.
 * [CN] 同时得知调用页面的方法。`caller` 是 WebView 报告的调用 frame 的地址或源，绝不取自消息内容：WebView 未报告时为 "null"，仅 App 自身的调用（`dispatchCall`）为 null。`sync`：页面正在 `window.prompt` 中等待。`reply`：向调用 frame 本身发送文本（任意线程）；WebView 做不到时为 null。
 */
internal fun interface CYLJSBridgeCallerMethod : CYLJSBridgeMethod {
    fun invoke(params: JSONObject?, responseCallback: CYLJSBridgeResponseCallback?, caller: String?, sync: Boolean, reply: ((String) -> Unit)?)

    override fun invoke(params: JSONObject?, responseCallback: CYLJSBridgeResponseCallback?) =
        invoke(params, responseCallback, null, false, null)
}

// [EN] The caller of a message of the web message listener. The reported origin decides; the top page's address is used
//      only for a main frame of a `file:` page that reports none. [CN] web message listener 消息的调用方。以 WebView 报告的源为准；
//      仅当 `file:` 页面的主 frame 未报告源时使用顶层页面地址。
internal fun cylCallerAddress(reported: String?, isMainFrame: Boolean, topAddress: String?): String =
    if (isMainFrame && (reported == null || reported == "null") && topAddress?.startsWith("file:", ignoreCase = true) == true) topAddress
    else reported ?: "null"

// [EN] The Ajax hook needs the origin of the calling frame, which only a WebView with the two features reports.
// [CN] Ajax hook 需要调用 frame 的源，只有具备两项特性的 WebView 才会报告。
internal fun cylAjaxHookAllowed(requested: Boolean, originScoped: Boolean): Boolean = requested && originScoped

/**
 * [EN] A JSBridge module: the page calls `window.CYLJSBridge.call(moduleName, method, data, callback)`.
 * [CN] JSBridge 模块：页面调用 `window.CYLJSBridge.call(moduleName, method, data, callback)`。
 */
interface CYLJSBridgeModule {
    val moduleName: String

    val methods: Map<String, CYLJSBridgeMethod>

    /**
     * [EN] Sends a method of this module to another one, `"method" to "otherModule.otherMethod"`. One level only, as on iOS.
     * [CN] 把本模块的方法映射到其他模块，`"method" to "otherModule.otherMethod"`。与 iOS 相同，只映射一层。
     */
    val methodInvokeMapper: Map<String, String> get() = emptyMap()

    /**
     * [EN] Where the methods run; null is the main thread (iOS: `methodInvokeQueue`). Sync calls always run on the calling thread.
     * [CN] 方法执行所在的线程；null 表示主线程（iOS：`methodInvokeQueue`）。同步调用始终在调用线程执行。
     */
    val methodInvokeExecutor: Executor? get() = null

    /**
     * [EN] Where the sync calls of this module run (`window.CYLJSBridge.syncCall`). Null: on the main thread, answered
     *      before `onJsPrompt` returns. An executor: the call runs there and the prompt is answered afterwards on the
     *      main thread, so a slow method (a network request) does not block the app while the page waits.
     * [CN] 本模块同步调用（`window.CYLJSBridge.syncCall`）的执行位置。null：在主线程执行，`onJsPrompt` 返回前应答。
     *      非 null：在该 executor 上执行，之后在主线程应答 prompt，因此耗时方法（网络请求）不会在页面等待期间阻塞 App。
     */
    val syncCallExecutor: Executor? get() = null
}

/**
 * [EN] The modules of one engine, by name. Registering a name again replaces the module.
 * [CN] 一个引擎的全部模块，按名称索引。同名再次注册会替换。
 */
class CYLJSBridgeModuleRegister {
    private val modules = HashMap<String, CYLJSBridgeModule>()

    @Synchronized
    fun registerModule(module: CYLJSBridgeModule) {
        modules[module.moduleName] = module
    }

    @Synchronized
    fun getModule(moduleName: String): CYLJSBridgeModule? = modules[moduleName]

    /** [EN] The names of the registered modules. [CN] 已注册模块的名称。 */
    @Synchronized
    fun moduleNames(): Set<String> = modules.keys.toSet()

    /** [EN] Removes a module; later calls to it answer `moduleNotFound`. [CN] 移除模块；之后对它的调用返回 `moduleNotFound`。 */
    @Synchronized
    fun unregisterModule(moduleName: String) {
        modules.remove(moduleName)
    }
}
