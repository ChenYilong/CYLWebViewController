/// <reference path="../types/index.d.ts" />
import * as FetchHook from "./lib/fetch.js"
import { CYLJSBridgeIframe } from "./util/CYLJSBridgeUtil"
import { CYLJSBridge } from "./bridge/CYLJSBridge"
import { _CYLJSBridgeFormData } from "./hook/CYLJSBridgeFormDataHook"
import { _CYLJSBridgeCOOKIE } from "./hook/CYLJSBridgeCookieHook"
import { _CYLJSBridgeXHR } from "./hook/CYLJSBridgeAjaxHook"

var init = function() {
  if (window.CYLJSBridge) {
    return;
  }

  /**
   * CYLJSBridge 配置
   */
  class CYLJSBridgeConfig {
    public static ajaxHook: boolean = false;
    public static relaysPageSwitch: boolean = false;
    public static cookieSetHook: boolean = true;
    public static cookieGetHook: boolean = true;
    
    /**
     * 开启 ajax hook
     */
    public static enableAjaxHook: Function = (enable: boolean, fromNative?: boolean) => {
      // [EN] A call made by the page (one argument) goes to the app first: the app stops or restarts the
      // [EN] interception of this web view and then calls back with the second argument set. Until then the page
      // [EN] keeps its hook, so a request sent in between keeps its body. (Before, the flag changed in the page only,
      // [EN] the app went on intercepting, and every POST after it lost its body.)
      // [CN] 页面自己的调用（一个参数）先发给 App：App 停止或恢复对本 WebView 的拦截，然后带着第二个参数回调。
      // [CN] 在此之前页面保持 hook，期间发出的请求仍保留 body。（此前只有页面内的标志改变，App 继续拦截，
      // [CN] 之后的每个 POST 都丢失 body。）
      // [EN] Only a native side that has called with the second argument (iOS) takes part in this relay: another
      // [EN] platform (Android) calls with one argument and the hook is switched directly.
      // [CN] 只有调用过带第二个参数的原生端（iOS）才参与此转发：其他平台（Android）以一个参数调用，直接切换 hook。
      if (fromNative) {
        CYLJSBridgeConfig.relaysPageSwitch = true;
      } else if (CYLJSBridgeConfig.relaysPageSwitch) {
        window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'setAjaxHookEnabled', { enable: enable ? 1 : 0 });
        return;
      }
      if (enable) {
        CYLJSBridgeConfig.ajaxHook = true;
        window._CYLJSBridgeXHR.enableAjaxHook(true);
        FetchHook.enableFetchHook(true);
      } else {
        CYLJSBridgeConfig.ajaxHook = false;
        window._CYLJSBridgeXHR.enableAjaxHook(false);
        FetchHook.enableFetchHook(false);
      }
    };

    /**
     * 开启 cookie set hook
     */
    public static enableCookieSetHook: Function = (enable: boolean) => {
      CYLJSBridgeConfig.cookieSetHook = enable;
    };

    /**
     * 开启 cookie get hook
     */
    public static enableCookieGetHook: Function = (enable: boolean) => {
      CYLJSBridgeConfig.cookieGetHook = enable;
    };

    /**
     * bridge Ready
     */
    public static bridgeReady: Function = () => {
      _CYLJSBridgeCOOKIE.ready();
      // 告诉 H5 新的 CYLJSBridge 已经 ready
      let CYLJSBridgeReadyEvent: Event = document.createEvent("Events");
      CYLJSBridgeReadyEvent.initEvent("CYLJSBridgeReady");
      document.dispatchEvent(CYLJSBridgeReadyEvent);
    };
  }

  // 初始化 CYLJSBridge 并设为全局对象
  window.CYLJSBridge = new CYLJSBridge();
  // 设置 CYLJSBridgeConfig 为全局对象
  window.CYLJSBridgeConfig = CYLJSBridgeConfig;
  // 设置 _CYLJSBridgeXHR 为全局对象
  window._CYLJSBridgeXHR = _CYLJSBridgeXHR;

  // iframe 内处理来自父 window 的消息
  CYLJSBridgeIframe.addMessageListener();
  CYLJSBridgeIframe.addAjaxMessageListener();
  // 安装 iframe hook： 设置 iframe 的 sandbox 属性
  CYLJSBridgeIframe.setupHook();

  // 安装 formData hook
  _CYLJSBridgeFormData.setupHook();

  // 安装 cookie hook
  _CYLJSBridgeCOOKIE.setupHook();

  // 安装 ajax hook
  _CYLJSBridgeXHR.setupHook();
  
  // JSBridge 安装完毕
  window.CYLJSBridgeConfig.bridgeReady();
};
init();
export default window.CYLJSBridge;

