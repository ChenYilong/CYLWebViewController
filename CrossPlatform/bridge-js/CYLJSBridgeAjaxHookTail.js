/*
 * [EN] Injected after the Ajax hook script (CYLJSBridgeAJAXHook.js of the iOS core) on a platform whose native side
 *      has the module "ajax": Android with CYLJSBridgeConfig(enableAjaxHook = true). The Cookie hooks stay off, as
 *      in CYLJSBridgeTail.js (the web view shares its cookie store with the app, and the native module reads and
 *      saves cookies there). The Ajax hook is turned on: XMLHttpRequest and fetch of the page are sent by native code.
 * [CN] 在原生端具备 "ajax" 模块的平台上（Android，CYLJSBridgeConfig(enableAjaxHook = true)），于 Ajax hook 脚本
 *      （iOS 核心的 CYLJSBridgeAJAXHook.js）之后注入。Cookie hook 与 CYLJSBridgeTail.js 一样保持关闭（WebView 与 App
 *      共用 Cookie 存储，原生模块在其中读写 Cookie）。Ajax hook 被开启：页面的 XMLHttpRequest 与 fetch 由原生代码发送。
 */
(function () {
  if (window.CYLJSBridgeConfig) {
    window.CYLJSBridgeConfig.enableCookieSetHook(false);
    window.CYLJSBridgeConfig.enableCookieGetHook(false);
    window.CYLJSBridgeConfig.enableAjaxHook(true);
  }
})();
