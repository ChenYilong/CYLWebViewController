package com.cyl.webview

import android.content.Context
import android.content.MutableContextWrapper
import android.os.Looper
import android.view.ViewGroup

/**
 * [EN] The pool logic without any Android class, so it is tested on the JVM: items created ahead of time, taken,
 *      given back and cleared between uses. Not thread-safe: use it on one thread.
 * [CN] 不含任何 Android 类的复用池逻辑，可在 JVM 上测试：提前创建、取出、归还，并在两次使用之间清理。
 *      非线程安全：请在同一线程使用。
 *
 * @param maximumSize [EN] How many idle items are kept. An item given back to a full pool is destroyed. [CN] 保留的空闲项上限；池满时归还的项会被销毁。
 * @param create [EN] Makes a new item. [CN] 创建新项。
 * @param reset [EN] Clears an item that is given back; false means it cannot be used again and is destroyed. [CN] 清理归还的项；返回 false 表示不可复用，将被销毁。
 * @param destroy [EN] Ends an item for good. [CN] 彻底销毁一项。
 * @param isUsable [EN] Asked for an idle item before it is handed out; false means it broke while it waited and is destroyed. [CN] 空闲项被取出前询问；返回 false 表示它在等待期间已损坏，将被销毁。
 */
class CYLReusePool<T : Any>(
    val maximumSize: Int,
    private val create: () -> T,
    private val reset: (T) -> Boolean,
    private val destroy: (T) -> Unit,
    private val isUsable: (T) -> Boolean = { true },
) {
    private val idle = ArrayDeque<T>()

    /** [EN] How many items wait in the pool. [CN] 池中等待的项数。 */
    val idleCount: Int get() = idle.size

    /** [EN] Creates items ahead of time until [count] are idle (never more than [maximumSize]). [CN] 提前创建，直到有 [count] 个空闲项（不超过 [maximumSize]）。 */
    fun prepare(count: Int = 1) {
        while (idle.size < minOf(count, maximumSize)) idle.addLast(create())
    }

    /** [EN] An idle item, or a new one when the pool is empty. [CN] 取出一个空闲项；池为空时新建。 */
    fun take(): T {
        while (true) {
            val item = idle.removeFirstOrNull() ?: return create()
            if (isUsable(item)) return item
            destroy(item)
        }
    }

    /**
     * [EN] Gives an item back. True when it was kept for the next use, false when it was destroyed (the reset failed,
     *      the pool is full, or it is already in the pool).
     * [CN] 归还一项。返回 true 表示已留待下次使用；返回 false 表示已销毁（清理失败、池已满）或它已在池中。
     */
    fun give(item: T): Boolean {
        if (idle.any { it === item }) return false
        if (idle.size >= maximumSize || !isUsable(item) || !reset(item)) {
            destroy(item)
            return false
        }
        idle.addLast(item)
        return true
    }

    /** [EN] Destroys every idle item, for example on low memory. [CN] 销毁所有空闲项，例如在内存不足时。 */
    fun clear() {
        while (true) destroy(idle.removeFirstOrNull() ?: return)
    }
}

/**
 * [EN] Web views created ahead of time (iOS: `CYLWebViewPool`). Creating the first WebView of a process takes a few
 *      hundred milliseconds; [prepare] moves that cost to an idle moment, so the first page opens faster. A pooled
 *      web view is created with the application context and gets the activity's context when it is taken
 *      (`MutableContextWrapper`). Main thread only.
 * [CN] 提前创建的 WebView（iOS：`CYLWebViewPool`）。进程中第一个 WebView 的创建需要数百毫秒；[prepare] 把这部分开销移到空闲时刻，
 *      首个页面因此打开得更快。池中的 WebView 用 application context 创建，取出时换成 Activity 的 context
 *      （`MutableContextWrapper`）。仅限主线程。
 *
 * ```kotlin
 * // Application.onCreate, or when the main thread is idle
 * CYLWebViewPool.prepare(applicationContext)
 * // Activity
 * val webView = CYLWebViewPool.take(this)
 * container.addView(webView)
 * // Activity.onDestroy
 * CYLWebViewPool.give(webView)
 * ```
 */
object CYLWebViewPool {
    /**
     * [EN] The configuration of the pooled web views. Set it before the first [prepare] or [take]; a later change
     *      applies to web views created after it.
     * [CN] 池中 WebView 的配置。请在第一次 [prepare] 或 [take] 之前设置；之后的修改只对其后创建的 WebView 生效。
     */
    var config: CYLJSBridgeConfig = CYLJSBridgeConfig()

    /** [EN] How many idle web views are kept. Default 2. Set it before the first use. [CN] 保留的空闲 WebView 数量上限，默认 2。请在首次使用前设置。 */
    var maximumSize: Int = 2

    private var applicationContext: Context? = null
    private var pool: CYLReusePool<CYLWebView>? = null

    /** [EN] How many web views wait in the pool. [CN] 池中等待的 WebView 数量。 */
    val idleCount: Int get() = pool?.idleCount ?: 0

    /**
     * [EN] true (default): when a [CYLWebViewContainer] that uses the pool takes the last idle web view, the core makes
     *      a new one the next time the main thread is idle, so the next pooled screen opens fast without the app
     *      calling [prepare]. Set it to false to keep the pool exactly as the app fills it.
     * [CN] 为 true（默认）时，使用复用池的 [CYLWebViewContainer] 取走最后一个空闲 WebView 后，核心会在主线程下次空闲时再创建一个，
     *      下一个使用复用池的页面因此无需 App 调用 [prepare] 也能快速打开。设为 false 则复用池只保留 App 自己准备的 WebView。
     */
    var refillsWhenIdle: Boolean = true

