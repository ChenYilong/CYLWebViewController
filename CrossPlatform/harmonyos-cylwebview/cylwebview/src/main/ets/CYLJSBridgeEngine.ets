import { deviceInfo } from '@kit.BasicServicesKit';
import { cylAjaxHookApplies, cylAjaxPageRulesScript, cylAjaxDefaultPageRules } from './CYLAjaxPageRules';
import { CYL_AJAX_TOP_ADDRESS_SCRIPT, cylAjaxTopPageOnly } from './CYLAjaxTopPageRule';
import { webview } from '@kit.ArkWeb';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { CYLJSBridgeData, CYLJSBridgeModuleRegister, CYLJSBridgeResponseCallback } from './CYLJSBridgeModule';
import { CYLJSBridgeMessageDispatcher } from './CYLJSBridgeMessageDispatcher';
import { cylOriginMatches } from './CYLJSBridgeOriginRules';
import { CYLAjaxTransport, CYLJSBridgeAjaxModule, cylAjaxServeOtherOrigins } from './CYLJSBridgeAjaxModule';
import { cylAjaxFreeBytes, CYLAjaxNativeCodec, CYLNetHttpAjaxTransport, CYLWebCookieStore } from './CYLJSBridgeAjaxNative';

const NATIVE_OBJECT_NAME: string = 'CYLJSBridgeNative';
const SYNC_CALL_PROMPT: string = 'CYLJSBridge';
const BRIDGE_SCRIPT_RAWFILE: string = 'cylwebview/CYLJSBridge.js';
const AJAX_HOOK_SCRIPT_RAWFILE: string = 'cylwebview/CYLJSBridgeAjaxHook.js';

/**
 * [EN] Settings of one engine.
 * [CN] 引擎的设置。
 */
export class CYLJSBridgeConfig {
  /**
   * [EN] The pages that get the bridge script: `ScriptItem.scriptRules` of `javaScriptOnDocumentStart`. The default `"*"`
   *      is every page, as on iOS; an app that shows pages it does not own should name its origins, for example
   *      `"https://example.com"` or `"https://*.example.com"`. The engine checks the sync calls (`Web.onPrompt`) against
   *      the same rules (`cylOriginMatches`). The rules do not limit `window.CYLJSBridgeNative`: that is `proxyPermission`.
   * [CN] 注入桥接脚本的页面：`javaScriptOnDocumentStart` 的 `ScriptItem.scriptRules`。默认 `"*"` 与 iOS 相同，即所有页面；
   *      展示非自有页面的 App 应指定来源，例如 `"https://example.com"` 或 `"https://*.example.com"`。引擎按同样的规则
   *      （`cylOriginMatches`）检查同步调用（`Web.onPrompt`）。这些规则不限制 `window.CYLJSBridgeNative`：那由 `proxyPermission` 决定。
   */
  scriptRules: Array<string> = ['*'];

  /**
   * [EN] The `permission` argument of `WebviewController.registerJavaScriptProxy`: JSON text that names the URLs allowed
   *      to call the native object. Empty (the default) allows every frame of every page, whatever `scriptRules` says:
   *      a frame that `scriptRules` leaves out gets no bridge script, but it can still post messages to the modules by
   *      calling `window.CYLJSBridgeNative.postMessage` itself. An app that shows pages it does not own must set both.
   * [CN] `WebviewController.registerJavaScriptProxy` 的 `permission` 参数：以 JSON 文本指定可调用原生对象的 URL。
   *      默认为空，即允许所有页面的所有 frame，与 `scriptRules` 无关：被 `scriptRules` 排除的 frame 得不到桥接脚本，
   *      但仍可自行调用 `window.CYLJSBridgeNative.postMessage` 向模块发消息。展示非自有页面的 App 必须两项都设置。
   */
  proxyPermission: string = '';

