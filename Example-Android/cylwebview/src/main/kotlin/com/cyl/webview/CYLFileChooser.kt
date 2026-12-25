package com.cyl.webview

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.view.View
import android.webkit.MimeTypeMap
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import androidx.activity.result.ActivityResult
import androidx.activity.result.ActivityResultRegistryOwner
import androidx.activity.result.contract.ActivityResultContracts
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.LifecycleOwner
import java.util.UUID

/**
 * [EN] What a file input of the page asks for.
 * [CN] 页面文件输入框的要求。
 *
 * @param mimeTypes [EN] From the input's `accept`; empty means every type. [CN] 来自输入框的 `accept`；空列表表示不限类型。
 * @param allowsMultiple [EN] The input has `multiple`. [CN] 输入框带 `multiple`。
 * @param title [EN] The title the page gives, or null. [CN] 页面给出的标题，可能为 null。
 */
class CYLFileChooserRequest(val mimeTypes: List<String>, val allowsMultiple: Boolean, val title: CharSequence?) {
    /** [EN] The system's file chooser for this request. [CN] 对应该请求的系统文件选择器。 */
    fun createIntent(): Intent {
        val pick = Intent(Intent.ACTION_GET_CONTENT).addCategory(Intent.CATEGORY_OPENABLE)
        pick.type = mimeTypes.singleOrNull() ?: "*/*"
        if (mimeTypes.size > 1) pick.putExtra(Intent.EXTRA_MIME_TYPES, mimeTypes.toTypedArray())
        pick.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, allowsMultiple)
        return Intent.createChooser(pick, title)
    }
}

/**
 * [EN] An app's own file chooser, for a web view whose activity has no `ActivityResultRegistry`.
 * [CN] App 自己的文件选择器，用于所在 Activity 没有 `ActivityResultRegistry` 的 WebView。
 */
fun interface CYLFileChooserOpener {
    /**
     * [EN] Returns false when nothing was opened. Otherwise [answer] is called once, on the main thread, with the chosen
     *      addresses (empty when the user cancelled). They pass the same check as those of the system chooser: `content`
     *      addresses of other apps only.
     * [CN] 未打开任何界面时返回 false。否则须在主线程调用一次 [answer]，传入所选地址（用户取消时传空列表）。这些地址与系统
     *      选择器的结果经过同样的检查：只接受其他应用的 `content` 地址。
     */
    fun open(webView: CYLWebView, request: CYLFileChooserRequest, answer: (List<Uri>) -> Unit): Boolean
}

