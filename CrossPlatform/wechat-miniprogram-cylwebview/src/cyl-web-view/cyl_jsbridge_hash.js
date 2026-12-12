/*
 * [EN] The only channel from a Mini Program to the page in its web-view is the src attribute: the Mini Program cannot
 *      run script in the page and has no postMessage towards it. So the messages for the page (callback answers and
 *      events) travel in the hash of src:
 *
 *        https://example.com/page.html#cyljsbridge=<encodeURIComponent(JSON text of an array)>
 *        https://example.com/page.html#section-2&cyljsbridge=<...>      (the page's own fragment is kept in front)
 *
 *      Each element is {seq, sid, message}: message is the wire message ({messageType: "callback", ...} or
 *      {messageType: "event", ...}), seq a number that grows by one per message, sid the id of the engine that sent
 *      it. The page file remembers the last seq of a sid (in sessionStorage), so a reload does not deliver the
 *      messages again, and it removes the bridge part from the address once it has read it. The numbers are needed because the
 *      same message sent twice must still change the hash (no change, no hashchange event in the page), and because
 *      the array holds the last few messages, not only the newest: when two updates of src reach the web-view as one,
 *      the page still gets both messages, and it skips the numbers it has already handled.
 *      A URL that differs from the shown one only in its hash is a same-document navigation for a browser: the page
 *      is expected to stay loaded and to get a hashchange event. This was not run in WeChat (see the README).
 * [CN] 小程序向 web-view 中的页面传数据的唯一通道是 src 属性：小程序无法在页面中执行脚本，也没有发往页面的 postMessage。
 *      因此发给页面的消息（回调应答与事件）放在 src 的 hash 中，格式见上（页面自己的片段保留在前面）。数组的每个元素为
 *      {seq, sid, message}：message 是协议消息，seq 逐条加一，sid 是发送它的引擎的 id。页面端文件（在 sessionStorage 中）记住每个 sid
 *      已处理的最后一个 seq，因此重新加载不会再次送达；读取之后它会把桥的部分从地址中移除。需要序号的原因：同一条消息发送两次时 hash 也必须变化（不变则页面收不到 hashchange）；数组保留最近的若干条
 *      而不只是最新一条，这样两次 src 更新被合并为一次时页面仍能收到全部消息，并跳过已处理过的序号。
 *      仅 hash 不同的 URL 对浏览器而言是同文档导航：预期页面不会重新加载，并收到 hashchange 事件。此行为未在微信中运行验证（见 README）。
 */
const CYL_HASH_KEY = 'cyljsbridge'

/**
 * [EN] Where the bridge part starts in a fragment (without "#"): at its start, or after the last "&" that is followed
 *      by "cyljsbridge=". -1 when there is none. The encoded messages contain no "&".
 * [CN] 桥的部分在片段（不含 "#"）中的起始位置：开头，或最后一个其后紧跟 "cyljsbridge=" 的 "&" 之后。没有时为 -1。编码后的消息不含 "&"。
 */
function cylBridgeStart(fragment) {
  const key = CYL_HASH_KEY + '='
  if (fragment.indexOf(key) === 0 && fragment.indexOf('&' + key) < 0) return 0
  const index = fragment.lastIndexOf('&' + key)
  return index < 0 ? -1 : index + 1
}

/** [EN] The hash, without "#", for a list of {seq, sid, message}. [CN] 把 {seq, sid, message} 列表编码为 hash（不含 "#"）。 */
function cylEncodeHash(entries) {
  return CYL_HASH_KEY + '=' + encodeURIComponent(JSON.stringify(entries))
}

/**
 * [EN] The list of {seq, sid, message} in a hash (with or without "#", with or without the page's own fragment in
 *      front); an empty list for any other hash.
 * [CN] 解析 hash（带或不带 "#"，前面带或不带页面自己的片段）中的 {seq, sid, message} 列表；其他 hash 返回空列表。
 */
function cylDecodeHash(hash) {
  const text = String(hash || '').replace(/^#/, '')
  const start = cylBridgeStart(text)
  if (start < 0) return []
  try {
    const entries = JSON.parse(decodeURIComponent(text.slice(start + CYL_HASH_KEY.length + 1)))
    if (!Array.isArray(entries)) return []
    return entries.filter((entry) => entry && typeof entry.seq === 'number' && entry.message && typeof entry.message === 'object')
  } catch (e) {
    return []
  }
}

/** [EN] The URL without its hash. [CN] 去掉 hash 的 URL。 */
function cylStripHash(url) {
  return String(url || '').split('#')[0]
}

/**
 * [EN] The page's own fragment of a URL (without "#"): what is after "#", without the bridge part.
 * [CN] URL 中页面自己的片段（不含 "#"）：即 "#" 之后、去掉桥的部分。
 */
function cylPageFragment(url) {
  const text = String(url || '')
  const index = text.indexOf('#')
  if (index < 0) return ''
  const fragment = text.slice(index + 1)
  const start = cylBridgeStart(fragment)
  return start < 0 ? fragment : fragment.slice(0, start).replace(/&$/, '')
}

/**
 * [EN] The fragment (without "#") for the web-view: the page's own fragment, then the bridge hash.
 * [CN] 交给 web-view 的片段（不含 "#"）：页面自己的片段在前，桥的 hash 在后。
 */
function cylJoinFragment(pageFragment, bridgeHash) {
  if (!bridgeHash) return pageFragment || ''
  return pageFragment ? pageFragment + '&' + bridgeHash : bridgeHash
}

module.exports = { CYL_HASH_KEY, cylEncodeHash, cylDecodeHash, cylStripHash, cylPageFragment, cylJoinFragment }
