// [EN] Plain TypeScript with no ArkUI or ArkWeb import, so `node --test` runs it (test/CYLJSBridgeMessageDispatcher.test.mjs).
// [CN] 纯 TypeScript，不导入 ArkUI 与 ArkWeb，因此 `node --test` 可以运行（test/CYLJSBridgeMessageDispatcher.test.mjs）。
import type {
  CYLJSBridgeData, CYLJSBridgeExecutor, CYLJSBridgeModuleRegister, CYLJSBridgeResponseCallback
} from './CYLJSBridgeModule';
import { cylFrameOriginOf } from './CYLJSBridgeFrameOrigin';

/** [EN] The JSON object in a text, or null (broken JSON, or JSON that is not an object). [CN] 文本中的 JSON 对象；JSON 无效或不是对象时为 null。 */
function cylJSONObject(text: string | null | undefined): Record<string, Object> | null {
  if (typeof text !== 'string') {
    return null;
  }
  try {
    return cylData(JSON.parse(text));
  } catch (error) {
    return null;
  }
}

function cylData(value: Object | null | undefined): CYLJSBridgeData {
  return value !== null && typeof value === 'object' && !Array.isArray(value) ? value as Record<string, Object> : null;
}

/**
 * [EN] The data of an answer that reports a failure, the same on every platform that is not iOS:
 *      `{error: "moduleNotFound" | "methodNotFound" | "failed", message}` (docs/CrossPlatform.md, "Failures").
 * [CN] 报告失败的应答数据，非 iOS 各平台一致：`{error: "moduleNotFound" | "methodNotFound" | "failed", message}`。
 */
export function cylJSBridgeError(error: string, message: string): Record<string, Object> {
  return { 'error': error, 'message': message };
}

function cylText(value: Object | null | undefined): string {
  if (typeof value === 'string') {
    return value;
  }
  return typeof value === 'number' || typeof value === 'boolean' ? String(value) : '';
}

/**
 * [EN] Routes messages between the page and the modules. The message formats are those of the iOS core
 *      (TS/types/index.d.ts): the page sends `{module, method, data, callbackId}`; native answers
 *      `{messageType: "callback", callbackId, data}` or sends `{messageType: "event", eventName, data}` through
 *      `window.CYLJSBridge._handleMessageFromNative(string)`. The behaviour is that of the Android dispatcher
 *      (Example-Android/cylwebview, CYLJSBridgeMessageDispatcher.kt).
 *      A call that cannot be done (unknown module or method, a method that throws) is answered with
 *      `cylJSBridgeError` when the page gave a callback; a sync call that cannot be done returns null, as on iOS.
 * [CN] 在页面与模块之间分发消息。消息格式与 iOS 核心一致；行为与 Android 的分发器相同。
 *      无法完成的调用（未知模块或方法、方法抛出异常）在页面带回调时以 `cylJSBridgeError` 应答；无法完成的同步调用返回 null，与 iOS 相同。
 */
export class CYLJSBridgeMessageDispatcher {
  /**
   * [EN] Called with the first message of each page (the bridge of that page is ready): the first message at all, and
   *      the first one after every `pageStarted()`.
   * [CN] 每个页面的第一条消息到达时调用（该页面的桥已就绪）：即最初的第一条消息，以及每次 `pageStarted()` 之后的第一条。
   */
  onFirstMessage: (() => void) | null = null;
  private receivedMessage: boolean = false;
  // [EN] Stands for the page whose calls are being answered; a callback keeps the one of the page that made the call. [CN] 代表当前正在应答其调用的页面；每个回调持有发起调用的那个页面的标记。
  private page: number = 0;
  private moduleRegister: CYLJSBridgeModuleRegister;
  private mainExecutor: CYLJSBridgeExecutor;
  private evaluateJavaScript: (script: string) => void;

  /**
   * @param mainExecutor [EN] runs module methods that name no executor. [CN] 执行未指定执行器的模块方法。
   * @param evaluateJavaScript [EN] runs a script in the page. [CN] 在页面中执行脚本。
   */
  constructor(moduleRegister: CYLJSBridgeModuleRegister, mainExecutor: CYLJSBridgeExecutor, evaluateJavaScript: (script: string) => void) {
    this.moduleRegister = moduleRegister;
    this.mainExecutor = mainExecutor;
    this.evaluateJavaScript = evaluateJavaScript;
  }

  /** [EN] A new page starts to load: its first message makes the bridge ready again. [CN] 新页面开始加载：它的第一条消息会再次触发桥就绪。 */
  pageStarted(): void {
    this.receivedMessage = false;
  }

  /**
   * [EN] Releases the callbacks of the calls of the page that goes away (navigation, reload, the end of the web view). An answer a module gives
   *      later is dropped; it would run in the next page, where the same callback id can belong to another call. Called by the owner of the
   *      page's lifecycle (`CYLJSBridgeEngine.releasePageResources`), as on Android.
   * [CN] 释放即将离开的页面（导航、刷新、WebView 销毁）的调用回调。模块之后给出的应答会被丢弃；否则它会在下一个页面中执行，而同一个回调 id
   *      在那里可能属于另一次调用。由页面生命周期的持有者调用（`CYLJSBridgeEngine.releasePageResources`），与 Android 相同。
   */
  releasePageCallbacks(): void {
    this.page++;
  }

