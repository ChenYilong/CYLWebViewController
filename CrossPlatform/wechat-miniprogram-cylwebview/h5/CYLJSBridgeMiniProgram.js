/*
 * [EN] Page-side transport of CYLWebViewController for a page shown in the web-view of a WeChat Mini Program
 *      (the cyl-web-view component). A Mini Program injects nothing into the page, so the page loads three scripts
 *      itself, in this order:
 *        1. the WeChat JSSDK (jweixin, 1.3.2 or later), which gives wx.miniProgram.postMessage;
 *        2. this file;
 *        3. the bridge script CYLJSBridge.js, the file scripts/sync-bridge-js.js writes
 *           (Example-Android/cylwebview/src/main/assets/cylwebview/CYLJSBridge.js); the site hosts a copy.
 *      What this file does:
 *      - page to Mini Program: installs window.CYLJSBridgeNative.postMessage(text), the object the bridge script's shim
 *        sends to; it calls wx.miniProgram.postMessage({data: {cyljsbridge: text}}). WeChat queues these and hands them
 *        to the Mini Program only when the user goes back, shares, or the web-view is destroyed;
 *      - Mini Program to page: reads the messages from location.hash (#cyljsbridge=..., see
 *        src/cyl-web-view/cyl_jsbridge_hash.js), when the page loads and on every hashchange, and gives each one once
 *        to window.KKJSBridge._handleMessageFromNative;
 *      - syncCall: there is no way to answer window.prompt from a Mini Program. Inside a Mini Program,
 *        window.prompt("KKJSBridge", ...) returns '' at once, so KKJSBridge.syncCall returns null without a dialog.
 *      In a web view that already has window.CYLJSBridgeNative (Android, HarmonyOS, Flutter) or
 *      window.ReactNativeWebView (React Native) this file does nothing.
 * [CN] CYLWebViewController 的页面端传输脚本，用于在微信小程序 web-view（cyl-web-view 组件）中显示的页面。小程序不会向页面注入
 *      任何脚本，所以页面要自己按以下顺序加载三个脚本：1. 微信 JSSDK（jweixin，1.3.2 及以上），提供 wx.miniProgram.postMessage；
 *      2. 本文件；3. 桥接脚本 CYLJSBridge.js，即 scripts/sync-bridge-js.js 生成的文件
 *      （Example-Android/cylwebview/src/main/assets/cylwebview/CYLJSBridge.js），由站点自行托管一份。
 *      本文件的作用：
 *      - 页面到小程序：提供 window.CYLJSBridgeNative.postMessage(text)（桥接脚本的垫片向它发送），内部调用
 *        wx.miniProgram.postMessage({data: {cyljsbridge: text}})。微信把这些消息排队，只在用户后退、分享或 web-view 销毁时交给小程序；
 *      - 小程序到页面：在页面加载时以及每次 hashchange 时，从 location.hash（#cyljsbridge=...）读取消息，
 *        每条只交给 window.KKJSBridge._handleMessageFromNative 一次；
 *      - syncCall：小程序无法应答 window.prompt。在小程序内，window.prompt("KKJSBridge", ...) 立即返回 ''，
 *        因此 KKJSBridge.syncCall 返回 null，且不会弹出对话框。
 *      在已经有 window.CYLJSBridgeNative（Android、HarmonyOS、Flutter）或 window.ReactNativeWebView（React Native）的 WebView 中，
 *      本文件什么都不做。
 */
(function (window) {
  // [EN] Another container owns the transport; the shim would otherwise prefer the object made here. [CN] 传输由其他容器提供；否则垫片会优先使用这里创建的对象。
  if (window.CYLJSBridgeNative || window.ReactNativeWebView) return

  var HASH_PREFIX = 'cyljsbridge='
  var lastSeq = 0

  // [EN] Asked at call time: WeChat may set __wxjs_environment after this file has run.
  // [CN] 在调用时判断：微信可能在本文件执行之后才设置 __wxjs_environment。
  function inMiniProgram() {
    return window.__wxjs_environment === 'miniprogram' ||
      /miniProgram/i.test((window.navigator && window.navigator.userAgent) || '')
  }

  window.CYLJSBridgeNative = {
    postMessage: function (text) {
      var miniProgram = window.wx && window.wx.miniProgram
      if (miniProgram && typeof miniProgram.postMessage === 'function') {
        miniProgram.postMessage({ data: { cyljsbridge: text } })
      } else if (window.console) {
        window.console.log('CYLJSBridge: wx.miniProgram.postMessage is missing; load the WeChat JSSDK before this file')
      }
    }
  }

  var originalPrompt = window.prompt
  window.prompt = function (message) {
    if (message === 'KKJSBridge' && inMiniProgram()) return ''
    return originalPrompt ? originalPrompt.apply(window, arguments) : null
  }

  function decodeHash(hash) {
    var text = String(hash || '').replace(/^#/, '')
    if (text.indexOf(HASH_PREFIX) !== 0) return []
    try {
      var entries = JSON.parse(decodeURIComponent(text.slice(HASH_PREFIX.length)))
      return Object.prototype.toString.call(entries) === '[object Array]' ? entries : []
    } catch (e) {
      return []
    }
  }

  // [EN] Without the bridge nothing is marked as handled, so the same hash is read again when the bridge is ready.
  // [CN] 桥尚未安装时不标记任何消息为已处理，待桥就绪后会再次读取同一个 hash。
  function deliver() {
    var bridge = window.KKJSBridge
    if (!bridge) return
    var entries = decodeHash(window.location.hash)
    for (var i = 0; i < entries.length; i++) {
      var entry = entries[i]
      if (!entry || typeof entry.seq !== 'number' || entry.seq <= lastSeq || !entry.message) continue
      lastSeq = entry.seq
      bridge._handleMessageFromNative(JSON.stringify(entry.message))
    }
  }

  window.addEventListener('hashchange', deliver)
  window.document.addEventListener('KKJSBridgeReady', deliver)
  deliver()
})(window);
