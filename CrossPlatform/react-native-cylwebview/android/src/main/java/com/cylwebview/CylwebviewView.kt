package com.cylwebview

import com.cyl.webview.CYLJSBridgeMessageDispatcher
import com.cyl.webview.CYLJSBridgeMethod
import com.cyl.webview.CYLJSBridgeModule
import com.cyl.webview.CYLJSBridgeResponseCallback
import com.cyl.webview.CYLWebView
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.ReadableMap
import com.facebook.react.bridge.UiThreadUtil
import com.facebook.react.bridge.WritableMap
import com.facebook.react.uimanager.ThemedReactContext
import com.facebook.react.uimanager.UIManagerHelper
import com.facebook.react.uimanager.events.Event
import org.json.JSONObject
import java.util.concurrent.Executor

/**
 * [EN] The Fabric view of `cyl-web-view-controller-react-native` on Android: the core's [CYLWebView] with React Native
 *      events. The core routes every message of the page; the modules registered in JavaScript appear in its register
 *      as [CylwebviewJSModule], whose methods forward the call to JavaScript (`onBridgeMessage`).
 * [CN] `cyl-web-view-controller-react-native` 在 Android 上的 Fabric 视图：核心的 [CYLWebView] 加上 React Native 事件。页面的所有消息
 *      仍由核心分发；JavaScript 中注册的模块以 [CylwebviewJSModule] 出现在核心的注册表中，其方法把调用转发给 JavaScript（`onBridgeMessage`）。
 */
class CylwebviewView(private val reactContext: ThemedReactContext) : CYLWebView(reactContext, null, CYLWebViewHost.config) {
  // [EN] The callbacks of the calls forwarded to JavaScript, by the token sent with them. [CN] 已转发给 JavaScript 的调用的回调，按随调用发出的令牌索引。
  private val pendingCallbacks = HashMap<String, CYLJSBridgeResponseCallback>()
  private val answerTimeouts = HashMap<String, Runnable>()
  private var lastCallbackId = 0
  private var jsModuleNames = emptySet<String>()
  private var source: List<String?>? = null
  private var loadedSource: List<String?>? = null

  init {
    CYLWebViewHost.onWebViewCreated?.invoke(this)
    val hostCallback = engine.bridgeReadyCallback
    engine.bridgeReadyCallback = {
      hostCallback?.invoke(it)
      dispatch(BridgeReadyEvent(surfaceId(), id))
    }
    // [EN] The page that asked is gone: its callbacks would answer nobody and would stay here for ever.
    // [CN] 发起调用的页面已不存在：它的回调无人接收，留着只会一直占用内存。
    val hostPageStarted = engine.pageStartedCallback
    engine.pageStartedCallback = {
      hostPageStarted?.invoke(it)
      clearPending()
    }
  }

  /** [EN] The prop `source`: `{uri, html, baseUrl}`. Loaded by [loadSourceIfChanged]. [CN] 属性 `source`；由 [loadSourceIfChanged] 加载。 */
  fun applySource(value: ReadableMap?) {
    source = value?.let { map -> listOf("uri", "html", "baseUrl").map { key -> if (map.hasKey(key)) map.getString(key) else null } }
  }

  /** [EN] Called after every props update, so the modules are registered before the page loads. [CN] 每次属性更新之后调用，保证模块先于页面加载完成注册。 */
  fun loadSourceIfChanged() {
    val value = source
    if (value == loadedSource) return
    loadedSource = value
    val (uri, html, baseUrl) = value ?: return
    if (html != null) {
      loadDataWithBaseURL(baseUrl, html, "text/html", "UTF-8", null)
    } else if (!uri.isNullOrEmpty()) {
      loadUrl(uri)
    }
  }

  /**
   * [EN] The prop `moduleMethods`: the methods of the JavaScript modules, each `"module.method"`. A module the host
   *      registered natively under the same name keeps its methods. The core has no way to remove a module, so a
   *      JavaScript module that is gone is replaced by one without JavaScript methods.
   * [CN] 属性 `moduleMethods`：JavaScript 模块的方法，每项为 `"module.method"`。宿主以同名注册的原生模块保留其方法。
   *      核心无法移除模块，因此不再存在的 JavaScript 模块会被替换为不含 JavaScript 方法的模块。
   */
  fun applyModuleMethods(names: List<String>) {
    val methodsByModule = LinkedHashMap<String, MutableSet<String>>()
    for (name in names) {
      val dot = name.indexOf('.')
      if (dot <= 0 || dot == name.length - 1) continue
      methodsByModule.getOrPut(name.substring(0, dot)) { LinkedHashSet() }.add(name.substring(dot + 1))
    }
    val current = methodsByModule.keys.toSet()
    for (gone in jsModuleNames - current) methodsByModule[gone] = LinkedHashSet()
    jsModuleNames = current
    for ((moduleName, methods) in methodsByModule) {
      val registered = engine.moduleRegister.getModule(moduleName)
      val nativeModule = if (registered is CylwebviewJSModule) registered.nativeModule else registered
      engine.moduleRegister.registerModule(
        CylwebviewJSModule(moduleName, nativeModule, methods.associateWith { method -> forwardToJavaScript(moduleName, method) })
      )
    }
  }

