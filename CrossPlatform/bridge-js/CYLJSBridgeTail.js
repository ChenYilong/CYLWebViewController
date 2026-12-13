/*
 * [EN] Injected after the bridge script on the platforms that are not iOS. The Cookie hooks exist because WKWebView
 *      keeps its cookies in another process; the other web views share one cookie store with the app, so the hooks
 *      are switched off.
 *      The Ajax hook is switched off for good: it sends every XHR, fetch, form and beacon body to the native module
 *      "ajax" first and sends the request only when that module has answered. This script's native side has no such
 *      module (nor the request interception the cached body is for), so a page that turned the hook on would never
 *      send its requests. enableAjaxHook is therefore a function that does nothing here; requests go out as the web
 *      view sends them. Android has the other variant of the hook, where native code sends the request: a script of
 *      its own with CYLJSBridgeAjaxHookTail.js, injected with CYLJSBridgeConfig(enableAjaxHook = true).
 * [CN] 非 iOS 平台在桥接脚本之后注入。Cookie hook 是为 WKWebView 的跨进程 Cookie 而设；其他 WebView 与 App 共用 Cookie 存储，故关闭。
 *      Ajax hook 被永久关闭：它会先把每个 XHR、fetch、表单与 beacon 的 body 交给原生模块 "ajax"，待其应答后才发送请求。
 *      只有 iOS 核心有该模块（以及缓存 body 所服务的请求拦截），在这些平台上开启 hook 的页面将永远发不出请求。
 *      因此这里的 enableAjaxHook 是空函数；请求按 WebView 原本的方式发出。Android 另有由原生发送请求的 hook 方案：
 *      使用独立的脚本与 CYLJSBridgeAjaxHookTail.js，通过 CYLJSBridgeConfig(enableAjaxHook = true) 注入。
 */
(function () {
  if (window.CYLJSBridgeConfig) {
    window.CYLJSBridgeConfig.enableCookieSetHook(false);
    window.CYLJSBridgeConfig.enableCookieGetHook(false);
    // [EN] The second argument marks the call as made by the app: a call with one argument is sent to native first.
    // [CN] 第二个参数表示该调用来自 App：只有一个参数的调用会先发给原生。
    window.CYLJSBridgeConfig.enableAjaxHook(false, true);
    window.CYLJSBridgeConfig.enableAjaxHook = function (enable) {
      if (enable && window.console) console.log('CYLJSBridge: the Ajax hook is off in this web view; enableAjaxHook(true) is ignored (Android: CYLJSBridgeConfig(enableAjaxHook = true))');
    };
  }
})();
