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
 * [EN] `failed`: an error page is shown or an address has failed; `retrying`: inside `onRetryLoad()`. With nothing committed (`shown`
 *      null or about:blank) `WebView.reload()` sends no request, so the address that was asked for is loaded, else the last committed
 *      one. A page whose own address is about:blank (HTML without a base address) is reloaded.
 * [CN] `failed`：错误页正在显示或有地址加载失败；`retrying`：正在 `onRetryLoad()` 中。尚未提交任何页面时（`shown` 为 null 或
 *      about:blank）`WebView.reload()` 不会发请求，因此加载被要求的地址，否则加载最近提交的地址。本身地址就是 about:blank 的页面
 *      （不带基础地址的 HTML）照常刷新。
 */
internal fun cylReloadPlan(failed: Boolean, retrying: Boolean, shown: String?, started: String?, committed: String?): CYLReloadPlan = when {
    failed -> if (retrying) CYLReloadPlan.DefaultRetry else CYLReloadPlan.Retry
    shown != null && shown != BLANK -> CYLReloadPlan.Reload
    started == BLANK -> CYLReloadPlan.Reload
    else -> listOf(started, committed).firstOrNull { it != null && it != BLANK }?.let { CYLReloadPlan.Load(it) } ?: CYLReloadPlan.Nothing
}

/**
 * [EN] True when the error page lies over a page that is still there: the failed address was never committed (a certificate error).
 * [CN] 错误页盖在仍然存在的页面之上时为 true：失败的地址从未提交过（证书错误）。
 */
internal fun cylErrorPageOverPage(showsFailure: Boolean, failed: String?, shown: String?, committed: String?): Boolean =
    showsFailure && failed != null && shown != null && shown != BLANK && failed != shown && failed != committed

/** [EN] The one answer to "can Back go anywhere": over an error page, or in a history that is not about to be cleared. [CN] “能否后退”的唯一判断：错误页之下有页面，或历史记录不是即将清除的。 */
internal fun cylCanGoBack(errorPageOverPage: Boolean, clearsHistory: Boolean, webViewCanGoBack: Boolean): Boolean =
    errorPageOverPage || (!clearsHistory && webViewCanGoBack)

/** [EN] True when the finished page is the first real one of a reused web view, so the history before it is cleared now. [CN] 结束加载的是复用 WebView 的第一个真正页面时为 true，此时清除之前的历史。 */
internal fun cylClearsHistoryNow(pending: Boolean, finished: String?, shown: String?): Boolean =
    pending && finished != null && finished != BLANK && shown != BLANK

/**
 * [EN] What the container has reported of the current load, so that a stop closes it exactly once. A WebView still reports progress and
 *      an end for a load that was stopped: both are dropped until a new load. If no end came before the new load, one more is dropped,
 *      since it is the stopped one's; a page that starts or fails ends the dropping.
 * [CN] 容器已上报的当前加载状态，保证停止操作恰好结束它一次。WebView 对已停止的加载仍会上报进度与结束：两者在下一次加载之前丢弃。
 *      新加载之前没有收到过结束时，再丢弃一次（它属于已停止的加载）；页面开始或失败后不再丢弃。
 */
internal class CYLLoadReport {
    var dropsProgress = false
        private set
    private var open = false
    private var closedByStop = false
    private var stoppedEndSeen = false
    private var loadedSinceStop = false

    /** [EN] Call once for every end the WebView reports; true when it is to be forwarded. [CN] WebView 每上报一次结束调用一次；应当转发时返回 true。 */
    fun webViewFinished(): Boolean {
        if (!closedByStop) return true
        stoppedEndSeen = true
        if (loadedSinceStop) closedByStop = false
        return false
    }

    fun newLoad() {
        dropsProgress = false
        if (stoppedEndSeen) closedByStop = false else loadedSinceStop = closedByStop
    }

    fun started() {
        dropsProgress = false
        closedByStop = false
        open = true
    }

    fun progressShown(progress: Int) {
        if (progress < 100) open = true
    }

    fun ended() {
        open = false
    }

    fun failed() {
        open = false
        closedByStop = false
    }

    /** [EN] True when a load was open: the container then reports its end itself. [CN] 有未结束的加载时返回 true，由容器自行上报其结束。 */
    fun stopped(): Boolean {
        dropsProgress = true
        if (!open) return false
        open = false
        closedByStop = true
        stoppedEndSeen = false
        loadedSinceStop = false
        return true
    }
}
