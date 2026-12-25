package com.cylwebview

import android.content.Context
import android.util.TypedValue
import android.view.ContextThemeWrapper
import android.view.View
import android.widget.FrameLayout
import com.cyl.refresh.layout.CYLRefreshLayout
import com.cyl.search.CYLSearchBarView
import com.cyl.search.CYLSearchURLCompletion
import com.cyl.webview.CYLGivenHtmlPage
import com.cyl.webview.CYLJSBridgeEngine
import com.cyl.webview.CYLJSBridgeMessageDispatcher
import com.cyl.webview.CYLJSBridgeMethod
import com.cyl.webview.CYLJSBridgeModule
import com.cyl.webview.CYLJSBridgeResponseCallback
import com.cyl.webview.CYLWebView
import com.cyl.webview.CYLWebViewContainer
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.ReadableMap
import com.facebook.react.bridge.UiThreadUtil
import com.facebook.react.bridge.WritableMap
import com.facebook.react.uimanager.ThemedReactContext
import com.facebook.react.uimanager.UIManagerHelper
import com.facebook.react.uimanager.events.Event
import org.json.JSONObject
import java.util.concurrent.Executor

/**
 * [EN] The Fabric view of `cyl-web-view-controller-react-native` on Android: the core's container ([CYLWebViewContainer]:
 *      its [CYLWebView] with the address field, the progress HUD, the error page, pull to refresh and the page lifecycle
 *      of docs/instructions/lifecycle.md) with React Native events. The core routes every message of the page; the
 *      modules registered in JavaScript appear in its register as [CylwebviewJSModule], whose methods forward the call
 *      to JavaScript (`onBridgeMessage`).
 * [CN] `cyl-web-view-controller-react-native` 在 Android 上的 Fabric 视图：核心的容器（[CYLWebViewContainer]：[CYLWebView] 加上
 *      docs/instructions/lifecycle.md 规定的地址栏、进度 HUD、错误页、下拉刷新与页面生命周期）加上 React Native 事件。页面的所有消息
 *      仍由核心分发；JavaScript 中注册的模块以 [CylwebviewJSModule] 出现在核心的注册表中，其方法把调用转发给 JavaScript（`onBridgeMessage`）。
 */
