package com.cyl.webview.example

import android.content.pm.ApplicationInfo
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorFilter
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.drawable.Drawable
import android.os.Build
import android.util.Log
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.widget.LinearLayout
import androidx.core.view.WindowCompat
import com.cyl.classifymenu.CYLTag
import com.cyl.classifymenu.CYLTagListView
import com.cyl.classifymenu.cyl_imageWithRenderingModeAlwaysOriginal
import com.cyl.search.CYLSearchBarView
import com.cyl.webview.CYLJSBridgeConfig
import com.cyl.webview.CYLJSBridgeEngine
import com.cyl.webview.CYLJSBridgeMethod
import com.cyl.webview.CYLJSBridgeModule
import com.cyl.webview.CYLWebView
import com.cyl.webview.CYLWebViewActivity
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
 * [EN] The demo's one screen (docs/instructions/examples.md, rules 10, 11 and 14). The address field, the progress HUD, the
 *      error page and pull to refresh are the core's ([CYLWebViewActivity]); this class only customises the field
 *      ([createAddressBar]) and adds the page's self-check results below the web view as CollectionViewClassifyMenu's
 *      [CYLTagListView], set up through its public API only.
 * [CN] 演示应用的唯一页面（docs/instructions/examples.md 规则 10、11、14）。地址栏、进度 HUD、错误页与下拉刷新都来自核心
 *      （[CYLWebViewActivity]）；本类只定制地址栏（[createAddressBar]），并在 WebView 下方用 CollectionViewClassifyMenu 的
 *      [CYLTagListView] 展示页面的自检结果（只通过其公开 API 配置）。
 */
class MainActivity : CYLWebViewActivity() {
    private lateinit var checkList: CYLTagListView

    // [EN] For tests on a debug build only (scripts/origin-test-server.js): `adb shell am start -n com.cyl.webview.example/.MainActivity
    //      --es url http://localhost:8765/index.html --es origins http://localhost:8765`. A release build ignores both extras.
    // [CN] 仅供调试版测试使用（scripts/origin-test-server.js）；正式版忽略这两个 extra。
    private fun testExtra(name: String): String? =
        if (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0) intent.getStringExtra(name) else null

    override fun createBridgeConfig(): CYLJSBridgeConfig =
        testExtra("origins")?.let { CYLJSBridgeConfig(it.split(",").toSet()) } ?: CYLJSBridgeConfig()

    // [EN] The core's address field, with the demo's placeholder text. [CN] 核心提供的地址栏，加上演示应用的占位文字。
    override fun createAddressBar(): CYLSearchBarView? = super.createAddressBar()?.apply { placeholder = "Enter an address" }

    override fun onWebViewCreated(webView: CYLWebView) {
        // [EN] The check list goes below the page, in the core's content column. [CN] 检查列表放在网页下方，位于核心的内容列中。
        checkList = CYLTagListView(this).apply { isScrollEnabled = false }
        contentView.addView(checkList, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        WindowCompat.getInsetsController(window, contentView).isAppearanceLightStatusBars = true

        webView.engine.moduleRegister.registerModule(DemoModule(webView.engine) { report -> runOnUiThread { showReport(report) } })
        webView.engine.bridgeReadyCallback = { Log.i("CYLWebViewDemo", "bridge ready") }
        webView.loadUrl(testExtra("url") ?: "file:///android_asset/web/index.html")
    }

    override fun onPageStarted(url: String?) {
        super.onPageStarted(url)
        // [EN] The check list belongs to one page. [CN] 检查列表只属于当前页面。
        checkList.title = null
        checkList.replaceTags(emptyList())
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
