package com.cylwebview

import com.cyl.webview.CYLJSBridgeConfig
import com.cyl.webview.CYLWebView
import java.util.Collections
import java.util.WeakHashMap

/**
 * [EN] The hook of the host app. Set it before React Native creates the first web view, for example in
 *      `Application.onCreate`. A sync call of the page (`window.CYLJSBridge.syncCall`, through `window.prompt`) must be
 *      answered before `WebChromeClient.onJsPrompt` returns, and JavaScript modules answer through an asynchronous
 *      event, so only a module registered here can answer one.
 * [CN] 宿主 App 的钩子。须在 React Native 创建第一个 WebView 之前设置，例如在 `Application.onCreate` 中。页面的同步调用
 *      （`window.CYLJSBridge.syncCall`，经 `window.prompt`）必须在 `WebChromeClient.onJsPrompt` 返回之前应答，而 JavaScript 模块
 *      通过异步事件应答，因此只有在此注册的模块才能应答同步调用。
 */
object CYLWebViewHost {
  /** [EN] The engine settings of every web view created after it is set. [CN] 设置之后创建的每个 WebView 的引擎设置。 */
  @JvmStatic
  var config: CYLJSBridgeConfig = CYLJSBridgeConfig()

  /**
   * [EN] Called with each new web view, before its props and its page: register native modules
   *      (`webView.engine.moduleRegister.registerModule`) and change settings here. A JavaScript module of the same name
   *      is merged with the native one; for a method both have, the native one runs.
   * [CN] 每个新 WebView 创建后调用，早于其属性与页面：在此注册原生模块（`webView.engine.moduleRegister.registerModule`）、修改设置。
   *      同名的 JavaScript 模块会与原生模块合并；两边都有的方法执行原生的。
   */
  @JvmStatic
  var onWebViewCreated: ((CYLWebView) -> Unit)? = null

  /**
   * [EN] true: every web view React Native creates afterwards is taken from the core's `CYLWebViewPool` and given back
   *      when its view is dropped; the core keeps a spare web view ready by itself (`CYLWebViewPool.refillsWhenIdle`),
   *      and `CYLWebViewPool.prepare` in `Application.onCreate` only makes the very first view faster too. The pool is used only when [config] names the origin rules of
   *      `CYLWebViewPool.config`; otherwise a web view is made as usual. Default false.
   * [CN] 为 true 时，之后 React Native 创建的每个 WebView 都取自核心的 `CYLWebViewPool`，视图被回收时归还；核心会自行准备一个备用 WebView
   *      （`CYLWebViewPool.refillsWhenIdle`），在 `Application.onCreate` 中调用 `CYLWebViewPool.prepare` 只会让第一个视图也更快。仅当 [config] 的来源规则与 `CYLWebViewPool.config`
   *      相同时才使用复用池，否则照常新建。默认 false。
   */
  @JvmStatic
  var usesWebViewPool: Boolean = false

  /**
   * [EN] true: a web view whose `source.uri` (or `loadUrl` command) names an address the host prerendered with the
   *      core's `CYLWebViewPreloader.prerender(context, url)` shows that web view, already loaded, and the page is not
   *      requested again. The JavaScript modules are registered on it when it is shown, after the page loaded.
   *      Default false.
   * [CN] 为 true 时，若 `source.uri`（或 `loadUrl` 命令）的地址已由宿主通过核心的 `CYLWebViewPreloader.prerender(context, url)`
   *      预渲染，则直接显示那个已加载好的 WebView，不会再次请求页面。JavaScript 模块在显示时（页面加载之后）注册到它上面。默认 false。
   */
  @JvmStatic
  var usesPrerenderedPages: Boolean = false

  /**
   * [EN] The web views React Native has created and not dropped yet (weak; main thread only). The module
   *      `CYLWebViewHostControl` reaches them to set the Ajax hook and to evaluate a script.
   * [CN] React Native 已创建且尚未丢弃的 WebView（弱引用；仅主线程访问）。`CYLWebViewHostControl` 模块通过它设置 Ajax hook、执行脚本。
   */
  @JvmStatic
  val liveWebViews: MutableSet<CYLWebView> = Collections.newSetFromMap(WeakHashMap())
}
