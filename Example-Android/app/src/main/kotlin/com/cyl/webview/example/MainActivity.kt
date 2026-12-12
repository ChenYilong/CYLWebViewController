package com.cyl.webview.example

import android.content.pm.ApplicationInfo
import android.os.Build
import android.util.Log
import com.cyl.webview.CYLJSBridgeConfig
import com.cyl.webview.CYLJSBridgeEngine
import com.cyl.webview.CYLJSBridgeMethod
import com.cyl.webview.CYLJSBridgeModule
import com.cyl.webview.CYLWebView
import com.cyl.webview.CYLWebViewActivity
import org.json.JSONObject

/**
 * [EN] The module the shared demo page (Example-Shared/web/index.html) talks to.
 * [CN] 共用演示页面（Example-Shared/web/index.html）所调用的模块。
 */
class DemoModule(private val engine: CYLJSBridgeEngine) : CYLJSBridgeModule {
    override val moduleName = "demo"
    override val methods = mapOf(
        "echo" to CYLJSBridgeMethod { params, callback -> callback?.invoke(params) },
        "deviceInfo" to CYLJSBridgeMethod { _, callback ->
            callback?.invoke(JSONObject().put("platform", "android").put("model", Build.MODEL).put("sdk", Build.VERSION.SDK_INT)
                .put("originScoped", engine.isOriginScoped))
        },
        "sendEvent" to CYLJSBridgeMethod { params, _ ->
            engine.dispatchEvent(params?.optString("name") ?: "demoEvent", JSONObject().put("from", "native"))
        },
        // [EN] The page's self-check; read it with `adb logcat -s CYLWebViewDemo`. [CN] 页面自检结果；用 `adb logcat -s CYLWebViewDemo` 查看。
        "report" to CYLJSBridgeMethod { params, _ -> Log.i("CYLWebViewDemo", "report " + params) },
    )
}

class MainActivity : CYLWebViewActivity() {
    // [EN] For tests on a debug build only (scripts/origin-test-server.js): `adb shell am start -n com.cyl.webview.example/.MainActivity
    //      --es url http://localhost:8765/index.html --es origins http://localhost:8765`. A release build ignores both extras.
    // [CN] 仅供调试版测试使用（scripts/origin-test-server.js）；正式版忽略这两个 extra。
    private fun testExtra(name: String): String? =
        if (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0) intent.getStringExtra(name) else null

    override fun createBridgeConfig(): CYLJSBridgeConfig =
        testExtra("origins")?.let { CYLJSBridgeConfig(it.split(",").toSet()) } ?: CYLJSBridgeConfig()

    override fun onWebViewCreated(webView: CYLWebView) {
        webView.engine.moduleRegister.registerModule(DemoModule(webView.engine))
        webView.engine.bridgeReadyCallback = { Log.i("CYLWebViewDemo", "bridge ready") }
        webView.loadUrl(testExtra("url") ?: "file:///android_asset/web/index.html")
    }
}
