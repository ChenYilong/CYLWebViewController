package cylwebview.example

import android.app.Application
import android.os.Build
import android.util.Log
import com.cyl.webview.CYLJSBridgeEngine
import com.cyl.webview.CYLJSBridgeMethod
import com.cyl.webview.CYLJSBridgeModule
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
 *      deviceInfo with syncCall, which only a native method can answer. The other methods are in src/App.tsx.
 * [CN] 共用演示页面（Example-Shared/web/index.html）"demo" 模块的原生部分：页面用 syncCall 调用 deviceInfo，只有原生方法才能应答。
 *      其余方法在 src/App.tsx 中。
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
    // [EN] Native modules are registered with each web view the React Native component creates. [CN] React Native 组件每创建一个 WebView，就为其注册原生模块。
    // [EN] A web view made ahead of time, which the component takes (`CYLWebViewHost.usesWebViewPool`). The log line of
    //      each web view shows it: idle is 1 after `prepare` and 0 once the component took the web view.
    // [CN] 提前创建一个 WebView，由组件取用（`CYLWebViewHost.usesWebViewPool`）。每个 WebView 的日志行可以看出这一点：
    //      `prepare` 之后 idle 为 1，组件取走后为 0。
    CYLWebViewPool.prepare(this)
    CYLWebViewHost.usesWebViewPool = true
    Log.i("CYLWebViewDemo", "pool prepared: idle=${CYLWebViewPool.idleCount}")
    CYLWebViewHost.onWebViewCreated = { webView ->
      Log.i("CYLWebViewDemo", "web view wired: idle=${CYLWebViewPool.idleCount} webView=${System.identityHashCode(webView)}")
      webView.engine.moduleRegister.registerModule(DemoNativeModule(webView.engine))
    }
    loadReactNative(this)
  }
}
