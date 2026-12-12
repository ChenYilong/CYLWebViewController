/// <reference path="../types/index.d.ts" />
import * as FetchHook from "./lib/fetch.js"
import { CYLJSBridgeIframe } from "./util/CYLJSBridgeUtil"
import { CYLJSBridge } from "./bridge/CYLJSBridge"
import { _CYLJSBridgeFormData } from "./hook/CYLJSBridgeFormDataHook"
import { _CYLJSBridgeCOOKIE } from "./hook/CYLJSBridgeCookieHook"
import { _CYLJSBridgeXHR } from "./hook/CYLJSBridgeAjaxProtocolHook"
import { _CYLJSBridgeSendBeaconHook } from "./hook/CYLJSBridgeSendBeaconHook"

var init = function() {
  if (window.CYLJSBridge) {
    return;
  }

  /**
   * CYLJSBridge 配置
   */
  class CYLJSBridgeConfig {
    public static ajaxHook: boolean = false;
    public static cookieSetHook: boolean = true;
    public static cookieGetHook: boolean = true;
    
    /**
     * 开启 ajax hook
     */
    public static enableAjaxHook: Function = (enable: boolean) => {
      if (enable) {
        CYLJSBridgeConfig.ajaxHook = true;
        FetchHook.enableFetchHook(true);
      } else {
        CYLJSBridgeConfig.ajaxHook = false;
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
      // [EN] Legacy event name of the upstream library. [CN] 上游库的旧事件名。
      let legacyReadyEvent: Event = document.createEvent("Events");
      legacyReadyEvent.initEvent("KKJSBridgeReady");
      document.dispatchEvent(legacyReadyEvent);
    };
  }

  // 初始化 CYLJSBridge 并设为全局对象
  window.CYLJSBridge = new CYLJSBridge();
  // [EN] `window.KKJSBridge` is the legacy name of the upstream library; it is an alias so old pages keep working.
  // [CN] `window.KKJSBridge` 是上游库的旧名称，仅作别名，旧页面无需修改。
  (window as any).KKJSBridge = window.CYLJSBridge;
  // 设置 CYLJSBridgeConfig 为全局对象
  window.CYLJSBridgeConfig = CYLJSBridgeConfig;
  // 设置 _CYLJSBridgeXHR 为全局对象
  window._CYLJSBridgeXHR = _CYLJSBridgeXHR;

  // iframe 内处理来自父 window 的消息
  CYLJSBridgeIframe.addMessageListener();
  // 安装 iframe hook： 设置 iframe 的 sandbox 属性
  CYLJSBridgeIframe.setupHook();

  // 安装 formData hook
  _CYLJSBridgeFormData.setupHook();

  // 安装 cookie hook
  _CYLJSBridgeCOOKIE.setupHook();

  // 安装 sendBeacon hook（上游 PR #72）
  _CYLJSBridgeSendBeaconHook.setupHook();

  // 安装 ajax hook
  _CYLJSBridgeXHR.setupHook();
  
  // JSBridge 安装完毕
  window.CYLJSBridgeConfig.bridgeReady();
};
init();
export default window.CYLJSBridge;