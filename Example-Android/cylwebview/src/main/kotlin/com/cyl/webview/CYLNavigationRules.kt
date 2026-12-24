package com.cyl.webview

private const val BLANK = "about:blank"

/** [EN] What `CYLWebViewContainer.reload()` does. [CN] `CYLWebViewContainer.reload()` 要做的事。 */
internal sealed class CYLReloadPlan {
    /** [EN] The Retry of the error page. [CN] 错误页的“重试”。 */
    object Retry : CYLReloadPlan()
    /** [EN] An app's `onRetryLoad()` called `reload()`: the library's own retry, not the app's again. [CN] App 的 `onRetryLoad()` 又调用了 `reload()`：执行库自带的重试，不再进入 App 的实现。 */
    object DefaultRetry : CYLReloadPlan()
    object Reload : CYLReloadPlan()
    data class Load(val address: String) : CYLReloadPlan()
    object Nothing : CYLReloadPlan()
}

/**
 * [EN] Whether the web view shows no committed page: it has no address, or it is a reused one that has not committed its first page yet
 *      (the history of the screen before is still to be cleared). Its address is then the pending one or nothing. about:blank alone
 *      says nothing: a page given as HTML has that address too.
 * [CN] WebView 是否尚未显示任何已提交的页面：没有地址，或是复用的 WebView 且首个页面尚未提交（上一个页面的历史仍待清除），此时它的地址
 *      是待加载地址或为空。仅凭 about:blank 不能判断：以 HTML 给出的页面也是这个地址。
 */
internal fun cylNothingCommitted(shown: String?, clearsHistory: Boolean): Boolean = shown == null || clearsHistory

/**
 * [EN] `failed`: an error page is shown or an address has failed; `retrying`: inside `onRetryLoad()`. With nothing committed
 *      ([cylNothingCommitted]) `WebView.reload()` sends no request, so the address that was asked for is loaded, else the last committed
 *      one; a load of HTML without a base address (about:blank) is reloaded.
 * [CN] `failed`：错误页正在显示或有地址加载失败；`retrying`：正在 `onRetryLoad()` 中。尚未提交任何页面时（[cylNothingCommitted]）
 *      `WebView.reload()` 不会发请求，因此加载被要求的地址，否则加载最近提交的地址；不带基础地址的 HTML（about:blank）照常刷新。
 */
internal fun cylReloadPlan(failed: Boolean, retrying: Boolean, nothingCommitted: Boolean, started: String?, committed: String?): CYLReloadPlan = when {
    failed -> if (retrying) CYLReloadPlan.DefaultRetry else CYLReloadPlan.Retry
    !nothingCommitted || started == BLANK -> CYLReloadPlan.Reload
    else -> listOf(started, committed).firstOrNull { it != null && it != BLANK }?.let { CYLReloadPlan.Load(it) } ?: CYLReloadPlan.Nothing
}

/**
 * [EN] True when the error page lies over a page that is still there: the failed address was never committed (a certificate error).
 * [CN] 错误页盖在仍然存在的页面之上时为 true：失败的地址从未提交过（证书错误）。
 */
internal fun cylErrorPageOverPage(showsFailure: Boolean, failed: String?, nothingCommitted: Boolean, shown: String?, committed: String?): Boolean =
    showsFailure && failed != null && !nothingCommitted && failed != shown && failed != committed

/** [EN] The one answer to "can Back go anywhere": over an error page, or in a history that is not about to be cleared. [CN] “能否后退”的唯一判断：错误页之下有页面，或历史记录不是即将清除的。 */
internal fun cylCanGoBack(errorPageOverPage: Boolean, clearsHistory: Boolean, webViewCanGoBack: Boolean): Boolean =
    errorPageOverPage || (!clearsHistory && webViewCanGoBack)

/** [EN] True when the committed page is the first real one of a reused web view, so the history before it is cleared now. [CN] 提交的是复用 WebView 的第一个真正页面时为 true，此时清除之前的历史。 */
internal fun cylClearsHistoryNow(pending: Boolean, committed: String?): Boolean =
    pending && committed != null && committed != BLANK

/**
 * [EN] What the container has reported of the current load, so that it is closed exactly once. A WebView still reports progress and ends
 *      for a load that was stopped, so after a stop every end is dropped until a page starts or fails: ends are not matched by address,
 *      since a second load of the same address that never commits has to keep its own. A load that never commits (a download) reports
 *      neither start nor end: full progress closes it.
 * [CN] 容器已上报的当前加载状态，保证它恰好结束一次。WebView 对已停止的加载仍会上报进度与结束，因此停止之后、某个页面开始或失败之前的
 *      结束全部丢弃：不按地址匹配结束，因为对同一地址的第二次、从不提交的加载需要保留它自己的结束。从不提交的加载（下载）既没有开始也没有结束：
 *      由满进度结束它。
 */
internal class CYLLoadReport {
    var dropsProgress = false
        private set
    private var open = false
    private var asked = false
    private var pageStarted = false
    private var dropsEnds = false
    private var closedByProgress = false

    /** [EN] Call once for every end the WebView reports; true when it is to be forwarded. [CN] WebView 每上报一次结束调用一次；应当转发时返回 true。 */
    fun webViewFinished(): Boolean {
        if (dropsEnds) return false
        if (!closedByProgress) return true
        closedByProgress = false
        return false
    }

    fun newLoad() {
        dropsProgress = false
        closedByProgress = false
        asked = true
        pageStarted = false
    }

    fun started() {
        dropsProgress = false
        dropsEnds = false
        closedByProgress = false
        open = true
        pageStarted = true
    }

    /** [EN] True when this progress closes the load: it is full and no page started. The container then reports the end. [CN] 本次进度结束了加载时返回 true（进度已满且没有页面开始），由容器上报结束。 */
    fun progressShown(progress: Int): Boolean {
        if (progress < 100) {
            open = true
            return false
        }
        if (!open || pageStarted) return false
        ended()
        closedByProgress = true
        return true
    }

    fun ended() {
        open = false
        asked = false
        pageStarted = false
    }

    fun failed() {
        ended()
        dropsEnds = false
    }

    /** [EN] True when a load was open: the container then reports its end itself. [CN] 有未结束的加载时返回 true，由容器自行上报其结束。 */
    fun stopped(): Boolean {
        val wasOpen = open
        dropsProgress = true
        if (open || asked) dropsEnds = true
        ended()
        return wasOpen
    }
}
