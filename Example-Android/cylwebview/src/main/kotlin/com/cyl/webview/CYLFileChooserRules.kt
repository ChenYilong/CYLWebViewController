package com.cyl.webview

// [EN] The decisions of the file chooser. No Android class in this file, so they are tested on the JVM.
// [CN] 文件选择器的各项判断。本文件不含 Android 类，因此可在 JVM 上测试。

/**
 * [EN] The MIME types the chooser is limited to, from the `accept` entries of the input (MIME types and file name
 *      endings, one per entry or joined by commas). Empty means every type: nothing was asked for, any type was asked
 *      for, or an ending has no known MIME type (a narrower list would keep the user from that file). A token that is
 *      neither a type nor an ending is ignored, as browsers do.
 * [CN] 由输入框的 `accept` 条目（MIME 类型与文件扩展名，每项一个或以逗号连接）得到选择器限定的 MIME 类型。空列表表示不限类型：
 *      未作要求、要求任意类型，或某个扩展名没有对应的已知 MIME 类型（收窄会使用户选不到该文件）。既不是类型也不是扩展名的
 *      内容会被忽略，与浏览器一致。
 */
internal fun cylAcceptedMimeTypes(acceptTypes: List<String>, mimeOfEnding: (String) -> String?): List<String> {
    val types = LinkedHashSet<String>()
    for (entry in acceptTypes.flatMap { it.split(',') }) {
        val token = entry.substringBefore(';').trim().lowercase()
        if (token.startsWith(".")) {
            types += mimeOfEnding(token.substring(1)) ?: return emptyList()
        } else if ('/' in token) {
            if (token == "*/*") return emptyList()
            types += token
        }
    }
    return types.toList()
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
        callback = null
        cleanups.forEach { it() }
        cleanups.clear()
        current(value)
    }
}

/**
 * [EN] The open request of one web view. A new request answers the older one with nothing, so that a chooser that never
 *      returns does not leave the next input dead.
 * [CN] 一个 WebView 当前未完成的请求。新请求会先以“未选择”应答旧请求，这样永不返回的选择器不会让下一个输入框失效。
 */
internal class CYLPendingAnswer<T : Any> {
    private var current: CYLAnswerOnce<T>? = null

    fun begin(callback: (T?) -> Unit): CYLAnswerOnce<T> {
        cancel()
        return CYLAnswerOnce(callback).also { current = it }
    }

    /** [EN] Answers the open request with nothing. [CN] 以“未选择”应答未完成的请求。 */
    fun cancel() {
        val open = current
        current = null
        open?.answer(null)
    }
}

// [EN] Without an activity with a registry: the app's own opener, else the one of the package that hosts the web view.
// [CN] 没有带 registry 的 Activity 时：先用 App 自己的选择器，否则用承载 WebView 的宿主包提供的选择器。
internal fun <T : Any> cylOpenerWithoutActivity(app: T?, host: T?): T? = app ?: host
