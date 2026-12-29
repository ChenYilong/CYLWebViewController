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

/**
 * [EN] The timers and unfinished runs of one Test panel. [cancel] is for the end of the panel's view: no timer set with [post] runs any more, the queue
 *      does not go on (the end of a cancelled run is never reported) and every setting a run changed is put back, once.
 * [CN] 一个测试面板的定时器与未结束的运行。[cancel] 用于面板视图结束时：经 [post] 设置的定时器不再执行，队列不再继续（被取消运行的结束永不上报），
 *      运行改过的设置恢复原值，且只恢复一次。
 */
class CYLPanelRunScope(private val delayed: (Long, () -> Unit) -> Unit) {
    var isCancelled = false
        private set
    private val open = LinkedHashSet<() -> Unit>()

    val post: (Long, () -> Unit) -> Unit = { delay, action -> delayed(delay) { if (!isCancelled) action() } }

    /** [EN] A load gate of these runs: after [cancel] it loads nothing. [CN] 本范围的加载闸门：[cancel] 之后不再加载任何页面。 */
    fun gate(load: (String) -> Unit) = CYLPanelLoadGate(post) { if (!isCancelled) load(it) }

    /** [EN] A run begins: the returned callback ends it ([restore], then [done]); [cancel] before that only calls [restore]. [CN] 一次运行开始：返回的回调结束它（先 [restore] 再 [done]）；在此之前 [cancel] 只调用 [restore]。 */
    fun <A, B> open(restore: () -> Unit, done: (A, B) -> Unit): (A, B) -> Unit {
        val abandon: () -> Unit = { restore() }
        open.add(abandon)
        return { a, b -> if (open.remove(abandon)) { restore(); done(a, b) } }
    }

    fun cancel() {
        if (isCancelled) return
        isCancelled = true
        open.toList().also { open.clear() }.forEach { it() }
    }
}

/**
 * [EN] The host mapping the panel last gave the proxy ([applied]; the library has no getter), and putting it back after a case.
 * [CN] 面板最近一次交给代理的主机映射（[applied]；库没有读取接口），以及在用例结束后把它恢复。
 */
class CYLPanelMapping(
    private val isEnabled: () -> Boolean,
    private val start: (Map<String, String>) -> Boolean,
    private val replaceRunning: (Map<String, String>) -> Unit,
    private val stop: () -> Unit,
) {
    var applied: Map<String, String> = emptyMap()
        private set

    /** [EN] Starts the proxy, or replaces the mapping of the running one; false when this WebView cannot. [CN] 启动代理，或替换运行中代理的映射；WebView 不支持时返回 false。 */
    fun enable(mappings: Map<String, String>): Boolean = start(mappings).also { if (it) applied = mappings }

    /** [EN] Replaces the mapping of a running proxy; nothing while it is off. [CN] 替换运行中代理的映射；代理关闭时无效。 */
    fun replace(mappings: Map<String, String>) {
        if (!isEnabled()) return
        replaceRunning(mappings)
        applied = mappings
    }

    /**
     * [EN] Reads the field and the proxy now; the returned action puts both back: the text, and the proxy with that mapping, or off when it was off.
     * [CN] 现在读取输入框与代理；返回的动作把两者恢复：文字，以及带原映射的代理；原来关闭则关闭。
     */
    fun remember(readText: () -> String?, writeText: (String) -> Unit): () -> Unit {
        val text = readText().orEmpty()
        val wasOn = isEnabled()
        val before = applied
        return {
            writeText(text)
            // [EN] A new proxy when the mapping changed: an open tunnel keeps its old address. [CN] 映射变化时使用新代理：已打开的隧道保持旧地址。
            if (!wasOn || (isEnabled() && applied != before)) stop()
            if (wasOn) start(before)
            applied = before
        }
    }
}

/** [EN] [text] as a mapping that maps something; null for a blank or broken one. [CN] [text] 解析出的非空映射；空白或格式错误时为 null。 */
fun cylUsableMapping(text: String?): Map<String, String>? = CYLExampleScenarios.hostMappings(text)?.takeIf { it.isNotEmpty() }

