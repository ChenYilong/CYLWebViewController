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
 *      neither start nor end: full progress closes it. A history step without a page start (`pushState`, the error page of a
 *      failed load) gives progress too: it ends the loading state only, since no load is left to report.
 * [CN] 容器已上报的当前加载状态，保证它恰好结束一次。WebView 对已停止的加载仍会上报进度与结束，因此停止之后、某个页面开始或失败之前的
 *      结束全部丢弃：不按地址匹配结束，因为对同一地址的第二次、从不提交的加载需要保留它自己的结束。从不提交的加载（下载）既没有开始也没有结束：
 *      由满进度结束它。没有页面开始的历史步骤（`pushState`、失败加载的错误页）同样会上报进度：
 *      只结束加载状态，因为已没有需要上报的加载。
 */
internal class CYLLoadReport {
    var dropsProgress = false
        private set
    private var open = false
    private var asked = false
    var pageStarted = false
        private set
    // [EN] A failure that came before its page started (an HTTP error): that load still reports an end. [CN] 早于页面开始的失败（HTTP 错误）：该加载仍会上报结束。
    private var failedBeforeStart = false
    private var dropsEnds = false
    private var closedByProgress = false

    /** [EN] True when the last progress ended a load whose end was reported: only the loading state ends. [CN] 上一次进度结束的加载已上报过结束时为 true：仅结束加载状态。 */
    var closesStateOnly = false
        private set
    private var quietEnd = false

    /** [EN] A history step (`doUpdateVisitedHistory`): without a page start it is no load of its own. [CN] 历史步骤（`doUpdateVisitedHistory`）：没有页面开始时它不是一次独立的加载。 */
    fun historyStepped() {
        if (!pageStarted) quietEnd = true
    }

    /** [EN] Call once for every end the WebView reports; true when it is to be forwarded. [CN] WebView 每上报一次结束调用一次；应当转发时返回 true。 */
    fun webViewFinished(): Boolean {
        if (dropsEnds) return false
        failedBeforeStart = false
        if (!closedByProgress) return true
        closedByProgress = false
        return false
    }

    fun newLoad() {
        dropsProgress = false
        closedByProgress = false
        asked = true
        quietEnd = false
        failedBeforeStart = false
        failedAddress = null
    }

    fun started() {
        dropsProgress = false
        dropsEnds = false
        closedByProgress = false
        open = true
        pageStarted = true
        quietEnd = false
        failedBeforeStart = false
        failedAddress = null
    }

    /** [EN] True when this progress closes the load: it is full and no page started. The container then reports the end. [CN] 本次进度结束了加载时返回 true（进度已满且没有页面开始），由容器上报结束。 */
    fun progressShown(progress: Int): Boolean {
        closesStateOnly = false
        if (progress < 100) {
            open = true
            return false
        }
        if (!open || pageStarted) return false
        ended()
        if (quietEnd) {
            quietEnd = false
            closesStateOnly = true
            return false
        }
        closedByProgress = true
        return true
    }

    fun ended() {
        open = false
        asked = false
        pageStarted = false
    }

    /** [EN] The address of a failed load, for its trailing end. [CN] 失败加载的地址，供其后续的结束事件使用。 */
    @Volatile
    var failedAddress: String? = null
        private set

    fun failed(url: String? = null) {
        if (!pageStarted) failedBeforeStart = true
        ended()
        dropsEnds = false
        failedAddress = url
    }

    /** [EN] True when a load was open: the container then reports its end itself. [CN] 有未结束的加载时返回 true，由容器自行上报其结束。 */
    /** [EN] The main frame asked for a page: an earlier failure is not its address. [CN] 主 frame 请求了页面：此前失败的地址与它无关。 */
    fun requested() {
        failedAddress = null
    }

    fun stopped(): Boolean {
        val wasOpen = open
        dropsProgress = true
        if (open || asked || failedBeforeStart) dropsEnds = true
        ended()
        failedAddress = null
        return wasOpen
    }
}

