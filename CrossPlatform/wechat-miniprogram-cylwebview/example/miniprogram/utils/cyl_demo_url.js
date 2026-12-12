/*
 * [EN] Replace with the address where you host the demo page (see the README: the page, the JSSDK tag,
 *      CYLJSBridgeMiniProgram.js and CYLJSBridge.js). The domain must be a business domain of the Mini Program.
 * [CN] 请替换为你托管演示页面的地址（见 README：页面、JSSDK 标签、CYLJSBridgeMiniProgram.js 与 CYLJSBridge.js）。
 *      该域名必须是小程序的业务域名。
 */
const CYL_DEMO_URL = 'https://example.com/cylwebview/index.html'

/**
 * [EN] The address of a page of Example-Shared on this platform. The catalog's `page` and the popular addresses name the
 *      shared page as a file (web/index.html, web/index.html#call): a web-view loads no file of the package, so it is the
 *      hosted copy, CYL_DEMO_URL, with the entry's fragment. An entry with a scheme is returned as it is.
 * [CN] Example-Shared 中的页面在本平台上的地址。目录的 `page` 与热门地址以文件名指向共用页面（web/index.html、web/index.html#call）：
 *      web-view 无法加载代码包内的文件，因此使用托管的副本 CYL_DEMO_URL，并保留条目的片段。带协议的条目原样返回。
 */
function cylSharedPageAddress(page) {
  const text = String(page)
  if (text.includes('://')) return text
  return CYL_DEMO_URL + (text.includes('#') ? text.slice(text.indexOf('#')) : '')
}

module.exports = { CYL_DEMO_URL, cylSharedPageAddress }
