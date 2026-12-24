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
  // [EN] Android answers the calling frame on the object it posted to. [CN] Android 在发消息所用的对象上直接应答调用 frame。
  var native = window.CYLJSBridgeNative;
  if (native && typeof native.addEventListener === 'function' && !native.cylListening) {
    try { native.cylListening = true; } catch (e) {}
    native.addEventListener('message', function (event) {
      var message;
      try { message = JSON.parse(event.data); } catch (e) { return; }
      if (message && message.messageType) {
        if (window.CYLJSBridge) window.CYLJSBridge._handleMessageFromNative(event.data, true);
      } else if (message && message.ajaxType && window._CYLJSBridgeXHR) {
        window._CYLJSBridgeXHR.setProperties(event.data, true);
      }
    });
  }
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
