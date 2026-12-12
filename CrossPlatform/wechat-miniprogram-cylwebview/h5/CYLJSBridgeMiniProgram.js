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
 *      - Mini Program to page: reads the messages from location.hash (#cyljsbridge=..., or after the page's own
 *        fragment, #section-2&cyljsbridge=...; see src/cyl-web-view/cyl_jsbridge_hash.js), when the page loads and on
 *        every hashchange, and gives each one once to window.CYLJSBridge._handleMessageFromNative. "Once" holds across
 *        reloads: the last handled seq of the engine (sid) is kept in sessionStorage, and the bridge part is taken
 *        out of the address after it was read. Only inside a Mini Program: elsewhere the hash is not read;
 *      - trust: the hash is part of the address, so whoever makes the link can put messages in it. The data of
 *        CYLJSBridge.on(...) and of callbacks is therefore untrusted input on this platform: never use it for a
 *        decision about security (a login state, a payment result) without asking your server;
 *      - syncCall: there is no way to answer window.prompt from a Mini Program. Inside a Mini Program,
 *        window.prompt("CYLJSBridge", ...) returns '' at once, so CYLJSBridge.syncCall returns null without a dialog.
 *      In a web view that already has window.CYLJSBridgeNative (Android, HarmonyOS, Flutter) or
 *      window.ReactNativeWebView (React Native) this file does nothing.
 * [CN] CYLWebViewController 的页面端传输脚本，用于在微信小程序 web-view（cyl-web-view 组件）中显示的页面。小程序不会向页面注入
 *      任何脚本，所以页面要自己按以下顺序加载三个脚本：1. 微信 JSSDK（jweixin，1.3.2 及以上），提供 wx.miniProgram.postMessage；
 *      2. 本文件；3. 桥接脚本 CYLJSBridge.js，即 scripts/sync-bridge-js.js 生成的文件
 *      （Example-Android/cylwebview/src/main/assets/cylwebview/CYLJSBridge.js），由站点自行托管一份。
 *      本文件的作用：
 *      - 页面到小程序：提供 window.CYLJSBridgeNative.postMessage(text)（桥接脚本的垫片向它发送），内部调用
 *        wx.miniProgram.postMessage({data: {cyljsbridge: text}})。微信把这些消息排队，只在用户后退、分享或 web-view 销毁时交给小程序；
 *      - 小程序到页面：在页面加载时以及每次 hashchange 时，从 location.hash（#cyljsbridge=...，或位于页面自己的片段之后：
 *        #section-2&cyljsbridge=...）读取消息，每条只交给 window.CYLJSBridge._handleMessageFromNative 一次。“一次”跨重载成立：
 *        引擎（sid）已处理的最后一个 seq 保存在 sessionStorage 中，读取之后桥的部分会从地址中移除。仅在小程序内读取，其他环境不读 hash；
 *      - 信任：hash 是地址的一部分，构造链接的人可以把消息放进去。因此在本平台上，CYLJSBridge.on(...) 与回调得到的数据属于不可信输入：
 *        未向你的服务器确认之前，不要用它做安全相关的判断（登录状态、支付结果）；
 *      - syncCall：小程序无法应答 window.prompt。在小程序内，window.prompt("CYLJSBridge", ...) 立即返回 ''，
 *        因此 CYLJSBridge.syncCall 返回 null，且不会弹出对话框。
 *      在已经有 window.CYLJSBridgeNative（Android、HarmonyOS、Flutter）或 window.ReactNativeWebView（React Native）的 WebView 中，
 *      本文件什么都不做。
 */
(function (window) {
  // [EN] Another container owns the transport; the shim would otherwise prefer the object made here. [CN] 传输由其他容器提供；否则垫片会优先使用这里创建的对象。
  if (window.CYLJSBridgeNative || window.ReactNativeWebView) return

  var HASH_KEY = 'cyljsbridge='
  var STORAGE_KEY = 'cyljsbridge.seq'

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
    if (message === 'CYLJSBridge' && inMiniProgram()) return ''
    return originalPrompt ? originalPrompt.apply(window, arguments) : null
  }

  // [EN] The last seq handled, per engine (sid). It is kept in sessionStorage as well: a reload, or a return to this
  //      address from the history, must not deliver the events again.
  // [CN] 每个引擎（sid）已处理的最后一个 seq。同时保存在 sessionStorage 中：重新加载或从历史记录回到该地址时，不能再次送达事件。
  var handled = { sid: '', seq: 0 }
  try {
    var saved = JSON.parse(window.sessionStorage.getItem(STORAGE_KEY))
    if (saved && typeof saved.sid === 'string' && typeof saved.seq === 'number') handled = saved
  } catch (e) { /* [EN] no storage: this load only. [CN] 无存储：仅对本次加载有效。 */ }

  function remember() {
    try { window.sessionStorage.setItem(STORAGE_KEY, JSON.stringify(handled)) } catch (e) { /* as above */ }
  }

  // [EN] Where the bridge part starts in the fragment: at its start, or after the last "&" followed by the key.
  // [CN] 桥的部分在片段中的起始位置：开头，或最后一个其后紧跟 key 的 "&" 之后。
  function bridgeStart(fragment) {
    if (fragment.indexOf(HASH_KEY) === 0 && fragment.indexOf('&' + HASH_KEY) < 0) return 0
    var index = fragment.lastIndexOf('&' + HASH_KEY)
    return index < 0 ? -1 : index + 1
  }

  function decodeHash(fragment, start) {
    try {
      var entries = JSON.parse(decodeURIComponent(fragment.slice(start + HASH_KEY.length)))
      return Object.prototype.toString.call(entries) === '[object Array]' ? entries : []
    } catch (e) {
      return []
    }
  }

  // [EN] Puts the page's own fragment back, so the address holds no message any more: a reload has nothing to replay,
  //      and an anchor or a hash route of the page is what it was. replaceState fires no hashchange.
  // [CN] 恢复页面自己的片段，地址中不再带消息：重新加载时无可重放，页面的锚点或 hash 路由也恢复原样。replaceState 不触发 hashchange。
  function restoreFragment(fragment, start) {
    var history = window.history
    if (!history || typeof history.replaceState !== 'function') return
    var own = fragment.slice(0, start).replace(/&$/, '')
    try {
      history.replaceState(history.state, '', own ? '#' + own : String(window.location.href || '').split('#')[0])
    } catch (e) { /* [EN] the address stays as it is. [CN] 地址保持不变。 */ }
  }

  /*
   * [EN] Returns true when the fragment carried bridge messages. Nothing is read outside a Mini Program: there, a link
   *      someone crafted (page.html#cyljsbridge=...) must not reach the page's handlers. Without the bridge nothing is
   *      marked as handled, so the same hash is read again when the bridge is ready.
   * [CN] 片段中带有桥消息时返回 true。不在小程序内时不读取：此时他人构造的链接（page.html#cyljsbridge=...）不得触达页面的处理函数。
   *      桥尚未安装时不标记任何消息为已处理，待桥就绪后会再次读取同一个 hash。
   */
  function deliver() {
    var fragment = String(window.location.hash || '').replace(/^#/, '')
    var start = bridgeStart(fragment)
    if (start < 0) return false
    if (!inMiniProgram()) return true
    var bridge = window.CYLJSBridge
    if (!bridge) return true
    var entries = decodeHash(fragment, start)
    for (var i = 0; i < entries.length; i++) {
      var entry = entries[i]
      if (!entry || typeof entry.seq !== 'number' || !entry.message) continue
      var sid = typeof entry.sid === 'string' ? entry.sid : ''
      if (sid !== handled.sid) handled = { sid: sid, seq: 0 }
      if (entry.seq <= handled.seq) continue
      handled.seq = entry.seq
      remember()
      bridge._handleMessageFromNative(JSON.stringify(entry.message))
    }
    restoreFragment(fragment, start)
    return true
  }

  // [EN] A hash change that only carries messages is not a navigation of the page: listeners added after this one (a
  //      hash router) do not see it.
  // [CN] 仅携带消息的 hash 变化不是页面的导航：在本监听之后添加的监听（如 hash 路由）不会看到它。
  // [EN] In the capture phase: at the target (window) a capture listener runs before the bubbling listeners registered earlier by a
  //      hash router, whatever the order of the scripts.
  // [CN] 在捕获阶段监听：在目标（window）上，捕获监听先于较早注册的冒泡监听（如 hash 路由）执行，与脚本顺序无关。
  window.addEventListener('hashchange', function (event) {
    if (deliver() && event && typeof event.stopImmediatePropagation === 'function') event.stopImmediatePropagation()
  }, true)

  // [EN] A link in the page content (a comment, rendered markdown) must not deliver messages: only the Mini Program sets
  //      this fragment. A click on an anchor whose address carries the key is cancelled. Script of the page itself can still
  //      set location.hash; it can call the bridge directly anyway.
  // [CN] 页面内容中的链接（评论、渲染后的 markdown）不得投递消息：只有小程序会设置该片段。点击地址带有该 key 的锚点会被取消。
  //      页面自己的脚本仍可设置 location.hash，但它本来就能直接调用桥。
  window.document.addEventListener('click', function (event) {
    var node = event.target
    while (node && node.nodeType === 1 && node.tagName !== 'A' && node.tagName !== 'AREA') node = node.parentNode
    var href = node && node.nodeType === 1 ? String(node.getAttribute('href') || '') : ''
    if (href.indexOf(HASH_KEY) >= 0) {
      event.preventDefault()
      event.stopPropagation()
    }
  }, true)
  window.document.addEventListener('CYLJSBridgeReady', deliver)
  deliver()
})(window);
