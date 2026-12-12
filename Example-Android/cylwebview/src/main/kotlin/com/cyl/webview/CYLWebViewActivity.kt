package com.cyl.webview

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.webkit.WebView
import android.widget.FrameLayout
import android.widget.ProgressBar
import androidx.activity.OnBackPressedCallback
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat

/**
 * [EN] A page that shows one URL in a [CYLWebView]: the page's title in the action bar, a progress bar while loading,
 *      Back goes back in the page's history first. Subclass it and register modules in [onWebViewCreated].
 * [CN] 用 [CYLWebView] 展示一个 URL 的页面：标题栏显示网页标题，加载时显示进度条，返回键先在网页历史中后退。
 *      继承后在 [onWebViewCreated] 中注册模块。
 */
open class CYLWebViewActivity : AppCompatActivity() {
    lateinit var webView: CYLWebView
        private set

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val progressBar = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply { max = 100 }
        webView = CYLWebView(this, null, createBridgeConfig())
        webView.webChromeClient = object : CYLWebChromeClient() {
            override fun onProgressChanged(view: WebView, newProgress: Int) {
                progressBar.progress = newProgress
                progressBar.visibility = if (newProgress >= 100) View.GONE else View.VISIBLE
            }

            override fun onReceivedTitle(view: WebView, title: String?) {
                if (intent.getStringExtra(EXTRA_TITLE) == null) supportActionBar?.title = title
            }
        }
        val root = FrameLayout(this).apply {
            addView(webView, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
            addView(progressBar, FrameLayout.LayoutParams(MATCH_PARENT, (3 * resources.displayMetrics.density).toInt(), Gravity.TOP))
        }
        setContentView(root)
        // [EN] With target SDK 35 the window is edge to edge: keep the page clear of the system bars, the cutout and the keyboard (the window no longer resizes for it).
        // [CN] 目标 SDK 35 起窗口为全面屏布局：让页面避开系统栏、刘海区域与输入法（窗口不再随输入法调整大小）。
        ViewCompat.setOnApplyWindowInsetsListener(root) { view, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout() or WindowInsetsCompat.Type.ime())
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            insets
        }
        intent.getStringExtra(EXTRA_TITLE)?.let { supportActionBar?.title = it }
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                if (webView.canGoBack()) webView.goBack() else finish()
            }
        })
        onWebViewCreated(webView)
        intent.getStringExtra(EXTRA_URL)?.let { webView.loadUrl(it) }
    }

    /**
     * [EN] The settings of the bridge, asked for once, before the web view is created. Override it to name the origins that get the bridge.
     * [CN] 桥的设置，在创建 WebView 之前取一次。重写它以指定可以使用桥的来源。
     */
    protected open fun createBridgeConfig(): CYLJSBridgeConfig = CYLJSBridgeConfig()

    /** [EN] Register modules and change settings here, before the page loads. [CN] 在此注册模块、修改设置（页面加载之前）。 */
    protected open fun onWebViewCreated(webView: CYLWebView) {}

    override fun onDestroy() {
        (webView.parent as? FrameLayout)?.removeView(webView)
        webView.destroy()
        super.onDestroy()
    }

    companion object {
        const val EXTRA_URL = "com.cyl.webview.URL"
        const val EXTRA_TITLE = "com.cyl.webview.TITLE"

        @JvmStatic
        @JvmOverloads
        fun intent(context: Context, url: String, title: String? = null): Intent =
            Intent(context, CYLWebViewActivity::class.java).putExtra(EXTRA_URL, url).putExtra(EXTRA_TITLE, title)
    }
}
