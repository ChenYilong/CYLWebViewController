import { webview } from '@kit.ArkWeb';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { CYLJSBridgeData, CYLJSBridgeModuleRegister, CYLJSBridgeResponseCallback } from './CYLJSBridgeModule';
import { CYLJSBridgeMessageDispatcher } from './CYLJSBridgeMessageDispatcher';

const NATIVE_OBJECT_NAME: string = 'CYLJSBridgeNative';
const SYNC_CALL_PROMPT: string = 'KKJSBridge';
const BRIDGE_SCRIPT_RAWFILE: string = 'cylwebview/CYLJSBridge.js';

/**
 * [EN] Settings of one engine.
 * [CN] 引擎的设置。
 */
export class CYLJSBridgeConfig {
  /**
   * [EN] The pages that get the bridge script: `ScriptItem.scriptRules` of `javaScriptOnDocumentStart`. The default `"*"`
   *      is every page, as on iOS; an app that shows pages it does not own should name its origins.
   * [CN] 注入桥接脚本的页面：`javaScriptOnDocumentStart` 的 `ScriptItem.scriptRules`。默认 `"*"` 与 iOS 相同，即所有页面；
   *      展示非自有页面的 App 应指定来源。
   */
  scriptRules: Array<string> = ['*'];

  /**
   * [EN] The `permission` argument of `WebviewController.registerJavaScriptProxy`: JSON text that names the URLs allowed
   *      to call the native object. Empty (the default) allows every frame of every page.
   * [CN] `WebviewController.registerJavaScriptProxy` 的 `permission` 参数：以 JSON 文本指定可调用原生对象的 URL。
   *      默认为空，即允许所有页面的所有 frame。
   */
  proxyPermission: string = '';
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
 *      the modules. The same pages as on iOS run on it: `window.KKJSBridge` (alias `window.CYLJSBridge`), event
 *      `KKJSBridgeReady`. `CYLWebView` does the wiring below; with your own `Web` component:
 *      `.javaScriptAccess(true)`, `.javaScriptOnDocumentStart(engine.documentStartScripts())`,
 *      `.onControllerAttached(() => { engine.onControllerAttached(); controller.loadUrl(url); })`,
 *      `.onPrompt((event) => engine.handlePrompt(event))`, and `engine.destroy()` in `aboutToDisappear`.
 * [CN] 一个 Web 组件的 JSBridge 引擎：提供待注入的桥接脚本、接收页面消息、管理模块。与 iOS 运行相同的页面。
 *      `CYLWebView` 已完成下列接线；使用自己的 `Web` 组件时需自行接线（见上）。
 */
export class CYLJSBridgeEngine {
  readonly controller: webview.WebviewController;
  readonly config: CYLJSBridgeConfig;
  readonly moduleRegister: CYLJSBridgeModuleRegister = new CYLJSBridgeModuleRegister();

  /** [EN] True after the page's first message. [CN] 收到页面第一条消息后为 true。 */
  isBridgeReady: boolean = false;

  bridgeReadyCallback: ((engine: CYLJSBridgeEngine) => void) | null = null;

  private dispatcher: CYLJSBridgeMessageDispatcher;
  private bridgeScript: string;
  private nativeObject: CYLJSBridgeNativeObject;

  private constructor(controller: webview.WebviewController, context: Context, config: CYLJSBridgeConfig) {
    this.controller = controller;
    this.config = config;
    // [EN] A HAR's rawfiles are built into the app, so the app's resource manager reads them. [CN] HAR 的 rawfile 会并入应用，由应用的资源管理器读取。
    this.bridgeScript = util.TextDecoder.create('utf-8').decodeToString(context.resourceManager.getRawFileContentSync(BRIDGE_SCRIPT_RAWFILE));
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
    this.nativeObject = new CYLJSBridgeNativeObject((message: string): void => {
      this.dispatcher.dispatchMessageFromJS(message);
    });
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
    if (this.config.proxyPermission === '') {
      this.controller.registerJavaScriptProxy(this.nativeObject, NATIVE_OBJECT_NAME, ['postMessage']);
    } else {
      this.controller.registerJavaScriptProxy(this.nativeObject, NATIVE_OBJECT_NAME, ['postMessage'], [], this.config.proxyPermission);
    }
  }

  /**
   * [EN] Call it from `Web.onPrompt` and return its value. It answers the sync calls of the page
   *      (`window.KKJSBridge.syncCall`); for any other prompt it returns false, which ArkWeb treats as a cancelled prompt.
   * [CN] 在 `Web.onPrompt` 中调用并返回其结果。用于应答页面的同步调用；其他 prompt 返回 false，ArkWeb 视为取消。
   */
  handlePrompt(event: OnPromptEvent): boolean {
    if (event.message !== SYNC_CALL_PROMPT) {
      return false;
    }
    // [EN] The page waits inside prompt(), so it is answered even when a module method throws. [CN] 页面阻塞在 prompt() 中，模块方法抛出异常时也必须应答。
    let answer: string | null = null;
    try {
      answer = this.dispatcher.handleSyncCall(event.value);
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
