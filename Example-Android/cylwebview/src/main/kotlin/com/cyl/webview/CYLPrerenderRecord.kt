package com.cyl.webview

/**
 * [EN] What the preloader saw of a prerendered page: `loadPage` reports exactly that again to the container, so a page taken before its
 *      start is not started twice, and a finished one still reports its commit. No Android class in it, so it is tested on the JVM.
 * [CN] 预加载器对预渲染页面见到的内容：`loadPage` 只向容器补报这些，因此在开始之前取走的页面不会开始两次，已结束的页面仍会上报提交。
 *      不含 Android 类，可在 JVM 上测试。
 */
internal class CYLPrerenderRecord {
    var startedAddress: String? = null
        private set
    var committedAddress: String? = null
        private set
    // [EN] Where the page is now, when it replaced or pushed an address after its commit. [CN] 页面提交后又替换或压入地址时，当前所在的地址。
    var latestAddress: String? = null
        private set
    private var finishedAddress: String? = null

    /** [EN] The main frame had a network, HTTP or certificate error: the page is not shown, the address is loaded again. [CN] 主 frame 出现网络、HTTP 或证书错误：不显示该页面，重新加载该地址。 */
    var failed = false
        private set

    fun pageStarted(url: String?) {
        if (url == null || url == "about:blank") return
        startedAddress = url
        committedAddress = null
        latestAddress = null
        finishedAddress = null
    }

    fun pageCommitted(url: String?) {
        if (committedAddress == null && url != null && url != "about:blank") committedAddress = url
    }

    fun historyStepped(url: String?) {
        pageCommitted(url)
        if (url != null && url != "about:blank") latestAddress = url
    }

    fun pageFinished(url: String?) {
        if (url != null && url != "about:blank") finishedAddress = url
    }

    // [EN] It stays over a later start: an HTTP error arrives before the start of its page. [CN] 之后的开始不清除它：HTTP 错误早于其页面的开始到达。
    fun mainFrameFailed() {
        failed = true
    }

    /** [EN] In the order of a load; nothing without a start. [CN] 按加载顺序；没有开始时什么都不上报。 */
    fun replay(started: (String) -> Unit, committed: (String) -> Unit, finished: (String) -> Unit, moved: (String) -> Unit = {}) {
        started(startedAddress ?: return)
        committedAddress?.let(committed)
        latestAddress?.takeIf { it != committedAddress }?.let(moved)
        finishedAddress?.let(finished)
    }
}