// [EN] The web view's own progress counts: WebView 149 to 159 delivers 10 where it holds 100, and a delivered 100 can be the
//      one of a stopped load. [CN] 以 WebView 自身的进度为准：WebView 149 至 159 在进度已为 100 时仍上报 10，而上报的 100 可能属于被停止的加载。
internal fun cylShownProgress(delivered: Int, current: Int): Int = when {
    current == 100 -> 100
    delivered >= 100 -> current
    else -> delivered
}

/** [EN] The address of the failure that is shown: a form is not sent again over an error page. [CN] 正在显示的失败的地址：错误页上不重新提交表单。 */
internal class CYLShownFailure {
    var address: String? = null
        private set

    fun failed(url: String?) {
        address = url
    }

    /** [EN] A page started; [stillShown] is true when the error page stays. [CN] 页面开始加载；错误页保留时 [stillShown] 为 true。 */
    fun pageStarted(stillShown: Boolean) {
        if (!stillShown) address = null
    }

    fun gone() {
        address = null
    }
}

/**
 * [EN] When a pooled web view clears the history of the screen before: at the first history step that follows a page
 *      start seen since it was taken. Late steps of the old page, and the blank page of the pool, have none.
 * [CN] 复用池中的 WebView 何时清除上一个页面的历史：取出后见到页面开始之后的第一个历史步骤。旧页面迟到的步骤与复用池的空白页都没有页面开始。
 */
internal class CYLPooledHistory {
    var pending = false
        private set
    private var givenBack = false
    private var started = false
    private var appPageNext = false
    private var blankIsAppPage = false

    fun givenBack() {
        givenBack = true
        pending = false
    }

    fun taken() {
        if (!givenBack) return
        givenBack = false
        pending = true
        started = false
        appPageNext = false
        blankIsAppPage = false
    }

    /** [EN] The app gives HTML without a base address: the next `about:blank` is its page. [CN] 应用给出没有基准地址的 HTML：下一个 `about:blank` 是应用的页面。 */
    fun appPageComing() {
        if (pending) appPageNext = true
    }

    fun started(url: String?) {
        if (!pending || url == null) return
        if (url == "about:blank" && !appPageNext) return
        blankIsAppPage = url == "about:blank"
        appPageNext = false
        started = true
    }

    /** [EN] True once: clear the history now. [CN] 仅一次返回 true：现在清除历史。 */
    fun clearsNow(committed: String?): Boolean {
        if (!started) return false
        val clears = cylClearsHistoryNow(pending, committed) || (blankIsAppPage && pending && committed == "about:blank")
        if (!clears) return false
        pending = false
        return true
    }
}

// [EN] An end without a page start (a link answered 204) carries the address that was asked for: the one shown is reported.
//      The end of a load that [failed] also has no page start left and keeps its own address.
// [CN] 没有页面开始的结束（应答 204 的链接）带的是请求的地址：上报实际显示的地址。失败（[failed]）加载的结束同样已没有页面开始，保留它自己的地址。
internal fun cylFinishedAddress(url: String?, shown: String?, end: CYLLoadEnd, failed: String? = null): String? {
    val withoutStart = !end.pageStarted && end.progress == 100 && shown != null && shown != BLANK && (failed == null || url != failed)
    return if (end.dropsProgress || withoutStart) shown else url
}

/** [EN] What the load report and the web view say when a load ends. [CN] 加载结束时加载记录与 WebView 给出的状态。 */
internal class CYLLoadEnd(val dropsProgress: Boolean, val pageStarted: Boolean, val progress: Int)

/** [EN] The one open question about a form (send it again?): a later one, or the end of its load, drops it. [CN] 唯一未应答的表单询问（是否重新提交）：新的询问或其加载结束会丢弃它。 */
internal class CYLOpenQuestion {
    private var dropCurrent: (() -> Unit)? = null

    /** [EN] Drops an open one and gives the function that answers this one, once. [CN] 丢弃未应答的询问，返回应答本次询问（仅一次）的函数。 */
    fun ask(answer: (Boolean) -> Unit, drop: () -> Unit): (Boolean) -> Unit {
        this.drop()
        dropCurrent = drop
        return { yes ->
            if (dropCurrent === drop) {
                dropCurrent = null
                answer(yes)
            }
        }
    }

