package com.cylwebview

import com.cyl.webview.withAjaxHook
import com.cyl.webview.CYLJSBridgeConfig
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactContextBaseJavaModule
import com.facebook.react.bridge.ReactMethod
import com.facebook.react.bridge.ReadableArray
import com.facebook.react.bridge.ReadableType
import com.facebook.react.bridge.UiThreadUtil
import com.facebook.react.modules.core.DeviceEventManagerModule

/**
 * [EN] `NativeModules.CYLWebViewHostControl`: the settings of [CYLWebViewHost] and the Ajax hook of the core's engine, reachable from
 *      JavaScript (used by the example's Test panel, docs/Example-Test-Panel.md). `setAjaxHook` sets
 *      `CYLJSBridgeEngine.isAjaxHookEnabled` on every live web view and the `enableAjaxHook` of [CYLWebViewHost.config] for the
 *      web views created afterwards; `setUsesWebViewPool` sets [CYLWebViewHost.usesWebViewPool], read when a web view is created.
 *      `evaluateJavaScript` runs a script in the live web view whose address starts with `urlPrefix` and answers its JSON result.
 *      Every call runs on the main thread, which the core requires.
 * [CN] `NativeModules.CYLWebViewHostControl`：让 JavaScript 能调用 [CYLWebViewHost] 的设置与核心引擎的 Ajax hook（供示例的测试面板使用，
 *      见 docs/Example-Test-Panel.md）。`setAjaxHook` 对每个存活的 WebView 设置 `CYLJSBridgeEngine.isAjaxHookEnabled`，并设置
 *      [CYLWebViewHost.config] 的 `enableAjaxHook`（之后创建的 WebView 使用）；`setUsesWebViewPool` 设置 [CYLWebViewHost.usesWebViewPool]
 *      （创建 WebView 时读取）。`evaluateJavaScript` 在地址以 `urlPrefix` 开头的存活 WebView 中执行脚本，并返回其 JSON 结果。
 *      每次调用都运行在主线程，这是核心的要求。
 */
class CYLWebViewHostControlModule(reactContext: ReactApplicationContext) : ReactContextBaseJavaModule(reactContext) {
  override fun getName(): String = NAME

  // [EN] One per module instance, so `invalidate` removes only its own. [CN] 每个模块实例一个，`invalidate` 只移除自己的。
  private val eventHandler: (String, Map<String, Any>) -> Unit = { event, info ->
    if (reactApplicationContext.hasActiveReactInstance()) {
      val body = Arguments.createMap()
      body.putString("event", event)
      for ((key, value) in info) {
        when (value) {
          is String -> body.putString(key, value)
          is Int -> body.putInt(key, value)
          is Number -> body.putDouble(key, value.toDouble())
          is Boolean -> body.putBoolean(key, value)
        }
      }
      reactApplicationContext.getJSModule(DeviceEventManagerModule.RCTDeviceEventEmitter::class.java).emit("CYLAjaxHookEvent", body)
    }
  }

  @ReactMethod
  fun setAjaxHookEventHandlerEnabled(enabled: Boolean, promise: Promise) = onMain(promise) {
    CYLJSBridgeConfig.ajaxHookEventHandler = if (enabled) eventHandler else null
    null
  }

  override fun invalidate() {
    if (CYLJSBridgeConfig.ajaxHookEventHandler === eventHandler) CYLJSBridgeConfig.ajaxHookEventHandler = null
    super.invalidate()
  }

  @ReactMethod
  fun getState(promise: Promise) = onMain(promise) {
    Arguments.createMap().apply {
      putBoolean("ajaxHook", CYLWebViewHost.config.enableAjaxHook)
      putBoolean("webViewPool", CYLWebViewHost.usesWebViewPool)
    }
  }

  @ReactMethod
  fun getAllowedOriginRules(promise: Promise) = onMain(promise) {
    Arguments.createArray().apply { CYLWebViewHost.config.allowedOriginRules.forEach { pushString(it) } }
  }

  @ReactMethod
  fun setAjaxHookIncludedPageRules(rules: ReadableArray, promise: Promise) = onMain(promise) {
    CYLJSBridgeConfig.ajaxHookIncludedPageRules = strings(rules)
    null
  }

  @ReactMethod
  fun setAjaxHookExcludedPageRules(rules: ReadableArray, promise: Promise) = onMain(promise) {
    CYLJSBridgeConfig.ajaxHookExcludedPageRules = strings(rules)
    null
  }

  private fun strings(array: ReadableArray): Set<String> =
    (0 until array.size()).mapNotNull { if (array.getType(it) == ReadableType.String) array.getString(it) else null }.toSet()

  @ReactMethod
  fun setAjaxHook(enabled: Boolean, promise: Promise) = onMain(promise) {
    CYLWebViewHost.config = CYLWebViewHost.config.withAjaxHook(enabled)
    CYLWebViewHost.liveWebViews.forEach { it.engine.isAjaxHookEnabled = enabled }
    null
  }

  @ReactMethod
  fun setUsesWebViewPool(enabled: Boolean, promise: Promise) = onMain(promise) {
    CYLWebViewHost.usesWebViewPool = enabled
    null
  }

  @ReactMethod
  fun evaluateJavaScript(urlPrefix: String, script: String, promise: Promise) {
    UiThreadUtil.runOnUiThread {
      val view = CYLWebViewHost.liveWebViews.firstOrNull { it.url?.startsWith(urlPrefix) == true }
      if (view == null) {
        promise.reject("E_NO_WEB_VIEW", "no web view shows an address starting with $urlPrefix")
      } else {
        view.evaluateJavascript(script) { promise.resolve(it) }
      }
    }
  }

  private fun onMain(promise: Promise, block: () -> Any?) {
    UiThreadUtil.runOnUiThread {
      try {
        promise.resolve(block())
      } catch (e: Exception) {
        promise.reject("E_HOST_CONTROL", e)
      }
    }
  }

  companion object {
    const val NAME = "CYLWebViewHostControl"
  }
}