/** [EN] The addresses a chooser's activity result names, unchecked. [CN] 选择器返回结果中给出的地址（尚未检查）。 */
internal fun cylChosenFiles(resultCode: Int, data: Intent?): List<Uri> {
    if (resultCode != Activity.RESULT_OK || data == null) return emptyList()
    val clip = data.clipData
    if (clip != null && clip.itemCount > 0) return (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
    return listOfNotNull(data.data)
}

/**
 * [EN] `<input type="file">` of a [CYLWebView]. Nothing has to be set up: the chooser is opened through the
 *      `ActivityResultRegistry` of the activity the web view is in (`ComponentActivity`, so also `AppCompatActivity` and
 *      `FragmentActivity`). Without such an activity the page is answered with "nothing chosen", unless
 *      [openerWithoutActivity] is set. No permission is needed. Limit: `capture` is ignored, there is no camera; the
 *      normal chooser opens.
 * [CN] [CYLWebView] 的 `<input type="file">`。无需任何配置：通过 WebView 所在 Activity 的 `ActivityResultRegistry` 打开选择器
 *      （`ComponentActivity`，因此包括 `AppCompatActivity` 与 `FragmentActivity`）。没有这样的 Activity 时，除非设置了
 *      [openerWithoutActivity]，否则向页面回答“未选择”。无需任何权限。限制：忽略 `capture`，不支持直接拍摄，打开的是普通选择器。
 */
object CYLFileChooser {
    /** [EN] Used when there is no activity with a registry. [CN] 没有带 registry 的 Activity 时使用。 */
    @JvmStatic
    var openerWithoutActivity: CYLFileChooserOpener? = null

    internal fun open(webView: CYLWebView, callback: ValueCallback<Array<Uri>>, params: WebChromeClient.FileChooserParams) {
        val pending = webView.fileRequest.begin { files -> callback.onReceiveValue(files?.toTypedArray()) }
        if (webView.isRenderProcessGone) return pending.answer(null)
        val extensions = MimeTypeMap.getSingleton()
        val request = CYLFileChooserRequest(
            cylAcceptedMimeTypes(params.acceptTypes?.toList().orEmpty(), extensions::getMimeTypeFromExtension),
            params.mode == WebChromeClient.FileChooserParams.MODE_OPEN_MULTIPLE,
            params.title,
        )
        val context = webView.context.applicationContext
        val deliver: (List<Uri>) -> Unit = { files ->
            onMainThread { pending.answer(allowed(context, files, request.allowsMultiple).ifEmpty { null }) }
        }
        // [EN] Whatever goes wrong while a chooser is opened, the page still gets its answer.
        // [CN] 打开选择器时无论出现什么错误，页面仍会得到应答。
        try {
            val owner = registryOwnerOf(webView)
            if (owner != null) {
                openThrough(owner, request, pending, deliver)
            } else if (cylOpenerWithoutActivity(openerWithoutActivity, webView.hostFileChooserOpener)?.open(webView, request, deliver) != true) {
                pending.answer(null)
            }
        } catch (e: RuntimeException) {
            pending.answer(null)
        }
    }

    private fun openThrough(
        owner: ActivityResultRegistryOwner,
        request: CYLFileChooserRequest,
        pending: CYLAnswerOnce<List<Uri>>,
        deliver: (List<Uri>) -> Unit,
    ) {
        val lifecycle = (owner as? LifecycleOwner)?.lifecycle
        if (lifecycle?.currentState == Lifecycle.State.DESTROYED) return pending.answer(null)
        // [EN] A new key each time: the registry keeps a result nobody took and gives it to the next registration of
        //      the same key, which would hand an old file to a new page.
        // [CN] 每次使用新的 key：registry 会保留无人接收的结果并交给下一个同名注册，那样旧文件就会交给新页面。
        val launcher = owner.activityResultRegistry.register(
            "com.cyl.webview.fileChooser#" + UUID.randomUUID(),
            ActivityResultContracts.StartActivityForResult(),
        ) { result: ActivityResult -> deliver(cylChosenFiles(result.resultCode, result.data)) }
        pending.whenDone { launcher.unregister() }
        // [EN] A recreated activity has a new web view; the old page's request ends here.
        // [CN] 重建后的 Activity 使用新的 WebView；旧页面的请求在此结束。
        if (lifecycle != null) {
            val observer = LifecycleEventObserver { _, event -> if (event == Lifecycle.Event.ON_DESTROY) pending.answer(null) }
            lifecycle.addObserver(observer)
            pending.whenDone { lifecycle.removeObserver(observer) }
        }
        launcher.launch(request.createIntent())
    }

    private fun allowed(context: Context, files: List<Uri>, multiple: Boolean): List<Uri> {
        // [EN] Without the list of this app's providers nothing can be checked, so nothing passes.
        // [CN] 拿不到本应用的 provider 列表就无法检查，因此一律不放行。
        val own = ownAuthorities(context) ?: return emptyList()
        // [EN] The web view gets the text of an address and parses it again: check, and hand on, what that parse gives.
        // [CN] WebView 拿到的是地址文本并重新解析：检查并交出按该文本解析得到的结果。
        val passed = files.map { it.toString() }.filter { cylFileChooserAllowsText(it, own) }.map { Uri.parse(it) }
            .filter { cylFileChooserAllows(it.scheme, it.authority, own) }
        return if (multiple) passed else passed.take(1)
    }

    @Suppress("DEPRECATION")
    private fun ownAuthorities(context: Context): Set<String>? = try {
        val flags = PackageManager.GET_PROVIDERS or PackageManager.MATCH_DISABLED_COMPONENTS
        context.packageManager.getPackageInfo(context.packageName, flags).providers.orEmpty()
            .flatMap { it.authority?.split(';').orEmpty() }.toSet()
    } catch (e: Exception) {
        null
    }

    // [EN] The web view's own context, then its parents': a host may have made the web view with a context that does not
    //      lead to the activity. [CN] 先查 WebView 自身的 context，再查各级父视图的：宿主创建 WebView 时用的 context 可能通不到 Activity。
    private fun registryOwnerOf(webView: CYLWebView): ActivityResultRegistryOwner? {
        (webView.activityProvider?.invoke() as? ActivityResultRegistryOwner)?.let { return it }
        var view: View? = webView
        while (view != null) {
            var context: Context? = view.context
            while (context != null) {
                if (context is ActivityResultRegistryOwner) return context
                context = (context as? ContextWrapper)?.baseContext
            }
            view = view.parent as? View
        }
        return null
    }

    private fun onMainThread(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) block() else Handler(Looper.getMainLooper()).post(block)
    }
}
