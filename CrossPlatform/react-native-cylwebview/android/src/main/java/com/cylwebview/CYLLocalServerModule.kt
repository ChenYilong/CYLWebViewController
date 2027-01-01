package com.cylwebview

import com.cyl.webview.CYLLocalServerHost
import com.cyl.webview.asLocalAssets
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactContextBaseJavaModule
import com.facebook.react.bridge.ReactMethod
import com.facebook.react.bridge.ReadableMap
import com.facebook.react.bridge.ReadableType

/**
 * [EN] `NativeModules.CYLLocalServer`: the local web server of the Android core (`CYLLocalServer`, see docs/Local-Server.md), one per React
 *      instance and stopped with it. All calls run on the native modules thread, so a stop sent after a start runs after it.
 * [CN] `NativeModules.CYLLocalServer`：Android 核心的本地 Web 服务（`CYLLocalServer`，见 docs/Local-Server.md），每个 React 实例一个并随之停止。
 *      所有调用都运行在原生模块线程上，因此在启动之后发出的停止一定在启动之后执行。
 */
class CYLLocalServerModule(reactContext: ReactApplicationContext) : ReactContextBaseJavaModule(reactContext) {
  private val host = CYLLocalServerHost(reactContext.applicationContext.assets.asLocalAssets())

  override fun getName(): String = NAME

  // [EN] `{token, exampleRoutes, allowedHosts}`: token is null or a string. Resolves to `{port, token}`. [CN] `{token, exampleRoutes, allowedHosts}`：token 为 null 或字符串。resolve 为 `{port, token}`。
  @ReactMethod
  fun start(options: ReadableMap?, promise: Promise) = answer(promise) {
    require(options != null && options.hasKey("exampleRoutes") && options.getType("exampleRoutes") == ReadableType.Boolean &&
      (!options.hasKey("token") || options.isNull("token") || options.getType("token") == ReadableType.String)) {
      "token must be null or a string, exampleRoutes a boolean"
    }
    val token = if (options.hasKey("token") && !options.isNull("token")) options.getString("token") else null
    val exampleRoutes = options.getBoolean("exampleRoutes")
    val names = if (options.hasKey("allowedHosts") && !options.isNull("allowedHosts")) options.getArray("allowedHosts")!!.toArrayList() else emptyList<Any>()
    require(names.all { it is String }) { "allowedHosts must be a list of strings" }
    val started = host.start(token, exampleRoutes, names.filterIsInstance<String>())
    Arguments.createMap().apply {
      putInt("port", started.port)
      putString("token", started.token)
    }
  }

  @ReactMethod
  fun stop(promise: Promise) = answer(promise) {
    host.stop()
    null
  }

  @ReactMethod
  fun isRunning(promise: Promise) = answer(promise) { host.isRunning }

  override fun invalidate() {
    host.close()
    super.invalidate()
  }

  private fun answer(promise: Promise, block: () -> Any?) {
    runCatching { promise.resolve(block()) }.onFailure {
      promise.reject("E_LOCALSERVER", it as? Exception ?: throw it)
    }
  }

  companion object {
    const val NAME = "CYLLocalServer"
  }
}
