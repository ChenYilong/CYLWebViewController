package com.cyl.webview

import com.chenyilong.cyldeallocblockexecutor.LifecycleRegistry

/**
 * [EN] One page shown in the web view, from the start of its load until the next page starts or the web view is
 *      destroyed. It is the owner CYLDeallocBlockExecutor's registry is asked for: what is registered on it lives as long as the page.
 * [CN] WebView 中展示的一个页面：从开始加载，到下一个页面开始加载或 WebView 被销毁为止。它是向 CYLDeallocBlockExecutor
 *      取注册表时的 owner：注册在它上面的内容与该页面同寿命。
 *
 * @property index [EN] 0 for the first page, one more for every page start (a reload is a new page). [CN] 第一个页面为 0，每次页面开始加载加一（刷新也算新页面）。
 */
class CYLWebViewPage internal constructor(val index: Int)

/**
 * [EN] The lifecycle of the pages of one web view, kept with CYLDeallocBlockExecutor (docs/instructions/lifecycle.md,
 *      rule 5): a cleanup registered for the current page is a teardown block of that page's `LifecycleRegistry`
 *      (`addDeallocCallback`), and it runs once (`runDealloc`) when the page goes away: a navigation or a reload
 *      ([pageStarted]) or the destruction of the web view ([destroy]). It has no Android class in it, so it is tested on
 *      the JVM. Not thread-safe: use it on the main thread, as the WebView callbacks are.
 * [CN] 一个 WebView 中各页面的生命周期，交由 CYLDeallocBlockExecutor 管理（docs/instructions/lifecycle.md 规则 5）：
 *      为当前页面注册的清理动作即该页面 `LifecycleRegistry` 的 teardown block（`addDeallocCallback`），在页面离开时执行一次
 *      （`runDealloc`）：导航或刷新（[pageStarted]），或 WebView 销毁（[destroy]）。不含任何 Android 类，可在 JVM 上测试。
 *      非线程安全：与 WebView 的回调一样，在主线程使用。
 */
class CYLWebViewPageLifecycle {
    /**
     * [EN] The page that is shown. Held strongly here: the registry holds its owner weakly.
     * [CN] 当前展示的页面。这里强引用它：注册表对 owner 只持弱引用。
     */
    var currentPage = CYLWebViewPage(0)
        private set

    /** [EN] True after [destroy]. [CN] 调用 [destroy] 之后为 true。 */
    var isDestroyed = false
        private set

    /** [EN] How many cleanups wait for the current page to go away. [CN] 等待当前页面离开的清理动作数量。 */
    val pageCleanupCount: Int get() = if (isDestroyed) 0 else LifecycleRegistry.of(currentPage).blockCount

    /**
     * [EN] Registers [cleanup] for the current page; it runs once, when that page goes away. With a [key], it replaces the
     *      cleanup registered before under that key for this page. Returns the identifier for [cancelPageCleanup].
     *      After [destroy] there is no page: [cleanup] runs at once and 0 is returned.
     * [CN] 为当前页面注册 [cleanup]；在该页面离开时执行一次。带 [key] 时替换本页面此前以同一 key 注册的清理动作。
     *      返回可用于 [cancelPageCleanup] 的标识。[destroy] 之后已没有页面：[cleanup] 立即执行，返回 0。
     */
    @JvmOverloads
    fun addPageCleanup(key: String? = null, cleanup: () -> Unit): Int {
        if (isDestroyed) {
            cleanup()
            return 0
        }
        return LifecycleRegistry.of(currentPage).addDeallocCallback<CYLWebViewPage>(key) { _, _, _ -> cleanup() }
    }

    /** [EN] Removes a cleanup of the current page without running it; true when one was removed. [CN] 移除当前页面的一个清理动作且不执行；确有移除时返回 true。 */
    fun cancelPageCleanup(identifier: Int): Boolean =
        !isDestroyed && LifecycleRegistry.of(currentPage).cancelDeallocCallback(identifier = identifier)

    /**
     * [EN] A page starts to load (a navigation or a reload): the cleanups of the page before it run, in the order they
     *      were registered, then [currentPage] is the new page. Call it from `WebViewClient.onPageStarted`.
     * [CN] 页面开始加载（导航或刷新）：先按注册顺序执行上一个页面的清理动作，然后 [currentPage] 变为新页面。
     *      在 `WebViewClient.onPageStarted` 中调用。
     */
    fun pageStarted() {
        if (isDestroyed) return
        LifecycleRegistry.of(currentPage).runDealloc()
        currentPage = CYLWebViewPage(currentPage.index + 1)
    }

    /**
     * [EN] The web view is destroyed: the cleanups of the current page run. Call it before `WebView.destroy()`.
     * [CN] WebView 被销毁：执行当前页面的清理动作。在 `WebView.destroy()` 之前调用。
     */
    fun destroy() {
        if (isDestroyed) return
        LifecycleRegistry.of(currentPage).runDealloc()
        isDestroyed = true
    }
}
