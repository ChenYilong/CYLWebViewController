/*
 * [EN] Transport shim for the platforms that are not iOS. The bridge script of the iOS core (built from TS/src) sends
 *      every message with window.webkit.messageHandlers.CYLJSBridgeMessage.postMessage(message). This file, injected
 *      before that script, gives the page such a handler and forwards the message, as a JSON string, to what the
 *      platform offers: window.CYLJSBridgeNative (Android, HarmonyOS, Flutter) or window.ReactNativeWebView.
 *      The wire names stay those of iOS (docs/CYLWebViewController-Port.md, decision 7), so one page runs everywhere.
 * [CN] 非 iOS 平台的传输垫片。iOS 核心的桥接脚本通过 window.webkit.messageHandlers.CYLJSBridgeMessage.postMessage 发送消息；
 *      本文件在其之前注入，为页面提供同名的 handler，并把消息以 JSON 字符串转发给平台提供的对象：
 *      window.CYLJSBridgeNative（Android、HarmonyOS、Flutter）或 window.ReactNativeWebView。
 */
(function () {
  var handlers = (window.webkit = window.webkit || {}).messageHandlers = (window.webkit.messageHandlers || {});
  if (handlers.CYLJSBridgeMessage) return;
  handlers.CYLJSBridgeMessage = {
    postMessage: function (message) {
      var text = JSON.stringify(message);
      if (window.CYLJSBridgeNative && typeof window.CYLJSBridgeNative.postMessage === 'function') {
        window.CYLJSBridgeNative.postMessage(text);
      } else if (window.ReactNativeWebView && typeof window.ReactNativeWebView.postMessage === 'function') {
        window.ReactNativeWebView.postMessage(text);
      } else if (window.console) {
        console.log('CYLJSBridge: no native transport in this web view');
      }
    }
  };
})();
