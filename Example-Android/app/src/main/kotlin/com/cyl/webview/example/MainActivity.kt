package com.cyl.webview.example

import android.content.pm.ApplicationInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorFilter
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.drawable.Drawable
import android.os.Build
import android.text.InputType
import android.util.Log
import android.view.ViewGroup
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.inputmethod.EditorInfo
import android.webkit.WebView
import android.widget.LinearLayout
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import com.cyl.classifymenu.CYLTag
import com.cyl.classifymenu.CYLTagListView
import com.cyl.classifymenu.cyl_imageWithRenderingModeAlwaysOriginal
import com.cyl.search.CYLSearchBarPreset
import com.cyl.search.CYLSearchBarView
import com.cyl.search.CYLSearchBarViewDelegate
import com.cyl.search.CYLTextAutocapitalizationType
import com.cyl.search.CYLTextAutocorrectionType
import com.cyl.webview.CYLJSBridgeConfig
import com.cyl.webview.CYLJSBridgeEngine
import com.cyl.webview.CYLJSBridgeMethod
import com.cyl.webview.CYLJSBridgeModule
import com.cyl.webview.CYLWebView
import com.cyl.webview.CYLWebViewActivity
import com.cyl.webview.CYLWebViewClient
import org.json.JSONObject

/**
 * [EN] The module the shared demo page (Example-Shared/web/index.html) talks to. [report] gets the page's self-check results.
 * [CN] 共用演示页面（Example-Shared/web/index.html）所调用的模块。[report] 接收页面的自检结果。
 */
class DemoModule(private val engine: CYLJSBridgeEngine, private val report: (JSONObject) -> Unit) : CYLJSBridgeModule {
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
        "report" to CYLJSBridgeMethod { params, _ ->
            Log.i("CYLWebViewDemo", "report " + params)
            params?.let(report)
        },
    )
}

/**
 * [EN] The icon of one check in the check list: a green disc with a check mark (passed) or a red disc with a cross (failed).
 * [CN] 检查列表中单项检查的图标：绿色圆内打勾（通过）或红色圆内打叉（未通过）。
 */
private class CYLCheckResultDrawable(private val passed: Boolean, private val size: Int) : Drawable() {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { strokeCap = Paint.Cap.ROUND }

    override fun draw(canvas: Canvas) {
        val side = minOf(bounds.width(), bounds.height()).toFloat()
        canvas.save()
        canvas.translate(bounds.left.toFloat(), bounds.top.toFloat())
        paint.style = Paint.Style.FILL
        paint.color = if (passed) Color.rgb(52, 199, 89) else Color.rgb(255, 59, 48)
        canvas.drawCircle(side / 2, side / 2, side / 2, paint)
        paint.style = Paint.Style.STROKE
        paint.color = Color.WHITE
        paint.strokeWidth = side / 9
        if (passed) {
            canvas.drawLine(side * 0.28f, side * 0.52f, side * 0.44f, side * 0.68f, paint)
            canvas.drawLine(side * 0.44f, side * 0.68f, side * 0.72f, side * 0.34f, paint)
        } else {
            canvas.drawLine(side * 0.33f, side * 0.33f, side * 0.67f, side * 0.67f, paint)
            canvas.drawLine(side * 0.67f, side * 0.33f, side * 0.33f, side * 0.67f, paint)
        }
        canvas.restore()
    }

    override fun getIntrinsicWidth(): Int = size

    override fun getIntrinsicHeight(): Int = size

    override fun setAlpha(alpha: Int) {
        paint.alpha = alpha
    }

    override fun setColorFilter(colorFilter: ColorFilter?) {
        paint.colorFilter = colorFilter
    }

    @Deprecated("Deprecated in Java")
    override fun getOpacity(): Int = PixelFormat.TRANSLUCENT
}

