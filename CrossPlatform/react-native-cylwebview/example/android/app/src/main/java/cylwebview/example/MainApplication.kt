package cylwebview.example

import android.app.Application
import android.os.Build
import com.cyl.webview.CYLJSBridgeEngine
import com.cyl.webview.CYLJSBridgeMethod
import com.cyl.webview.CYLJSBridgeModule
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
    CYLWebViewHost.onWebViewCreated = { webView ->
      webView.engine.moduleRegister.registerModule(DemoNativeModule(webView.engine))
    }
    loadReactNative(this)
  }
}