/**
 * [EN] A case with a mapping of its own that turns the mapping on does not run without one: it would be answered by the normal DNS and could pass.
 *      A case without a mapping of its own runs through the proxy with what is typed, and with the mapping off when nothing is (cylLeavesMappingOff).
 * [CN] 自带映射且开启映射的用例，没有可用映射时不运行：否则由普通 DNS 应答，可能误判通过。没有自带映射的用例按输入的内容经代理运行，未输入内容时关闭映射运行（cylLeavesMappingOff）。
 */
fun cylRefusesMapping(ownMapping: Map<String, String>, turnsMappingOn: Boolean, text: String?): Boolean =
    cylMappingRefusal(ownMapping, turnsMappingOn, text) != null

/**
 * [EN] The word that says why a mapping is refused, or null. Read as the proxy reads it: host names in any case, an address with or without one
 *      pair of brackets. `no_host`: a usable mapping that leaves a host of the card out.
 * [CN] 说明映射被拒绝原因的词条，可接受时为 null。按代理的读法：主机名不区分大小写，地址可带或不带一对方括号。`no_host`：映射可用，但缺少卡片的主机。
 */
fun cylMappingRefusal(ownMapping: Map<String, String>, turnsMappingOn: Boolean, text: String?): String? {
    if (ownMapping.isEmpty() || !turnsMappingOn) return null
    val typed = cylUsableMapping(text) ?: return "type_pairs"
    return when {
        cylMissingHosts(ownMapping, text).isNotEmpty() -> "no_host"
        !typed.values.all { cylIsIpLiteral(cylBareIp(it)) } -> "type_pairs"
        else -> null
    }
}

/** [EN] The hosts of the card that the typed mapping leaves out; names compare in any case. [CN] 输入的映射缺少的卡片主机；主机名不区分大小写。 */
fun cylMissingHosts(ownMapping: Map<String, String>, text: String?): List<String> {
    val typed = cylUsableMapping(text)?.keys.orEmpty()
    return ownMapping.keys.filter { host -> typed.none { it.equals(host, ignoreCase = true) } }
}

/** [EN] [text] without blanks around it and without one pair of brackets. Only an IPv6 address is written in brackets. [CN] 去掉首尾空白与一对方括号后的 [text]；只有 IPv6 地址用方括号书写。 */
fun cylBareIp(text: String): String = text.trim().let { if (it.startsWith('[') && it.endsWith(']') && ':' in it) it.substring(1, it.length - 1) else it }

/** [EN] True for an IPv4 or IPv6 address written out; no name is looked up. [CN] 文本是写出的 IPv4 或 IPv6 地址时为 true；不做任何域名解析。 */
fun cylIsIpLiteral(text: String): Boolean {
    if (':' in text) {
        // [EN] An IPv4 tail follows the IPv4 rule. [CN] IPv4 结尾遵循 IPv4 的规则。
        val tail = text.substringAfterLast(':')
        if ('.' in tail && !cylIsIpLiteral(tail)) return false
        return text.all { it in "0123456789abcdefABCDEF:." } && runCatching { java.net.InetAddress.getByName(text) }.isSuccess
    }
    // [EN] No leading zero: `010` reads as 8. [CN] 不允许前导零：`010` 会被读成 8。
    val parts = text.split('.')
    return parts.size == 4 && parts.all { part -> part.length in 1..3 && part.all { it in '0'..'9' } && (part.length == 1 || part[0] != '0') && part.toInt() <= 255 }
}

/** [EN] A url that needs the person's IP does not run without one. [CN] 需要使用者填写 IP 的 url，没有 IP 时不运行。 */
fun cylRefusesUrlIp(url: String, text: String): Boolean = CYLPanelCard.PLACEHOLDER in url && !cylIsIpLiteral(cylBareIp(text))