  /**
   * [EN] Run on the emulator (not a physical device). True sends the page's XMLHttpRequest and fetch from native code (module `ajax`, as the
   *      iOS `.ajaxHook` mode and Android `enableAjaxHook`), so a request body and the cookies stay under the app's control.
   *      Off by default. The pages that get the hook are the pages of `scriptRules`. Synchronous XMLHttpRequest is not
   *      supported (ArkWeb's `onPrompt` cannot wait for the network); it ends with an error. `ajaxHookIncludedPageRules` and `ajaxHookExcludedPageRules` narrow them. Not here yet:
   *      a hook without a bridge, the cookie hooks (one cookie store).
   * [CN] 已在模拟器上运行（未在真机）。为 true 时页面的 XMLHttpRequest 与 fetch 由原生发送（模块 `ajax`，与 iOS `.ajaxHook` 模式、
   *      Android `enableAjaxHook` 相同），请求体与 Cookie 因此由 App 掌控。默认关闭。获得 hook 的页面即 `scriptRules` 的页面。
   *      不支持同步 XMLHttpRequest（ArkWeb 的 `onPrompt` 无法等待网络），会以错误结束。`ajaxHookIncludedPageRules` 与 `ajaxHookExcludedPageRules` 可进一步限定。尚未提供：
   *      不带桥接的 hook、Cookie hook（只有一个 Cookie 存储）。
   */
  enableAjaxHook: boolean = false;

  /**
   * [EN] The pages the Ajax hook works for, as origin rules (the syntax of `scriptRules` here and of `allowedOriginRules` on Android: "*",
   *      "https://example.com", a "*." host for subdomains, "https://"), as `ajaxHookIncludedPageRules` of iOS. Default
   *      `*`. Decided for each frame by the frame's address (iOS decides once, by the main page). A frame outside keeps its
   *      own `XMLHttpRequest` and `fetch`; native code refuses its hooked requests. For all web views; read when a web view
   *      is created, so a change holds for the web views made afterwards.
   * [CN] Ajax hook 生效的页面，以来源规则表示，同 iOS 的 `ajaxHookIncludedPageRules`。默认 `*`。按每个 frame 的地址决定（iOS 按主页面
   *      决定一次）。规则之外的 frame 保留自身的 `XMLHttpRequest` 与 `fetch`；原生拒绝其经 hook 发出的请求。对所有 WebView 生效；
   *      在创建 WebView 时读取，修改只对之后创建的 WebView 生效。
   */
  static ajaxHookIncludedPageRules: Array<string> = ['*'];
  /** [EN] The pages the Ajax hook is off for, whatever the included rules say. Default empty. [CN] 无论包含规则如何都关闭 hook 的页面。默认为空。 */
  static ajaxHookExcludedPageRules: Array<string> = [];

  /**
   * [EN] The network of the `ajax` module; null is Remote Communication Kit with redirects off (`CYLNetHttpAjaxTransport`). The place for HTTPDNS.
   * [CN] `ajax` 模块的网络层；null 为关闭重定向的 Remote Communication Kit（`CYLNetHttpAjaxTransport`）。HTTPDNS 的接入点。
   */
  ajaxTransport: CYLAjaxTransport | null = null;

  /**
   * [EN] Hosts that count as one site, for example `www.example.com` and `api.example.org`: a `withCredentials` request
   *      between two of them carries cookies. Without it, only equal hosts and subdomains do: ArkWeb tells nothing about SameSite.
   * [CN] 视为同一站点的主机：两个列出主机之间的 `withCredentials` 请求携带 Cookie。否则只有相同主机与子域携带：
   *      ArkWeb 不提供 SameSite 信息。
   */
  ajaxSameSiteHosts: Array<string> = [];

  /**
   * [EN] The largest answer body the `ajax` module passes to the page, counted after decompression; a larger one ends with
   *      status 0 and an `error` event. 0: a sixteenth of the memory the app can still use.
   * [CN] `ajax` 模块传给页面的应答 body 上限（解压后计算）；超过时以状态 0 和 `error` 事件结束。0 表示应用还可使用内存的十六分之一。
   */
  ajaxMaxResponseBytes: number = 0;