  /** [EN] A message the page posted, as JSON text. [CN] 页面发来的消息（JSON 文本）。 */
  dispatchMessageFromJS(messageJson: string, caller: string = 'null'): void {
    const message = cylJSONObject(messageJson);
    if (message === null) {
      return;
    }
    if (!this.receivedMessage) {
      this.receivedMessage = true;
      if (this.onFirstMessage !== null) {
        this.onFirstMessage();
      }
    }
    const callbackId = cylText(message['callbackId']);
    const page = this.page;
    const callback: CYLJSBridgeResponseCallback | null = callbackId === '' ? null : (responseData: CYLJSBridgeData): void => {
      if (page !== this.page) {
        return;
      }
      const answer: Record<string, Object | null> = { 'messageType': 'callback', 'callbackId': callbackId, 'data': responseData ?? null };
      // [EN] "null" is a frame the web view cannot tell: the answer names no origin and goes to the top page.
      // [CN] "null" 表示 WebView 无法识别的 frame：应答不带源，交给顶层页面。
      if (caller !== 'null') {
        answer['frameOrigin'] = cylFrameOriginOf(caller);
      }
      this.sendToJS(answer);
    };
    this.invoke(cylText(message['module']), cylText(message['method']), cylData(message['data']), callback, false, caller);
  }

  /** [EN] A call from native code into a module. [CN] 来自原生代码的模块调用。 */
  dispatchCall(module: string, method: string, data: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null): void {
    this.invoke(module, method, data, callback, false);
  }

  /** [EN] Sends an event to the page: `window.CYLJSBridge.on(eventName, callback)`. [CN] 向页面发送事件。 */
  dispatchEvent(eventName: string, data: CYLJSBridgeData): void {
    this.sendToJS({ 'messageType': 'event', 'eventName': eventName, 'data': data ?? null });
  }

  /**
   * [EN] A sync call: the text the page gave to `window.prompt("CYLJSBridge", text)`. The method runs in the caller and
   *      must call its callback before it returns. Returns the JSON text for the page, or null (no module, no answer,
   *      an empty answer: the same as iOS).
   * [CN] 同步调用：页面传给 `window.prompt("CYLJSBridge", text)` 的文本。方法在调用方执行，且必须在返回前调用回调。
   *      返回给页面的 JSON 文本；无模块、无应答或应答为空时返回 null（与 iOS 相同）。
   */
  handleSyncCall(text: string | null | undefined, caller: string = 'null'): string | null {
    const message = cylJSONObject(text);
    if (message === null) {
      return null;
    }
    let result: CYLJSBridgeData = null;
    this.invoke(cylText(message['module']), cylText(message['method']), cylData(message['data']), (responseData: CYLJSBridgeData): void => {
      result = responseData;
    }, true, caller);
    const answer = result as CYLJSBridgeData;
    return answer !== null && answer !== undefined && Object.keys(answer).length > 0 ? JSON.stringify(answer) : null;
  }

  private invoke(moduleName: string, methodName: string, data: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null, sync: boolean,
    caller: string | null = null): void {
    if (moduleName === '' || methodName === '') {
      this.fail(callback, sync, 'moduleNotFound', 'the message names no module or no method');
      return;
    }
    let module = this.moduleRegister.getModule(moduleName);
    if (module === undefined) {
      this.fail(callback, sync, 'moduleNotFound', moduleName);
      return;
    }
    let method = methodName;
    const mapped = module.methodInvokeMapper?.get(methodName)?.split('.');
    if (mapped !== undefined && mapped.length === 2) {
      module = this.moduleRegister.getModule(mapped[0]);
      if (module === undefined) {
        this.fail(callback, sync, 'moduleNotFound', mapped[0]);
        return;
      }
      method = mapped[1];
    }
    const name = module.moduleName + '.' + method;
    const target = module.methods.get(method);
    if (target === undefined) {
      this.fail(callback, sync, 'methodNotFound', name);
      return;
    }
    // [EN] A method that throws is answered as failed: the page must not wait for ever. [CN] 方法抛出异常时按失败应答：页面不能一直等待。
    const run = (): void => {
      try {
        target(data, callback, caller, sync);
      } catch (error) {
        this.fail(callback, sync, 'failed', name + ': ' + String(error));
      }
    };
    if (sync) {
      run();
    } else {
      (module.methodInvokeExecutor ?? this.mainExecutor)(run);
    }
  }

  // [EN] A sync call keeps the iOS behaviour: no answer, the page gets null. [CN] 同步调用保持 iOS 的行为：不应答，页面得到 null。
  private fail(callback: CYLJSBridgeResponseCallback | null, sync: boolean, error: string, message: string): void {
    if (!sync && callback !== null) {
      callback(cylJSBridgeError(error, message));
    }
  }

  private sendToJS(message: Record<string, Object | null>): void {
    // [EN] JSON text is a JavaScript string literal once U+2028 and U+2029 are escaped. [CN] 转义 U+2028 与 U+2029 后，JSON 文本即 JavaScript 字符串字面量。
    const literal = JSON.stringify(JSON.stringify(message)).replace(/\u2028/g, '\\u2028').replace(/\u2029/g, '\\u2029');
    this.evaluateJavaScript('window.CYLJSBridge&&window.CYLJSBridge._handleMessageFromNative(' + literal + ')');
  }
}
