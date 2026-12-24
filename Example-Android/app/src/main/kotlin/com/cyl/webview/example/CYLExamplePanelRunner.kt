package com.cyl.webview.example

/**
 * [EN] The order and timing rules of the Test panel's runs, without Android types, so JVM tests run them with a fake clock. `post` runs an action after a
 *      delay on the main thread.
 * [CN] 测试面板运行时的顺序与时限规则，不含 Android 类型，因此 JVM 测试可用假时钟运行。`post` 在主线程上延迟执行一个动作。
 */
class CYLPanelLoadGate(private val post: (Long, () -> Unit) -> Unit, private val load: (String) -> Unit) {
    private var runId = 0
    private var waiting = false
    private var blankFirst = false
    private var url = ""
    private var settleMs = 0L
    private var onLoaded: () -> Unit = {}
    private var onFailed: (String) -> Unit = {}

    /**
     * [EN] Loads about:blank, then [url]: the end of the previous page (or its late events) is over before the target loads, so a stale event cannot end this run.
     *      Exactly one of the three callbacks is called: [onLoaded] [settleMs] after the load event (scripts may build the page after it), [onFailed] with the
     *      reason, or [onTimeout] after [limitMs].
     * [CN] 先加载 about:blank，再加载 [url]：上一页（及其迟到的事件）在目标加载前已结束，过期事件无法结束本次运行。三个回调恰好调用一个：加载事件后
     *      [settleMs] 调用 [onLoaded]（脚本可能在其后才构建页面）、带原因的 [onFailed]，或 [limitMs] 之后的 [onTimeout]。
     */
    fun start(url: String, limitMs: Long, settleMs: Long, onLoaded: () -> Unit, onFailed: (String) -> Unit, onTimeout: () -> Unit) {
        val id = ++runId
        this.url = url
        this.settleMs = settleMs
        this.onLoaded = onLoaded
        this.onFailed = onFailed
        waiting = true
        blankFirst = true
        post(limitMs) { if (runId == id && waiting) { waiting = false; onTimeout() } }
        load(BLANK)
    }

    fun pageFinished(finished: String?) {
        if (!waiting) return
        if (blankFirst) {
            if (finished == BLANK) { blankFirst = false; load(url) }
            return
        }
        if (finished == BLANK) return
        waiting = false
        val id = runId
        val loaded = onLoaded
        post(settleMs) { if (runId == id) loaded() }
    }

    fun pageFailed(failed: String?, description: String?) {
        if (!waiting || blankFirst || failed == BLANK) return
        waiting = false
        onFailed(description ?: "load failed")
    }

    companion object {
        const val BLANK = "about:blank"
    }
}

/** [EN] Collects [count] answers and calls [done] once: when all are in, or at [expire] (missing ones are null). [CN] 收集 [count] 个结果并只调用一次 [done]：全部到齐时，或 [expire] 时（缺少的为 null）。 */
class CYLPanelCollector<T : Any>(count: Int, private val done: (List<T?>) -> Unit) {
    private val values = MutableList<T?>(count) { null }
    private var left = count
    private var finished = false

    fun put(index: Int, value: T) {
        if (finished || values[index] != null) return
        values[index] = value
        if (--left == 0) expire()
    }

    fun expire() {
        if (finished) return
        finished = true
        done(values.toList())
    }
}

/** [EN] Runs [queue] one after another ("Run all"): the next one starts when [run] calls its callback. [CN] 依次运行 [queue]（“全部运行”）：[run] 调用回调后才开始下一个。 */
fun <T> cylRunQueue(queue: List<T>, progress: (Int, T) -> Unit, run: (T, () -> Unit) -> Unit, finished: () -> Unit) {
    fun next(index: Int) {
        if (index >= queue.size) return finished()
        progress(index, queue[index])
        run(queue[index]) { next(index + 1) }
    }
    next(0)
}

/** [EN] Reads a setting now and returns a callback that puts that value back before it calls [done]. [CN] 现在读取一个设置，返回的回调在调用 [done] 前先把它恢复。 */
fun <V, A, B> cylRestoring(read: () -> V, write: (V) -> Unit, done: (A, B) -> Unit): (A, B) -> Unit {
    val previous = read()
    return { a, b -> write(previous); done(a, b) }
}

/** [EN] `fallbackToSystemDns` during a run: the case value, else true (as on React Native). [CN] 运行期间的 `fallbackToSystemDns`：用例的值，否则为 true（同 React Native）。 */
internal fun cylRunFallback(case: Boolean?): Boolean = case ?: true

/** [EN] The last answer of one check; [raw] is null when the script gave nothing. [CN] 一项检查的最后一次应答；脚本没有给出结果时 [raw] 为 null。 */
class CYLPanelAnswer(val raw: String?)

/**
 * [EN] Asks [count] checks. One that [passes] says is wrong is asked again (`CYLPanelLogic.asksAgain`). [done] is called once: when every check is
 *      settled, or after [limitMs]; it gets the last answer of each, null for a check that never answered.
 * [CN] 执行 [count] 项检查。[passes] 判为不通过的会再次执行（`CYLPanelLogic.asksAgain`）。[done] 只调用一次：所有检查都有定论时，或 [limitMs]
 *      之后；传入每项的最后一次应答，从未应答的为 null。
 */
fun cylAskChecks(
    count: Int,
    limitMs: Long,
    post: (Long, () -> Unit) -> Unit,
    ask: (Int, (String?) -> Unit) -> Unit,
    passes: (Int, String?) -> Boolean,
    done: (List<CYLPanelAnswer?>) -> Unit,
) {
    val last = MutableList<CYLPanelAnswer?>(count) { null }
    var finished = false
    val settled = CYLPanelCollector<Unit>(count) {
        finished = true
        done(last.toList())
    }
    post(limitMs) { settled.expire() }
    fun one(index: Int, askedAgain: Int) {
        if (finished) return
        ask(index) { raw ->
            if (!finished) {
                last[index] = CYLPanelAnswer(raw)
                if (CYLPanelLogic.asksAgain(passes(index, raw), askedAgain)) post(CYLPanelLogic.ASK_AGAIN_MS) { one(index, askedAgain + 1) }
                else settled.put(index, Unit)
            }
        }
    }
    repeat(count) { one(it, 0) }
}

/** [EN] The end of "Run all": [done] gets the number of cards that ran, then one line per card that did not. [CN] “全部运行”的结束语：[done] 得到实际运行的卡片数，之后每张未运行的卡片一行。 */
fun cylEndLine(done: (Int) -> String, total: Int, notRun: List<String>): String = (listOf(done(total - notRun.size)) + notRun).joinToString("\n")

/** [EN] A card that could not start keeps no older status: it would read as the result of this run. [CN] 未能启动的卡片不保留旧状态：否则会被当成本次结果。 */
fun <S, O> cylForgetRun(statuses: MutableMap<String, S>, outcomes: MutableMap<String, O>, id: String, initial: S) {
    statuses[id] = initial
    outcomes.remove(id)
}