  /**
   * [EN] Told about hooked requests, for the app's own log; the names, fields and `(event, info)` shape are those of
   *      `ajaxHookEventHandler` of iOS. `pageSwitchedHook` (`enabled`, `url`): a page switched its own hook with
   *      `enableAjaxHook(0 / 1)`; it holds for that document until its next load, and any page script can send it.
   *      `pageSwitchedHook`：页面用 `enableAjaxHook(0 / 1)` 切换了自己的 hook，仅对该文档生效至下次加载。Each hooked request ends in exactly one of two events, and a request the page
   *      aborted (also by leaving, unless it is `keepalive`) in none; one that `xhr.timeout` ends is a `requestFailed`. `requestFinished`, for every answer, also with a status
   *      of 400 or more: `method` (string, upper case), `url` (the final address after redirects), `status`, `size`
   *      (bytes of the body handed to the page, after decompression) and `time` (milliseconds, redirects included).
   *      `requestFailed`: `url` and `error`. No headers, no cookies and no bodies; addresses carry no user name and no
   *      fragment. Called on the UI thread; what it throws is ignored. For all web views; null reports nothing.
   * [CN] 向 App 自己的日志报告被接管的请求；事件名、字段与 `(event, info)` 形式同 iOS 的 `ajaxHookEventHandler`。每个被接管的
   *      请求恰好以两个事件之一结束；页面中止的请求（包括离开页面，`keepalive` 除外）不上报；因 `xhr.timeout` 结束的请求上报 `requestFailed`。`requestFinished`：收到应答即上报，
   *      状态码 400 及以上也算：`method`（大写）、`url`（重定向后的最终地址）、`status`、`size`（交给页面的 body 字节数，解压之后）
   *      与 `time`（毫秒，含重定向）。`requestFailed`：`url` 与 `error`。不含请求头、Cookie 与 body；地址不含用户名与片段。
   *      在 UI 线程调用；其抛出的异常会被忽略。对所有 WebView 生效；null 表示不上报。
   */
  static ajaxHookEventHandler: ((event: string, info: Record<string, Object>) => void) | null = null;
}

/**
 * [EN] The object the page sees as `window.CYLJSBridgeNative`. `postMessage` is a property holding a closure, so it
 *      does not depend on `this` when ArkWeb calls it.
 * [CN] 页面中的 `window.CYLJSBridgeNative` 对象。`postMessage` 是保存闭包的属性，ArkWeb 调用时不依赖 `this`。
 */
class CYLJSBridgeNativeObject {
  postMessage: (message: string) => void;

  constructor(postMessage: (message: string) => void) {
    this.postMessage = postMessage;
  }
}

/**
 * [EN] The JSBridge engine of one Web component: gives the bridge script to inject, receives the page's messages, owns
 *      the modules. The same pages as on iOS run on it: `window.CYLJSBridge`, event
 *      `CYLJSBridgeReady`. `CYLWebView` does the wiring below; with your own `Web` component:
 *      `.javaScriptAccess(true)`, `.javaScriptOnDocumentStart(engine.documentStartScripts())`,
 *      `.onControllerAttached(() => { engine.onControllerAttached(); controller.loadUrl(url); })`,
 *      `.onPageBegin(() => engine.onPageBegin())` (from the second page on also `engine.releasePageResources()` right after it),
 *      `.onPrompt((event) => engine.handlePrompt(event))`, and `engine.destroy()` in `aboutToDisappear`.
 * [CN] 一个 Web 组件的 JSBridge 引擎：提供待注入的桥接脚本、接收页面消息、管理模块。与 iOS 运行相同的页面。
 *      `CYLWebView` 已完成下列接线；使用自己的 `Web` 组件时需自行接线（见上）。
 */
export class CYLJSBridgeEngine {
  readonly controller: webview.WebviewController;
  readonly config: CYLJSBridgeConfig;
  readonly moduleRegister: CYLJSBridgeModuleRegister = new CYLJSBridgeModuleRegister();

  /**
   * [EN] True after the first message of the page that is shown; false again when the next page starts to load.
   * [CN] 收到当前页面的第一条消息后为 true；下一个页面开始加载时重新变为 false。
   */
  isBridgeReady: boolean = false;

  /**
   * [EN] Called once per page, with the page's first message (every platform of this library: once per page).
   * [CN] 每个页面调用一次：收到该页面第一条消息时（本库各平台一致：每个页面一次）。
   */
  bridgeReadyCallback: ((engine: CYLJSBridgeEngine) => void) | null = null;

