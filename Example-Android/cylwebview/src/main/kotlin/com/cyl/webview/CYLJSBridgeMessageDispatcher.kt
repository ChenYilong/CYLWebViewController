package com.cyl.webview

import org.json.JSONObject
import java.util.concurrent.Executor

/**
 * [EN] Routes messages between the page and the modules. It has no Android class in it, so it is tested on the JVM.
 *      The message formats are those of the iOS core (TS/types/index.d.ts): the page sends
 *      `{module, method, data, callbackId}`; native answers `{messageType: "callback", callbackId, data}` or sends
 *      `{messageType: "event", eventName, data}` through `window.CYLJSBridge._handleMessageFromNative(string)`.
 *      A call that cannot be done is answered too, when the page gave a callback: the data is
 *      `{"error": "moduleNotFound" | "methodNotFound" | "failed", "message": text}`, the same on every platform. A sync
 *      call that cannot be done returns null.
 * [CN] 在页面与模块之间分发消息。不依赖任何 Android 类，可在 JVM 上测试。消息格式与 iOS 核心一致。
 *      无法完成的调用在页面带回调时也会应答：数据为 `{"error": "moduleNotFound" | "methodNotFound" | "failed", "message": 文本}`，
 *      各平台一致。无法完成的同步调用返回 null。
 *
 * @param mainExecutor [EN] runs module methods that name no executor. [CN] 执行未指定线程的模块方法。
 * @param evaluateJavaScript [EN] runs a script in the page; called from any thread. [CN] 在页面中执行脚本；可能在任意线程调用。
 */
