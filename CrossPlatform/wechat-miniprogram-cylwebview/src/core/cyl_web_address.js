/*
 * [EN] The address rules of the address field (docs/instructions/examples.md, rule 11), the same as
 *      CYLWebViewActivity.addressForInput on Android. Plain JavaScript: no wx call, no other library.
 * [CN] 地址栏的地址规则（docs/instructions/examples.md 规则 11），与 Android 的 CYLWebViewActivity.addressForInput 相同。
 *      纯 JavaScript：不调用 wx，不依赖其他库。
 */
const { cylStripHash, cylPageFragment } = require('../cyl-web-view/cyl_jsbridge_hash')

/**
 * [EN] Turns what the user typed into the address to load, by the rule of CYLSearchViewController
 *      (CYLSearchURLCompletion.completedURL): surrounding spaces are removed; an empty text gives ''; a text with a
 *      scheme stays; any other (also `//host`) gets http for localhost, *.localhost and every IP literal, else https.
 *      Repeated here because cyl-web-view needs no other package.
 * [CN] 按 CYLSearchViewController 的规则（CYLSearchURLCompletion.completedURL）把用户输入的文本变为要加载的地址：去掉首尾空格；
 *      空文本返回 ''；带协议的文本保持原样；其他（含 `//host`）对 localhost、*.localhost 与所有 IP 字面量补 http，其余补
 *      https。因为 cyl-web-view 不需要其他包，规则在此重复实现。
 */
function cylAddressForInput(text) {
  const input = String(text == null ? '' : text).trim()
  if (!input || cylHasScheme(input)) return input
  const rest = input.startsWith('//') ? input.substring(2) : input
  return (cylIsLocalOrLiteralHost(cylHostOfInput(rest)) ? 'http://' : 'https://') + rest
}

// [EN] `localhost:8765` is a host with a port, not a scheme. [CN] `localhost:8765` 是带端口的主机，不是协议。
function cylHasScheme(text) {
  if (/^[A-Za-z][A-Za-z0-9+.-]*:\/\//.test(text)) return true
  const prefix = /^[A-Za-z][A-Za-z0-9+.-]*:/.exec(text)
  return prefix !== null && !/^\d{1,5}([/?#][\s\S]*)?$/.test(text.substring(prefix[0].length))
}

// [EN] The host of a text without a scheme, without user information and port. [CN] 无协议文本中的主机，不含用户信息与端口。
function cylHostOfInput(text) {
  const authority = text.split(/[/?#]/)[0]
  const host = authority.substring(authority.lastIndexOf('@') + 1)
  if (host.startsWith('[')) return host.split(']')[0] + ']'
  return host.split(':')[0]
}

function cylIsLocalOrLiteralHost(host) {
  const name = host.toLowerCase()
  return name === 'localhost' || name.endsWith('.localhost') || (name.startsWith('[') && name.endsWith(']')) ||
    cylIsIPv4(name)
}

function cylIsIPv4(name) {
  const parts = name.split('.')
  return parts.length === 4 && parts.every((part) => /^(25[0-5]|2[0-4]\d|1?\d?\d)$/.test(part))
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
