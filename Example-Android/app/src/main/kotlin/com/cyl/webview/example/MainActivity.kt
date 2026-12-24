package com.cyl.webview.example

import android.content.pm.ApplicationInfo
import android.os.Bundle
import androidx.activity.OnBackPressedCallback
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.WindowCompat
import com.cyl.tabbar.CYLTabBarController
import com.cyl.tabbar.CYLTabBarPageRegistry
import com.cyl.webview.CYLWebViewFragment
import com.cyl.webview.CYLWebViewHttpDns

/**
 * [EN] The demo (docs/Examples.md; docs/instructions/examples.md, rules 1 to 4): a CYLTabBarController created from
 *      Example-Shared/Configurations/cyl_tabbar_configuration.json (the tabs Browser, Demos, Events, About and the plus
 *      button with its Self-check page). The pages are found by their page identifiers in CYLTabBarPageRegistry; each is in
 *      CYLExamplePages.kt and uses the public API of the libraries only.
 * [CN] 演示应用（docs/Examples.md；docs/instructions/examples.md 规则 1 至 4）：由
 *      Example-Shared/Configurations/cyl_tabbar_configuration.json 创建的 CYLTabBarController（Browser、Demos、Events、About 四个 Tab，
 *      以及带 Self-check 页面的 PlusButton）。各页面按页面标识在 CYLTabBarPageRegistry 中查找；它们都在 CYLExamplePages.kt 中，
 *      且只使用各库的公开 API。
 */
class MainActivity : AppCompatActivity() {
    // [EN] For tests on a debug build only (scripts/origin-test-server.js): `adb shell am start -n com.cyl.webview.example/.MainActivity
    //      --es url http://localhost:8765/index.html --es origins http://localhost:8765` (the Browser tab), and `--ei tab 2`
    //      to select a tab for a screenshot. A release build ignores them.
    // [CN] 仅供调试版测试使用（scripts/origin-test-server.js）：`url` 与 `origins` 作用于 Browser 页，`--ei tab 2` 用于截图时选中某个 Tab。
    //      正式版忽略这些 extra。
    private val isDebuggable: Boolean get() = applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0

    override fun onCreate(savedInstanceState: Bundle?) {
        testUrl = if (isDebuggable) intent.getStringExtra("url") else null
        testOrigins = if (isDebuggable) intent.getStringExtra("origins") else null
        // [EN] `--ez ajaxHook true`: the Browser tab turns the native Ajax hook on (scripts/origin-test-server.js, /ajax.html).
        // [CN] `--ez ajaxHook true`：Browser 页开启原生 Ajax hook（scripts/origin-test-server.js 的 /ajax.html）。
        testAjaxHook = isDebuggable && intent.getBooleanExtra("ajaxHook", false)
        // [EN] Before super.onCreate: a recreated activity restores its fragments there. [CN] 在 super.onCreate 之前：重建的 Activity 会在其中恢复 Fragment。
        CYLTabBarPageRegistry.sharedRegistry.apply {
            registerPageProvider({ _, _ -> CYLExampleBrowserFragment() }, "browser")
            registerPageProvider({ _, _ -> CYLExampleDemosFragment() }, "demos")
            registerPageProvider({ _, _ -> CYLExampleEventsFragment() }, "events")
            registerPageProvider({ _, _ -> CYLExampleAboutFragment() }, "about")
            registerPageProvider({ _, _ -> CYLExampleSelfCheckFragment() }, "selfcheck")
        }
        super.onCreate(savedInstanceState)
        // [EN] Case D of the Test panel needs it: the proxy leaves the silent mapped address while the web view still waits. [CN] Test 面板用例 D 需要：代理在 WebView 仍在等待时放弃无应答的映射地址。
        CYLWebViewHttpDns.connectTimeoutMillis = 3000
        // [EN] `--ez browser true`: the browser demo instead of the tabs (debug builds). [CN] `--ez browser true`：显示浏览器演示而不是各 Tab（调试版）。
        if (isDebuggable && intent.getBooleanExtra("browser", false)) {
            startActivity(android.content.Intent(this, CYLExampleWebBrowserActivity::class.java).putExtras(intent))
            finish()
            return
        }
        // [EN] Dark status bar icons on the light window, light icons on the dark window. [CN] 浅色窗口用深色状态栏图标，深色窗口用浅色图标。
        WindowCompat.getInsetsController(window, window.decorView).isAppearanceLightStatusBars = !cylExampleIsDark(this)
        // [EN] The assets root is Example-Shared (app/build.gradle.kts), so this is the shared file itself. [CN] assets 根目录即 Example-Shared（见 app/build.gradle.kts），因此读取的就是共用文件本身。
        val controller = CYLTabBarController.tabBarControllerWithConfigurationFile(this, "Configurations/cyl_tabbar_configuration.json")
        val tab = if (isDebuggable) intent.getIntExtra("tab", -1) else -1
        if (tab in controller.viewControllers.indices) controller.selectedIndex = tab
        setContentView(controller.view)
        // [EN] Back goes back in the history of the web view that is shown, then leaves. [CN] 返回键先在当前显示的 WebView 历史中后退，然后退出。
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                val shown = supportFragmentManager.fragments.filterIsInstance<CYLWebViewFragment>().firstOrNull { it.isVisible }
                if ((shown as? CYLExampleBrowserFragment)?.handleBack() == true) return
                if (shown?.container?.goBack() != true) finish()
            }
        })
    }

    companion object {
        /** [EN] The debug extra `url`: the Browser tab's first page. [CN] 调试用 extra `url`：Browser 页的首个页面。 */
        var testUrl: String? = null
            private set

        /** [EN] The debug extra `origins`: the origins that get the bridge on the Browser tab, comma separated. [CN] 调试用 extra `origins`：Browser 页中可以使用桥的来源，以逗号分隔。 */
        var testOrigins: String? = null
            private set

        /** [EN] The debug extra `ajaxHook`: the Browser tab sends the page's requests by native code. [CN] 调试用 extra `ajaxHook`：Browser 页由原生代码发送页面的请求。 */
        var testAjaxHook: Boolean = false
            private set
    }
}
