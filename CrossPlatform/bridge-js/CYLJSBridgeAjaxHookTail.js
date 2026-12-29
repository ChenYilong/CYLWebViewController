/*
 * [EN] Injected after the Ajax hook script (CYLJSBridgeAJAXHook.js of the iOS core) on a platform whose native side
 *      has the module "ajax": Android with CYLJSBridgeConfig(enableAjaxHook = true). The Cookie hooks stay off, as
 *      in CYLJSBridgeTail.js (the web view shares its cookie store with the app, and the native module reads and
 *      saves cookies there). The Ajax hook is turned on: XMLHttpRequest and fetch of the page are sent by native code.
 * [CN] 在原生端具备 "ajax" 模块的平台上（Android，CYLJSBridgeConfig(enableAjaxHook = true)），于 Ajax hook 脚本
 *      （iOS 核心的 CYLJSBridgeAJAXHook.js）之后注入。Cookie hook 与 CYLJSBridgeTail.js 一样保持关闭（WebView 与 App
 *      共用 Cookie 存储，原生模块在其中读写 Cookie）。Ajax hook 被开启：页面的 XMLHttpRequest 与 fetch 由原生代码发送。
 */
/*
 * [EN] Page rules (`ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules`): when they are not the default, native code
 *      puts `window.__CYLAjaxPageRules={included,excluded}` in front of this script. A frame outside them is not hooked and
 *      keeps its own XMLHttpRequest and fetch. Native code checks every request against the same rules again. The
 *      matching is that of `allowedOriginRules`, over the frame's origin (`window.origin`; a file: page: its address).
 * [CN] 页面规则（`ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules`）：非默认值时，原生在本脚本前放置
 *      `window.__CYLAjaxPageRules={included,excluded}`。规则之外的 frame 不安装 hook，保留自身的 XMLHttpRequest 与 fetch。
 *      原生端会用相同规则再次检查每个请求。匹配方式与 `allowedOriginRules` 相同，对象为 frame 的源（`window.origin`；file: 页面取其地址）。
 */
(function () {
  var rules = window.__CYLAjaxPageRules;
  if (rules !== undefined) {
    delete window.__CYLAjaxPageRules;
  }

  function parse(text) {
    var separator = text.indexOf('://');
    if (separator <= 0) return null;
    var scheme = text.slice(0, separator).toLowerCase();
    var authority = text.slice(separator + 3).split(/[/?#]/)[0];
    authority = authority.slice(authority.lastIndexOf('@') + 1);
    var host = authority;
    var port = -1;
    if (scheme === 'http' || scheme === 'ws') port = 80;
    else if (scheme === 'https' || scheme === 'wss') port = 443;
    var bracket = authority.indexOf(']:');
    var colon = authority.lastIndexOf(':');
    if (authority.charAt(0) === '[') colon = bracket < 0 ? -1 : bracket + 1;
    if (colon >= 0) {
      host = authority.slice(0, colon);
      var digits = authority.slice(colon + 1);
      if (!/^\d+$/.test(digits)) return null;
      port = Number(digits);
    }
    return { scheme: scheme, host: host.toLowerCase(), port: port };
  }

  function matches(list, origin) {
    if (list.indexOf('*') >= 0) return true;
    if (origin === null) return false;
    return list.some(function (rule) {
      var pattern = parse(rule);
      if (pattern === null || pattern.scheme !== origin.scheme) return false;
      if (pattern.host === '') return true;
      if (pattern.port !== origin.port) return false;
      if (pattern.host.indexOf('*.') !== 0) return pattern.host === origin.host;
      var suffix = pattern.host.slice(1);
      return origin.host.length > suffix.length && origin.host.slice(-suffix.length) === suffix;
    });
  }

  function hooked() {
    if (rules === undefined) return true;
    var address = window.location.protocol === 'file:' ? window.location.href : String(window.origin);
    // [EN] HarmonyOS native matches the frame's address; the origin here is "null" for a scheme of the app's own, and for a
    //      sandboxed page. A sandboxed http(s) frame stays unmatched: only the top page's address is surely its own.
    // [CN] 鸿蒙原生按 frame 地址匹配；对 App 自定义 scheme 与沙盒页面，这里的源为 "null"。沙盒的 http(s) frame 仍不匹配：
    //      只有顶层页面的地址一定是它自己的。
    var unmatched = window === window.top ? ['about:', 'data:', 'blob:'] : ['about:', 'data:', 'blob:', 'http:', 'https:'];
    if (address === 'null' && rules.matchOwnScheme && unmatched.indexOf(window.location.protocol) < 0) {
      address = window.location.href;
    }
    var origin = parse(address);
    return matches(rules.included, origin) && !(rules.excluded.length > 0 && matches(rules.excluded, origin));
  }

  if (window.CYLJSBridgeConfig) {
    window.CYLJSBridgeConfig.enableCookieSetHook(false);
    window.CYLJSBridgeConfig.enableCookieGetHook(false);
    if (hooked()) {
      var set = window.CYLJSBridgeConfig.enableAjaxHook;
      set(true);
      // [EN] A page's call switches this document at once; native is only told, for the app's `pageSwitchedHook`. A call with the second argument is the app's own.
      // [CN] 页面的调用立即切换本文档；原生端只被告知，用于 App 的 `pageSwitchedHook`。带第二个参数的调用来自 App。
      window.CYLJSBridgeConfig.enableAjaxHook = function (enable, fromNative) {
        set(enable);
        if (!fromNative) window.CYLJSBridge.call('ajax', 'setAjaxHookEnabled', { enable: enable ? 1 : 0 });
      };
    } else {
      // [EN] Native refuses this frame's requests: a page that turns the hook on itself would lose them all.
      // [CN] 原生会拒绝此 frame 的请求：页面若自行开启 hook，请求会全部失败。
      window.CYLJSBridgeConfig.enableAjaxHook = function () {};
    }
  }
})();
