import type { CYLJSBridgeData, CYLJSBridgeModuleRegister, CYLJSBridgeResponseCallback } from './CYLJSBridgeModule';

/**
 * [EN] What the native side sends to the page through `window.CYLJSBridge._handleMessageFromNative`: the answer of a
 *      call, or an event (the formats of the iOS core, TS/types/index.d.ts).
 * [CN] 原生端通过 `window.CYLJSBridge._handleMessageFromNative` 发给页面的内容：调用的应答，或事件（格式与 iOS 核心一致）。
 */
export type CYLJSBridgeNativeMessage =
  | { messageType: 'callback'; callbackId: string; data: CYLJSBridgeData | null }
  | { messageType: 'event'; eventName: string; data: CYLJSBridgeData | null };

function own<T>(record: Record<string, T>, key: string): T | undefined {
  return Object.prototype.hasOwnProperty.call(record, key) ? record[key] : undefined;
}

function text(value: unknown): string {
  return value === null || value === undefined ? '' : String(value);
}

/**
 * [EN] The data of an answer that reports a failure, the same on every platform that is not iOS:
 *      `{error: "moduleNotFound" | "methodNotFound" | "failed", message}` (docs/CrossPlatform.md, "Failures").
 * [CN] 报告失败的应答数据，非 iOS 各平台一致：`{error: "moduleNotFound" | "methodNotFound" | "failed", message}`。
 */
export function cylJSBridgeError(error: 'moduleNotFound' | 'methodNotFound' | 'failed', message: string): CYLJSBridgeData {
  return { error, message };
}

function object(value: unknown): CYLJSBridgeData | null {
  return typeof value === 'object' && value !== null && !Array.isArray(value) ? (value as CYLJSBridgeData) : null;
}

/**
 * [EN] Routes the page's calls to the JavaScript modules, with the rules of the Android core's dispatcher
 *      (`CYLJSBridgeMessageDispatcher.kt`): text that is not JSON is ignored; an unknown module, an unknown method and a
 *      method that throws are answered with `cylJSBridgeError` when the call has a `callbackId`;
 *      a call with a `callbackId` is answered once per call of its callback with `{messageType: "callback", callbackId, data}`;
 *      `methodInvokeMapper` is followed one level. It has no React Native import, so it is tested with `node --test`.
 *      Not here, because the hosted native core does them before a call reaches JavaScript: the "first message makes the
 *      bridge ready" rule (the component's `onBridgeReady`) and sync calls (native modules only). JavaScript has one
 *      thread, so there is no `methodInvokeExecutor`.
 * [CN] 按 Android 核心分发器（`CYLJSBridgeMessageDispatcher.kt`）的规则，把页面的调用分发给 JavaScript 模块：非 JSON 文本被忽略；
 *      未知模块、未知方法、抛出异常的方法在调用带 `callbackId` 时以 `cylJSBridgeError` 应答；
 *      带 `callbackId` 的调用通过 `{messageType: "callback", callbackId, data}` 应答；`methodInvokeMapper` 只映射一层。
 *      本文件不引用 React Native，可用 `node --test` 测试。「第一条消息即桥就绪」（组件的 `onBridgeReady`）与同步调用（仅原生模块）
 *      由被封装的原生核心在调用到达 JavaScript 之前处理，不在此处。JavaScript 只有一个线程，因此没有 `methodInvokeExecutor`。
 */
export class CYLJSBridgeMessageDispatcher {
  private moduleRegister: CYLJSBridgeModuleRegister;
  private sendToPage: (message: CYLJSBridgeNativeMessage) => void;

  /**
   * @param sendToPage [EN] delivers a message to the page; the component does it with a native command.
   *                   [CN] 把消息送达页面；组件通过原生命令完成。
   */
  constructor(moduleRegister: CYLJSBridgeModuleRegister, sendToPage: (message: CYLJSBridgeNativeMessage) => void) {
    this.moduleRegister = moduleRegister;
    this.sendToPage = sendToPage;
  }

  /**
   * [EN] A call of the page, as JSON text `{module, method, data, callbackId}`.
   * [CN] 页面的一次调用，JSON 文本 `{module, method, data, callbackId}`。
   */
  dispatchMessageFromJS(messageJson: string): void {
    let message: unknown;
    try {
      message = JSON.parse(messageJson);
    } catch {
      return;
    }
    this.dispatchMessage(message);
  }

  /**
   * [EN] The same call, already parsed; anything that is not an object is ignored.
   * [CN] 同一调用（已解析）；不是对象的内容会被忽略。
   */
  dispatchMessage(value: unknown): void {
    const message = object(value);
    if (!message) {
      return;
    }
    const callbackId = text(message.callbackId);
    const callback: CYLJSBridgeResponseCallback | null = callbackId
      ? (responseData) => this.sendToPage({ messageType: 'callback', callbackId, data: object(responseData) })
      : null;
    this.invoke(text(message.module), text(message.method), object(message.data), callback);
  }

  /**
   * [EN] Sends an event to the page: `window.CYLJSBridge.on(eventName, callback)`.
   * [CN] 向页面发送事件：`window.CYLJSBridge.on(eventName, callback)`。
   */
  dispatchEvent(eventName: string, data?: CYLJSBridgeData | null): void {
    this.sendToPage({ messageType: 'event', eventName, data: object(data) });
  }

  private invoke(
    moduleName: string,
    methodName: string,
    data: CYLJSBridgeData | null,
    callback: CYLJSBridgeResponseCallback | null
  ): void {
    if (!moduleName || !methodName) {
      callback?.(cylJSBridgeError('moduleNotFound', 'the message names no module or no method'));
      return;
    }
    let module = this.moduleRegister.getModule(moduleName);
    if (!module) {
      callback?.(cylJSBridgeError('moduleNotFound', moduleName));
      return;
    }
    let method = methodName;
    const mapped = own(module.methodInvokeMapper, methodName)?.split('.');
    if (mapped && mapped.length === 2) {
      module = this.moduleRegister.getModule(mapped[0]!);
      if (!module) {
        callback?.(cylJSBridgeError('moduleNotFound', mapped[0]!));
        return;
      }
      method = mapped[1]!;
    }
    const target = own(module.methods, method);
    const name = module.moduleName + '.' + method;
    if (!target) {
      callback?.(cylJSBridgeError('methodNotFound', name));
      return;
    }
    // [EN] A method that throws, or whose promise rejects, is answered as failed: the page must not wait for ever.
    // [CN] 方法抛出异常或其 promise 被拒绝时按失败应答：页面不能一直等待。
    const failed = (error: unknown) => callback?.(cylJSBridgeError('failed', name + ': ' + String(error)));
    try {
      const result: unknown = target(data, callback);
      if (typeof (result as PromiseLike<unknown> | undefined)?.then === 'function') {
        (result as PromiseLike<unknown>).then(undefined, failed);
      }
    } catch (error) {
      failed(error);
    }
  }
}
