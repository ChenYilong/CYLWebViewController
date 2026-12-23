package com.cyl.webview.flutter_cylwebview_example

import android.os.Build
import android.util.Log
import com.cyl.webview.CYLJSBridgeEngine
import com.cyl.webview.CYLJSBridgeMethod
import com.cyl.webview.CYLJSBridgeModule
import com.cyl.webview.CYLWebViewHttpDns
import com.cyl.webview.CYLWebViewPool
import com.cyl.webview.flutter_cylwebview.CYLFlutterWebViewPlugin
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

/**
 * [EN] The native part of the module the shared demo page (Example-Shared/web/index.html) talks to. The page calls
 *      `deviceInfo` with `syncCall`, and only a native module can answer a sync call; the other methods are mapped to
 *      the Dart module "demoDart" (example/lib/cyl_example_pages.dart).
 * [CN] 共用演示页面（Example-Shared/web/index.html）所调用模块的原生部分。页面用 `syncCall` 调用 `deviceInfo`，只有原生模块能应答同步调用；
 *      其余方法映射到 Dart 模块 "demoDart"（example/lib/cyl_example_pages.dart）。
 */
class DemoModule(private val engine: CYLJSBridgeEngine) : CYLJSBridgeModule {
    override val moduleName = "demo"
    override val methods = mapOf(
        "deviceInfo" to CYLJSBridgeMethod { _, callback ->
            callback?.invoke(JSONObject().put("platform", "flutter-android").put("model", Build.MODEL).put("sdk", Build.VERSION.SDK_INT)
                .put("originScoped", engine.isOriginScoped))
        },
    )
    override val methodInvokeMapper = mapOf(
        "echo" to "demoDart.echo",
        "sendEvent" to "demoDart.sendEvent",
        "report" to "demoDart.report",
        "contentHeight" to "demoDart.contentHeight",
    )
}

/**
 * [EN] A FlutterFragmentActivity: CYLTabBarController's Flutter tab bar needs a FragmentActivity on Android.
 * [CN] 使用 FlutterFragmentActivity：CYLTabBarController 的 Flutter TabBar 在 Android 上需要 FragmentActivity。
 */
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        // [EN] The widget takes its web view from the core's pool (`useWebViewPool` in example/lib/cyl_example_pages.dart); the core
        //      makes a spare by itself when the main thread is idle, so the app calls no `prepare`. The log line of each
        //      web view shows the pool.
        // [CN] 组件的 WebView 取自核心的复用池（example/lib/cyl_example_pages.dart 中的 `useWebViewPool`）；核心会在主线程空闲时自行补充一个，
        //      App 无需调用 `prepare`。每个 WebView 的日志行可以看出复用池的状态。
        CYLFlutterWebViewPlugin.registerNativeModule("demo") { engine ->
            Log.i("CYLWebViewDemo", "web view wired: idle=${CYLWebViewPool.idleCount} webView=${System.identityHashCode(engine.webView)}")
            DemoModule(engine)
        }
        super.configureFlutterEngine(flutterEngine)
        // [EN] Case D of the Test panel needs it: the proxy leaves the silent mapped address while the web view still waits. [CN] Test 面板用例 D 需要：代理在 WebView 仍在等待时放弃无应答的映射地址。
        CYLWebViewHttpDns.connectTimeoutMillis = 3000
        // [EN] The files of Example-Shared are Android assets of this app (app/build.gradle.kts), not Flutter assets: Dart
        //      reads the catalog and the addresses through this channel (lib/cyl_example_data.dart), so there is no second copy.
        // [CN] Example-Shared 的文件是本 App 的 Android assets（app/build.gradle.kts），不是 Flutter assets：Dart 通过这个 channel
        //      读取示例目录与地址（lib/cyl_example_data.dart），因此没有第二份副本。
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.cyl.webview.example/shared").setMethodCallHandler { call, result ->
            when (call.method) {
                "read" -> try {
                    result.success(assets.open(call.arguments as String).bufferedReader().use { it.readText() })
                } catch (e: Exception) {
                    result.error("read", e.message, null)
                }
                "version" -> result.success(packageManager.getPackageInfo(packageName, 0).versionName)
                else -> result.notImplemented()
            }
        }
    }
}
