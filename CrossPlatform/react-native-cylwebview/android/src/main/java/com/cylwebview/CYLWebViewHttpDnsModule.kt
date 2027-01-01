package com.cylwebview

import com.cyl.webview.CYLWebViewHttpDns
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactContextBaseJavaModule
import com.facebook.react.bridge.ReactMethod
import com.facebook.react.bridge.ReadableMap
import com.facebook.react.bridge.ReadableType
import com.facebook.react.bridge.UiThreadUtil

/**
 * [EN] `NativeModules.CYLWebViewHttpDns`: the opt-in HTTPDNS / IP direct connection of the Android core (`CYLWebViewHttpDns`, see
 *      docs/HTTPDNS-Android.md). A classic native module (the package has no TurboModule spec); the New Architecture loads it through
 *      the interop layer. Every call runs on the main thread, which the core requires.
 * [CN] `NativeModules.CYLWebViewHttpDns`：Android 核心可选启用的 HTTPDNS / IP 直连（`CYLWebViewHttpDns`，见 docs/HTTPDNS-Android.md）。
 *      经典原生模块（本包没有 TurboModule 规范）；新架构经 interop 层加载它。每次调用都运行在主线程，这是核心的要求。
 */
class CYLWebViewHttpDnsModule(reactContext: ReactApplicationContext) : ReactContextBaseJavaModule(reactContext) {
  override fun getName(): String = NAME

  @ReactMethod
  fun enable(hostMappings: ReadableMap?, promise: Promise) = onMain(promise) { CYLWebViewHttpDns.enable(toMap(hostMappings)) }

  @ReactMethod
  fun setFallbackToSystemDns(value: Boolean, promise: Promise) = onMain(promise) {
    CYLWebViewHttpDns.fallbackToSystemDns = value
    null
  }

  @ReactMethod
  fun getFallbackToSystemDns(promise: Promise) = onMain(promise) { CYLWebViewHttpDns.fallbackToSystemDns }

  @ReactMethod
  fun setHostMappings(hostMappings: ReadableMap?, promise: Promise) = onMain(promise) {
    CYLWebViewHttpDns.setHostMappings(toMap(hostMappings))
    null
  }

  @ReactMethod
  fun setHostAddresses(hostAddresses: ReadableMap?, promise: Promise) = onMain(promise) {
    CYLWebViewHttpDns.setHostAddresses(toListMap(hostAddresses))
    null
  }

  // [EN] `{connectTimeoutMillis}`: null is the default of the core; a missing key, another type and a number that is not a whole one from 1 to 2147483647 are rejected. [CN] `{connectTimeoutMillis}`：null 为核心默认值；缺少该键、其他类型，以及不是 1 到 2147483647 之间整数的数值都会 reject。
  @ReactMethod
  fun setConnectTimeoutMillis(options: ReadableMap?, promise: Promise) = onMain(promise) {
    val key = "connectTimeoutMillis"
    require(options != null && options.hasKey(key) && (options.isNull(key) || options.getType(key) == ReadableType.Number)) {
      "connectTimeoutMillis must be a number or null"
    }
    val value = if (options.isNull(key)) null else options.getDouble(key)
    require(value == null || (value >= 1 && value <= Int.MAX_VALUE && value % 1 == 0.0)) {
      "connectTimeoutMillis must be null or a whole number from 1 to 2147483647"
    }
    CYLWebViewHttpDns.connectTimeoutMillis = value?.toInt()
    null
  }

  @ReactMethod
  fun disable(promise: Promise) = onMain(promise) {
    CYLWebViewHttpDns.disable()
    null
  }

  @ReactMethod
  fun isEnabled(promise: Promise) = onMain(promise) { CYLWebViewHttpDns.isEnabled }

  private fun onMain(promise: Promise, block: () -> Any?) {
    UiThreadUtil.runOnUiThread {
      try {
        promise.resolve(block())
      } catch (e: Exception) {
        promise.reject("E_HTTPDNS", e)
      }
    }
  }

  // [EN] Keeps the entries whose value is a string. [CN] 只保留值为字符串的条目。
  private fun toMap(map: ReadableMap?): Map<String, String> {
    val out = LinkedHashMap<String, String>()
    val it = map?.keySetIterator() ?: return out
    while (it.hasNextKey()) {
      val key = it.nextKey()
      if (map.getType(key) == ReadableType.String) map.getString(key)?.let { v -> out[key] = v }
    }
    return out
  }

  // [EN] Keeps the arrays, with their strings. [CN] 只保留数组及其中的字符串。
  private fun toListMap(map: ReadableMap?): Map<String, List<String>> {
    val out = LinkedHashMap<String, List<String>>()
    val it = map?.keySetIterator() ?: return out
    while (it.hasNextKey()) {
      val key = it.nextKey()
      val array = if (map.getType(key) == ReadableType.Array) map.getArray(key) else null
      if (array != null) out[key] = (0 until array.size()).mapNotNull { i -> if (array.getType(i) == ReadableType.String) array.getString(i) else null }
    }
    return out
  }

  companion object {
    const val NAME = "CYLWebViewHttpDns"
  }
}
