/*
 * [EN] The address rules of the address field (docs/instructions/examples.md, rule 11), the same as
 *      CYLWebViewActivity.addressForInput on Android. Plain JavaScript: no wx call, no other library.
 * [CN] 地址栏的地址规则（docs/instructions/examples.md 规则 11），与 Android 的 CYLWebViewActivity.addressForInput 相同。
 *      纯 JavaScript：不调用 wx，不依赖其他库。
 */
const { cylStripHash, cylPageFragment } = require('../cyl-web-view/cyl_jsbridge_hash')

/**
 * [EN] Turns what the user typed into the address to load: surrounding spaces are removed, a text without a scheme gets
 *      one (http for this machine: localhost, 127.0.0.1, 10.0.2.2; https otherwise). An empty text gives ''.
 *      CYLSearch's cyl-search-bar has no API for it yet (docs/Examples.md, TODO).
 * [CN] 把用户输入的文本变为要加载的地址：去掉首尾空格，给没有协议的文本补上协议（本机 localhost、127.0.0.1、10.0.2.2 用 http，
 *      其余用 https）。空文本返回 ''。CYLSearch 的 cyl-search-bar 暂无对应 API（见 docs/Examples.md 的 TODO）。
 */
function cylAddressForInput(text) {
  const input = String(text == null ? '' : text).trim()
  if (!input) return ''
  if (/^[A-Za-z][A-Za-z0-9+.-]*:\/\//.test(input)) return input
  if (/^(localhost|127\.0\.0\.1|10\.0\.2\.2)([:/]|$)/.test(input)) return 'http://' + input
  return 'https://' + input
}

/**
 * [EN] The address of the page a web-view reports in bindload (detail.src), without the bridge's messages that
 *      cyl-web-view adds to the hash; the page's own fragment is kept.
 * [CN] web-view 在 bindload 中报告的页面地址（detail.src），去掉 cyl-web-view 加在 hash 中的桥消息；保留页面自己的片段。
 */
function cylAddressOfPage(src) {
  const fragment = cylPageFragment(src)
  return fragment ? cylStripHash(src) + '#' + fragment : cylStripHash(src)
}

module.exports = { cylAddressForInput, cylAddressOfPage }