class CylwebviewView(private val reactContext: ThemedReactContext) : FrameLayout(reactContext) {
  // [EN] The container of this view: its hooks become the events `onAddressChange` and `onLoadStateChange`.
  // [CN] 本视图的容器：其钩子即事件 `onAddressChange` 与 `onLoadStateChange`。
  private inner class Container(context: Context) : CYLWebViewContainer(context) {
    override fun createBridgeConfig() = CYLWebViewHost.config

    // [EN] `CYLWebViewHost.usesWebViewPool`: the web view comes from the core's `CYLWebViewPool`. [CN] `CYLWebViewHost.usesWebViewPool`：WebView 取自核心的 `CYLWebViewPool`。
    override val usesWebViewPool: Boolean get() = CYLWebViewHost.usesWebViewPool

    // [EN] `CYLWebViewHost.usesPrerenderedPages`: a prerendered page is shown instead of loaded again. [CN] `CYLWebViewHost.usesPrerenderedPages`：直接显示预渲染好的页面，不再加载。
    override val usesPrerenderedPages: Boolean get() = CYLWebViewHost.usesPrerenderedPages

    // [EN] Called for the first web view and for each one the container makes after the render process of the last one
    //      was lost: everything this view puts on a web view is put on the new one, so the page that comes back finds
    //      its modules again.
    // [CN] 首个 WebView 以及上一个 WebView 的渲染进程丢失后容器新建的每个 WebView 都会调用：本视图放在 WebView 上的全部内容
    //      都会放到新的 WebView 上，因此恢复后的页面仍能找到它的模块。
    override fun onWebViewCreated(webView: CYLWebView) {
      givenHtml.newHistory()
      CYLWebViewHost.liveWebViews.add(webView)
      // [EN] React Native's views do not have the activity as their context: the file chooser asks here.
      // [CN] React Native 视图的 context 不是 Activity：文件选择器从这里取得。
      webView.activityProvider = { reactContext.currentActivity }
      CYLWebViewHost.onWebViewCreated?.invoke(webView)
      wire(webView)
    }

    // [EN] The container loads the last address again. A page given as HTML text has no address to load: it is given again.
    // [CN] 容器会重新加载最后的地址。以 HTML 文本给出的页面没有可加载的地址：这里重新给出。
    override fun showPageAfterRenderProcessLoss(address: String?, again: Boolean) {
      // [EN] Another page may have been opened from the HTML: then that one is loaded. [CN] 可能已从该 HTML 打开了别的页面：此时加载那个页面。
      if (!givenHtml.isShown) return super.showPageAfterRenderProcessLoss(address, again)
      // [EN] A page that ends its process every time is not given again without end. [CN] 每次都使进程退出的页面不再无休止地重新给出。
      if (again) {
        onPageLoadFailed(loadedSource?.getOrNull(2) ?: "about:blank", "The page ended its process again")
        retryGivesHtml = true
      } else {
        loadedSource = null
        loadSourceIfChanged()
      }
    }

    // [EN] Whether the HTML given by [loadHtml] is the page that is shown: not after another page commits, again after Back to it. [CN] [loadHtml] 给出的 HTML 是否为当前显示的页面：别的页面提交后不是，后退回到它后又是。
    private val givenHtml = CYLGivenHtmlPage()

    // [EN] The address of the latest failed load: WebView may commit its own error document for it. [CN] 最近一次加载失败的地址：WebView 可能为它提交自己的错误文档。
    private var lastFailedUrl: String? = null

    override fun onHistoryCommitted(url: String) {
      val history = webView.copyBackForwardList()
      givenHtml.committed(url, lastFailedUrl, history.currentIndex, history.size)
    }

    // [EN] The error page over a page given as HTML: its Retry gives the HTML again. [CN] 盖在 HTML 页面上的错误页：其“重试”重新给出 HTML。
    private var retryGivesHtml = false

    override fun onRetryLoad() {
      if (!retryGivesHtml) return super.onRetryLoad()
      loadedSource = null
      loadSourceIfChanged()
    }

    override fun onNewNavigation() {
      super.onNewNavigation()
      givenHtml.newNavigation()
    }

    // [EN] A load that goes to the web view directly is a new navigation too. [CN] 直接交给 WebView 的加载也是一次新的导航。
    fun loadDirectly(url: String) {
      onNewNavigation()
      webView.loadUrl(url)
    }

    fun loadHtml(html: String, baseUrl: String?) {
      willLoad()
      givenHtml.given(baseUrl)
      webView.loadDataWithBaseURL(baseUrl, html, "text/html", "UTF-8", null)
    }

    // [EN] The prop `addressBarEditable` (CYLSearchBarViewDelegate): false makes the field a button that reports its tap.
    // [CN] 属性 `addressBarEditable`（CYLSearchBarViewDelegate）：为 false 时地址栏是一个上报点击的按钮。
    override fun searchBarViewShouldBeginEditing(searchBarView: CYLSearchBarView): Boolean = addressBarEditable

    override fun searchBarViewDidTapWhileNotEditable(searchBarView: CYLSearchBarView) {
      dispatch(AddressBarPressEvent(surfaceId(), id))
    }

    override fun onAddressChanged(url: String?) {
      super.onAddressChanged(url)
      dispatch(AddressChangeEvent(surfaceId(), id, url.orEmpty()))
    }

    override fun onHistoryChanged(canGoBack: Boolean, canGoForward: Boolean) {
      dispatch(HistoryChangeEvent(surfaceId(), id, canGoBack = canGoBack, canGoForward = canGoForward))
    }

    override fun onPageStarted(url: String?) {
      super.onPageStarted(url)
      retryGivesHtml = false
      lastFailedUrl = null
      givenHtml.pageStarted(url)
      sendLoadState("started", url = url)
    }

    override fun onLoadProgressShown(progress: Int) {
      super.onLoadProgressShown(progress)
      sendLoadState("progress", progress = progress)
    }

    override fun onPageFinished(url: String?) {
      super.onPageFinished(url)
      givenHtml.ended()
      sendLoadState("finished", url = url)
    }

    override fun onPageLoadFailed(url: String?, description: String?) {
      retryGivesHtml = false
      lastFailedUrl = url
      super.onPageLoadFailed(url, description)
      sendLoadState("failed", url = url, description = description)
    }

    private fun sendLoadState(state: String, url: String? = null, progress: Int = 0, description: String? = null) {
      dispatch(LoadStateChangeEvent(surfaceId(), id, state, url.orEmpty(), progress, description.orEmpty()))
    }
  }

