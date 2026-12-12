import { webview } from '@kit.ArkWeb';
import { CYLJSBridgeConfig, CYLJSBridgeEngine } from './CYLJSBridgeEngine';

/**
 * [EN] A Web component with its JSBridge engine (iOS: `CYLWebView`). Register modules in `onEngineCreated`; it runs
 *      before the page loads. `src` is loaded when the controller is attached, and again whenever the parent gives
 *      another value. A `window.prompt` of the page that is not a sync call of the bridge gets false from `onPrompt`
 *      (the SDK: "considered as a cancellation"; on the emulator the page got null);
 *      for your own prompt dialog use a `Web` component and wire the engine yourself (see `CYLJSBridgeEngine`).
 * [CN] 自带 JSBridge 引擎的 Web 组件（iOS：`CYLWebView`）。在 `onEngineCreated` 中注册模块，它在页面加载之前执行。
 *      `src` 在 controller 绑定时加载，父组件传入新值时再次加载。页面中不属于桥同步调用的 `window.prompt`
 *      在 `onPrompt` 中得到 false（SDK 的说明为“视为取消”，模拟器上页面得到 null）；需要自己的 prompt 弹窗时，请使用 `Web` 组件并自行接线引擎（见 `CYLJSBridgeEngine`）。
 */
@Component
export struct CYLWebView {
  @Prop @Watch('onSrcChanged') src: string | Resource = '';
  controller: webview.WebviewController = new webview.WebviewController();
  config: CYLJSBridgeConfig = new CYLJSBridgeConfig();
  onEngineCreated: (engine: CYLJSBridgeEngine) => void = (engine: CYLJSBridgeEngine): void => {};
  onTitleChange: (title: string) => void = (title: string): void => {};
  onProgressChange: (progress: number) => void = (progress: number): void => {};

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
      .onPageBegin(() => {
        this.engine?.onPageBegin();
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