/** [EN] [url] with the typed IP; IPv6 goes in brackets. [CN] 把输入的 IP 填入 [url]；IPv6 加方括号。 */
fun cylUrlWithIp(url: String, text: String): String = cylBareIp(text).let { url.replace(CYLPanelCard.PLACEHOLDER, if (':' in it) "[$it]" else it) }

/** [EN] What the system Back key does. [CN] 系统返回键要做的事。 */
enum class CYLPanelBack { CloseDetail, HidePanel, Ignore, Web }

/**
 * [EN] An open panel takes Back: the detail closes, else the panel. With the panel hidden during a run the key does nothing, so the
 *      web view of the run does not move.
 * [CN] 面板打开时由面板处理返回键：先关闭详情，否则关闭面板。运行期间面板已隐藏时该键无效，使运行中的 WebView 不后退。
 */
fun cylPanelBack(panelShown: Boolean, detailOpen: Boolean, running: Boolean): CYLPanelBack = when {
    panelShown -> if (detailOpen) CYLPanelBack.CloseDetail else CYLPanelBack.HidePanel
    running -> CYLPanelBack.Ignore
    else -> CYLPanelBack.Web
}

/** [EN] A person's tap on a switch: the mapping needs something to map. A run does not ask this. [CN] 使用者点按开关：主机映射需要可映射的内容。运行过程不经过此判断。 */
fun cylRefusesTap(toggleId: String, on: Boolean, text: String?): Boolean = on && when (toggleId) {
    "hostMapping" -> cylUsableMapping(text) == null
    in CYL_PAGE_RULE_SWITCHES -> cylPageRules(text).isEmpty()
    else -> false
}

/** [EN] The word that says why [cylRefusesTap] refused. [CN] 说明 [cylRefusesTap] 拒绝原因的词条。 */
fun cylRefusedTapWord(toggleId: String): String = if (toggleId in CYL_PAGE_RULE_SWITCHES) "type_rule" else "type_pairs"

/** [EN] Why a tap that turns `toggleId` to `on` is refused, or null; [field] gives the text of a switch's own field. [CN] 点按把 `toggleId` 设为 `on` 时被拒绝的原因词条，可接受时为 null；[field] 返回开关自身输入框的文字。 */
fun cylTapRefusal(toggleId: String, on: Boolean, field: (String) -> String?): String? =
    if (cylRefusesTap(toggleId, on, field(toggleId))) cylRefusedTapWord(toggleId) else null

/** [EN] The switches that hold page rules of the Ajax hook. [CN] 保存 Ajax hook 页面规则的开关。 */
val CYL_PAGE_RULE_SWITCHES = setOf("hookIncludedPages", "hookExcludedPages")

/** [EN] A comma separated list of origin rules without empty entries, as on iOS. [CN] 逗号分隔的来源规则列表，去掉空项，与 iOS 一致。 */
fun cylPageRules(text: String?): Set<String> = text.orEmpty().split(',').map { it.trim() }.filter { it.isNotEmpty() }.toSet()

/**
 * [EN] The two page-rule switches over the library's included and excluded rules: on writes the typed list, off the library's default
 *      (every page included, none excluded); a switch is on while its rules differ from that default.
 * [CN] 两个页面规则开关，对应库的包含与排除规则：开启时写入输入的列表，关闭时写入库的默认值（包含全部页面、不排除任何页面）；
 *      规则与默认值不同即视为开启。
 */
class CYLPanelPageRules(
    private val included: () -> Set<String>,
    private val setIncluded: (Set<String>) -> Unit,
    private val excluded: () -> Set<String>,
    private val setExcluded: (Set<String>) -> Unit,
) {
    fun isOn(id: String): Boolean = if (id == "hookIncludedPages") included() != setOf("*") else excluded().isNotEmpty()

    /** [EN] False when `id` is turned on without a rule: nothing changes then. [CN] 开启 `id` 但没有规则时返回 false，且不做任何改动。 */
    fun set(id: String, on: Boolean, text: String?): Boolean {
        val rules = cylPageRules(text)
        if (on && rules.isEmpty()) return false
        if (id == "hookIncludedPages") setIncluded(if (on) rules else setOf("*")) else setExcluded(if (on) rules else emptySet())
        return true
    }

    /** [EN] Reads both rule sets now; the returned action writes back the ones that changed. [CN] 现在读取两组规则；返回的动作写回发生变化的部分。 */
    fun remember(): () -> Unit {
        val beforeIncluded = included()
        val beforeExcluded = excluded()
        return {
            if (included() != beforeIncluded) setIncluded(beforeIncluded)
            if (excluded() != beforeExcluded) setExcluded(beforeExcluded)
        }
    }
}