  private val container = Container(appCompatContext(reactContext))

  /** [EN] The core's web view inside the container. [CN] 容器中的核心 WebView。 */
  val webView: CYLWebView get() = container.webView
  private val engine: CYLJSBridgeEngine get() = webView.engine

  // [EN] The callbacks of the calls forwarded to JavaScript, by the token sent with them. [CN] 已转发给 JavaScript 的调用的回调，按随调用发出的令牌索引。
  private val pendingCallbacks = HashMap<String, CYLJSBridgeResponseCallback>()
  private val answerTimeouts = HashMap<String, Runnable>()
  private var lastCallbackId = 0
  private var jsModuleNames = emptySet<String>()
  private var moduleMethodNames = emptyList<String>()
  private var refreshEnabled = true
  private var ajaxSameSiteHosts = emptySet<String>()
  private var ajaxMaxResponseBytes = 0L
  private var source: List<String?>? = null
  private var loadedSource: List<String?>? = null

  init {
    addView(container.createView(), LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT))
  }

  private fun wire(webView: CYLWebView) {
    val engine = webView.engine
    val hostCallback = engine.bridgeReadyCallback
    engine.bridgeReadyCallback = {
      hostCallback?.invoke(it)
      dispatch(BridgeReadyEvent(surfaceId(), id))
    }
    // [EN] The page that asked is gone: its callbacks would answer nobody and would stay here for ever.
    // [CN] 发起调用的页面已不存在：它的回调无人接收，留着只会一直占用内存。
    val hostPageStarted = engine.pageStartedCallback
    engine.pageStartedCallback = {
      hostPageStarted?.invoke(it)
      clearPending()
    }
    // [EN] A new web view after a lost render process: the JavaScript modules and the refresh setting of the old one.
    // [CN] 渲染进程丢失后的新 WebView：补上旧 WebView 的 JavaScript 模块与下拉刷新设置。
    clearPending()
    registerModuleMethods(engine, moduleMethodNames)
    applyAjaxSettings(engine)
    (webView.parent as? CYLRefreshLayout)?.setEnableRefresh(refreshEnabled)
  }

  /** [EN] The prop `source`: `{uri, html, baseUrl}`. Loaded by [loadSourceIfChanged]. [CN] 属性 `source`；由 [loadSourceIfChanged] 加载。 */
  fun applySource(value: ReadableMap?) {
    source = value?.let { map -> listOf("uri", "html", "baseUrl").map { key -> if (map.hasKey(key)) map.getString(key) else null } }
  }

  /** [EN] Called after every props update, so the modules are registered before the page loads. [CN] 每次属性更新之后调用，保证模块先于页面加载完成注册。 */
  fun loadSourceIfChanged() {
    val value = source
    if (value == loadedSource) return
    loadedSource = value
    val (uri, html, baseUrl) = value ?: return
    if (html != null) {
      container.loadHtml(html, baseUrl)
    } else if (!uri.isNullOrEmpty()) {
      container.loadPage(uri)
    }
  }

  /** [EN] The command `loadUrl`. [CN] 命令 `loadUrl`。 */
  fun loadUrl(url: String) = container.loadPage(url)

  // [EN] The commands of the same names. [CN] 同名命令。
  fun goBack() {
    container.goBack()
  }

  fun reload() {
    container.reload()
  }

  fun stopLoading() {
    container.stopLoading()
  }

  /** [EN] The prop `keepsServerErrorPage`, kept by the container. [CN] 属性 `keepsServerErrorPage`，由容器保存。 */
  var keepsServerErrorPage: Boolean
    get() = container.keepsServerErrorPage
    set(value) {
      container.keepsServerErrorPage = value
    }

  /** [EN] The prop `addressBarEditable`. [CN] 属性 `addressBarEditable`。 */
  var addressBarEditable = true

  /**
   * [EN] The command `loadAddress`: the same path as Go in the address field (scheme completion, the field's text, the load).
   *      Without a field the text is completed and loaded.
   * [CN] 命令 `loadAddress`：与在地址栏中按“前往”相同的路径（补全协议、更新地址栏文本、加载）。没有地址栏时补全后直接加载。
   */
  fun loadAddress(text: String) {
    val addressBar = container.addressBar
    if (addressBar == null) {
      container.loadDirectly(CYLSearchURLCompletion.completedURL(text))
      return
    }
    addressBar.text = text
    container.searchBarViewSearchButtonClicked(addressBar)
  }

  /**
   * [EN] The prop `addressBarVisible`. The field sits in a toolbar of its own at the top of the container
   *      (`CYLWebViewContainer.embedAddressBar`): hiding the toolbar gives its height to the page.
   * [CN] 属性 `addressBarVisible`。地址栏位于容器顶部它自己的工具栏中（`CYLWebViewContainer.embedAddressBar`）：隐藏该工具栏后其高度归网页。
   */
  fun applyAddressBarVisible(visible: Boolean) {
    (container.addressBar?.parent as? View)?.visibility = if (visible) View.VISIBLE else View.GONE
  }

  /** [EN] The prop `ajaxSameSiteHosts`. [CN] 属性 `ajaxSameSiteHosts`。 */
  fun applyAjaxSameSiteHosts(hosts: Set<String>) {
    ajaxSameSiteHosts = hosts
    applyAjaxSettings(engine)
  }

  /** [EN] The prop `ajaxMaxResponseBytes`. [CN] 属性 `ajaxMaxResponseBytes`。 */
  fun applyAjaxMaxResponseBytes(bytes: Long) {
    ajaxMaxResponseBytes = bytes
    applyAjaxSettings(engine)
  }

  // [EN] A prop that is not set keeps the host's value; applied to every web view, so a pooled one carries nothing over.
  // [CN] 未设置的属性沿用宿主的值；对每个 WebView 都应用，复用池中的 WebView 不会带着上一个组件的值。
  private fun applyAjaxSettings(engine: CYLJSBridgeEngine) {
    engine.ajaxSameSiteHosts = ajaxSameSiteHosts.ifEmpty { CYLWebViewHost.config.ajaxSameSiteHosts }
    engine.ajaxMaxResponseBytes = if (ajaxMaxResponseBytes > 0) ajaxMaxResponseBytes else CYLWebViewHost.config.ajaxMaxResponseBytes
  }

  /**
   * [EN] The prop `refreshEnabled`: `CYLSearchView.setRefreshHandler` (called by the container) put the web view into a `CYLRefreshLayout`.
   * [CN] 属性 `refreshEnabled`：容器调用的 `CYLSearchView.setRefreshHandler` 已把 WebView 放入 `CYLRefreshLayout`。
   */
  fun applyRefreshEnabled(enabled: Boolean) {
    refreshEnabled = enabled
    (webView.parent as? CYLRefreshLayout)?.setEnableRefresh(enabled)
  }

  // [EN] React Native lays out its own views only, and a requestLayout of a native child stops here: the container's
  //      views (the toolbar, the HUD, the error page, the refresh header) are measured and laid out whenever one asks
  //      (CollectionViewClassifyMenu's React Native view does the same for its native list).
  // [CN] React Native 只布局它自己的视图，原生子视图的 requestLayout 到这里为止：容器中的视图（工具栏、HUD、错误页、刷新头）
  //      一旦请求布局，就在此测量并布局（CollectionViewClassifyMenu 的 React Native 视图对其原生列表做法相同）。
  private val measureAndLayout = Runnable {
    measure(MeasureSpec.makeMeasureSpec(width, MeasureSpec.EXACTLY), MeasureSpec.makeMeasureSpec(height, MeasureSpec.EXACTLY))
    layout(left, top, right, bottom)
  }

  override fun requestLayout() {
    super.requestLayout()
    // [EN] The first call comes from the constructor of View, before this property exists. [CN] 第一次调用来自 View 的构造函数，此时该属性尚未初始化。
    @Suppress("SENSELESS_COMPARISON")
    if (measureAndLayout != null) post(measureAndLayout)
  }

  override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
    super.onSizeChanged(w, h, oldw, oldh)
    post(measureAndLayout)
  }

  /**
   * [EN] The prop `moduleMethods`: the methods of the JavaScript modules, each `"module.method"`. A module the host
   *      registered natively under the same name keeps its methods. The core has no way to remove a module, so a
   *      JavaScript module that is gone is replaced by one without JavaScript methods.
   * [CN] 属性 `moduleMethods`：JavaScript 模块的方法，每项为 `"module.method"`。宿主以同名注册的原生模块保留其方法。
   *      核心无法移除模块，因此不再存在的 JavaScript 模块会被替换为不含 JavaScript 方法的模块。
   */
  fun applyModuleMethods(names: List<String>) {
    moduleMethodNames = names
    registerModuleMethods(engine, names)
  }

  private fun registerModuleMethods(engine: CYLJSBridgeEngine, names: List<String>) {
    val methodsByModule = LinkedHashMap<String, MutableSet<String>>()
    for (name in names) {
      val dot = name.indexOf('.')
      if (dot <= 0 || dot == name.length - 1) continue
      methodsByModule.getOrPut(name.substring(0, dot)) { LinkedHashSet() }.add(name.substring(dot + 1))
    }
    val current = methodsByModule.keys.toSet()
    for (gone in jsModuleNames - current) methodsByModule[gone] = LinkedHashSet()
    jsModuleNames = current
    for ((moduleName, methods) in methodsByModule) {
      val registered = engine.moduleRegister.getModule(moduleName)
      val nativeModule = if (registered is CylwebviewJSModule) registered.nativeModule else registered
      engine.moduleRegister.registerModule(
        CylwebviewJSModule(moduleName, nativeModule, methods.associateWith { method -> forwardToJavaScript(moduleName, method) })
      )
    }
  }

  private fun forwardToJavaScript(moduleName: String, methodName: String) = CYLJSBridgeMethod { params, responseCallback ->
    val callbackId = responseCallback?.let { callback ->
      synchronized(pendingCallbacks) { "rn_${++lastCallbackId}".also { pendingCallbacks[it] = callback } }
    }
    // [EN] JavaScript may never answer (a method that keeps its callback, a reload of the JavaScript context): after
    //      [ANSWER_TIMEOUT_MS] the page is answered with the error "failed", so neither side waits for ever.
    // [CN] JavaScript 可能永远不应答（方法一直持有回调、JavaScript 上下文重载）：超过 [ANSWER_TIMEOUT_MS] 后以错误 "failed" 应答页面，双方都不会一直等待。
    if (callbackId != null) {
      val timeout = Runnable {
        synchronized(pendingCallbacks) { answerTimeouts.remove(callbackId); pendingCallbacks.remove(callbackId) }
          ?.invoke(CYLJSBridgeMessageDispatcher.errorData(CYLJSBridgeMessageDispatcher.ERROR_FAILED, "$moduleName.$methodName: no answer from JavaScript"))
      }
      synchronized(pendingCallbacks) { answerTimeouts[callbackId] = timeout }
      postDelayed(timeout, ANSWER_TIMEOUT_MS)
    }
    val message = JSONObject()
      .put("module", moduleName)
      .put("method", methodName)
      .put("data", params ?: JSONObject.NULL)
      .put("callbackId", callbackId ?: JSONObject.NULL)
      .toString()
    // [EN] A native module's `methodInvokeExecutor` may run this off the main thread. [CN] 原生模块的 `methodInvokeExecutor` 可能让这里在非主线程执行。
    UiThreadUtil.runOnUiThread { dispatch(BridgeMessageEvent(surfaceId(), id, message)) }
  }

  private fun clearPending() {
    synchronized(pendingCallbacks) {
      answerTimeouts.values.forEach { removeCallbacks(it) }
      answerTimeouts.clear()
      pendingCallbacks.clear()
    }
  }

  /** [EN] The command `respond`: the answer of JavaScript to a forwarded call. [CN] 命令 `respond`：JavaScript 对被转发调用的应答。 */
  fun respond(callbackId: String, dataJson: String?) {
    // [EN] JavaScript answered in time: the timeout runnable is removed, so a page that calls often leaves none in the queue. [CN] JavaScript 及时应答：移除超时任务，频繁调用的页面不会在消息队列中堆积任务。
    val callback = synchronized(pendingCallbacks) { answerTimeouts.remove(callbackId)?.let { removeCallbacks(it) }; pendingCallbacks.remove(callbackId) } ?: return
    callback.invoke(jsonObject(dataJson))
  }

  /** [EN] The command `dispatchEvent`. [CN] 命令 `dispatchEvent`。 */
  fun dispatchEventToPage(eventName: String, dataJson: String?) {
    engine.dispatchEvent(eventName, jsonObject(dataJson))
  }

  /** [EN] The view is dropped by React Native. [CN] 视图被 React Native 回收。 */
  fun drop() {
    clearPending()
    // [EN] A web view that goes back to the pool gets the host's values again. [CN] 归还复用池的 WebView 恢复宿主的值。
    ajaxSameSiteHosts = emptySet()
    ajaxMaxResponseBytes = 0
    applyAjaxSettings(engine)
    keepsServerErrorPage = false
    container.destroy()
  }

  // [EN] JSON text of an object; anything else ("null", an array) is null, as the core carries objects only. [CN] 对象的 JSON 文本；其他（"null"、数组）为 null，核心只传递对象。
  private fun jsonObject(text: String?): JSONObject? = text?.let { runCatching { JSONObject(it) }.getOrNull() }

  private fun surfaceId() = UIManagerHelper.getSurfaceId(this)

  companion object {
    /** [EN] How long a call forwarded to JavaScript may stay unanswered. [CN] 转发给 JavaScript 的调用最长可等待应答的时间。 */
    const val ANSWER_TIMEOUT_MS = 30_000L
  }

  private fun dispatch(event: Event<*>) {
    UIManagerHelper.getEventDispatcher(reactContext)?.dispatchEvent(event)
  }
}

