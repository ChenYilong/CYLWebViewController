package com.cyl.webview

import org.json.JSONObject
import java.util.concurrent.Executor

/**
 * [EN] Routes messages between the page and the modules. It has no Android class in it, so it is tested on the JVM.
 *      The message formats are those of the iOS core (TS/types/index.d.ts): the page sends
 *      `{module, method, data, callbackId}`; native answers `{messageType: "callback", callbackId, data}` or sends
 *      `{messageType: "event", eventName, data}` through `window.KKJSBridge._handleMessageFromNative(string)`.
 * [CN] 在页面与模块之间分发消息。不依赖任何 Android 类，可在 JVM 上测试。消息格式与 iOS 核心一致。
 *
 * @param mainExecutor [EN] runs module methods that name no executor. [CN] 执行未指定线程的模块方法。
 * @param evaluateJavaScript [EN] runs a script in the page; called from any thread. [CN] 在页面中执行脚本；可能在任意线程调用。
 */
class CYLJSBridgeMessageDispatcher(
    private val moduleRegister: CYLJSBridgeModuleRegister,
    private val mainExecutor: Executor,
    private val evaluateJavaScript: (String) -> Unit,
) {
    /** [EN] Called once, with the first message of the page (the bridge is ready). [CN] 收到页面第一条消息时调用一次（桥已就绪）。 */
    var onFirstMessage: (() -> Unit)? = null
    private var receivedMessage = false

    /** [EN] A message the page posted, as JSON text. [CN] 页面发来的消息（JSON 文本）。 */
    fun dispatchMessageFromJS(messageJson: String) {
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
        val callback = callbackId?.let { id ->
            CYLJSBridgeResponseCallback { responseData ->
                val response = JSONObject()
                response.put("messageType", "callback")
                response.put("callbackId", id)
                response.put("data", responseData ?: JSONObject.NULL)
                sendToJS(response)
            }
        }
        invoke(message.optString("module", ""), message.optString("method", ""), message.optJSONObject("data"), callback, sync = false)
    }

    /** [EN] A call from native code, or from the page, into a module. [CN] 来自原生代码或页面的模块调用。 */
    fun dispatchCall(module: String, method: String, data: JSONObject?, callback: CYLJSBridgeResponseCallback?) {
        invoke(module, method, data, callback, sync = false)
    }

    /** [EN] Sends an event to the page: `window.KKJSBridge.on(eventName, callback)`. [CN] 向页面发送事件。 */
    fun dispatchEvent(eventName: String, data: JSONObject?) {
        val message = JSONObject()
        message.put("messageType", "event")
        message.put("eventName", eventName)
        message.put("data", data ?: JSONObject.NULL)
        sendToJS(message)
    }

    /**
     * [EN] A sync call: the text the page gave to `window.prompt("KKJSBridge", text)`. The method runs on the calling
     *      thread and must call its callback before it returns. Returns the JSON text for the page, or null (no module,
     *      no answer, an empty answer: the same as iOS).
     * [CN] 同步调用：页面传给 `window.prompt("KKJSBridge", text)` 的文本。方法在调用线程执行，且必须在返回前调用回调。
     *      返回给页面的 JSON 文本；无模块、无应答或应答为空时返回 null（与 iOS 相同）。
     */
    fun handleSyncCall(text: String?): String? {
        val message = try {
            JSONObject(text ?: return null)
        } catch (e: Exception) {
            return null
        }
        var result: JSONObject? = null
        invoke(message.optString("module", ""), message.optString("method", ""), message.optJSONObject("data"),
            CYLJSBridgeResponseCallback { result = it }, sync = true)
        return result?.takeIf { it.length() > 0 }?.toString()
    }

    private fun invoke(moduleName: String, methodName: String, data: JSONObject?, callback: CYLJSBridgeResponseCallback?, sync: Boolean) {
        if (moduleName.isEmpty() || methodName.isEmpty()) return
        var module = moduleRegister.getModule(moduleName) ?: return
        var method = methodName
        val mapped = module.methodInvokeMapper[methodName]?.split(".")
        if (mapped != null && mapped.size == 2) {
            module = moduleRegister.getModule(mapped[0]) ?: return
            method = mapped[1]
        }
        val target = module.methods[method] ?: return
        if (sync) {
            target.invoke(data, callback)
        } else {
            (module.methodInvokeExecutor ?: mainExecutor).execute { target.invoke(data, callback) }
        }
    }

    private fun sendToJS(message: JSONObject) {
        evaluateJavaScript("window.KKJSBridge&&window.KKJSBridge._handleMessageFromNative(" + JSONObject.quote(message.toString()) + ")")
    }
}
