package com.cyl.webview

// [EN] The decisions of the file chooser. No Android class in this file, so they are tested on the JVM.
// [CN] 文件选择器的各项判断。本文件不含 Android 类，因此可在 JVM 上测试。

/**
 * [EN] The MIME types the chooser is limited to, from the `accept` entries of the input (MIME types and file name
 *      endings, one per entry or joined by commas). Empty means every type: nothing was asked for, any type was asked
 *      for, or a type or an ending is unknown to the system (a narrower list would keep the user from that file). An exact
 *      type also names the type the system gives files of its ending (`image/jpg` and `image/jpeg`), and `.csv` also
 *      `text/csv`. A token that is neither a type nor an ending is ignored, as browsers do.
 * [CN] 由输入框的 `accept` 条目（MIME 类型与文件扩展名，每项一个或以逗号连接）得到选择器限定的 MIME 类型。空列表表示不限类型：
 *      未作要求、要求任意类型，或系统不认识某个类型或扩展名（收窄会使用户选不到该文件）。精确类型还会带上系统给其扩展名文件的类型
 *      （`image/jpg` 与 `image/jpeg`），`.csv` 还带上 `text/csv`。既不是类型也不是扩展名的内容会被忽略，与浏览器一致。
 */
internal fun cylAcceptedMimeTypes(acceptTypes: List<String>, mimeOfEnding: (String) -> String?, endingOfMime: (String) -> String?): List<String> {
    val types = LinkedHashSet<String>()
    for (entry in acceptTypes.flatMap { it.split(',') }) {
        val token = entry.substringBefore(';').trim().lowercase()
        types += cylMimeTypesOfToken(token, mimeOfEnding, endingOfMime) ?: return emptyList()
    }
    return types.toList()
}

// [EN] The types one token adds; null means every type. [CN] 单个内容带来的类型；null 表示不限类型。
private fun cylMimeTypesOfToken(token: String, mimeOfEnding: (String) -> String?, endingOfMime: (String) -> String?): List<String>? = when {
    token.startsWith(".") -> mimeOfEnding(token.substring(1))?.let { if (token == ".csv") listOf(it, "text/csv") else listOf(it) }
    '/' !in token -> emptyList()
    token == "*/*" -> null
    token.endsWith("/*") -> listOf(token)
    else -> endingOfMime(token)?.let { listOfNotNull(token, mimeOfEnding(it)) }
}

/**
 * [EN] Whether an address that came back from a chooser may be given to the page: a `content` address of another app
 *      only. A `file` address, or one of a provider of this app, could make the page read a private file of this app
 *      that another app named. A user id in front of the authority (`10@name`) still names the same provider.
 * [CN] 选择器返回的地址能否交给页面：只允许其他应用的 `content` 地址。`file` 地址或本应用自己 provider 的地址，可能让页面读到
 *      由其他应用指定的本应用私有文件。authority 前的用户编号（`10@name`）指向的仍是同一个 provider。
 */
internal fun cylFileChooserAllows(scheme: String?, authority: String?, ownAuthorities: Set<String>): Boolean {
    if (scheme != "content") return false
    val name = authority?.substringAfterLast('@').orEmpty()
    return name.isNotEmpty() && name !in ownAuthorities
}

/**
 * [EN] [cylFileChooserAllows] for the text of an address. The web view opens the text and reads it again, so what counts
 *      is where the authority ends in the text: at the first `/`, `?` or `#`. A text with a NUL is refused.
 * [CN] 针对地址文本的 [cylFileChooserAllows]。WebView 打开的是文本并重新解析，因此以文本中 authority 的结束位置为准：
 *      第一个 `/`、`?` 或 `#`。含 NUL 的文本一律拒绝。
 */
internal fun cylFileChooserAllowsText(text: String, ownAuthorities: Set<String>): Boolean {
    if ('\u0000' in text || !text.startsWith("content://")) return false
    val authority = text.substring("content://".length).takeWhile { it != '/' && it != '?' && it != '#' }
    return cylFileChooserAllows("content", authority, ownAuthorities)
}

/**
 * [EN] False when the provider of [authority] runs under [myUid]; [ownerUid] gives the user id of a provider name, or null.
 *      A second name of a syncable provider and a provider of a package with the same user id are found only this way.
 *      A lookup that fails refuses.
 * [CN] [authority] 的 provider 运行在 [myUid] 下时返回 false；[ownerUid] 给出 provider 名称对应的用户 id，没有则为 null。
 *      syncable provider 的第二个名称、共享用户 id 的其他包的 provider，只能这样发现。查询失败时拒绝。
 */
