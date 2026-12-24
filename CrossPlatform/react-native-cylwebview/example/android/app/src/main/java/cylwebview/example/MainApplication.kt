package cylwebview.example

import android.app.Application
import android.os.Build
import android.util.Log
import com.cyl.webview.CYLJSBridgeEngine
import com.cyl.webview.CYLJSBridgeMethod
import com.cyl.webview.CYLJSBridgeModule
import com.cyl.webview.CYLWebViewHttpDns
import com.cyl.webview.CYLWebViewPool
import com.cylwebview.CYLWebViewHost
import com.facebook.react.PackageList
import com.facebook.react.ReactApplication
import com.facebook.react.ReactHost
import com.facebook.react.ReactNativeApplicationEntryPoint.loadReactNative
import com.facebook.react.defaults.DefaultReactHost.getDefaultReactHost
import org.json.JSONObject

/**
 * [EN] The native half of the "demo" module of the shared demo page (Example-Shared/web/index.html): the page calls
 *      deviceInfo with syncCall, which only a native method can answer. The other methods are in src/CYLExamplePages.tsx.
 * [CN] 共用演示页面（Example-Shared/web/index.html）"demo" 模块的原生部分：页面用 syncCall 调用 deviceInfo，只有原生方法才能应答。
 *      其余方法在 src/CYLExamplePages.tsx 中。
 */
class DemoNativeModule(private val engine: CYLJSBridgeEngine) : CYLJSBridgeModule {
  override val moduleName = "demo"
  override val methods = mapOf(
    "deviceInfo" to CYLJSBridgeMethod { _, callback ->
      callback?.invoke(JSONObject().put("platform", "android").put("framework", "react-native").put("model", Build.MODEL)
        .put("sdk", Build.VERSION.SDK_INT).put("originScoped", engine.isOriginScoped))
    },
  )
}

class MainApplication : Application(), ReactApplication {

  override val reactHost: ReactHost by lazy {
    getDefaultReactHost(
      context = applicationContext,
      packageList =
        PackageList(this).packages,
    )
  }

  override fun onCreate() {
    super.onCreate()
    // [EN] Case D of the Test panel needs it: the proxy leaves the silent mapped address while the web view still waits. [CN] Test 面板用例 D 需要：代理在 WebView 仍在等待时放弃无应答的映射地址。
    CYLWebViewHttpDns.connectTimeoutMillis = 3000
    // [EN] Native modules are registered with each web view the React Native component creates. [CN] React Native 组件每创建一个 WebView，就为其注册原生模块。
    // [EN] The component takes its web view from the core's pool (`CYLWebViewHost.usesWebViewPool`); the core makes a
    //      spare by itself when the main thread is idle, so the app calls no `prepare`. The log line of each web view
    //      shows the pool.
    // [CN] 组件的 WebView 取自核心的复用池（`CYLWebViewHost.usesWebViewPool`）；核心会在主线程空闲时自行补充一个，
    //      App 无需调用 `prepare`。每个 WebView 的日志行可以看出复用池的状态。
    CYLWebViewHost.usesWebViewPool = true
    CYLWebViewHost.onWebViewCreated = { webView ->
      Log.i("CYLWebViewDemo", "web view wired: idle=${CYLWebViewPool.idleCount} webView=${System.identityHashCode(webView)}")
      webView.engine.moduleRegister.registerModule(DemoNativeModule(webView.engine))
    }
    loadReactNative(this)
  }
}
