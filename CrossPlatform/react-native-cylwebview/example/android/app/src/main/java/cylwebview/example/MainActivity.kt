package cylwebview.example

import android.os.Bundle
import android.util.Log
import com.cyl.webview.CYLWebViewPreloader
import com.cylwebview.CYLWebViewHost
import com.facebook.react.ReactActivity
import com.facebook.react.ReactActivityDelegate
import com.facebook.react.defaults.DefaultReactActivityDelegate

class MainActivity : ReactActivity() {

  /** [EN] The component index.js registers. [CN] index.js 注册的组件。 */
  override fun getMainComponentName(): String = "CylwebviewExample"

  /**
   * [EN] Two optional cases, chosen by intent extras (default: the shared demo page, no prerender):
   *      `--es cylDemoPage <address>` shows that page instead, and `--ez cylDemoPrerender true` loads it off screen
   *      here, before React Native starts, so the component shows it without a second request
   *      (`CYLWebViewHost.usesPrerenderedPages`).
   * [CN] 两个可选用例，由 intent extra 选择（默认：共用演示页面，不预渲染）：`--es cylDemoPage <地址>` 改为显示该页面；
   *      `--ez cylDemoPrerender true` 在 React Native 启动之前就在这里离屏加载它，组件显示时不会再次请求
   *      （`CYLWebViewHost.usesPrerenderedPages`）。
   */
  override fun onCreate(savedInstanceState: Bundle?) {
    val page = intent.getStringExtra(EXTRA_PAGE)
    if (page != null && intent.getBooleanExtra(EXTRA_PRERENDER, false)) {
      CYLWebViewHost.usesPrerenderedPages = true
      Log.i("CYLWebViewDemo", "prerender started=${CYLWebViewPreloader.prerender(applicationContext, page)} $page")
    }
    super.onCreate(savedInstanceState)
  }

  override fun createReactActivityDelegate(): ReactActivityDelegate =
      object : DefaultReactActivityDelegate(this, mainComponentName) {
        // [EN] The page's address as a property of the root component (index.js). [CN] 页面地址作为根组件的属性（index.js）。
        override fun getLaunchOptions(): Bundle? =
            intent.getStringExtra(EXTRA_PAGE)?.let { Bundle().apply { putString("demoPage", it) } }
      }

  private companion object {
    const val EXTRA_PAGE = "cylDemoPage"
    const val EXTRA_PRERENDER = "cylDemoPrerender"
  }
}