    fun drop() {
        val open = dropCurrent ?: return
        dropCurrent = null
        open()
    }
}

/**
 * [EN] True when [url], committed by a document, belongs to a page given as HTML text with [baseUrl]: the base address, or
 *      what WebView reports without one. A fragment does not make it another page.
 * [CN] 文档提交时的 [url] 属于以 HTML 文本（基地址 [baseUrl]）给出的页面时为 true：基地址，或没有基地址时 WebView 上报的
 *      地址。片段不同不算另一个页面。
 */
fun cylIsGivenHtmlAddress(url: String, baseUrl: String?): Boolean {
    if (url == "about:blank" || url.startsWith("data:")) return true
    fun plain(address: String) = address.substringBefore('#').trimEnd('/')
    return baseUrl != null && plain(url) == plain(baseUrl)
}

/**
 * [EN] Whether the page shown is the one given as HTML text, which has no address to load again.
 * [CN] 当前显示的页面是否为以 HTML 文本给出的页面（它没有可重新加载的地址）。
 */
class CYLGivenHtmlPage {
    var isShown = false
        private set
    private var base: String? = null
    // [EN] The HTML's place in the back / forward list; -1 when it is not known or gone. [CN] HTML 在后退 / 前进列表中的位置；未知或已不在时为 -1。
    private var entry = -1
    // [EN] A new document of another address: a `pushState` of the HTML has no page start before it. [CN] 另一地址的新文档：HTML 自身的 `pushState` 之前没有页面开始事件。
    private var startedElsewhere = false

    /** [EN] The HTML is given with [baseUrl]. [CN] 以 [baseUrl] 给出 HTML。 */
    fun given(baseUrl: String?) {
        isShown = true
        startedElsewhere = false
        leaving = false
        base = baseUrl
        entry = -1
    }

    // [EN] A new navigation is on its way (a link, the app's load): what commits next is not a step through the history. [CN] 新的导航正在进行（链接、App 发起的加载）：接下来提交的不是历史记录中的前进后退。
    private var leaving = false

    fun newNavigation() {
        leaving = true
    }

    /** [EN] The load ended: a navigation that never committed is over. [CN] 加载结束：从未提交的导航到此为止。 */
    fun ended() {
        leaving = false
    }

    fun pageStarted(url: String?) {
        startedElsewhere = url != null && (leaving || !cylIsGivenHtmlAddress(url, base))
    }

    /**
     * [EN] A navigation committed [url], at [index] of a back / forward list of [size] entries. The first commit of the
     *      HTML's address is its place: a commit there with such an address is the HTML again (Back, Forward).
     *      [failedUrl]: the latest failed load, whose error document may commit.
     * [CN] 导航提交了 [url]，位于长度为 [size] 的后退 / 前进列表的 [index] 处。首次提交 HTML 地址的位置即其所在位置：之后在该位置提交这样的
     *      地址就是又回到了 HTML（后退、前进）。[failedUrl]：最近一次失败的加载，其错误文档可能被提交。
     */
    fun committed(url: String, failedUrl: String?, index: Int, size: Int) {
        // [EN] A new navigation from an earlier entry, or a shorter history of a reused web view, dropped it. [CN] 从更早记录发起的新导航，或复用 WebView 的历史变短，已将其移除。
        if (size <= entry) entry = -1
        val given = cylIsGivenHtmlAddress(url, base)
        if (isShown && entry < 0 && given) entry = index
        val left = leaving
        leaving = false
        val steppedAway = startedElsewhere && url != failedUrl
        if (steppedAway && (left || !given)) {
            isShown = false
            if (index == entry) entry = -1
        } else if (index == entry && given) {
            isShown = true
        }
    }

    /** [EN] The web view was made again: the history is new. [CN] WebView 已重建：历史记录是新的。 */
    fun newHistory() {
        entry = -1
    }
}