  private dispatcher: CYLJSBridgeMessageDispatcher;
  private bridgeScript: string;
  private nativeObject: CYLJSBridgeNativeObject;
  private ajaxModule: CYLJSBridgeAjaxModule | null = null;

  /** [EN] True when the page's requests are sent by native code (`config.enableAjaxHook`). [CN] 页面请求由原生发送时为 true。 */
  get isAjaxHookActive(): boolean {
    return this.ajaxModule !== null;
  }

  /** [EN] The `ajax` module, or null. [CN] `ajax` 模块或 null。 */
  get ajax(): CYLJSBridgeAjaxModule | null {
    return this.ajaxModule;
  }

  private constructor(controller: webview.WebviewController, context: Context, config: CYLJSBridgeConfig) {
    this.controller = controller;
    this.config = config;
    // [EN] A HAR's rawfiles are built into the app, so the app's resource manager reads them. [CN] HAR 的 rawfile 会并入应用，由应用的资源管理器读取。
    this.bridgeScript = util.TextDecoder.create('utf-8').decodeToString(context.resourceManager.getRawFileContentSync(
      config.enableAjaxHook ? AJAX_HOOK_SCRIPT_RAWFILE : BRIDGE_SCRIPT_RAWFILE));
    // [EN] The script and the native check of this web view use the same rules. [CN] 本 WebView 的脚本与原生检查使用同一份规则。
    const includedPages = CYLJSBridgeConfig.ajaxHookIncludedPageRules.slice();
    const excludedPages = CYLJSBridgeConfig.ajaxHookExcludedPageRules.slice();
    if (config.enableAjaxHook) {
      this.bridgeScript = cylAjaxPageRulesScript(includedPages, excludedPages) + this.bridgeScript;
    }
    // [EN] ArkWeb calls the native object on the UI thread, so methods run at once. [CN] ArkWeb 在 UI 线程调用原生对象，方法立即执行。
    this.dispatcher = new CYLJSBridgeMessageDispatcher(this.moduleRegister, (run: () => void): void => run(), (script: string): void => {
      this.runJavaScript(script);
    });
    this.dispatcher.onFirstMessage = (): void => {
      this.isBridgeReady = true;
      if (this.bridgeReadyCallback !== null) {
        this.bridgeReadyCallback(this);
      }
    };
    const topPageOnly = config.enableAjaxHook && cylAjaxTopPageOnly(deviceInfo.sdkApiVersion);
    if (topPageOnly) {
      this.bridgeScript = 'window.__CYLAjaxTopOnly=true;\n' + this.bridgeScript;
    }
    if (config.enableAjaxHook) {
      this.ajaxModule = new CYLJSBridgeAjaxModule((script: string): void => {
        this.runJavaScript(script);
      }, config.ajaxTransport ?? new CYLNetHttpAjaxTransport(), new CYLWebCookieStore(), new CYLAjaxNativeCodec());
      this.ajaxModule.sameSiteHosts = config.ajaxSameSiteHosts;
      // [EN] Read at each event, so a handler set later counts. [CN] 每次事件时读取，之后设置的处理器同样有效。
      this.ajaxModule.eventHandler = (event: string, info: Record<string, Object>): void => {
        const handler = CYLJSBridgeConfig.ajaxHookEventHandler;
        if (handler !== null) {
          handler(event, info);
        }
      };
      this.ajaxModule.pageAddress = (): string => {
        try {
          return this.controller.getUrl();
        } catch (error) {
          return '';
        }
      };
      this.ajaxModule.pageHooked = (caller: string, shownPage: string): boolean =>
        cylAjaxHookApplies(includedPages, excludedPages, caller, shownPage);
      this.ajaxModule.maxResponseBytes = config.ajaxMaxResponseBytes;
      this.ajaxModule.freeBytes = cylAjaxFreeBytes;
      // [EN] With page rules of its own the app needs the top address for `about:` frames on every system. [CN] App 设置了页面规则时，任何系统版本都需要为 `about:` frame 取得顶层地址。
      if (topPageOnly || !cylAjaxDefaultPageRules(includedPages, excludedPages)) {
        this.ajaxModule.askTopOrigin = (): Promise<string> => this.controller.runJavaScript(CYL_AJAX_TOP_ADDRESS_SCRIPT);
      }
      if (!topPageOnly) {
        cylAjaxServeOtherOrigins(this.ajaxModule);
      }
      this.moduleRegister.registerModule(this.ajaxModule);
    }
    this.nativeObject = new CYLJSBridgeNativeObject((message: string): void => {
      // [EN] First of all: the API answers for the last call. [CN] 必须最先读取：该接口返回最后一次调用的值。
      const caller = this.callingFrame();
      // [EN] Early, so that a synchronous request seldom comes before the answer. [CN] 尽早询问，使同步请求很少早于应答到达。
      this.ajaxModule?.prepareTopOrigin();
      this.dispatcher.dispatchMessageFromJS(message, caller);
    });
  }

