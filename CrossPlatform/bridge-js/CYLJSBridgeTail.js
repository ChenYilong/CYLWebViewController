/*
 * [EN] Injected after the bridge script on the platforms that are not iOS. The Cookie hooks exist because WKWebView
 *      keeps its cookies in another process; the other web views share one cookie store with the app, so the hooks
 *      are switched off. window.CYLJSBridge is the alias of decision 7.
 * [CN] 非 iOS 平台在桥接脚本之后注入。Cookie hook 是为 WKWebView 的跨进程 Cookie 而设；其他 WebView 与 App 共用 Cookie 存储，故关闭。
 */
(function () {
  if (window.KKJSBridgeConfig) {
    window.KKJSBridgeConfig.enableCookieSetHook(false);
    window.KKJSBridgeConfig.enableCookieGetHook(false);
  }
  if (window.KKJSBridge && !window.CYLJSBridge) window.CYLJSBridge = window.KKJSBridge;
})();
