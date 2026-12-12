import { webview } from '@kit.ArkWeb';
import { CYLJSBridgeConfig, CYLJSBridgeEngine } from './CYLJSBridgeEngine';

/**
 * [EN] A Web component with its JSBridge engine (iOS: `CYLWebView`). Register modules in `onEngineCreated`; it runs
 *      before the page loads. `src` is loaded once, when the controller is attached; load other pages with
 *      `controller.loadUrl`. A `window.prompt` of the page that is not a sync call of the bridge is answered as cancelled;
 *      for your own prompt dialog use a `Web` component and wire the engine yourself (see `CYLJSBridgeEngine`).
 * [CN] 自带 JSBridge 引擎的 Web 组件（iOS：`CYLWebView`）。在 `onEngineCreated` 中注册模块，它在页面加载之前执行。
 *      `src` 只在 controller 绑定时加载一次；其他页面用 `controller.loadUrl` 加载。页面中不属于桥同步调用的 `window.prompt`
 *      按取消应答；需要自己的 prompt 弹窗时，请使用 `Web` 组件并自行接线引擎（见 `CYLJSBridgeEngine`）。
 */
@Component
export struct CYLWebView {
  src: string | Resource = '';
  controller: webview.WebviewController = new webview.WebviewController();
  config: CYLJSBridgeConfig = new CYLJSBridgeConfig();
  onEngineCreated: (engine: CYLJSBridgeEngine) => void = (engine: CYLJSBridgeEngine): void => {};
  onTitleChange: (title: string) => void = (title: string): void => {};
  onProgressChange: (progress: number) => void = (progress: number): void => {};

  private engine?: CYLJSBridgeEngine;
  private scripts: Array<ScriptItem> = [];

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
        this.controller.loadUrl(this.src);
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
