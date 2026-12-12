/*
 * [EN] Injected after the bridge script on the platforms that are not iOS. The Cookie hooks exist because WKWebView
 *      keeps its cookies in another process; the other web views share one cookie store with the app, so the hooks
 *      are switched off. window.KKJSBridge is the legacy alias of decision 7.
 *      The Ajax hook is switched off for good: it sends every XHR, fetch, form and beacon body to the native module
 *      "ajax" first and sends the request only when that module has answered. Only the iOS core has that module (and
 *      the request interception the cached body is for), so on these platforms a page that turned the hook on would
 *      never send its requests. enableAjaxHook is therefore a function that does nothing here; requests go out as the
 *      web view sends them.
 * [CN] 非 iOS 平台在桥接脚本之后注入。Cookie hook 是为 WKWebView 的跨进程 Cookie 而设；其他 WebView 与 App 共用 Cookie 存储，故关闭。
 *      Ajax hook 被永久关闭：它会先把每个 XHR、fetch、表单与 beacon 的 body 交给原生模块 "ajax"，待其应答后才发送请求。
 *      只有 iOS 核心有该模块（以及缓存 body 所服务的请求拦截），在这些平台上开启 hook 的页面将永远发不出请求。
 *      因此这里的 enableAjaxHook 是空函数；请求按 WebView 原本的方式发出。
 */
(function () {
  if (window.CYLJSBridgeConfig) {
    window.CYLJSBridgeConfig.enableCookieSetHook(false);
    window.CYLJSBridgeConfig.enableCookieGetHook(false);
    window.CYLJSBridgeConfig.enableAjaxHook(false);
    window.CYLJSBridgeConfig.enableAjaxHook = function (enable) {
      if (enable && window.console) console.log('CYLJSBridge: the Ajax hook exists on iOS only; enableAjaxHook(true) is ignored');
    };
  }
  if (window.CYLJSBridge && !window.CYLJSBridge) window.CYLJSBridge = window.CYLJSBridge;
})();
