package com.cyl.webview

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Handler
import android.os.CancellationSignal
import android.os.Looper
import android.os.Process
import android.provider.OpenableColumns
import android.util.Log
import android.view.View
import android.webkit.MimeTypeMap
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import androidx.activity.result.ActivityResult
import androidx.activity.result.ActivityResultRegistryOwner
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.net.toUri
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.LifecycleOwner
import java.util.UUID
import java.util.concurrent.Callable
import java.util.concurrent.ExecutionException
import java.util.concurrent.FutureTask
import java.util.concurrent.TimeUnit
import java.util.concurrent.TimeoutException
import kotlin.concurrent.thread

/**
 * [EN] What a file input of the page asks for.
 * [CN] 页面文件输入框的要求。
 *
 * @param mimeTypes [EN] From the input's `accept`; empty means every type. [CN] 来自输入框的 `accept`；空列表表示不限类型。
 * @param allowsMultiple [EN] The input has `multiple`. [CN] 输入框带 `multiple`。
 * @param title [EN] The title the page gives, or null. WebView gives none today, so the system's own title shows.
 *      [CN] 页面给出的标题，可能为 null。目前 WebView 不提供标题，因此显示系统自己的标题。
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
     * [EN] Returns false when nothing was opened: a hosting package's opener is then asked. Otherwise [answer] must be called once, in every case (also when your
     *      screen is swiped away), on the main thread, with the chosen addresses (empty when the user cancelled). They pass the same check as those of the system chooser: `content`
     *      addresses of other apps only.
     * [CN] 未打开任何界面时返回 false：此时再询问宿主包的选择器。否则无论何种情况（包括界面被划掉）都必须在主线程调用一次 [answer]，传入所选地址（用户取消时传空列表）。这些地址与系统
     *      选择器的结果经过同样的检查：只接受其他应用的 `content` 地址。
     */
    fun open(webView: CYLWebView, request: CYLFileChooserRequest, answer: (List<Uri>) -> Unit): Boolean
}

// [EN] How long the providers of the chosen files are asked. [CN] 查询所选文件的 provider 的最长时间。
internal const val CYL_FILE_CHOOSER_QUERY_MS = 30_000L

/**
 * [EN] The result of [work], or [fallback] when it throws or takes longer than [limitMs]; a timeout also calls [cancel]. Work that does not
 *      heed that goes on in its own thread.
 * [CN] [work] 的结果；超时还会调用 [cancel]。抛出异常或超过 [limitMs] 时为 [fallback]，此时该工作仍在自己的线程中继续。
 */
internal fun <T> cylAnswerWithin(limitMs: Long, fallback: T, cancel: () -> Unit = {}, work: () -> T): T {
    val result = FutureTask(Callable { work() })
    thread(name = "CYLFileChooserQuery", isDaemon = true) { result.run() }
    return runCatching { result.get(limitMs, TimeUnit.MILLISECONDS) }.getOrElse {
        if (it is TimeoutException) cancel() else if (it !is ExecutionException) throw it
        fallback
    }
}

/** [EN] The addresses a chooser's activity result names, unchecked. [CN] 选择器返回结果中给出的地址（尚未检查）。 */
internal fun cylChosenFiles(resultCode: Int, data: Intent?): List<Uri> {
    if (resultCode != Activity.RESULT_OK || data == null) return emptyList()
    val clip = data.clipData
    return cylChosenAddresses(data.data, List(clip?.itemCount ?: 0) { clip?.getItemAt(it)?.uri })
}

