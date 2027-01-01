package com.cyl.webview

import android.annotation.SuppressLint
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.webkit.JavascriptInterface
import android.webkit.JsPromptResult
import android.webkit.WebView
import androidx.webkit.JavaScriptReplyProxy
import androidx.webkit.ScriptHandler
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import org.json.JSONObject
import java.util.concurrent.Executor

/**
 * [EN] Settings of one engine.
 * [CN] 引擎的设置。
 *
 * @property allowedOriginRules [EN] the origins whose frames get the bridge (`androidx.webkit` origin rules, for example
 *   `"https://example.com"`, or the same with a wildcard subdomain). The default `"*"` is every frame of every page, as on iOS; an app that shows pages it does
 *   not own should name its origins. Only used where the WebView supports document-start scripts and message listeners
 *   ([CYLJSBridgeEngine.isOriginScoped]); on older WebViews every frame gets the bridge.
 *   [CN] 可以使用桥的来源（`androidx.webkit` 的来源规则）。默认 `"*"` 与 iOS 相同，即所有页面的所有 frame；展示非自有页面的 App 应指定来源。
 *   仅在 WebView 支持文档开始脚本与消息监听时生效；较旧的 WebView 上所有 frame 都能使用桥。
 *   [EN] Sync calls (`window.prompt`) are checked against the same rules on every WebView.
 *   [CN] 同步调用（`window.prompt`）在所有 WebView 上都按同样的规则检查。
 * @property requiresOriginScoping [EN] true: on a WebView that cannot limit the bridge to [allowedOriginRules] (see
 *   [CYLJSBridgeEngine.isOriginScoped]) the bridge is not installed at all, instead of being given to every frame.
 *   Use it together with named origins when the app shows pages it does not own.
 *   [EN] The default is true when [allowedOriginRules] names origins (no `"*"`): an app that named its origins wants "not installed"
 *   rather than "every frame can post" on an old WebView. With `"*"` the default is false (every frame, as on iOS).
 *   [CN] 默认值：[allowedOriginRules] 指定了具体来源（不含 `"*"`）时为 true：指定了来源的 App 在旧版 WebView 上要的是“不安装”，
 *   而不是“所有 frame 都能发消息”。含 `"*"` 时默认为 false（与 iOS 相同，所有 frame）。
 *   [CN] 为 true 时：在无法按 [allowedOriginRules] 限制桥的 WebView 上完全不安装桥，而不是开放给所有 frame。
 *   App 展示非自有页面时，请与具体的来源规则一起使用。
 * @property enableAjaxHook [EN] true: the page's `XMLHttpRequest` and `fetch` are sent by native code (the module
 *   `ajax`, [CYLJSBridgeModuleXMLHttpRequestDispatcher]), as in the `.ajaxHook` mode on iOS; the engine then injects the
 *   Ajax hook script instead of the default one. Off by default: native code sends the request with the WebView's
 *   cookies and applies a browser's CORS rules (preflight, `Access-Control-Allow-Origin`, cookies to another origin only with
 *   `withCredentials`). This is not a security boundary: turn it on only for pages the app fully trusts (docs/AjaxHook.md).
 *   [CN] 为 true 时，页面的 `XMLHttpRequest` 与 `fetch` 由原生代码发送（`ajax` 模块，
 *   [CYLJSBridgeModuleXMLHttpRequestDispatcher]），与 iOS 的 `.ajaxHook` 模式相同；引擎此时注入 Ajax hook 脚本而不是默认脚本。
 *   默认关闭：原生发送请求时带着 WebView 的 Cookie，并执行浏览器的 CORS 规则（预检、`Access-Control-Allow-Origin`、跨源仅在
 *   `withCredentials` 时携带 Cookie）。它不是安全边界：只应对 App 完全信任的页面开启（docs/AjaxHook.md）。
 *   [EN] This is the value the engine starts with; [CYLJSBridgeEngine.isAjaxHookEnabled] changes it while the app runs.
 *   [CN] 这是引擎的初始值；运行期间用 [CYLJSBridgeEngine.isAjaxHookEnabled] 修改。
 * @property ajaxConnectionFactory [EN] opens the connections of the native `ajax` module: the entry point for an app's
 *   own name lookup (HTTPDNS), see [CYLJSBridgeAjaxConnectionFactory]. The default is `URL.openConnection`.
 *   [CN] 为原生 `ajax` 模块打开连接：App 自有域名解析（HTTPDNS）的接入点，见 [CYLJSBridgeAjaxConnectionFactory]。默认即 `URL.openConnection`。
 * @property ajaxSameSiteHosts [EN] hosts (ASCII, as in an address) that count as one site, for example `www.example.com` and
 *   `api.example.org`: a `withCredentials` request between two of them carries the cookies of a same-site request.
 *   [CN] 视为同一站点的主机（地址中的 ASCII 形式）：两个列出主机之间的 `withCredentials` 请求按同站携带 Cookie。
 * @property ajaxMaxResponseBytes [EN] the largest answer body the `ajax` module passes to the page; 0: a sixteenth of the
 *   app's largest heap. [CN] `ajax` 模块传给页面的应答 body 上限；0 表示应用最大堆内存的十六分之一。
 */