  private fun forwardToJavaScript(moduleName: String, methodName: String) = CYLJSBridgeMethod { params, responseCallback ->
    val callbackId = responseCallback?.let { callback ->
      synchronized(pendingCallbacks) { "rn_${++lastCallbackId}".also { pendingCallbacks[it] = callback } }
    }
    // [EN] JavaScript may never answer (a method that keeps its callback, a reload of the JavaScript context): after
    //      [ANSWER_TIMEOUT_MS] the page is answered with the error "failed", so neither side waits for ever.
    // [CN] JavaScript 可能永远不应答（方法一直持有回调、JavaScript 上下文重载）：超过 [ANSWER_TIMEOUT_MS] 后以错误 "failed" 应答页面，双方都不会一直等待。
    if (callbackId != null) {
      val timeout = Runnable {
        synchronized(pendingCallbacks) { answerTimeouts.remove(callbackId); pendingCallbacks.remove(callbackId) }
          ?.invoke(CYLJSBridgeMessageDispatcher.errorData(CYLJSBridgeMessageDispatcher.ERROR_FAILED, "$moduleName.$methodName: no answer from JavaScript"))
      }
      synchronized(pendingCallbacks) { answerTimeouts[callbackId] = timeout }
      postDelayed(timeout, ANSWER_TIMEOUT_MS)
    }
    val message = JSONObject()
      .put("module", moduleName)
      .put("method", methodName)
      .put("data", params ?: JSONObject.NULL)
      .put("callbackId", callbackId ?: JSONObject.NULL)
      .toString()
    // [EN] A native module's `methodInvokeExecutor` may run this off the main thread. [CN] 原生模块的 `methodInvokeExecutor` 可能让这里在非主线程执行。
    UiThreadUtil.runOnUiThread { dispatch(BridgeMessageEvent(surfaceId(), id, message)) }
  }

  private fun clearPending() {
    synchronized(pendingCallbacks) {
      answerTimeouts.values.forEach { removeCallbacks(it) }
      answerTimeouts.clear()
      pendingCallbacks.clear()
    }
  }

  /** [EN] The command `respond`: the answer of JavaScript to a forwarded call. [CN] 命令 `respond`：JavaScript 对被转发调用的应答。 */
  fun respond(callbackId: String, dataJson: String?) {
    // [EN] JavaScript answered in time: the timeout runnable is removed, so a page that calls often leaves none in the queue. [CN] JavaScript 及时应答：移除超时任务，频繁调用的页面不会在消息队列中堆积任务。
    val callback = synchronized(pendingCallbacks) { answerTimeouts.remove(callbackId)?.let { removeCallbacks(it) }; pendingCallbacks.remove(callbackId) } ?: return
    callback.invoke(jsonObject(dataJson))
  }

  /** [EN] The command `dispatchEvent`. [CN] 命令 `dispatchEvent`。 */
  fun dispatchEventToPage(eventName: String, dataJson: String?) {
    engine.dispatchEvent(eventName, jsonObject(dataJson))
  }

  /** [EN] The view is dropped by React Native. [CN] 视图被 React Native 回收。 */
  fun drop() {
    clearPending()
    destroy()
  }

  // [EN] JSON text of an object; anything else ("null", an array) is null, as the core carries objects only. [CN] 对象的 JSON 文本；其他（"null"、数组）为 null，核心只传递对象。
  private fun jsonObject(text: String?): JSONObject? = text?.let { runCatching { JSONObject(it) }.getOrNull() }

  private fun surfaceId() = UIManagerHelper.getSurfaceId(this)

  companion object {
    /** [EN] How long a call forwarded to JavaScript may stay unanswered. [CN] 转发给 JavaScript 的调用最长可等待应答的时间。 */
    const val ANSWER_TIMEOUT_MS = 30_000L
  }

  private fun dispatch(event: Event<*>) {
    UIManagerHelper.getEventDispatcher(reactContext)?.dispatchEvent(event)
  }
}

/**
 * [EN] A module registered in JavaScript, as the core sees it. [nativeModule] is the module the host registered under
 *      the same name, if any: its methods win (they can answer sync calls), and its mapper and executor are kept.
 * [CN] 核心所见的 JavaScript 模块。[nativeModule] 是宿主以同名注册的模块（如有）：其方法优先（它们可以应答同步调用），其映射与执行线程保持不变。
 */
internal class CylwebviewJSModule(
  override val moduleName: String,
  val nativeModule: CYLJSBridgeModule?,
  javaScriptMethods: Map<String, CYLJSBridgeMethod>,
) : CYLJSBridgeModule {
  override val methods: Map<String, CYLJSBridgeMethod> = javaScriptMethods + (nativeModule?.methods ?: emptyMap())
  override val methodInvokeMapper: Map<String, String> get() = nativeModule?.methodInvokeMapper ?: emptyMap()
  override val methodInvokeExecutor: Executor? get() = nativeModule?.methodInvokeExecutor
}

class BridgeMessageEvent(surfaceId: Int, viewId: Int, private val message: String) : Event<BridgeMessageEvent>(surfaceId, viewId) {
  override fun getEventName() = "topBridgeMessage"

  // [EN] Every call must arrive: by default React Native keeps only the newest queued event of one name per view.
  // [CN] 每次调用都必须送达：React Native 默认对同一视图的同名排队事件只保留最新的一个。
  override fun canCoalesce() = false
  override fun getEventData(): WritableMap = Arguments.createMap().apply { putString("message", message) }
}

class BridgeReadyEvent(surfaceId: Int, viewId: Int) : Event<BridgeReadyEvent>(surfaceId, viewId) {
  override fun getEventName() = "topBridgeReady"
  override fun getEventData(): WritableMap = Arguments.createMap()
}