  // [EN] The address of the frame that called the JavaScript proxy (API 12, UI thread); "null" when the web view cannot tell.
  // [CN] 调用 JavaScript 代理的 frame 地址（API 12，UI 线程）；WebView 无法给出时为 "null"。
  private callingFrame(): string {
    try {
      const url = this.controller.getLastJavascriptProxyCallingFrameUrl();
      return url === '' ? 'null' : url;
    } catch (error) {
      hilog.warn(0x0000, 'CYLJSBridge', 'the calling frame is unknown: %{public}s', JSON.stringify(error));
      return 'null';
    }
  }

  /**
   * [EN] Creates the engine of a Web component's controller. `context` reads the bridge script from the rawfiles.
   * [CN] 为 Web 组件的 controller 创建引擎。`context` 用于从 rawfile 读取桥接脚本。
   */
  static bridgeForController(controller: webview.WebviewController, context: Context, config: CYLJSBridgeConfig = new CYLJSBridgeConfig()): CYLJSBridgeEngine {
    return new CYLJSBridgeEngine(controller, context, config);
  }

  /**
   * [EN] For `Web.javaScriptOnDocumentStart`: the bridge script as one item (several items run in lexicographic order).
   * [CN] 供 `Web.javaScriptOnDocumentStart` 使用：桥接脚本为单独一项（多项按字典序执行）。
   */
  documentStartScripts(): Array<ScriptItem> {
    const item: ScriptItem = { script: this.bridgeScript, scriptRules: this.config.scriptRules };
    return [item];
  }

  /**
   * [EN] Call it from `Web.onControllerAttached`, then load the page: an object registered with
   *      `registerJavaScriptProxy` appears in the page at the next load.
   * [CN] 在 `Web.onControllerAttached` 中调用，然后再加载页面：`registerJavaScriptProxy` 注册的对象在下一次加载时才出现在页面中。
   */
  onControllerAttached(): void {
    if (this.config.proxyPermission === '' && !this.config.scriptRules.includes('*')) {
      // [EN] scriptRules limit the script and the sync calls, not window.CYLJSBridgeNative: say so where it is easy to miss.
      // [CN] scriptRules 只限制脚本与同步调用，不限制 window.CYLJSBridgeNative：在容易遗漏之处明确提示。
      hilog.warn(0x0000, 'CYLJSBridge', 'scriptRules is narrowed but proxyPermission is empty: every frame can still post messages');
    }
    if (this.config.proxyPermission === '') {
      this.controller.registerJavaScriptProxy(this.nativeObject, NATIVE_OBJECT_NAME, ['postMessage']);
    } else {
      this.controller.registerJavaScriptProxy(this.nativeObject, NATIVE_OBJECT_NAME, ['postMessage'], [], this.config.proxyPermission);
    }
  }

  /**
   * [EN] Call it from `Web.onPageBegin`. The next message is the first one of the new page, so `bridgeReadyCallback`
   *      runs again.
   * [CN] 在 `Web.onPageBegin` 中调用。之后的第一条消息属于新页面，因此 `bridgeReadyCallback` 会再次执行。
   */
  onPageBegin(): void {
    this.isBridgeReady = false;
    if (this.ajaxModule !== null) {
      this.ajaxModule.cancelAll(true);
    }
    this.dispatcher.pageStarted();
  }