/**
 * [EN] The demo's one screen (docs/instructions/examples.md, rules 10, 11 and 14): the address field, which is
 *      CYLSearchViewController's [CYLSearchBarView], above the web view, and the page's self-check results below it as
 *      CollectionViewClassifyMenu's [CYLTagListView]. Both are set up through their public API only. Not here, because
 *      CYLSearchBarView has no API for it yet (docs/Examples.md, TODO): a loading state with a way to stop.
 * [CN] 演示应用的唯一页面（docs/instructions/examples.md 规则 10、11、14）：WebView 上方是地址栏，即 CYLSearchViewController 的
 *      [CYLSearchBarView]；下方用 CollectionViewClassifyMenu 的 [CYLTagListView] 展示页面的自检结果。两者都只通过公开 API 配置。
 *      尚未实现（CYLSearchBarView 暂无对应 API，见 docs/Examples.md 的 TODO）：带停止操作的加载状态。
 */
class MainActivity : CYLWebViewActivity(), CYLSearchBarViewDelegate {
    private lateinit var addressBar: CYLSearchBarView
    private lateinit var checkList: CYLTagListView

    // [EN] For tests on a debug build only (scripts/origin-test-server.js): `adb shell am start -n com.cyl.webview.example/.MainActivity
    //      --es url http://localhost:8765/index.html --es origins http://localhost:8765`. A release build ignores both extras.
    // [CN] 仅供调试版测试使用（scripts/origin-test-server.js）；正式版忽略这两个 extra。
    private fun testExtra(name: String): String? =
        if (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0) intent.getStringExtra(name) else null

    override fun createBridgeConfig(): CYLJSBridgeConfig =
        testExtra("origins")?.let { CYLJSBridgeConfig(it.split(",").toSet()) } ?: CYLJSBridgeConfig()

