package com.cylwebview

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.cyl.webview.CYLJSBridgeConfig
import com.cyl.webview.CYLJSBridgeModuleXMLHttpRequestDispatcher
import com.facebook.react.bridge.BridgeReactContext
import com.facebook.react.bridge.JavaOnlyArray
import com.facebook.react.bridge.JavaOnlyMap
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.PromiseImpl
import com.facebook.react.bridge.ReactMethod
import com.facebook.react.bridge.ReadableArray
import com.facebook.react.uimanager.ReactStylesDiffMap
import com.facebook.react.uimanager.ThemedReactContext
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] The props `ajaxSameSiteHosts` and `ajaxMaxResponseBytes`, set by their declared names as React does (the view manager's
 *      `updateProperties`, which goes through the generated delegate), reach the native `ajax` module of the view's web view;
 *      removed, the module gets `CYLWebViewHost.config` again. The page rules are set through the host control module's
 *      methods, found by their names as the bridge does.
 * [CN] 属性 `ajaxSameSiteHosts` 与 `ajaxMaxResponseBytes` 按声明名、以 React 的方式（视图管理器的 `updateProperties`，经过生成的
 *      delegate）设置后到达视图 WebView 的原生 `ajax` 模块；移除后模块恢复为 `CYLWebViewHost.config` 的值。页面规则经宿主控制
 *      模块的方法设置，像桥一样按名称查找方法。
 */
@RunWith(AndroidJUnit4::class)
class CylwebviewAjaxPropsTest {
  private val instrumentation = InstrumentationRegistry.getInstrumentation()

  @Test
  @Suppress("DEPRECATION")
  fun theAjaxPropsReachTheAjaxModule() {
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
        fun set(vararg namesAndValues: Any?) = manager.updateProperties(view, ReactStylesDiffMap(JavaOnlyMap.of(*namesAndValues)))
        val ajax = view.webView.engine.moduleRegister.getModule("ajax") as CYLJSBridgeModuleXMLHttpRequestDispatcher
        set("ajaxSameSiteHosts", JavaOnlyArray.of("a.example", "b.example"), "ajaxMaxResponseBytes", 1000.0)
        assertEquals(setOf("a.example", "b.example"), ajax.sameSiteHosts)
        assertEquals(1000L, ajax.maxResponseBytes)
        set("ajaxSameSiteHosts", null, "ajaxMaxResponseBytes", null)
        assertEquals(setOf("config.example"), ajax.sameSiteHosts)
        assertEquals(5000L, ajax.maxResponseBytes)
        view.webView.destroy()
      } finally {
        CYLWebViewHost.config = before
      }
    }
  }

  @Test
  fun thePageRulesAreSetByTheirMethodNames() {
    val module = CYLWebViewHostControlModule(BridgeReactContext(instrumentation.targetContext))
    val included = CYLJSBridgeConfig.ajaxHookIncludedPageRules
    val excluded = CYLJSBridgeConfig.ajaxHookExcludedPageRules
    fun call(name: String, vararg rules: String) {
      val method = module.javaClass.getMethod(name, ReadableArray::class.java, Promise::class.java)
      assertNotNull("$name is not a @ReactMethod", method.getAnnotation(ReactMethod::class.java))
      method.invoke(module, JavaOnlyArray.of(*rules), PromiseImpl(null, null))
      // [EN] The module posts to the main thread. [CN] 模块投递到主线程执行。
      instrumentation.waitForIdleSync()
    }
    try {
      call("setAjaxHookIncludedPageRules", "https://in.example/*")
      call("setAjaxHookExcludedPageRules", "https://out.example/*")
      assertEquals(setOf("https://in.example/*"), CYLJSBridgeConfig.ajaxHookIncludedPageRules)
      assertEquals(setOf("https://out.example/*"), CYLJSBridgeConfig.ajaxHookExcludedPageRules)
    } finally {
      CYLJSBridgeConfig.ajaxHookIncludedPageRules = included
      CYLJSBridgeConfig.ajaxHookExcludedPageRules = excluded
    }
  }
}
