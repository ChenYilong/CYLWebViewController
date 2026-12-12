/*
 * [EN] The history of the addresses the user opened, newest first, without duplicates. It keeps them in a cache with
 *      the four methods of CYLSearch's CYLSearchSuggestionCache (cachedQueries, addQuery, removeQuery,
 *      removeAllQueries): give it CYLSearchResources.suggestionCache(policy, name) to keep them in wx storage. Without
 *      a cache they stay in memory. Plain JavaScript: no wx call, no other library.
 * [CN] 用户打开过的地址历史：最新的在前，不重复。地址保存在一个具有 CYLSearch 的 CYLSearchSuggestionCache 四个方法
 *      （cachedQueries、addQuery、removeQuery、removeAllQueries）的缓存中：传入 CYLSearchResources.suggestionCache(policy, name)
 *      即可保存到 wx storage；不传则只保存在内存中。纯 JavaScript：不调用 wx，不依赖其他库。
 */
const { cylAddressForInput } = require('./cyl_web_address')

/** [EN] The cache used when none is given: in memory, at most maximumCount addresses. [CN] 未传入缓存时使用的内存缓存，最多 maximumCount 个地址。 */
class CYLWebAddressMemoryCache {
  constructor(maximumCount) {
    this.maximumCount = maximumCount > 0 ? maximumCount : 20
    this.queries = []
  }

  cachedQueries() {
    return this.queries.slice()
  }

  addQuery(query) {
    this.queries = [query].concat(this.queries.filter((item) => item !== query)).slice(0, this.maximumCount)
  }

  removeQuery(query) {
    this.queries = this.queries.filter((item) => item !== query)
  }

  removeAllQueries() {
    this.queries = []
  }
}

class CYLWebAddressHistory {
  constructor(cache) {
    this.cache = cache || new CYLWebAddressMemoryCache()
  }

  /** [EN] The addresses, newest first. [CN] 地址列表，最新的在前。 */
  addresses() {
    return (this.cache.cachedQueries() || []).slice()
  }

  /**
   * [EN] Adds what the user typed, as the address it stands for (cylAddressForInput), or moves that address to the
   *      front. Returns the address, '' for an empty text (nothing is added).
   * [CN] 把用户输入的文本按其对应的地址（cylAddressForInput）加入历史，已存在则移到最前。返回该地址；空文本返回 ''（不添加）。
   */
  add(text) {
    const address = cylAddressForInput(text)
    if (address) this.cache.addQuery(address)
    return address
  }

  remove(address) {
    this.cache.removeQuery(address)
  }

  clear() {
    this.cache.removeAllQueries()
  }
}

module.exports = { CYLWebAddressHistory, CYLWebAddressMemoryCache }