class CYLJSBridgeConfig @JvmOverloads constructor(
    val allowedOriginRules: Set<String> = setOf("*"),
    val requiresOriginScoping: Boolean = !allowedOriginRules.contains("*"),
    val enableAjaxHook: Boolean = false,
    val ajaxConnectionFactory: CYLJSBridgeAjaxConnectionFactory = CYLJSBridgeAjaxConnectionFactory.Default,
    val ajaxMaxResponseBytes: Long = 0,
    val ajaxSameSiteHosts: Set<String> = emptySet(),
) {
    companion object {
        /**
         * [EN] The pages the Ajax hook works for, as origin rules ("*", "https://example.com", a "*." host for subdomains,
         *      "https://": the syntax of `allowedOriginRules`), as `ajaxHookIncludedPageRules` of iOS. Default `*`. With
         *      [ajaxHookExcludedPageRules] it is decided for each frame by the frame's own origin (iOS decides once, by the
         *      main page). A frame outside keeps its own `XMLHttpRequest` and `fetch`; native code refuses its hooked requests.
         *      For all web views; set on the main thread. A change holds from the load after it: a page that is loading meanwhile may keep the old script until a reload.
         * [CN] Ajax hook 生效的页面，以来源规则表示（与 `allowedOriginRules` 语法相同），同 iOS 的 `ajaxHookIncludedPageRules`。
         *      默认 `*`。它与 [ajaxHookExcludedPageRules] 按每个 frame 自身的源决定（iOS 按主页面决定一次）。规则之外的 frame
         *      保留自身的 `XMLHttpRequest` 与 `fetch`；原生拒绝其经 hook 发出的请求。对所有 WebView 生效；在主线程设置。
         *      修改自之后发起的加载起生效：修改时正在加载的页面可能沿用旧脚本，直到刷新。
         */
        @JvmStatic
        var ajaxHookIncludedPageRules: Set<String> = setOf("*")
            set(value) {
                CYLJSBridgeEngine.checkPageRulesThread()
                field = value.toSet()
                CYLJSBridgeEngine.pageRulesChanged()
            }

        /**
         * [EN] The pages the Ajax hook is off for, whatever [ajaxHookIncludedPageRules] says. Default empty. A rule does not
         *      reach a sandboxed frame, which has no origin.
         * [CN] 无论 [ajaxHookIncludedPageRules] 如何都关闭 hook 的页面。默认为空。规则覆盖不到沙盒 frame（它没有源）。
         */
        @JvmStatic
        var ajaxHookExcludedPageRules: Set<String> = emptySet()
            set(value) {
                CYLJSBridgeEngine.checkPageRulesThread()
                field = value.toSet()
                CYLJSBridgeEngine.pageRulesChanged()
            }

        /**
         * [EN] Told about hooked requests, for the app's own log; the names, fields and `(event, info)` shape are those of
         *      `ajaxHookEventHandler` of iOS. `pageSwitchedHook` (`enabled` Boolean, `url`): a page switched its own hook with
         *      `enableAjaxHook(0 / 1)`; it holds for that document until its next load, and any page script can send it, so it
         *      is information, not proof. `pageSwitchedHook`（`enabled`、`url`）：页面用 `enableAjaxHook(0 / 1)` 切换了自己的 hook；
         *      仅对该文档生效至下次加载，页面脚本可直接发送它，因此只作参考。Each hooked request ends in exactly one of two events, and a request the page
         *      aborted (also by leaving, unless it is `keepalive`) in none. One that `xhr.timeout` ends is a `requestFailed`.
         *      `requestFinished`, for every answer, also with a status of 400 or more: `method` (String, upper case),
         *      `url` (String, the final address after redirects), `status` (Int), `size` (Long, bytes of the body handed
         *      to the page, after decompression: what `ajaxMaxResponseBytes` counts) and `time` (Long, milliseconds from
         *      the start of the request to its end, redirects included).
         *      `requestFailed`, when there is no answer for the page: `url` and `error` (String).
         *      No headers, no cookies and no bodies; addresses carry no user name and no fragment. Called on the main
         *      thread; what it throws is ignored. For all web views; null (the default) reports nothing.
         * [CN] 向 App 自己的日志报告被接管的请求；事件名、字段与 `(event, info)` 形式同 iOS 的 `ajaxHookEventHandler`。每个被接管的
         *      请求恰好以两个事件之一结束；页面中止的请求（包括离开页面，`keepalive` 除外）不上报；因 `xhr.timeout` 结束的请求上报 `requestFailed`。
         *      `requestFinished`：收到应答即上报，状态码 400 及以上也算：`method`（String，大写）、`url`（String，重定向后的最终
         *      地址）、`status`（Int）、`size`（Long，交给页面的 body 字节数，解压之后，即 `ajaxMaxResponseBytes` 计数的值）与
         *      `time`（Long，从请求开始到结束的毫秒数，含重定向）。
         *      `requestFailed`：没有可交给页面的应答时上报：`url` 与 `error`（String）。
         *      不含请求头、Cookie 与 body；地址不含用户名与片段。在主线程调用；其抛出的异常会被忽略。对所有 WebView 生效；
         *      null（默认）不上报。
         */
        @JvmStatic
        @Volatile
        var ajaxHookEventHandler: ((String, Map<String, Any>) -> Unit)? = null
    }
}