internal fun cylProvidedByAnotherApp(authority: String?, ownerUid: (String) -> Int?, myUid: Int): Boolean =
    runCatching { ownerUid(authority.orEmpty().substringAfterLast('@')) != myUid }.getOrDefault(false)

// [EN] The addresses whose provider answers [ask]: WebView asks too, and ends the process when that throws.
// [CN] provider 能应答 [ask] 的地址：WebView 也会查询，查询抛出异常时进程会退出。
internal fun <T> cylReadableAddresses(files: List<T>, ask: (T) -> Unit): List<T> = files.filter { runCatching { ask(it) }.isSuccess }

/** [EN] A chooser only opens for the two modes that read existing files. [CN] 只有读取现有文件的两种模式才打开选择器。 */
internal fun cylFileChooserOpens(mode: Int, open: Int, openMultiple: Int): Boolean = mode == open || mode == openMultiple

/** [EN] The addresses of a result: [data] first, then those of the clip, each once. [CN] 结果中的地址：[data] 在前，其后是 clip 中的，各出现一次。 */
internal fun <T : Any> cylChosenAddresses(data: T?, clip: List<T?>): List<T> =
    LinkedHashSet<T>().apply {
        data?.let { add(it) }
        clip.forEach { address -> address?.let { add(it) } }
    }.toList()

/** [EN] The first of [owners] that is not destroyed. [CN] [owners] 中第一个未销毁的。 */
internal fun <T : Any> cylFirstAlive(owners: Sequence<T>, destroyed: (T) -> Boolean): T? = owners.firstOrNull { !destroyed(it) }

/**
 * [EN] One callback of a page, answered once. A callback that is never answered leaves its input dead.
 * [CN] 页面的一个回调，只应答一次。从未应答的回调会使对应的输入框失效。
 */
internal class CYLAnswerOnce<T : Any>(private var callback: ((T?) -> Unit)?) {
    private val cleanups = mutableListOf<() -> Unit>()

    /** [EN] Runs [block] once, when the request is answered; at once when it already is. [CN] 请求应答时执行一次 [block]；已应答则立即执行。 */
    fun whenDone(block: () -> Unit) {
        if (callback == null) block() else cleanups += block
    }

    fun answer(value: T?) {
        val current = callback ?: return
        drop()
        current(value)
    }

    /** [EN] Ends the request without calling the callback; the cleanups run. [CN] 结束请求但不调用回调；清理动作照常执行。 */
    fun drop() {
        if (callback == null) return
        callback = null
        cleanups.forEach { it() }
        cleanups.clear()
    }
}

/**
 * [EN] The open request of one web view. A new request drops the older one without calling it: the web view has put the
 *      new callback in its place already, and the old one would cancel the new request. Only an answer frees an input;
 *      not even a reload does.
 * [CN] 一个 WebView 当前未完成的请求。新请求直接丢弃旧请求而不调用它：WebView 已用新回调替换旧回调，调用旧的会取消新请求。
 *      只有应答才能让输入框恢复可用，刷新也不行。
 */
internal class CYLPendingAnswer<T : Any> {
    private var current: CYLAnswerOnce<T>? = null

    fun begin(callback: (T?) -> Unit): CYLAnswerOnce<T> {
        current?.drop()
        return CYLAnswerOnce(callback).also { current = it }
    }

    /** [EN] Answers the open request with nothing. [CN] 以“未选择”应答未完成的请求。 */
    fun cancel() {
        val open = current
        current = null
        open?.answer(null)
    }
}

// [EN] Without an activity with a registry: the app's own opener is asked, then, when it opened nothing (false), the one of
//      the package that hosts the web view. False: nobody opened a chooser.
// [CN] 没有带 registry 的 Activity 时：先问 App 自己的选择器，它什么都没打开（false）时再问承载 WebView 的宿主包的选择器。
//      返回 false 表示没有任何一方打开选择器。
internal fun <T : Any> cylOpenWithoutActivity(app: T?, host: T?, open: (T) -> Boolean): Boolean =
    (app != null && open(app)) || (host != null && open(host))
