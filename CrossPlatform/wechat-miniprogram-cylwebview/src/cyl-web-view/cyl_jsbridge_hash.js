/*
 * [EN] The only channel from a Mini Program to the page in its web-view is the src attribute: the Mini Program cannot
 *      run script in the page and has no postMessage towards it. So the messages for the page (callback answers and
 *      events) travel in the hash of src:
 *
 *        https://example.com/page.html#cyljsbridge=<encodeURIComponent(JSON text of an array)>
 *
 *      Each element is {seq, message}: message is the wire message ({messageType: "callback", ...} or
 *      {messageType: "event", ...}), seq a number that grows by one per message. The numbers are needed because the
 *      same message sent twice must still change the hash (no change, no hashchange event in the page), and because
 *      the array holds the last few messages, not only the newest: when two updates of src reach the web-view as one,
 *      the page still gets both messages, and it skips the numbers it has already handled.
 *      A URL that differs from the shown one only in its hash is a same-document navigation for a browser: the page
 *      is expected to stay loaded and to get a hashchange event. This was not run in WeChat (see the README).
 * [CN] 小程序向 web-view 中的页面传数据的唯一通道是 src 属性：小程序无法在页面中执行脚本，也没有发往页面的 postMessage。
 *      因此发给页面的消息（回调应答与事件）放在 src 的 hash 中，格式见上。数组的每个元素为 {seq, message}：message 是协议消息，
 *      seq 逐条加一。需要序号的原因：同一条消息发送两次时 hash 也必须变化（不变则页面收不到 hashchange）；数组保留最近的若干条
 *      而不只是最新一条，这样两次 src 更新被合并为一次时页面仍能收到全部消息，并跳过已处理过的序号。
 *      仅 hash 不同的 URL 对浏览器而言是同文档导航：预期页面不会重新加载，并收到 hashchange 事件。此行为未在微信中运行验证（见 README）。
 */
const CYL_HASH_KEY = 'cyljsbridge'

/** [EN] The hash, without "#", for a list of {seq, message}. [CN] 把 {seq, message} 列表编码为 hash（不含 "#"）。 */
function cylEncodeHash(entries) {
  return CYL_HASH_KEY + '=' + encodeURIComponent(JSON.stringify(entries))
}

/**
 * [EN] The list of {seq, message} in a hash (with or without "#"); an empty list for any other hash.
 * [CN] 解析 hash（带或不带 "#"）中的 {seq, message} 列表；其他 hash 返回空列表。
 */
function cylDecodeHash(hash) {
  const text = String(hash || '').replace(/^#/, '')
  if (text.indexOf(CYL_HASH_KEY + '=') !== 0) return []
  try {
    const entries = JSON.parse(decodeURIComponent(text.slice(CYL_HASH_KEY.length + 1)))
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

module.exports = { CYL_HASH_KEY, cylEncodeHash, cylDecodeHash, cylStripHash }
