package com.cyl.webview.flutter_cylwebview

import android.app.Activity
import android.content.Intent
import android.net.Uri
import com.cyl.webview.CYLFileChooserOpener
import com.cyl.webview.CYLFileChooserRequest
import com.cyl.webview.CYLWebView
import com.cyl.webview.cylChosenFiles
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.PluginRegistry

/**
 * [EN] The one open request of `startActivityForResult`. A new request or [end] answers the open one with [empty]; every request has a code of its
 *      own, so a late result of an earlier one is not taken for it. Main thread only.
 * [CN] `startActivityForResult` 当前唯一未完成的请求。新请求或 [end] 会用 [empty] 应答未完成的请求；每个请求使用自己的请求码，因此较早请求的
 *      迟到结果不会被当作当前结果。仅限主线程。
 */
internal class CYLFlutterResultWaiter<T>(private val empty: T) {
    private var count = 0
    private var code = 0
    private var waiting: ((T) -> Unit)? = null

    fun begin(answer: (T) -> Unit): Int {
        end()
        code = FIRST_CODE + (count++ and (CODES - 1))
        waiting = answer
        return code
    }

    /** [EN] True when the code is one of this waiter's. [CN] 请求码属于本对象时返回 true。 */
    fun deliver(requestCode: Int, value: () -> T): Boolean {
        if (requestCode !in FIRST_CODE until FIRST_CODE + CODES) return false
        if (requestCode == code) take()?.invoke(value())
        return true
    }

    fun end() {
        take()?.invoke(empty)
    }

    private fun take() = waiting.also { waiting = null }

    private companion object {
        const val FIRST_CODE = 0xC100
        const val CODES = 0x100
    }
}

/**
 * [EN] The file chooser of `<input type="file">` in an activity without an `ActivityResultRegistry` (a plain `FlutterActivity`). The core asks it
 *      after the activity's registry and after `CYLFileChooser.openerWithoutActivity` of the app, and checks the chosen addresses.
 * [CN] 没有 `ActivityResultRegistry` 的 Activity（普通 `FlutterActivity`）中 `<input type="file">` 的文件选择器。核心先使用 Activity 的 registry，
 *      再使用 App 的 `CYLFileChooser.openerWithoutActivity`，最后才使用它；所选地址由核心检查。
 */
internal class CYLFlutterFileChooser : CYLFileChooserOpener, PluginRegistry.ActivityResultListener {
    private var binding: ActivityPluginBinding? = null
    val results = CYLFlutterResultWaiter<List<Uri>>(emptyList())

    val activity: Activity? get() = binding?.activity

    fun attach(binding: ActivityPluginBinding) {
        detach()
        this.binding = binding
        binding.addActivityResultListener(this)
    }

    // [EN] Also for a configuration change: the open request ends with nothing chosen. [CN] 配置变化时同样：未完成的请求以未选择结束。
    fun detach() {
        binding?.removeActivityResultListener(this)
        binding = null
        results.end()
    }

    override fun open(webView: CYLWebView, request: CYLFileChooserRequest, answer: (List<Uri>) -> Unit): Boolean {
        val activity = activity ?: return false
        activity.startActivityForResult(request.createIntent(), results.begin(answer))
        return true
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean =
        results.deliver(requestCode) { cylChosenFiles(resultCode, data) }
}