/**
 * [EN] This configuration with the Ajax hook on or off; the origin rules, scoping and connection factory stay as they are.
 * [CN] 仅改变 Ajax hook 开关的配置副本；来源规则、来源限定与连接工厂保持不变。
 */
fun CYLJSBridgeConfig.withAjaxHook(enabled: Boolean): CYLJSBridgeConfig =
    CYLJSBridgeConfig(allowedOriginRules, requiresOriginScoping, enabled, ajaxConnectionFactory, ajaxMaxResponseBytes, ajaxSameSiteHosts)

/**
 * [EN] The JSBridge engine of one WebView: injects the bridge script, receives the page's messages, owns the modules.
 *      The same pages as on iOS run on it: `window.CYLJSBridge`, event `CYLJSBridgeReady`.
 * [CN] 一个 WebView 的 JSBridge 引擎：注入桥接脚本、接收页面消息、管理模块。与 iOS 运行相同的页面。
 */
class CYLJSBridgeEngine private constructor(val webView: WebView, val config: CYLJSBridgeConfig) {
    val moduleRegister = CYLJSBridgeModuleRegister()

    /**
     * [EN] True after the first message of the page that is shown; false again when the next page starts to load.
     * [CN] 收到当前页面的第一条消息后为 true；下一个页面开始加载时重新变为 false。
     */
    var isBridgeReady = false
        private set

    /**
     * [EN] Called once per page, with the page's first message (every platform of this library: once per page).
     * [CN] 每个页面调用一次：收到该页面第一条消息时（本库各平台一致：每个页面一次）。
     */
    var bridgeReadyCallback: ((CYLJSBridgeEngine) -> Unit)? = null

