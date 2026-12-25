package com.cyl.webview.example

import com.cyl.webview.CYLJSBridgeConfig

/**
 * [EN] What the Test panel's switch `eventLog` shows: the newest hooked requests, from `CYLJSBridgeConfig.ajaxHookEventHandler`.
 *      On from the start, until it is switched off. It only watches, so a run and a Showcase demo leave it as it is. Main thread.
 * [CN] 测试面板开关 `eventLog` 显示的内容：来自 `CYLJSBridgeConfig.ajaxHookEventHandler` 的最新被接管请求。启动即开启，直到被关闭。
 *      它只做观察，因此卡片运行与展示示例不会改动它。在主线程使用。
 */
internal object CYLExampleEventLog {
    const val SWITCH = "eventLog"
    private const val KEPT = 20

    /** [EN] The lines, newest first. [CN] 各行，最新的在前。 */
    var lines: List<String> = emptyList()
        private set
    var onChange: (() -> Unit)? = null
    private var turnedOff = false

    private val handler: (String, Map<String, Any>) -> Unit = { event, info ->
        lines = (listOf(line(event, info)) + lines).take(KEPT)
        onChange?.invoke()
    }

    val isOn: Boolean get() = CYLJSBridgeConfig.ajaxHookEventHandler === handler

    fun start() {
        if (!turnedOff) set(true)
    }

    fun set(on: Boolean) {
        turnedOff = !on
        if (on) {
            CYLJSBridgeConfig.ajaxHookEventHandler = handler
        } else if (isOn) {
            CYLJSBridgeConfig.ajaxHookEventHandler = null
        }
        if (!on && lines.isNotEmpty()) {
            lines = emptyList()
            onChange?.invoke()
        }
    }

    /** [EN] As at app start; for tests. [CN] 回到 App 启动时的状态；供测试使用。 */
    fun reset() {
        set(false)
        turnedOff = false
    }

    private fun line(event: String, info: Map<String, Any>): String =
        if (event == "requestFinished") "$event ${info["method"]} ${info["status"]} ${info["size"]} B ${info["time"]} ms ${info["url"]}"
        else if (event == "pageSwitchedHook") "$event ${info["enabled"]} ${info["url"]}"
        else "$event ${info["url"]} ${info["error"]}"
}
