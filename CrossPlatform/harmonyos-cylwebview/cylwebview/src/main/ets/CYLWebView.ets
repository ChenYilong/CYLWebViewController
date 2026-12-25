import { i18n } from '@kit.LocalizationKit';
import { webview } from '@kit.ArkWeb';
import { CYLJSBridgeConfig, CYLJSBridgeEngine } from './CYLJSBridgeEngine';
import { cylAnswerResubmission } from './CYLFormResubmission';
import { cylIsTopPageAddress, cylSourceKey } from './CYLWebViewAddress';
import { cylRenderReloadAllowed } from './CYLWebViewPageLifecycle';

/** [EN] The default question before a form is sent again, as a browser asks it. [CN] 表单重新发送前的默认询问，与浏览器一致。 */
export function cylAskToResubmit(uiContext: UIContext): Promise<boolean> {
  const chinese: boolean = i18n.System.getSystemLanguage().startsWith('zh');
  return new Promise<boolean>((resolve: (yes: boolean) => void): void => {
    uiContext.showAlertDialog({
      title: chinese ? '确认重新提交表单' : 'Confirm form resubmission',
      message: chinese ? '此页面来自表单提交。继续将再次发送表单，之前的操作（例如付款）可能会重复。' :
        'This page came from a form. Going on sends the form again, which may repeat what it did (a payment, for example).',
      primaryButton: {
        value: chinese ? '取消' : 'Cancel',
        action: (): void => resolve(false)
      },
      secondaryButton: {
        value: chinese ? '继续' : 'Continue',
        action: (): void => resolve(true)
      },
      cancel: (): void => resolve(false)
    });
  });
}