    /** [EN] Called when a page starts to load, after [isBridgeReady] became false. [CN] 页面开始加载时调用，此时 [isBridgeReady] 已变为 false。 */
    var pageStartedCallback: ((CYLJSBridgeEngine) -> Unit)? = null

    /**
     * [EN] False when [CYLJSBridgeConfig.requiresOriginScoping] is set and this WebView cannot limit the bridge to the
     *      origin rules: then no page gets the bridge.
     * [CN] 设置了 [CYLJSBridgeConfig.requiresOriginScoping] 而该 WebView 无法按来源规则限制桥时为 false：此时任何页面都得不到桥。
     */
    val isInstalled: Boolean

    /**
     * [EN] True when the bridge is limited to [CYLJSBridgeConfig.allowedOriginRules] and injected before the page's scripts.
     *      False on a WebView without the two features: then the script is evaluated in [onPageStarted] (main frame only,
     *      possibly after the page's first scripts) and every frame can post messages.
     *      There is also no origin of the calling frame then, so the Ajax hook stays off ([isAjaxHookEnabled] is false) and the
     *      page uses the WebView's own `XMLHttpRequest` with the browser's rules; only the app's transport is lost.
     * [CN] 为 true 时，桥受来源规则限制，并在页面脚本之前注入。WebView 不支持这两项特性时为 false：脚本在 [onPageStarted] 中执行
     *      （仅主 frame，可能晚于页面最早的脚本），且所有 frame 都可以发消息。此时也拿不到调用 frame 的源，因此 Ajax hook 保持关闭（[isAjaxHookEnabled] 为 false），页面使用 WebView 自身的 `XMLHttpRequest`
     *      与浏览器规则；仅失去 App 的传输层。
     */
    val isOriginScoped: Boolean

    private val mainHandler = Handler(Looper.getMainLooper())
    // [EN] The main frame's address from the last page start; never `WebView.url`, which names a page that is still
    //      loading. Null: unknown. [CN] 最近一次页面开始时主 frame 的地址；绝不用 `WebView.url`（它指向仍在加载的页面）。null：未知。
    private var pageAddress: String? = null
    // [EN] One sender per reply proxy, which androidx keeps for a frame's document. [CN] 每个 reply proxy（androidx 按 frame 文档保持）一个发送器。
    private val replies = java.util.IdentityHashMap<JavaScriptReplyProxy, (String) -> Unit>()

    private fun replyTo(proxy: JavaScriptReplyProxy): (String) -> Unit =
        replies.getOrPut(proxy) { { answer -> mainExecutor.execute { proxy.postMessage(answer) } } }
    // [EN] The switch to the main thread of the whole engine: on the main thread the work runs at once (inside the
    //      call, so the order of two calls is kept), on any other thread it is posted to the main looper.
    // [CN] 整个引擎切换到主线程的方式：已在主线程时立即执行（在调用之内完成，两次调用的顺序不变）；在其他线程时投递到主线程 Looper。
    internal val mainExecutor = Executor { command ->
        if (Looper.myLooper() == Looper.getMainLooper()) command.run() else mainHandler.post(command)
    }
    private val dispatcher = CYLJSBridgeMessageDispatcher(moduleRegister, mainExecutor) { script ->
        mainExecutor.execute { webView.evaluateJavascript(script, null) }
    }
    private fun readScript(ajaxHook: Boolean): String {
        val script = webView.context.assets.open(if (ajaxHook) "cylwebview/CYLJSBridgeAjaxHook.js" else "cylwebview/CYLJSBridge.js")
            .bufferedReader().use { it.readText() }
        if (!ajaxHook) return script
        return cylAjaxPageRulesScript(CYLJSBridgeConfig.ajaxHookIncludedPageRules, CYLJSBridgeConfig.ajaxHookExcludedPageRules) + script
    }