    // [EN] One refill at a time; [clear] drops a refill that has not run yet.
    // [CN] 同一时间只安排一次补充；[clear] 会取消尚未执行的补充。
    private var refillScheduled = false
    private var generation = 0

    internal fun refillWhenIdle(context: Context) {
        checkMainThread()
        if (!refillsWhenIdle || refillScheduled || idleCount > 0) return
        refillScheduled = true
        val application = context.applicationContext
        val scheduledIn = generation
        Looper.myQueue().addIdleHandler {
            refillScheduled = false
            if (refillsWhenIdle && scheduledIn == generation && idleCount == 0) prepare(application, 1)
            false
        }
    }

    /** [EN] Creates web views ahead of time until [count] are idle. [CN] 提前创建 WebView，直到有 [count] 个空闲。 */
    fun prepare(context: Context, count: Int = 1) {
        checkMainThread()
        poolFor(context).prepare(count)
    }

    /** [EN] A web view for [context] (an activity): an idle one, or a new one. [CN] 取出一个用于 [context]（Activity）的 WebView：空闲的，或新建的。 */
    fun take(context: Context): CYLWebView {
        checkMainThread()
        val webView = poolFor(context).take()
        webView.pooledHistory.taken()
        (webView.context as? MutableContextWrapper)?.baseContext = context
        return webView
    }

    /**
     * [EN] Gives a web view back when its screen is closed. It is removed from its parent, its page, history and
     *      listener are cleared, and its context becomes the application context again, so the activity is not kept
     *      alive. Only a web view from [take] goes back to the pool; any other is destroyed.
     *      Also cleared: the modules, callbacks and unanswered calls the last user put on its engine. Not cleared:
     *      its `settings`, and a module that replaced one of the engine's own.
     * [CN] 页面关闭时归还 WebView。它会被从父视图移除，页面、历史和监听被清空，context 换回 application context，
     *      因此不会使 Activity 无法释放。只有通过 [take] 取得的 WebView 才会回到池中，其他的会被销毁。
     *      同时清除：上一个使用者放在 engine 上的模块、回调与未应答的调用。不会清除：`settings`，以及替换了引擎自带模块的模块。
     */
    fun give(webView: CYLWebView): Boolean {
        checkMainThread()
        return poolFor(webView.context).give(webView)
    }

    /** [EN] Destroys the idle web views, for example in `onTrimMemory`. [CN] 销毁空闲的 WebView，例如在 `onTrimMemory` 中。 */
    fun clear() {
        checkMainThread()
        generation++
        pool?.clear()
    }

    private fun poolFor(context: Context): CYLReusePool<CYLWebView> {
        pool?.let { return it }
        val application = context.applicationContext
        applicationContext = application
        return CYLReusePool(
            maximumSize = maximumSize,
            create = { CYLWebView(MutableContextWrapper(application), null, config) },
            reset = { webView -> reset(webView, application) },
            destroy = { webView ->
                (webView.parent as? ViewGroup)?.removeView(webView)
                webView.destroy()
            },
            // [EN] A web view whose render process is gone shows nothing any more: it never goes back into the pool
            //      and never comes out of it.
            // [CN] 渲染进程已退出的 WebView 不再显示任何内容：它不会回到池中，也不会从池中被取出。
            isUsable = { webView -> !webView.isRenderProcessGone },
        ).also { pool = it }
    }

    private fun reset(webView: CYLWebView, application: Context): Boolean {
        val wrapper = webView.context as? MutableContextWrapper ?: return false
        (webView.parent as? ViewGroup)?.removeView(webView)
        webView.stopLoading()
        webView.onRenderProcessGone = null
        webView.fileRequest.cancel()
        webView.activityProvider = null
        webView.hostFileChooserOpener = null
        webView.webViewClient = CYLWebViewClient()
        webView.webChromeClient = CYLWebChromeClient()
        // [EN] What the last user put on the engine goes away, or it would keep that screen alive: its modules, its
        //      callbacks and the unanswered calls of its page.
        // [CN] 上一个使用者放在引擎上的内容需要清除，否则会使其页面无法释放：模块、回调以及其页面尚未应答的调用。
        // [EN] The Ajax hook switch goes back to the pool's configuration (a user may have changed it while the app ran).
        // [CN] Ajax hook 开关恢复为复用池的配置（使用者可能在运行期间修改过）。
        webView.engine.isAjaxHookEnabled = webView.engine.config.enableAjaxHook
        // [EN] So do the Ajax settings. [CN] Ajax 设置同样恢复。
        webView.engine.ajaxSameSiteHosts = webView.engine.config.ajaxSameSiteHosts
        webView.engine.ajaxMaxResponseBytes = webView.engine.config.ajaxMaxResponseBytes
        val register = webView.engine.moduleRegister
        (register.moduleNames() - webView.builtInModuleNames).forEach { register.unregisterModule(it) }
        webView.engine.bridgeReadyCallback = null
        webView.engine.pageStartedCallback = null
        webView.engine.releasePageResources()
        // [EN] The old page goes away now; its history entries go when the first page of the next use is committed.
        // [CN] 旧页面立即离开；其历史条目在下一次使用的第一个页面提交时清除。
        // [EN] `sessionStorage` belongs to the web view, not to the page: without this the next user's page of the
        //      same origin would read the last user's values.
        // [CN] `sessionStorage` 属于 WebView 而不是页面：不清除的话，下一个使用者的同源页面会读到上一个使用者的值。
        webView.evaluateJavascript("try { sessionStorage.clear() } catch (e) {}", null)
        webView.loadUrl("about:blank")
        webView.pooledHistory.givenBack()
        wrapper.baseContext = application
        return true
    }

    private fun checkMainThread() {
        check(Looper.myLooper() == Looper.getMainLooper()) { "CYLWebViewPool is used on the main thread only" }
    }
}