/**
 * [EN] A Web component with its JSBridge engine (iOS: `CYLWebView`). Register modules in `onEngineCreated`; it runs
 *      before the page loads. `src` is loaded when the controller is attached, and again whenever the parent gives
 *      another value (the same string, or a resource for the same file, is not another value: `cylSourceKey`; to load
 *      the same page again call `controller.refresh()`). A `window.prompt` of the page that is not a sync call of the bridge gets false from `onPrompt`
 *      (the SDK: "considered as a cancellation"; on the emulator the page got null);
 *      for your own prompt dialog use a `Web` component and wire the engine yourself (see `CYLJSBridgeEngine`).
 *      The `on…` members report the load of the page; all are optional. `CYLWebViewContainer` adds the address field,
 *      the error page and pull to refresh around this component.
 * [CN] 自带 JSBridge 引擎的 Web 组件（iOS：`CYLWebView`）。在 `onEngineCreated` 中注册模块，它在页面加载之前执行。
 *      `src` 在 controller 绑定时加载，父组件传入新值时再次加载（相同的字符串、或指向同一文件的资源不算新值：`cylSourceKey`；
 *      需要重新加载同一页面时调用 `controller.refresh()`）。页面中不属于桥同步调用的 `window.prompt`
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
   *      The top page only: a navigation committed by a frame inside the page is not reported (`cylIsTopPageAddress`).
   * [CN] 页面地址发生变化（`Web.onRefreshAccessedHistory`：导航已提交）；刷新时 `isReload` 为 true。
   *      仅限顶层页面：页面内 frame 提交的导航不报告（`cylIsTopPageAddress`）。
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
  /**
   * [EN] Asked for a main frame answer of 400 or more: true keeps the server's page, which then counts as loaded and is not
   *      reported to `onPageLoadFailed`. Default false. `CYLWebViewContainer` answers it from `keepsServerErrorPage`.
   * [CN] 主 frame 应答 400 及以上时询问：返回 true 则保留服务器页面，视为加载成功，不再报告给 `onPageLoadFailed`。默认 false。
   *      `CYLWebViewContainer` 按 `keepsServerErrorPage` 应答。
   */
  keepsServerPage: (status: number, contentLength: string | undefined) => boolean =
    (status: number, contentLength: string | undefined): boolean => false;
  /** [EN] The page scrolled (`Web.onScroll`, offsets in vp). [CN] 页面发生滚动（`Web.onScroll`，偏移单位为 vp）。 */
  onPageScroll: (xOffset: number, yOffset: number) => void = (xOffset: number, yOffset: number): void => {};

  /**
   * [EN] The render process of the page ended (`Web.onRenderExited`: a crash, or the system took its memory). The page is
   *      loaded again; a second loss soon after goes to `onPageLoadFailed` instead.
   * [CN] 页面的渲染进程已退出（`Web.onRenderExited`：崩溃或被系统回收内存）。页面会重新加载；短时间内再次退出时改为
   *      调用 `onPageLoadFailed`。
   */
  onRenderProcessGone: () => void = (): void => {};
  /**
   * [EN] A page that came from a form POST is loaded again (`Web.onDataResubmitted`): resolve true to send the form again. The default asks the
   *      user with a dialog, as a browser does.
   * [CN] 由表单 POST 得到的页面被再次加载（`Web.onDataResubmitted`）：返回 true 则重新发送表单。默认与浏览器一样弹出对话框询问用户。
   */
  confirmFormResubmission: () => Promise<boolean> = (): Promise<boolean> => cylAskToResubmit(this.getUIContext());
  /** [EN] The form was not sent again: the page stays as it is. [CN] 表单没有重新发送：页面保持原样。 */
  onFormResubmissionCancelled: () => void = (): void => {};
  /** [EN] The question about sending a form again is about to be asked: the load that led to it has stopped. [CN] 即将询问是否重新发送表单：引出它的加载已停下。 */
  onFormResubmissionAsked: () => void = (): void => {};

  private engine?: CYLJSBridgeEngine;
  // [EN] When the render process ended last, 0 never. [CN] 渲染进程上次退出的时间，0 表示从未。
  private lastRenderExit: number = 0;
  private scripts: Array<ScriptItem> = [];
  private attached: boolean = false;
  // [EN] The component is gone: an open question about a form must not be answered any more. [CN] 组件已销毁：尚未回答的表单询问不得再应答。
  private gone: boolean = false;
  // [EN] Calls the first page makes may arrive before its onPageBegin, so only later page starts release. [CN] 第一个页面的调用可能早于它的 onPageBegin 到达，因此只有之后的页面开始才释放。
  private pageHasBegun: boolean = false;
  // [EN] `cylSourceKey` of the `src` that was loaded last. [CN] 最近一次加载的 `src` 的 `cylSourceKey`。
  private loadedSourceKey: string | undefined = undefined;

  // [EN] Before the controller is attached there is nothing to load into; onControllerAttached loads the newest value.
  //      A parent that builds again gives a new resource object for the same file (seen on the emulator: a colour mode
  //      change loaded the bundled page again); that is not a new value.
  // [CN] controller 绑定之前无处可加载；onControllerAttached 会加载最新的值。父组件重新 build 时会为同一文件传入新的资源对象
  //      （模拟器上确认：深浅色切换会重新加载内置页面）；这不算新值。
  onSrcChanged(): void {
    if (this.attached && cylSourceKey(this.src) !== this.loadedSourceKey) {
      this.loadSource();
    }
  }

  private loadSource(): void {
    this.loadedSourceKey = cylSourceKey(this.src);
    this.controller.loadUrl(this.src);
  }

  // [EN] The address of the top page, or undefined when the controller cannot be asked (`getUrl` throws while no Web
  //      component is attached).
  // [CN] 顶层页面的地址；无法询问 controller 时为 undefined（未绑定 Web 组件时 `getUrl` 会抛出异常）。
  private topPageAddress(): string | undefined {
    try {
      return this.controller.getUrl();
    } catch (error) {
      return undefined;
    }
  }

  private renderExited(): void {
    const now = Date.now();
    const reload = cylRenderReloadAllowed(this.lastRenderExit, now);
    this.lastRenderExit = now;
    this.onRenderProcessGone();
    if (reload) {
      try {
        // [EN] By address, not `refresh()`: a page that answered a form POST would only ask to send the form again.
        // [CN] 按地址加载而非 `refresh()`：表单 POST 得到的页面只会请求重新提交表单。
        const address = this.topPageAddress() ?? '';
        if (address !== '') {
          this.controller.loadUrl(address);
        } else {
          this.loadSource();
        }
      } catch (error) {
        // [EN] No Web component is attached any more. [CN] 已没有绑定的 Web 组件。
      }
    } else {
      const address = this.topPageAddress() ?? '';
      this.onPageLoadFailed(address, 'The page ended its process again');
      // [EN] No load is running, so none will end by itself. [CN] 没有正在进行的加载，因此不会自行结束。
      this.onPageEnd(address);
    }
  }

  aboutToAppear(): void {
    const engine = CYLJSBridgeEngine.bridgeForController(this.controller, this.getUIContext().getHostContext() as Context, this.config);
    this.engine = engine;
    this.scripts = engine.documentStartScripts();
    this.onEngineCreated(engine);
  }

  aboutToDisappear(): void {
    this.gone = true;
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
        this.loadSource();
      })
      .onPageBegin((event: OnPageBeginEvent) => {
        this.engine?.onPageBegin();
        if (this.pageHasBegun) {
          this.engine?.releasePageResources();
        }
        this.pageHasBegun = true;
        this.onPageBegin(event.url);
      })
      .onPageEnd((event: OnPageEndEvent) => {
        this.onPageEnd(event.url);
      })
      .onRefreshAccessedHistory((event: OnRefreshAccessedHistoryEvent) => {
        // [EN] ArkWeb calls this for a frame's navigation too, with the frame's URL: that is not the page's address.
        // [CN] frame 的导航也会触发该回调，且带的是 frame 的 URL：那不是页面的地址。
        if (cylIsTopPageAddress(event.url, this.topPageAddress())) {
          this.onAddressChange(event.url, event.isRefreshed);
        }
      })
      .onErrorReceive((event: OnErrorReceiveEvent) => {
        if (event.request.isMainFrame()) {
          this.onPageLoadFailed(event.request.getRequestUrl(), event.error.getErrorInfo());
        }
      })
      .onHttpErrorReceive((event: OnHttpErrorReceiveEvent) => {
        if (event.request.isMainFrame() && event.response.getResponseCode() >= 400) {
          let length: string | undefined = undefined;
          event.response.getResponseHeader().forEach((header: Header): void => {
            if (header.headerKey.toLowerCase() === 'content-length') {
              length = header.headerValue;
            }
          });
          if (!this.keepsServerPage(event.response.getResponseCode(), length)) {
            this.onPageLoadFailed(event.request.getRequestUrl(), 'HTTP ' + event.response.getResponseCode());
          }
        }
      })
      .onRenderExited(() => {
        this.renderExited();
      })
      .onDataResubmitted((event: OnDataResubmittedEvent) => {
        this.onFormResubmissionAsked();
        cylAnswerResubmission(this.confirmFormResubmission, (): void => event.handler.resend(), (): void => event.handler.cancel(),
          this.onFormResubmissionCancelled, (): boolean => this.gone);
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
