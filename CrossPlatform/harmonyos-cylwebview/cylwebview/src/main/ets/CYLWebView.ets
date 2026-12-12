import { webview } from '@kit.ArkWeb';
import { CYLJSBridgeConfig, CYLJSBridgeEngine } from './CYLJSBridgeEngine';

/**
 * [EN] A Web component with its JSBridge engine (iOS: `CYLWebView`). Register modules in `onEngineCreated`; it runs
 *      before the page loads. `src` is loaded when the controller is attached, and again whenever the parent gives
 *      another value. A `window.prompt` of the page that is not a sync call of the bridge gets false from `onPrompt`
 *      (the SDK: "considered as a cancellation"; on the emulator the page got null);
 *      for your own prompt dialog use a `Web` component and wire the engine yourself (see `CYLJSBridgeEngine`).
 *      The `on…` members report the load of the page; all are optional. `CYLWebViewContainer` adds the address field,
 *      the error page and pull to refresh around this component.
 * [CN] 自带 JSBridge 引擎的 Web 组件（iOS：`CYLWebView`）。在 `onEngineCreated` 中注册模块，它在页面加载之前执行。
 *      `src` 在 controller 绑定时加载，父组件传入新值时再次加载。页面中不属于桥同步调用的 `window.prompt`
 *      在 `onPrompt` 中得到 false（SDK 的说明为“视为取消”，模拟器上页面得到 null）；需要自己的 prompt 弹窗时，请使用 `Web` 组件并自行接线引擎（见 `CYLJSBridgeEngine`）。
 *      各 `on…` 成员报告页面的加载过程，均为可选。`CYLWebViewContainer` 在本组件外加上地址栏、错误页与下拉刷新。
 */
@Component
export struct CYLWebView {
  @Prop @Watch('onSrcChanged') src: string | Resource = '';
  controller: webview.WebviewController = new webview.WebviewController();
  config: CYLJSBridgeConfig = new CYLJSBridgeConfig();
  onEngineCreated: (engine: CYLJSBridgeEngine) => void = (engine: CYLJSBridgeEngine): void => {};
  onTitleChange: (title: string) => void = (title: string): void => {};
  onProgressChange: (progress: number) => void = (progress: number): void => {};
  /** [EN] A page starts to load (`Web.onPageBegin`; a reload too). [CN] 页面开始加载（`Web.onPageBegin`；刷新也是）。 */
  onPageBegin: (url: string) => void = (url: string): void => {};
  /** [EN] The load ended (`Web.onPageEnd`). [CN] 加载结束（`Web.onPageEnd`）。 */
  onPageEnd: (url: string) => void = (url: string): void => {};
  /**
   * [EN] The address of the page changed (`Web.onRefreshAccessedHistory`: a navigation was committed); `isReload` is true for a reload.
   * [CN] 页面地址发生变化（`Web.onRefreshAccessedHistory`：导航已提交）；刷新时 `isReload` 为 true。
   */
  onAddressChange: (url: string, isReload: boolean) => void = (url: string, isReload: boolean): void => {};
  /**
   * [EN] The main frame could not be loaded: `Web.onErrorReceive` (`description` is `WebResourceError.getErrorInfo()`), or
   *      `Web.onHttpErrorReceive` with a status of 400 or more (`description` is "HTTP " and the status). Other frames and
   *      resources are not reported.
   * [CN] 主 frame 加载失败：`Web.onErrorReceive`（`description` 为 `WebResourceError.getErrorInfo()`），或状态码不小于 400 的
   *      `Web.onHttpErrorReceive`（`description` 为 "HTTP " 加状态码）。其他 frame 与资源不报告。
   */
  onPageLoadFailed: (url: string, description: string) => void = (url: string, description: string): void => {};
  /** [EN] The page scrolled (`Web.onScroll`, offsets in vp). [CN] 页面发生滚动（`Web.onScroll`，偏移单位为 vp）。 */
  onPageScroll: (xOffset: number, yOffset: number) => void = (xOffset: number, yOffset: number): void => {};

  private engine?: CYLJSBridgeEngine;
  private scripts: Array<ScriptItem> = [];
  private attached: boolean = false;

  // [EN] Before the controller is attached there is nothing to load into; onControllerAttached loads the newest value.
  // [CN] controller 绑定之前无处可加载；onControllerAttached 会加载最新的值。
  onSrcChanged(): void {
    if (this.attached) {
      this.controller.loadUrl(this.src);
    }
  }

  aboutToAppear(): void {
    const engine = CYLJSBridgeEngine.bridgeForController(this.controller, this.getUIContext().getHostContext() as Context, this.config);
    this.engine = engine;
    this.scripts = engine.documentStartScripts();
    this.onEngineCreated(engine);
  }

  aboutToDisappear(): void {
    this.engine?.destroy();
  }

  build() {
    Web({ src: '', controller: this.controller })
      .javaScriptAccess(true)
      .domStorageAccess(true)
      .javaScriptOnDocumentStart(this.scripts)
      .onControllerAttached(() => {
        this.engine?.onControllerAttached();
        this.attached = true;
        this.controller.loadUrl(this.src);
      })
      .onPageBegin((event: OnPageBeginEvent) => {
        this.engine?.onPageBegin();
        this.onPageBegin(event.url);
      })
      .onPageEnd((event: OnPageEndEvent) => {
        this.onPageEnd(event.url);
      })
      .onRefreshAccessedHistory((event: OnRefreshAccessedHistoryEvent) => {
        this.onAddressChange(event.url, event.isRefreshed);
      })
      .onErrorReceive((event: OnErrorReceiveEvent) => {
        if (event.request.isMainFrame()) {
          this.onPageLoadFailed(event.request.getRequestUrl(), event.error.getErrorInfo());
        }
      })
      .onHttpErrorReceive((event: OnHttpErrorReceiveEvent) => {
        if (event.request.isMainFrame() && event.response.getResponseCode() >= 400) {
          this.onPageLoadFailed(event.request.getRequestUrl(), 'HTTP ' + event.response.getResponseCode());
        }
      })
      .onScroll((event: OnScrollEvent) => {
        this.onPageScroll(event.xOffset, event.yOffset);
      })
      .onPrompt((event: OnPromptEvent): boolean => this.engine?.handlePrompt(event) ?? false)
      .onTitleReceive((event: OnTitleReceiveEvent) => {
        this.onTitleChange(event.title);
      })
      .onProgressChange((event: OnProgressChangeEvent) => {
        this.onProgressChange(event.newProgress);
      })
      .width('100%')
      .height('100%')
  }
}