/**
 * [EN] A module registered in JavaScript, as the core sees it. [nativeModule] is the module the host registered under
 *      the same name, if any: its methods win (they can answer sync calls), and its mapper and executor are kept.
 * [CN] 核心所见的 JavaScript 模块。[nativeModule] 是宿主以同名注册的模块（如有）：其方法优先（它们可以应答同步调用），其映射与执行线程保持不变。
 */
internal class CylwebviewJSModule(
  override val moduleName: String,
  val nativeModule: CYLJSBridgeModule?,
  javaScriptMethods: Map<String, CYLJSBridgeMethod>,
) : CYLJSBridgeModule {
  override val methods: Map<String, CYLJSBridgeMethod> = javaScriptMethods + (nativeModule?.methods ?: emptyMap())
  override val methodInvokeMapper: Map<String, String> get() = nativeModule?.methodInvokeMapper ?: emptyMap()
  override val methodInvokeExecutor: Executor? get() = nativeModule?.methodInvokeExecutor
}

class BridgeMessageEvent(surfaceId: Int, viewId: Int, private val message: String) : Event<BridgeMessageEvent>(surfaceId, viewId) {
  override fun getEventName() = "topBridgeMessage"

  // [EN] Every call must arrive: by default React Native keeps only the newest queued event of one name per view.
  // [CN] 每次调用都必须送达：React Native 默认对同一视图的同名排队事件只保留最新的一个。
  override fun canCoalesce() = false
  override fun getEventData(): WritableMap = Arguments.createMap().apply { putString("message", message) }
}

