/// <reference path="../../types/index.d.ts" />
import { CYLJSBridgeIframe } from "../util/CYLJSBridgeUtil"

/**
 * 建立与 native 的数据通信
 */
export class CYLJSBridge {
  private uniqueId: number; // 用于记录标记唯一的函数回调
  private framePrefix: string; // [EN] random per frame [CN] 每个 frame 随机生成
  private callbackCache: { [key: string]: CYL.Callback }; // 用于 H5 监听来自 Native 的回调
  private eventCallbackCache: { [key: string]: [CYL.EventCallback] }; // 用于处理来自 Native 的事件

  constructor() {
    // [CN] 每个 frame 从随机值开始，避免主页面与 iframe 的 callbackId 相同而互相消费回调（issue #79）。
    // [EN] Start each frame at a random value so the main page and its iframes never share a callbackId and
    // [EN] consume each other's callbacks (issue #79).
    this.uniqueId = Math.floor(Math.random() * 1000000) + 1;
    // [EN] A random prefix per frame plus the counter makes the id unique, not only unlikely to collide.
    // [CN] 每个 frame 的随机前缀加上计数器，使 id 唯一，而不仅仅是不太可能冲突。
    this.framePrefix = Math.random().toString(36).slice(2, 10);
    this.callbackCache = {};
    this.eventCallbackCache = {};
  }

  /**
   * 调用 Natvie 方法
   * @param module 模块
   * @param method 方法
   * @param data 数据
   * @param callback 调用回调
   */
  private callNative(module: string, method: string, data: {}, callback?: CYL.Callback) {
    let message: CYL.SendMessage = {
      module: module || 'default',
      method,
      data : data,
      callbackId: null
    };

    if (callback) {
      // 拼装 callbackId
      const callbackId: string =  'cb_' + message.module + '_' + method + '_' + this.framePrefix + '_' + (this.uniqueId++) + '_' + new Date().getTime();
      // 缓存 callback，用于在 Native 处理完消息后，通知 H5
      this.callbackCache[callbackId] = callback;
      // 追加 callbackId 属性
      message.callbackId = callbackId;
    }

    // 发送消息给 Native
    window.webkit.messageHandlers.CYLJSBridgeMessage.postMessage(message);
  }

  /**
   * 用于处理来自 Native 的消息
   * @param callbackMessage 回调消息
   */
  public _handleMessageFromNative(messageString: string, direct?: boolean) {
    let callbackMessage: CYL.CallbackMessage = JSON.parse(messageString);
    // [EN] An answer to a call of this frame stays here. [CN] 本 frame 自己调用的应答不再转发。
    let own: boolean = false;
    if (callbackMessage.messageType === CYL.MessageType.Callback) { // 回调消息
      let callback: CYL.Callback = this.callbackCache[callbackMessage.callbackId];
      if (callback && CYLJSBridgeIframe.isForThisFrame(callbackMessage)) { // 执行 callback 回调，并删除缓存的 callback
        own = true;
        callback(callbackMessage.data);
        this.callbackCache[callbackMessage.callbackId] = null;
        delete this.callbackCache[callbackMessage.callbackId];
      }
    } else if (callbackMessage.messageType === CYL.MessageType.Event) { // 事件消息
      // 支持批量事件调用
      let obsevers: [CYL.EventCallback] = this.eventCallbackCache[callbackMessage.eventName];
      if (obsevers) {
        for(let i = 0; i < obsevers.length; i++) {
          let eventCallback: CYL.EventCallback = obsevers[i];
          if (eventCallback) {
            eventCallback(callbackMessage.data);
          }
        }
      }
    }

    // 处理有 iframe 的情况
    // [EN] What arrived on the native object is already in its frame. [CN] 经原生对象到达的消息已经在它的 frame 中。
    if (!own && !direct) {
      CYLJSBridgeIframe.dispatchMessage(messageString, callbackMessage.messageType === CYL.MessageType.Event);
    }
  }

  /**
   * 异步调用方法
   * @param module 模块
   * @param method 方法
   * @param data 数据
   * @param callback 调用回调
   */
  public call(module: string, method: string, data: {}, callback?: CYL.Callback) {
    this.callNative(module, method, data, callback);
  }

  /**
   * 同步调用方法
   * @param module 模块
   * @param method 方法
   * @param data 数据
   */
  public syncCall(module: string, method: string, data: {}) : any {
    function call() : any {
      let message: CYL.SendMessage = {
        module: module || 'default',
        method,
        data : data,
      };
  
      const messageString: string = JSON.stringify(message);
      let response: any = window.prompt("CYLJSBridge", messageString);
      return response ? JSON.parse(response) : null;
    }

    try {
			return call();
		} catch(e) {
      // https://developer.mozilla.org/en-US/docs/Web/API/WindowEventHandlers/onbeforeunload
			console.log('window.prompt will happen error when beforeunload event triggered', e);
      return null;
    }
  }

  /**
   * 监听事件
   * @param eventName 事件名字
   * @param callback 事件回调
   */
  public on(eventName: string, callback: CYL.EventCallback) {
    // 使用数组，支持多个观察者
    let obsevers: [CYL.EventCallback] = this.eventCallbackCache[eventName];
    if (obsevers) {
      obsevers.push(callback);
    } else {
      obsevers = [callback];
      this.eventCallbackCache[eventName] = obsevers;
    }
  }

  /**
   * 取消监听事件
   * @param eventName 事件名字
   */
  public off(eventName: string) {
    let obsevers: [CYL.EventCallback] = this.eventCallbackCache[eventName];
    if (obsevers && obsevers.length > 0) {
      obsevers.splice(0, obsevers.length);
    }
  }
}