  /**
   * [EN] Releases what is kept for the page that goes away: the callbacks of its calls that are not answered yet. `CYLWebViewContainer` calls it
   *      through the page lifecycle; with your own `Web` component call it when the page is left (a new page begins, or the component goes away).
   *      With the back/forward cache on, a page that is restored from it has lost the answers to the calls it had open.
   * [CN] 释放为即将离开的页面保留的内容：尚未应答的调用回调。`CYLWebViewContainer` 经页面生命周期调用；自己使用 `Web` 组件时，在页面离开时调用
   *      （新页面开始，或组件销毁）。开启前进/后退缓存时，从缓存恢复的页面收不到它此前未完成调用的应答。
   */
  releasePageResources(): void {
    this.dispatcher.releasePageCallbacks();
  }

  /**
   * [EN] Call it from `Web.onPrompt` and return its value. It answers the sync calls of the page
   *      (`window.CYLJSBridge.syncCall`). A sync call from a frame whose URL does not match
   *      `CYLJSBridgeConfig.scriptRules` runs no module: its prompt is cancelled, so the page gets null.
   *      For any other prompt it returns false. The SDK (`web.d.ts`, `onPrompt`) says of false: "the pop-up window
   *      processing result is considered as a cancellation"; on the Mate 70 Pro emulator the page got null.
   * [CN] 在 `Web.onPrompt` 中调用并返回其结果。用于应答页面的同步调用。URL 不符合 `CYLJSBridgeConfig.scriptRules` 的 frame
   *      发起的同步调用不会执行任何模块：其 prompt 被取消，页面得到 null。其他 prompt 返回 false；SDK（`web.d.ts` 的 `onPrompt`）
   *      对 false 的说明是“弹窗的处理结果视为取消”，在 Mate 70 Pro 模拟器上页面得到 null。
   */
  handlePrompt(event: OnPromptEvent): boolean {
    if (event.message !== SYNC_CALL_PROMPT) {
      return false;
    }
    if (!cylOriginMatches(this.config.scriptRules, event.url)) {
      // [EN] The URL without query and fragment: they can hold private data. [CN] 记录的 URL 不含查询与片段：其中可能有隐私数据。
      hilog.warn(0x0000, 'CYLJSBridge', 'sync call refused: the frame URL is not in scriptRules: %{public}s', event.url.split(/[?#]/)[0]);
      event.result.handleCancel();
      return true;
    }
    // [EN] The page waits inside prompt(), so it is answered even when a module method throws. [CN] 页面阻塞在 prompt() 中，模块方法抛出异常时也必须应答。
    let answer: string | null = null;
    try {
      answer = this.dispatcher.handleSyncCall(event.value, event.url);
    } catch (error) {
      hilog.error(0x0000, 'CYLJSBridge', 'sync call failed: %{public}s', JSON.stringify(error));
    }
    event.result.handlePromptConfirm(answer ?? '');
    return true;
  }

  /** [EN] Sends an event to the page. [CN] 向页面发送事件。 */
  dispatchEvent(eventName: string, data: CYLJSBridgeData = null): void {
    this.dispatcher.dispatchEvent(eventName, data);
  }

  /** [EN] Calls a module method from native code. [CN] 从原生代码调用模块方法。 */
  dispatchCall(module: string, method: string, data: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null): void {
    this.dispatcher.dispatchCall(module, method, data, callback);
  }

  /**
   * [EN] Removes the native object from the controller. Call it when the Web component goes away (`aboutToDisappear`).
   * [CN] 从 controller 移除原生对象。Web 组件销毁时（`aboutToDisappear`）调用。
   */
  destroy(): void {
    try {
      this.controller.deleteJavaScriptRegister(NATIVE_OBJECT_NAME);
    } catch (error) {
      // [EN] Not registered, or the controller is already released. [CN] 未注册，或 controller 已释放。
    }
  }

  private runJavaScript(script: string): void {
    try {
      this.controller.runJavaScript(script).catch(() => {});
    } catch (error) {
      // [EN] An answer after the Web component is gone has no page to go to. [CN] Web 组件销毁后的应答已无页面可送达。
    }
  }
}