    // [EN] The page rules changed: the script of the next page carries the new ones. [CN] 页面规则已改变：下一个页面的脚本带新规则。
    private fun reinstallScript() {
        bridgeScript = readScript(isAjaxHookEnabled)
        if (isOriginScoped && WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)) {
            bridgeScriptHandler?.remove()
            bridgeScriptHandler = WebViewCompat.addDocumentStartJavaScript(webView, bridgeScript, config.allowedOriginRules)
        }
    }

    private var bridgeScript: String = readScript(cylAjaxHookAllowed(config.enableAjaxHook, supportsOriginScoping()))

    // [EN] The document-start script that is installed now; removed when the other script takes its place.
    // [CN] 当前安装的文档开始脚本；换成另一份脚本时移除。
    private var bridgeScriptHandler: ScriptHandler? = null

    // [EN] The native `ajax` module; null while the Ajax hook is off. [CN] 原生 `ajax` 模块；Ajax hook 关闭期间为 null。
    private var ajaxModule: CYLJSBridgeModuleXMLHttpRequestDispatcher? = null

    /**
     * [EN] [CYLJSBridgeConfig.ajaxMaxResponseBytes] of this engine; can be changed while the app runs, on the main thread.
     * [CN] 本引擎的 [CYLJSBridgeConfig.ajaxMaxResponseBytes]；可在运行期间于主线程修改。
     */
    var ajaxMaxResponseBytes: Long = config.ajaxMaxResponseBytes
        set(value) {
            field = value
            ajaxModule?.let { applyAjaxSettings(it) }
        }

    /**
     * [EN] [CYLJSBridgeConfig.ajaxSameSiteHosts] of this engine; can be changed while the app runs, on the main thread.
     * [CN] 本引擎的 [CYLJSBridgeConfig.ajaxSameSiteHosts]；可在运行期间于主线程修改。
     */
    var ajaxSameSiteHosts: Set<String> = config.ajaxSameSiteHosts
        set(value) {
            field = value
            ajaxModule?.let { applyAjaxSettings(it) }
        }

    private fun applyAjaxSettings(module: CYLJSBridgeModuleXMLHttpRequestDispatcher) {
        module.maxResponseBytes = if (ajaxMaxResponseBytes > 0) ajaxMaxResponseBytes else Runtime.getRuntime().maxMemory() / 16
        module.sameSiteHosts = ajaxSameSiteHosts
    }

    private fun makeAjaxModule() = CYLJSBridgeModuleXMLHttpRequestDispatcher(
        { script -> mainExecutor.execute { webView.evaluateJavascript(script, null) } },
        CYLJSBridgeWebKitCookieStore(),
        { text -> android.util.Base64.decode(text, android.util.Base64.DEFAULT) },
        connectionFactory = config.ajaxConnectionFactory,
        eventExecutor = mainExecutor,
        pageAddress = { pageAddress },
    ).also { applyAjaxSettings(it) }

    /**
     * [EN] Whether the page's `XMLHttpRequest` and `fetch` are sent by native code (the module `ajax`). Starts as
     *      [CYLJSBridgeConfig.enableAjaxHook] and can be changed while the app runs, on the main thread. A change holds
     *      from the next page that is loaded (also a reload): the page that is shown keeps the script it was loaded
     *      with. Turning it off ends the requests native code is sending for the page and removes the module, so a
     *      page still shown with the hook script gets no answer for a new request; reload it.
     * [CN] 页面的 `XMLHttpRequest` 与 `fetch` 是否由原生代码（`ajax` 模块）发送。初始值为 [CYLJSBridgeConfig.enableAjaxHook]，
     *      可在运行期间于主线程修改。修改自下一个加载的页面（包括刷新）起生效：当前显示的页面保留其加载时的脚本。
     *      关闭时会结束原生正在为该页面发送的请求并移除模块，因此仍带着 hook 脚本显示的页面发出新请求将得不到应答；请刷新页面。
     *      [EN] Keepalive requests of pages that were already left are not ended.
     *      [CN] 已离开页面的 keepalive 请求不会被结束。
     */
    var isAjaxHookEnabled: Boolean = cylAjaxHookAllowed(config.enableAjaxHook, supportsOriginScoping())
        set(value) {
            check(Looper.myLooper() == Looper.getMainLooper()) { "isAjaxHookEnabled is set on the main thread only" }
            val on = cylAjaxHookAllowed(value, isOriginScoped)
            if (value && !on) Log.w(TAG, "the Ajax hook stays off: this WebView does not report the calling frame")
            if (field == on) return
            field = on
            ajaxModule?.cancelAll()
            if (on) {
                ajaxModule = makeAjaxModule().also { moduleRegister.registerModule(it) }
            } else {
                ajaxModule?.let { moduleRegister.unregisterModule(it.moduleName) }
                ajaxModule = null
            }
            reinstallScript()
        }

    init {
        if (isAjaxHookEnabled) ajaxModule = makeAjaxModule().also { moduleRegister.registerModule(it) }
        dispatcher.onFirstMessage = {
            isBridgeReady = true
            bridgeReadyCallback?.invoke(this)
        }
        @SuppressLint("SetJavaScriptEnabled")
        webView.settings.javaScriptEnabled = true
        isOriginScoped = supportsOriginScoping()
        isInstalled = isOriginScoped || !config.requiresOriginScoping
        if (!isInstalled) Log.e(TAG, "the bridge is not installed: this WebView cannot limit it to allowedOriginRules (requiresOriginScoping)")
        if (isOriginScoped) {
            WebViewCompat.addWebMessageListener(webView, NATIVE_OBJECT_NAME, config.allowedOriginRules) { _, message, sourceOrigin, isMainFrame, replyProxy ->
                message.data?.let {
                    // [EN] The proxy answers the frame that posted, as often as needed. [CN] proxy 应答发消息的 frame，可多次使用。
                    dispatcher.dispatchMessageFromJS(it, cylCallerAddress(sourceOrigin.toString(), isMainFrame, pageAddress), replyTo(replyProxy))
                }
            }
            bridgeScriptHandler = WebViewCompat.addDocumentStartJavaScript(webView, bridgeScript, config.allowedOriginRules)
        } else if (isInstalled) {
            // [EN] addJavascriptInterface gives the object to every frame of every origin. [CN] addJavascriptInterface 会把对象开放给所有来源的所有 frame。
            if (!config.allowedOriginRules.contains("*")) {
                Log.w(TAG, "this WebView cannot limit the bridge to allowedOriginRules: every frame can post messages (CYLJSBridgeConfig.requiresOriginScoping refuses that)")
            }
            @SuppressLint("JavascriptInterface", "AddJavascriptInterface")
            webView.addJavascriptInterface(object {
                @JavascriptInterface
                fun postMessage(message: String) {
                    mainHandler.post { dispatcher.dispatchFromUnknownFrame(message, pageAddress ?: "null") }
                }
            }, NATIVE_OBJECT_NAME)
        }
        webView.setTag(R.id.cyl_jsbridge_engine, this)
        engines.add(this)
    }

    /** [EN] Sends an event to the page. [CN] 向页面发送事件。 */
    fun dispatchEvent(eventName: String, data: JSONObject? = null) = dispatcher.dispatchEvent(eventName, data)

    /** [EN] Calls a module method from native code. [CN] 从原生代码调用模块方法。 */
    fun dispatchCall(module: String, method: String, data: JSONObject?, callback: CYLJSBridgeResponseCallback?) =
        dispatcher.dispatchCall(module, method, data, callback)

    /**
     * [EN] For a custom `WebViewClient`: call it from `onPageStarted`. [CYLWebViewClient] does. The next message is the
     *      first one of the new page, so [bridgeReadyCallback] runs again.
     * [CN] 自定义 `WebViewClient` 时，在 `onPageStarted` 中调用。[CYLWebViewClient] 已调用。之后的第一条消息属于新页面，
     *      因此 [bridgeReadyCallback] 会再次执行。
     */
    @Deprecated("The address of the page is then unknown.", ReplaceWith("onPageStarted(url)"))
    fun onPageStarted() {
        if (isAjaxHookEnabled && !warnedAboutPageAddress) {
            warnedAboutPageAddress = true
            Log.w(TAG, "onPageStarted() without the url: Ajax from file: pages counts as an opaque origin. Call onPageStarted(url).")
        }
        onPageStarted(null)
    }

    private var warnedAboutPageAddress = false

    /**
     * [EN] As [onPageStarted], with the `url` of `WebViewClient.onPageStarted`: the engine takes it as the main frame's
     *      address. Without it the address is unknown, so a `file:` page whose origin the WebView does not report counts
     *      as an opaque origin.
     * [CN] 同 [onPageStarted]，并传入 `WebViewClient.onPageStarted` 的 `url`：引擎把它作为主 frame 的地址。不传时地址未知，
     *      WebView 未报告源的 `file:` 页面按不透明源处理。
     */
    fun onPageStarted(url: String?) {
        pageAddress = url
        replies.clear()
        isBridgeReady = false
        ajaxModule?.cancelForNewPage()
        dispatcher.pageStarted()
        pageStartedCallback?.invoke(this)
        injectOnOldWebView()
    }

    /**
     * [EN] For a custom `WebViewClient`: call it from `onPageFinished`. [CYLWebViewClient] does. On a WebView without
     *      document-start scripts, `evaluateJavascript` in `onPageStarted` can still reach the previous document; this
     *      second try gives the new page the bridge in any case, late. It does nothing where the bridge is there.
     * [CN] 自定义 `WebViewClient` 时，在 `onPageFinished` 中调用。[CYLWebViewClient] 已调用。在不支持文档开始脚本的 WebView 上，
     *      `onPageStarted` 中的 `evaluateJavascript` 可能仍作用于上一个文档；这里的第二次注入保证新页面最终得到桥（较晚）。桥已存在时不做任何事。
     */
    fun onPageFinished() = injectOnOldWebView()

    /**
     * [EN] Releases what the engine keeps for the page that goes away: the callbacks of its calls that are not answered
     *      yet (their late answers are dropped instead of reaching the next page). Call it when the page is left
     *      (navigation, reload) and before the web view is destroyed. [CYLWebViewContainer] does, as a cleanup of the page
     *      registered with CYLDeallocBlockExecutor; the engine itself has no dependency on that library.
     * [CN] 释放引擎为即将离开的页面保留的内容：其尚未应答的调用回调（迟到的应答会被丢弃，不会到达下一个页面）。在离开页面
     *      （导航、刷新）时以及销毁 WebView 之前调用。[CYLWebViewContainer] 已调用：它把这一步作为页面的清理动作注册到
     *      CYLDeallocBlockExecutor；引擎自身不依赖该库。
     */
    fun releasePageResources() = dispatcher.releasePageCallbacks()

    private fun injectOnOldWebView() {
        if (isOriginScoped || !isInstalled) return
        webView.evaluateJavascript("if(!window.CYLJSBridge){$bridgeScript\n}", null)
    }

    /**
     * [EN] For a custom `WebChromeClient`: call it from `onJsPrompt`, with the `url` that method gets, and return true
     *      when it does. It answers the sync calls of the page (`window.CYLJSBridge.syncCall`). A sync call from a frame
     *      whose URL does not match [CYLJSBridgeConfig.allowedOriginRules] runs no module: its prompt is cancelled, so
     *      the page gets null. [CYLWebChromeClient] does.
     * [EN] The `url` is the one that `WebChromeClient.onJsPrompt` receives. The Android documentation calls it "the url of the
     *      page requesting the dialog"; Chromium is expected to pass the requesting frame's URL (not verified), so a cross-origin iframe on
     *      an allowed page is refused. Seen on the API 37 emulator (WebView 145) with `scripts/origin-test-server.js`: the prompt of a cross-origin iframe arrives with the URL of the iframe and is refused (docs/CrossPlatform.md, log).
     * [CN] `url` 即 `WebChromeClient.onJsPrompt` 收到的参数。Android 文档称其为“请求弹窗的页面的 url”；Chromium 预期传入发起请求的 frame（未验证）的 URL；旧文本：frame
     *      最后提交的 URL，因此允许页面中的跨域 iframe 会被拒绝。已在 API 37 模拟器（WebView 145）上用 `scripts/origin-test-server.js` 确认：跨域 iframe 的 prompt 带着 iframe 自身的 URL 到达并被拒绝（docs/CrossPlatform.md，记录）。
     * [CN] 自定义 `WebChromeClient` 时，在 `onJsPrompt` 中调用（传入该方法收到的 `url`），返回 true 时直接返回 true。用于应答页面的同步调用。
     *      URL 不符合 [CYLJSBridgeConfig.allowedOriginRules] 的 frame 发起的同步调用不会执行任何模块：其 prompt 被取消，页面得到 null。
     */
    fun handleJsPrompt(url: String?, message: String?, defaultValue: String?, result: JsPromptResult): Boolean {
        if (message != SYNC_CALL_PROMPT) return false
        if (!isInstalled || !CYLJSBridgeOriginRules.matches(config.allowedOriginRules, url)) {
            Log.w(TAG, "sync call refused: the frame's URL is not in allowedOriginRules")
            result.cancel()
            return true
        }
        // [EN] A module with a `syncCallExecutor` (the `ajax` module) runs there; the page keeps waiting in its prompt
        //      while the main thread is free, and the answer is confirmed on the main thread.
        // [CN] 带 `syncCallExecutor` 的模块（`ajax` 模块）在该线程执行；页面仍在 prompt 中等待，主线程保持空闲，应答在主线程确认。
        val executor = dispatcher.syncCallExecutor(defaultValue)
        if (executor != null) {
            executor.execute {
                val answer = try { dispatcher.handleSyncCall(defaultValue, url ?: "null") } catch (e: Throwable) { null }
                mainHandler.post { result.confirm(answer ?: "") }
            }
            return true
        }
        result.confirm(dispatcher.handleSyncCall(defaultValue, url ?: "null") ?: "")
        return true
    }

    companion object {
        // [EN] The engines that are alive (weak; main thread only). [CN] 仍存活的引擎（弱引用；仅主线程）。
        private val engines: MutableSet<CYLJSBridgeEngine> = java.util.Collections.newSetFromMap(java.util.WeakHashMap())

        // [EN] Before the value is written. Without an engine there is nothing to reach, so any thread may set the rules. [CN] 在写入值之前检查。没有引擎时无需通知，任何线程都可设置。
        internal fun checkPageRulesThread() {
            if (engines.isEmpty()) return
            check(Looper.myLooper() == Looper.getMainLooper()) { "the Ajax hook page rules are set on the main thread only" }
        }

        internal fun pageRulesChanged() {
            if (engines.isEmpty()) return
            // [EN] A destroyed web view that is not collected yet takes no script. [CN] 已销毁但尚未回收的 WebView 不接受脚本。
            engines.forEach { engine -> runCatching { engine.ajaxModule?.pageRulesChanged(); engine.reinstallScript() }.onFailure { Log.w("CYLJSBridge", "the page rules did not reach a web view", it) } }
        }

        private const val NATIVE_OBJECT_NAME = "CYLJSBridgeNative"
        private fun supportsOriginScoping(): Boolean =
            WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT) &&
                WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)

        private const val SYNC_CALL_PROMPT = "CYLJSBridge"
        private const val TAG = "CYLJSBridge"

        /** [EN] Creates the engine of a WebView. Call it before the first page is loaded. [CN] 为 WebView 创建引擎。须在加载第一个页面之前调用。 */
        @JvmStatic
        @JvmOverloads
        fun bridgeForWebView(webView: WebView, config: CYLJSBridgeConfig = CYLJSBridgeConfig()): CYLJSBridgeEngine =
            CYLJSBridgeEngine(webView, config)

        /** [EN] The engine created for this WebView, if any. [CN] 该 WebView 已创建的引擎（如有）。 */
        @JvmStatic
        fun engineOf(webView: WebView): CYLJSBridgeEngine? = webView.getTag(R.id.cyl_jsbridge_engine) as? CYLJSBridgeEngine
    }
}