/** [EN] The event `onAddressBarPress`. [CN] 事件 `onAddressBarPress`。 */
class AddressBarPressEvent(surfaceId: Int, viewId: Int) : Event<AddressBarPressEvent>(surfaceId, viewId) {
  override fun getEventName() = "topAddressBarPress"
  override fun getEventData(): WritableMap = Arguments.createMap()
}

/** [EN] The event `onAddressChange`: `url` is "" when there is none. [CN] 事件 `onAddressChange`：没有地址时 `url` 为 ""。 */
class AddressChangeEvent(surfaceId: Int, viewId: Int, private val url: String) : Event<AddressChangeEvent>(surfaceId, viewId) {
  override fun getEventName() = "topAddressChange"
  override fun getEventData(): WritableMap = Arguments.createMap().apply { putString("url", url) }
}

/** [EN] The event `onHistoryChange`: whether there is a page to go back or forward to. [CN] 事件 `onHistoryChange`：能否后退与前进。 */
class HistoryChangeEvent(surfaceId: Int, viewId: Int, private val canGoBack: Boolean, private val canGoForward: Boolean) :
  Event<HistoryChangeEvent>(surfaceId, viewId) {
  override fun getEventName() = "topHistoryChange"
  override fun getEventData(): WritableMap = Arguments.createMap().apply {
    putBoolean("canGoBack", canGoBack)
    putBoolean("canGoForward", canGoForward)
  }
}

