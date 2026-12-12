// [EN] Plain TypeScript with no ArkUI or ArkWeb import, so `node --test` runs it (test/CYLJSBridgeMessageDispatcher.test.mjs).
// [CN] 纯 TypeScript，不导入 ArkUI 与 ArkWeb，因此 `node --test` 可以运行（test/CYLJSBridgeMessageDispatcher.test.mjs）。
import type {
  CYLJSBridgeData, CYLJSBridgeExecutor, CYLJSBridgeModuleRegister, CYLJSBridgeResponseCallback
} from './CYLJSBridgeModule';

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
 *      `window.KKJSBridge._handleMessageFromNative(string)`. The behaviour is that of the Android dispatcher
 *      (Example-Android/cylwebview, CYLJSBridgeMessageDispatcher.kt).
 * [CN] 在页面与模块之间分发消息。消息格式与 iOS 核心一致；行为与 Android 的分发器相同。
 */
export class CYLJSBridgeMessageDispatcher {
  /** [EN] Called once, with the first message of the page (the bridge is ready). [CN] 收到页面第一条消息时调用一次（桥已就绪）。 */
  onFirstMessage: (() => void) | null = null;
  private receivedMessage: boolean = false;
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

  /** [EN] A message the page posted, as JSON text. [CN] 页面发来的消息（JSON 文本）。 */
  dispatchMessageFromJS(messageJson: string): void {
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
    const callback: CYLJSBridgeResponseCallback | null = callbackId === '' ? null : (responseData: CYLJSBridgeData): void => {
      this.sendToJS({ 'messageType': 'callback', 'callbackId': callbackId, 'data': responseData ?? null });
    };
    this.invoke(cylText(message['module']), cylText(message['method']), cylData(message['data']), callback, false);
  }

  /** [EN] A call from native code into a module. [CN] 来自原生代码的模块调用。 */
  dispatchCall(module: string, method: string, data: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null): void {
    this.invoke(module, method, data, callback, false);
  }

  /** [EN] Sends an event to the page: `window.KKJSBridge.on(eventName, callback)`. [CN] 向页面发送事件。 */
  dispatchEvent(eventName: string, data: CYLJSBridgeData): void {
    this.sendToJS({ 'messageType': 'event', 'eventName': eventName, 'data': data ?? null });
  }

  /**
   * [EN] A sync call: the text the page gave to `window.prompt("KKJSBridge", text)`. The method runs in the caller and
   *      must call its callback before it returns. Returns the JSON text for the page, or null (no module, no answer,
   *      an empty answer: the same as iOS).
   * [CN] 同步调用：页面传给 `window.prompt("KKJSBridge", text)` 的文本。方法在调用方执行，且必须在返回前调用回调。
   *      返回给页面的 JSON 文本；无模块、无应答或应答为空时返回 null（与 iOS 相同）。
   */
  handleSyncCall(text: string | null | undefined): string | null {
    const message = cylJSONObject(text);
    if (message === null) {
      return null;
    }
    let result: CYLJSBridgeData = null;
    this.invoke(cylText(message['module']), cylText(message['method']), cylData(message['data']), (responseData: CYLJSBridgeData): void => {
      result = responseData;
    }, true);
    const answer = result as CYLJSBridgeData;
    return answer !== null && answer !== undefined && Object.keys(answer).length > 0 ? JSON.stringify(answer) : null;
  }

  private invoke(moduleName: string, methodName: string, data: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null, sync: boolean): void {
    if (moduleName === '' || methodName === '') {
      return;
    }
    let module = this.moduleRegister.getModule(moduleName);
    if (module === undefined) {
      return;
    }
    let method = methodName;
    const mapped = module.methodInvokeMapper?.get(methodName)?.split('.');
    if (mapped !== undefined && mapped.length === 2) {
      module = this.moduleRegister.getModule(mapped[0]);
      if (module === undefined) {
        return;
      }
      method = mapped[1];
    }
    const target = module.methods.get(method);
    if (target === undefined) {
      return;
    }
    if (sync) {
      target(data, callback);
    } else {
      (module.methodInvokeExecutor ?? this.mainExecutor)((): void => target(data, callback));
    }
  }

  private sendToJS(message: Record<string, Object | null>): void {
    // [EN] JSON text is a JavaScript string literal once U+2028 and U+2029 are escaped. [CN] 转义 U+2028 与 U+2029 后，JSON 文本即 JavaScript 字符串字面量。
    const literal = JSON.stringify(JSON.stringify(message)).replace(/\u2028/g, '\\u2028').replace(/\u2029/g, '\\u2029');
    this.evaluateJavaScript('window.KKJSBridge&&window.KKJSBridge._handleMessageFromNative(' + literal + ')');
  }
}
