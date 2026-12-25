package com.cyl.webview

import android.app.Activity
import android.app.AlertDialog
import android.content.Context
import android.content.ContextWrapper
import java.util.Locale

/**
 * [EN] The default of `CYLWebViewContainer.confirmFormResubmission`: the same dialog and words as on HarmonyOS. Without an activity that can
 *      show it the answer is no, so a form is never sent again unasked.
 * [CN] `CYLWebViewContainer.confirmFormResubmission` 的默认实现：与 HarmonyOS 相同的对话框与文字。没有可显示对话框的 Activity 时回答
 *      “否”，因此表单绝不会在未询问的情况下重新发送。
 */
internal fun cylAskToResubmit(webView: CYLWebView, answer: (Boolean) -> Unit): AlertDialog? {
    val activity = webView.activityProvider?.invoke() ?: activityOf(webView.context)
    if (activity == null || activity.isFinishing || activity.isDestroyed) {
        answer(false)
        return null
    }
    val chinese = Locale.getDefault().language == "zh"
    return AlertDialog.Builder(activity)
        .setTitle(if (chinese) "确认重新提交表单" else "Confirm form resubmission")
        .setMessage(
            if (chinese) "此页面来自表单提交。继续将再次发送表单，之前的操作（例如付款）可能会重复。"
            else "This page came from a form. Going on sends the form again, which may repeat what it did (a payment, for example).",
        )
        .setNegativeButton(if (chinese) "取消" else "Cancel") { _, _ -> answer(false) }
        .setPositiveButton(if (chinese) "继续" else "Continue") { _, _ -> answer(true) }
        .setOnCancelListener { answer(false) }
        .show()
}

private fun activityOf(context: Context): Activity? {
    var current: Context? = context
    while (current != null) {
        if (current is Activity) return current
        current = (current as? ContextWrapper)?.baseContext
    }
    return null
}