    override fun onWebViewCreated(webView: CYLWebView) {
        addressBar = CYLSearchBarView(this).apply {
            applyPreset(CYLSearchBarPreset.NavigationField)
            placeholder = "Enter an address"
            // [EN] Rule 11: the URL keyboard, no capitalisation, no correction, the return key is Go, Cancel while editing.
            // [CN] 规则 11：URL 键盘、不自动大写、不自动纠错、回车键为“前往”、编辑时显示取消。
            keyboardType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_URI
            autocapitalizationType = CYLTextAutocapitalizationType.None
            autocorrectionType = CYLTextAutocorrectionType.No
            returnKeyType = EditorInfo.IME_ACTION_GO
            showsCancelButtonWhenEditing = true
            // [EN] Focus selects the whole address. The bar has no property for it; `textField` is its public text field.
            // [CN] 获得焦点时全选地址。搜索栏没有对应属性；`textField` 是它公开的输入框。
            textField.setSelectAllOnFocus(true)
            delegate = this@MainActivity
        }
        checkList = CYLTagListView(this).apply { isScrollEnabled = false }

        // [EN] CYLWebViewActivity's content (the web view and its progress bar) goes between the address field and the check list.
        //      embedInToolbar puts the bar into a toolbar at the top of `content`, as CYLSearchViewController's example does.
        // [CN] CYLWebViewActivity 的内容（WebView 与进度条）放在地址栏与检查列表之间。
        //      embedInToolbar 把搜索栏放进 `content` 顶部的工具栏，与 CYLSearchViewController 的示例相同。
        val page = webView.parent as ViewGroup
        (page.parent as ViewGroup).removeView(page)
        val content = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        content.addView(page, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
        content.addView(checkList, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        addressBar.embedInToolbar(this, content)
        setContentView(content)
        // [EN] The whole screen keeps clear of the system bars, the cutout and the keyboard; the page inside gets no insets of its own.
        // [CN] 整个页面避开系统栏、刘海区域与输入法；其中的网页区域不再单独处理 insets。
        ViewCompat.setOnApplyWindowInsetsListener(content) { view, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout() or WindowInsetsCompat.Type.ime())
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            WindowInsetsCompat.CONSUMED
        }
        WindowCompat.getInsetsController(window, content).isAppearanceLightStatusBars = true
        // [EN] The page has the focus at the start, not the address field (outside touch mode the first focusable view would take it).
        // [CN] 启动时焦点在网页上，而不是地址栏（非触摸模式下，第一个可获得焦点的视图会取得焦点）。
        webView.requestFocus()

        webView.engine.moduleRegister.registerModule(DemoModule(webView.engine) { report -> runOnUiThread { showReport(report) } })
        webView.engine.bridgeReadyCallback = { Log.i("CYLWebViewDemo", "bridge ready") }
        webView.webViewClient = object : CYLWebViewClient() {
            // [EN] The text follows the page: called for every committed navigation, also after a redirect and for Back.
            // [CN] 文本跟随页面：每次导航提交时调用，包括重定向之后与后退。
            override fun doUpdateVisitedHistory(view: WebView, url: String?, isReload: Boolean) {
                super.doUpdateVisitedHistory(view, url, isReload)
                if (!addressBar.isActive) addressBar.text = url
            }

            override fun onPageStarted(view: WebView, url: String?, favicon: Bitmap?) {
                super.onPageStarted(view, url, favicon)
                // [EN] The check list belongs to one page. [CN] 检查列表只属于当前页面。
                checkList.title = null
                checkList.replaceTags(emptyList())
            }
        }
        webView.loadUrl(testExtra("url") ?: "file:///android_asset/web/index.html")
    }

    // [EN] Go (the return key) and the search button: load the text. [CN] “前往”（回车键）与搜索按钮：加载输入的文本。
    override fun searchBarViewSearchButtonClicked(searchBarView: CYLSearchBarView) {
        val text = searchBarView.text.orEmpty().trim()
        if (text.isEmpty()) return
        val address = addressWithScheme(text)
        searchBarView.hideKeyboard()
        searchBarView.text = address
        webView.loadUrl(address)
    }

    // [EN] Cancel, or leaving the field in any other way, puts the address of the current page back.
    // [CN] 点击取消或以其他方式离开输入框时，恢复当前页面的地址。
    override fun searchBarViewCancelButtonClicked(searchBarView: CYLSearchBarView) {
        searchBarView.text = webView.url
    }

    override fun searchBarViewDidEndEditing(searchBarView: CYLSearchBarView) {
        searchBarView.text = webView.url
    }

    // [EN] A text without a scheme gets one: http for this machine (the test server), https otherwise. CYLSearchBarView has no API
    //      for it (docs/Examples.md, TODO).
    // [CN] 没有协议的文本补上协议：本机（测试服务器）用 http，其余用 https。CYLSearchBarView 没有对应 API（见 docs/Examples.md 的 TODO）。
    private fun addressWithScheme(text: String): String = when {
        Regex("^[A-Za-z][A-Za-z0-9+.-]*://").containsMatchIn(text) -> text
        Regex("^(localhost|127\\.0\\.0\\.1|10\\.0\\.2\\.2)([:/]|$)").containsMatchIn(text) -> "http://$text"
        else -> "https://$text"
    }

    // [EN] Rule 14: one tag per check; its state is the icon and the subtitle (shown on a long press). The probe pages of
    //      scripts/origin-test-server.js also call `report`, with values that are not check results: those are not shown.
    // [CN] 规则 14：每项检查一个标签；状态体现在图标与副标题（长按显示）上。scripts/origin-test-server.js 的探测页面也会调用
    //      `report`，但其值不是检查结果，这里不展示。
    private fun showReport(report: JSONObject) {
        val names = report.keys().asSequence().filter { report.opt(it) is Boolean }.toList()
        if (names.isEmpty()) return
        val iconSize = (18 * resources.displayMetrics.density).toInt()
        checkList.title = "Self-check: ${names.count { report.optBoolean(it) }} of ${names.size} passed"
        checkList.replaceTags(names.map { name ->
            val passed = report.optBoolean(name)
            CYLTag(name).apply {
                subtitle = if (passed) "passed" else "failed"
                image = CYLCheckResultDrawable(passed, iconSize).cyl_imageWithRenderingModeAlwaysOriginal()
            }
        })
    }
}
