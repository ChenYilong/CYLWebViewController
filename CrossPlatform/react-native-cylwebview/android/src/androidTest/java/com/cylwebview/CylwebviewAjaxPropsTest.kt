package com.cylwebview

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.cyl.webview.CYLJSBridgeConfig
import com.cyl.webview.CYLJSBridgeModuleXMLHttpRequestDispatcher
import com.facebook.react.bridge.BridgeReactContext
import com.facebook.react.bridge.JavaOnlyArray
import com.facebook.react.uimanager.ThemedReactContext
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] The props `ajaxSameSiteHosts` and `ajaxMaxResponseBytes`, set through the view manager on a real view, reach the
 *      native `ajax` module of its web view; removed, the module gets `CYLWebViewHost.config` again.
 * [CN] 经视图管理器在真实视图上设置的属性 `ajaxSameSiteHosts` 与 `ajaxMaxResponseBytes` 到达其 WebView 的原生 `ajax`
 *      模块；移除后模块恢复为 `CYLWebViewHost.config` 的值。
 */
@RunWith(AndroidJUnit4::class)
class CylwebviewAjaxPropsTest {
  @Test
  @Suppress("DEPRECATION")
  fun theAjaxPropsReachTheAjaxModule() {
    val instrumentation = InstrumentationRegistry.getInstrumentation()
    instrumentation.runOnMainSync {
      val before = CYLWebViewHost.config
      CYLWebViewHost.config = CYLJSBridgeConfig(
        enableAjaxHook = true,
        ajaxSameSiteHosts = setOf("config.example"),
        ajaxMaxResponseBytes = 5000,
      )
      try {
        val app = instrumentation.targetContext
        val view = CylwebviewView(ThemedReactContext(BridgeReactContext(app), app, null, -1))
        val manager = CylwebviewViewManager()
        val ajax = view.webView.engine.moduleRegister.getModule("ajax") as CYLJSBridgeModuleXMLHttpRequestDispatcher
        manager.setAjaxSameSiteHosts(view, JavaOnlyArray.of("a.example", "b.example"))
        manager.setAjaxMaxResponseBytes(view, 1000.0)
        assertEquals(setOf("a.example", "b.example"), ajax.sameSiteHosts)
        assertEquals(1000L, ajax.maxResponseBytes)
        manager.setAjaxSameSiteHosts(view, null)
        manager.setAjaxMaxResponseBytes(view, 0.0)
        assertEquals(setOf("config.example"), ajax.sameSiteHosts)
        assertEquals(5000L, ajax.maxResponseBytes)
        view.webView.destroy()
      } finally {
        CYLWebViewHost.config = before
      }
    }
  }
}