/**
 * [EN] `<input type="file">` of a [CYLWebView]. Nothing has to be set up: the chooser is opened through the
 *      `ActivityResultRegistry` of the activity the web view is in (`ComponentActivity`, so also `AppCompatActivity` and
 *      `FragmentActivity`). Without such an activity the page is answered with "nothing chosen", unless
 *      [openerWithoutActivity] is set. No permission is needed. Limits: `capture` is ignored, there is no camera; the
 *      normal chooser opens. There is no save picker and no folder picker: the page gets "nothing chosen", and files from
 *      `showOpenFilePicker` can be read but not written. WebView 100 and older ask for a folder (`webkitdirectory`) as
 *      for saving, so that is cancelled too. Files of this app's own providers, its own `DocumentsProvider` included, do
 *      not reach the page.
 * [CN] [CYLWebView] 的 `<input type="file">`。无需任何配置：通过 WebView 所在 Activity 的 `ActivityResultRegistry` 打开选择器
 *      （`ComponentActivity`，因此包括 `AppCompatActivity` 与 `FragmentActivity`）。没有这样的 Activity 时，除非设置了
 *      [openerWithoutActivity]，否则向页面回答“未选择”。无需任何权限。限制：忽略 `capture`，不支持直接拍摄，打开的是普通选择器。
 *      没有保存选择器与文件夹选择器：页面得到“未选择”，`showOpenFilePicker` 得到的文件可读不可写。WebView 100 及更早版本以保存模式请求
 *      文件夹（`webkitdirectory`），因此同样被取消。本应用自己 provider 的文件（包括自己的 `DocumentsProvider`）不会交给页面。
 */
object CYLFileChooser {
    /** [EN] Used when there is no activity with a registry. [CN] 没有带 registry 的 Activity 时使用。 */
    @JvmStatic
    var openerWithoutActivity: CYLFileChooserOpener? = null