class CYLJSBridgeMessageDispatcher(
    private val moduleRegister: CYLJSBridgeModuleRegister,
    private val mainExecutor: Executor,
    private val evaluateJavaScript: (String) -> Unit,
) {
    /**
     * [EN] Called with the first message of each page (the bridge of that page is ready): the first message at all, and
     *      the first one after every [pageStarted].
     * [CN] 每个页面的第一条消息到达时调用（该页面的桥已就绪）：即最初的第一条消息，以及每次 [pageStarted] 之后的第一条。
     */
    var onFirstMessage: (() -> Unit)? = null
    private var receivedMessage = false

    // [EN] Stands for the page whose calls are being answered; a callback keeps the one of the page that made the call.
    // [CN] 代表当前正在应答其调用的页面；每个回调持有发起调用的那个页面的标记。
    @Volatile
    private var pageToken = Any()

    /** [EN] A new page starts to load: its first message makes the bridge ready again. [CN] 新页面开始加载：它的第一条消息会再次触发桥就绪。 */
    fun pageStarted() {
        receivedMessage = false
    }

    /**
     * [EN] Releases what is kept for the page that goes away (navigation, reload, the web view's destruction): the
     *      callbacks of its calls that are not answered yet. An answer a module gives later is dropped; it would
     *      otherwise be evaluated in the next page, where the same callback id can belong to another call. The dispatcher
     *      does not call this itself: the owner of the page's lifecycle does (CYLWebViewContainer, through
     *      CYLDeallocBlockExecutor; docs/Lifecycle.md).
     * [CN] 释放为即将离开的页面（导航、刷新、WebView 销毁）保留的内容：其尚未应答的调用回调。模块之后给出的应答会被丢弃；
     *      否则它会在下一个页面中执行，而同一个回调 id 在那里可能属于另一次调用。分发器自身不调用本方法：由页面生命周期的
     *      持有者调用（CYLWebViewContainer，经由 CYLDeallocBlockExecutor；见 docs/Lifecycle.md）。
     */
    fun releasePageCallbacks() {
        pageToken = Any()
    }

    /** [EN] A message the page posted, as JSON text. [CN] 页面发来的消息（JSON 文本）。 */
    fun dispatchMessageFromJS(messageJson: String) = dispatchFromUnknownFrame(messageJson, "null")

    /** [EN] [caller]: what the web view reports for the frame that posted. [CN] [caller]：WebView 报告的发消息 frame。 */
    internal fun dispatchMessageFromJS(messageJson: String, caller: String, reply: ((String) -> Unit)? = null) = dispatch(messageJson, caller, reply, frameKnown = true)

    /**
     * [EN] For a web view that reports nothing about the frame that posted (no `WebMessageListener`): the answer names no
     *      origin and the script takes it as the top page's. [caller] still counts for what the call may access.
     * [CN] 用于对发消息 frame 一无所知的 WebView（没有 `WebMessageListener`）：应答不带源，脚本按顶层页面处理。[caller]
     *      仍决定调用可访问什么。
     */
    internal fun dispatchFromUnknownFrame(messageJson: String, caller: String) = dispatch(messageJson, caller, null, frameKnown = false)

    private fun dispatch(messageJson: String, caller: String, reply: ((String) -> Unit)?, frameKnown: Boolean) {
        val message = try {
            JSONObject(messageJson)
        } catch (e: Exception) {
            return
        }
        if (!receivedMessage) {
            receivedMessage = true
            onFirstMessage?.invoke()
        }
        val callbackId = message.optString("callbackId", "").takeIf { it.isNotEmpty() && !message.isNull("callbackId") }
        val token = pageToken
        val callback = callbackId?.let { id ->
            CYLJSBridgeResponseCallback { responseData ->
                if (token !== pageToken) return@CYLJSBridgeResponseCallback
                val response = JSONObject()
                response.put("messageType", "callback")
                response.put("callbackId", id)
                response.put("data", responseData ?: JSONObject.NULL)
                if (reply != null) {
                    reply(response.toString())
                } else {
                    if (frameKnown) response.put("frameOrigin", CYLJSBridgeXMLHttpRequest.frameOriginOf(caller))
                    sendToJS(response)
                }
            }
        }
        invoke(name(message, "module"), name(message, "method"), message.optJSONObject("data"), callback, sync = false, caller = caller, reply = reply)
    }

    /** [EN] A call from native code, or from the page, into a module. [CN] 来自原生代码或页面的模块调用。 */
    fun dispatchCall(module: String, method: String, data: JSONObject?, callback: CYLJSBridgeResponseCallback?) {
        invoke(module, method, data, callback, sync = false)
    }

    /** [EN] Sends an event to the page: `window.CYLJSBridge.on(eventName, callback)`. [CN] 向页面发送事件。 */
    fun dispatchEvent(eventName: String, data: JSONObject?) {
        val message = JSONObject()
        message.put("messageType", "event")
        message.put("eventName", eventName)
        message.put("data", data ?: JSONObject.NULL)
        sendToJS(message)
    }

    /**
     * [EN] A sync call: the text the page gave to `window.prompt("CYLJSBridge", text)`. The method runs on the calling
     *      thread and must call its callback before it returns. Returns the JSON text for the page, or null (no module,
     *      no answer, an empty answer: the same as iOS).
     * [CN] 同步调用：页面传给 `window.prompt("CYLJSBridge", text)` 的文本。方法在调用线程执行，且必须在返回前调用回调。
     *      返回给页面的 JSON 文本；无模块、无应答或应答为空时返回 null（与 iOS 相同）。
     */
    /**
     * [EN] The [CYLJSBridgeModule.syncCallExecutor] of the module a sync call names (after its `methodInvokeMapper`);
     *      null when the call runs on the calling thread.
     * [CN] 同步调用所指模块（经 `methodInvokeMapper` 映射后）的 [CYLJSBridgeModule.syncCallExecutor]；在调用线程执行时为 null。
     */
    fun syncCallExecutor(text: String?): Executor? {
        val message = try {
            JSONObject(text ?: return null)
        } catch (e: Exception) {
            return null
        }
        val module = moduleRegister.getModule(name(message, "module")) ?: return null
        val mapped = module.methodInvokeMapper[name(message, "method")]?.split(".")
        if (mapped != null && mapped.size == 2) return moduleRegister.getModule(mapped[0])?.syncCallExecutor
        return module.syncCallExecutor
    }

    fun handleSyncCall(text: String?): String? = handleSyncCall(text, "null")

    internal fun handleSyncCall(text: String?, caller: String): String? {
        val message = try {
            JSONObject(text ?: return null)
        } catch (e: Exception) {
            return null
        }
        var result: JSONObject? = null
        invoke(name(message, "module"), name(message, "method"), message.optJSONObject("data"),
            CYLJSBridgeResponseCallback { result = it }, sync = true, caller = caller)
        return result?.takeIf { it.length() > 0 }?.toString()
    }

    // [EN] Android's `optString` reads a JSON `null` as the text "null". [CN] Android 的 `optString` 把 JSON `null` 读成文本 "null"。
    private fun name(message: JSONObject, key: String): String = if (message.isNull(key)) "" else message.optString(key, "")

    private fun invoke(moduleName: String, methodName: String, data: JSONObject?, callback: CYLJSBridgeResponseCallback?, sync: Boolean, caller: String? = null,
        reply: ((String) -> Unit)? = null) {
        if (moduleName.isEmpty() || methodName.isEmpty()) return fail(callback, sync, ERROR_MODULE_NOT_FOUND, "the message names no module or no method")
        var module = moduleRegister.getModule(moduleName) ?: return fail(callback, sync, ERROR_MODULE_NOT_FOUND, moduleName)
        var method = methodName
        val mapped = module.methodInvokeMapper[methodName]?.split(".")
        if (mapped != null && mapped.size == 2) {
            module = moduleRegister.getModule(mapped[0]) ?: return fail(callback, sync, ERROR_MODULE_NOT_FOUND, mapped[0])
            method = mapped[1]
        }
        val target = module.methods[method] ?: return fail(callback, sync, ERROR_METHOD_NOT_FOUND, module.moduleName + "." + method)
        // [EN] A method that throws is answered as failed: the page must not wait for ever. [CN] 方法抛出异常时按失败应答：页面不能一直等待。
        val run = Runnable {
            try {
                if (target is CYLJSBridgeCallerMethod) target.invoke(data, callback, caller, sync, reply) else target.invoke(data, callback)
            } catch (e: Exception) {
                fail(callback, sync, ERROR_FAILED, module.moduleName + "." + method + ": " + e)
            }
        }
        if (sync) run.run() else (module.methodInvokeExecutor ?: mainExecutor).execute(run)
    }

    // [EN] A sync call keeps the iOS behaviour: no answer, the page gets null. [CN] 同步调用保持 iOS 的行为：不应答，页面得到 null。
    private fun fail(callback: CYLJSBridgeResponseCallback?, sync: Boolean, error: String, message: String) {
        if (!sync) callback?.invoke(errorData(error, message))
    }

    private fun sendToJS(message: JSONObject) {
        evaluateJavaScript("window.CYLJSBridge&&window.CYLJSBridge._handleMessageFromNative(" + JSONObject.quote(message.toString()) + ")")
    }

    companion object {
        const val ERROR_MODULE_NOT_FOUND = "moduleNotFound"
        const val ERROR_METHOD_NOT_FOUND = "methodNotFound"
        const val ERROR_FAILED = "failed"

        /** [EN] The data of an answer that reports a failure. [CN] 报告失败的应答数据。 */
        @JvmStatic
        fun errorData(error: String, message: String): JSONObject = JSONObject().put("error", error).put("message", message)
    }
}