/**
 * [EN] What a run locks: the controls registered here are disabled while it goes, also one that is made during the run (a view that is rebuilt).
 *      [unlessBusy] is for a person's action that must do nothing then.
 * [CN] 运行期间锁定的内容：在此登记的控件在运行中被禁用，运行中新建的控件（视图重建）也一样。[unlessBusy] 用于此时必须无效的用户操作。
 */
class CYLPanelBusy {
    var isBusy = false
        private set
    private val controls = HashMap<String, ArrayList<(Boolean) -> Unit>>()

    /** [EN] Registers a control of [group] and gives it the current state at once. [CN] 登记 [group] 的控件，并立即应用当前状态。 */
    fun add(group: String, setEnabled: (Boolean) -> Unit) {
        controls.getOrPut(group) { ArrayList() }.add(setEnabled)
        setEnabled(!isBusy)
    }

    /** [EN] Forgets the controls of a view that is being rebuilt. [CN] 丢弃即将重建的视图的控件。 */
    fun clear(group: String) {
        controls.remove(group)
    }

    fun set(busy: Boolean) {
        isBusy = busy
        controls.values.forEach { group -> group.forEach { it(!busy) } }
    }

    fun unlessBusy(action: () -> Unit) {
        if (!isBusy) action()
    }
}

/**
 * [EN] A case that turns the mapping on without one of its own, with nothing typed: there is nothing to map, so it runs with the mapping off.
 * [CN] 开启映射但自身不带映射、且输入框空白的用例：没有可映射的内容，因此在映射关闭的状态下运行。
 */
fun cylLeavesMappingOff(ownMapping: Map<String, String>, turnsMappingOn: Boolean, text: String?): Boolean =
    ownMapping.isEmpty() && turnsMappingOn && text.orEmpty().all { it == ',' || it.isWhitespace() }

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

/** [EN] The checks of one run: how many, how to ask one, and whether an answer passes. [CN] 一次运行的检查：数量、如何执行一项、应答是否通过。 */
class CYLPanelChecks(val count: Int, val ask: (Int, (String?) -> Unit) -> Unit, val passes: (Int, String?) -> Boolean)

/**
 * [EN] Asks the [checks]. One that `passes` says is wrong is asked again (`CYLPanelLogic.asksAgain`). [done] is called once: when every check is
 *      settled, or after [limitMs]; it gets the last answer of each, null for a check that never answered.
 * [CN] 执行 [checks] 中的各项检查。`passes` 判为不通过的会再次执行（`CYLPanelLogic.asksAgain`）。[done] 只调用一次：所有检查都有定论时，或 [limitMs]
 *      之后；传入每项的最后一次应答，从未应答的为 null。
 */
fun cylAskChecks(checks: CYLPanelChecks, limitMs: Long, post: (Long, () -> Unit) -> Unit, done: (List<CYLPanelAnswer?>) -> Unit) {
    val count = checks.count
    val last = MutableList<CYLPanelAnswer?>(count) { null }
    var finished = false
    val settled = CYLPanelCollector<Unit>(count) {
        finished = true
        done(last.toList())
    }
    post(limitMs) { settled.expire() }
    fun one(index: Int, askedAgain: Int) {
        if (finished) return
        checks.ask(index) { raw ->
            if (!finished) {
                last[index] = CYLPanelAnswer(raw)
                if (CYLPanelLogic.asksAgain(checks.passes(index, raw), askedAgain)) post(CYLPanelLogic.ASK_AGAIN_MS) { one(index, askedAgain + 1) }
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