/**
 * [EN] The event `onLoadStateChange`: `state` is "started", "progress", "finished" or "failed"; a text that does not apply is "", `progress` is 0 to 100.
 * [CN] 事件 `onLoadStateChange`：`state` 为 "started"、"progress"、"finished" 或 "failed"；不适用的文本为 ""，`progress` 为 0 到 100。
 */
class LoadStateChangeEvent(
  surfaceId: Int,
  viewId: Int,
  private val state: String,
  private val url: String,
  private val progress: Int,
  private val description: String,
) : Event<LoadStateChangeEvent>(surfaceId, viewId) {
  override fun getEventName() = "topLoadStateChange"

  // [EN] Every step must arrive ("started" and "failed" are not replaced by a later "finished"). [CN] 每一步都必须送达（"started" 与 "failed" 不会被之后的 "finished" 取代）。
  override fun canCoalesce() = false
  override fun getEventData(): WritableMap = Arguments.createMap().apply {
    putString("state", state)
    putString("url", url)
    putInt("progress", progress)
    putString("description", description)
  }
}

// [EN] The container's address field, HUD and error page are AppCompat views: a host whose theme is not an AppCompat theme gets one (DayNight follows the system setting).
// [CN] 容器的地址栏、HUD 与错误页是 AppCompat 视图：宿主主题不是 AppCompat 主题时在此补上（DayNight 跟随系统设置）。
private fun appCompatContext(context: Context): Context =
  if (context.theme.resolveAttribute(androidx.appcompat.R.attr.colorPrimary, TypedValue(), true)) context
  else ContextThemeWrapper(context, androidx.appcompat.R.style.Theme_AppCompat_DayNight_NoActionBar)

class BridgeReadyEvent(surfaceId: Int, viewId: Int) : Event<BridgeReadyEvent>(surfaceId, viewId) {
  override fun getEventName() = "topBridgeReady"
  override fun getEventData(): WritableMap = Arguments.createMap()
}