    internal fun open(webView: CYLWebView, callback: ValueCallback<Array<Uri>>, params: WebChromeClient.FileChooserParams) {
        val pending = webView.fileRequest.begin { files -> callback.onReceiveValue(files?.toTypedArray()) }
        if (webView.isRenderProcessGone) return pending.answer(null)
        // [EN] After `begin`: a callback answered before it can crash the web view. [CN] 须在 `begin` 之后：在此之前应答回调可能导致 WebView 崩溃。
        if (!cylFileChooserOpens(params.mode, WebChromeClient.FileChooserParams.MODE_OPEN, WebChromeClient.FileChooserParams.MODE_OPEN_MULTIPLE)) {
            return pending.answer(null)
        }
        val extensions = MimeTypeMap.getSingleton()
        val request = CYLFileChooserRequest(
            cylAcceptedMimeTypes(params.acceptTypes?.toList().orEmpty(), extensions::getMimeTypeFromExtension, extensions::getExtensionFromMimeType),
            params.mode == WebChromeClient.FileChooserParams.MODE_OPEN_MULTIPLE,
            params.title,
        )
        val context = webView.context.applicationContext
        val deliver: (List<Uri>) -> Unit = { files ->
            // [EN] The providers are asked off the main thread: one can be slow. [CN] 在主线程之外查询 provider：它可能很慢。
            if (files.isEmpty()) {
                onMainThread { pending.answer(null) }
            } else {
                thread(name = "CYLFileChooser") {
                    val signal = CancellationSignal()
                    val passed = cylAnswerWithin(CYL_FILE_CHOOSER_QUERY_MS, emptyList(), signal::cancel) {
                        allowed(context, files, request.allowsMultiple, signal)
                    }
                    onMainThread { pending.answer(passed.ifEmpty { null }) }
                }
            }
        }
        // [EN] Whatever goes wrong while a chooser is opened, the page still gets its answer.
        // [CN] 打开选择器时无论出现什么错误，页面仍会得到应答。
        runCatching {
            val owner = registryOwnerOf(webView)
            if (owner != null) {
                openThrough(owner, request, pending, deliver)
            } else if (!cylOpenWithoutActivity(openerWithoutActivity, webView.hostFileChooserOpener) { it.open(webView, request, deliver) }) {
                pending.answer(null)
            }
        }.onFailure {
            if (it !is RuntimeException) throw it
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
        // [EN] A new key each time: the registry keeps a result nobody took and gives it to the next registration of
        //      the same key, which would hand an old file to a new page.
        // [CN] 每次使用新的 key：registry 会保留无人接收的结果并交给下一个同名注册，那样旧文件就会交给新页面。
        // [EN] The registration stays until the result comes, also for a request that ended before. Unregistering inside the
        //      result callback keeps the key in the saved state, so it is posted.
        // [CN] 注册保留到结果返回为止，即使请求已先结束。在结果回调内部注销会让 key 留在保存的状态中，因此延后执行。
        var release: () -> Unit = {}
        val launcher = owner.activityResultRegistry.register(
            "com.cyl.webview.fileChooser#" + UUID.randomUUID(),
            ActivityResultContracts.StartActivityForResult(),
        ) { result: ActivityResult ->
            deliver(cylChosenFiles(result.resultCode, result.data))
            Handler(Looper.getMainLooper()).post { release() }
        }
        // [EN] A destroyed activity gets no result here any more; the request ends with it.
        // [CN] 已销毁的 Activity 不会再在此收到结果；请求随之结束。
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_DESTROY) {
                pending.answer(null)
                release()
            }
        }
        release = {
            release = {}
            lifecycle?.removeObserver(observer)
            launcher.unregister()
        }
        lifecycle?.addObserver(observer)
        runCatching { launcher.launch(request.createIntent()) }.onFailure {
            if (it is RuntimeException) release()
            throw it
        }
    }

    private fun allowed(context: Context, files: List<Uri>, multiple: Boolean, signal: CancellationSignal): List<Uri> {
        // [EN] Without the list of this app's providers nothing can be checked, so nothing passes.
        // [CN] 拿不到本应用的 provider 列表就无法检查，因此一律不放行。
        val own = ownAuthorities(context) ?: return emptyList()
        // [EN] The web view gets the text of an address and parses it again: check, and hand on, what that parse gives.
        // [CN] WebView 拿到的是地址文本并重新解析：检查并交出按该文本解析得到的结果。
        val allowed = files.map { it.toString() }.filter { cylFileChooserAllowsText(it, own) }.map { it.toUri() }
            .filter { cylFileChooserAllows(it.scheme, it.authority, own) }
            .filter { cylProvidedByAnotherApp(it.authority, { name -> ownerUid(context, name) }, Process.myUid()) }
        // [EN] The question WebView asks, asked first: a provider that refuses it must not reach WebView. [CN] 先问 WebView 会问的问题：拒绝回答的 provider 不能交给 WebView。
        val passed = cylReadableAddresses(allowed) { address ->
            context.contentResolver.query(address, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null, signal)?.use { if (it.moveToFirst()) it.getString(0) }
        }
        if (passed.size < files.size) {
            val refused = files.filter { it !in passed }.map { it.authority }.distinct()
            Log.w("CYLFileChooser", "addresses not given to the page, authority: $refused")
        }
        return if (multiple) passed else passed.take(1)
    }

    @Suppress("DEPRECATION")
    private fun ownerUid(context: Context, name: String): Int? =
        context.packageManager.resolveContentProvider(name, PackageManager.GET_DISABLED_COMPONENTS)?.applicationInfo?.uid

    @Suppress("DEPRECATION")
    private fun ownAuthorities(context: Context): Set<String>? = runCatching {
        // [EN] `GET_DISABLED_COMPONENTS` is the pre API 24 name of `MATCH_DISABLED_COMPONENTS`. [CN] 即 `MATCH_DISABLED_COMPONENTS` 在 API 24 之前的名称。
        val flags = PackageManager.GET_PROVIDERS or PackageManager.GET_DISABLED_COMPONENTS
        context.packageManager.getPackageInfo(context.packageName, flags).providers.orEmpty()
            .flatMap { it.authority?.split(';').orEmpty() }.toSet()
    }.getOrElse {
        if (it !is Exception) throw it
        null
    }

    // [EN] The activity the host names, then the web view's own context and its parents'. A destroyed one is passed over:
    //      a web view kept over a rotation still has the context of the activity that is gone.
    // [CN] 先查宿主指定的 Activity，再查 WebView 自身及各级父视图的 context。已销毁的跳过：跨旋转保留的 WebView 仍持有已销毁
    //      Activity 的 context。
    private fun registryOwnerOf(webView: CYLWebView): ActivityResultRegistryOwner? {
        val owners = sequence {
            (webView.activityProvider?.invoke() as? ActivityResultRegistryOwner)?.let { yield(it) }
            var view: View? = webView
            while (view != null) {
                var context: Context? = view.context
                while (context != null) {
                    if (context is ActivityResultRegistryOwner) yield(context)
                    context = (context as? ContextWrapper)?.baseContext
                }
                view = view.parent as? View
            }
        }
        return cylFirstAlive(owners) { (it as? LifecycleOwner)?.lifecycle?.currentState == Lifecycle.State.DESTROYED }
    }

    private fun onMainThread(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) block() else Handler(Looper.getMainLooper()).post(block)
    }
}
