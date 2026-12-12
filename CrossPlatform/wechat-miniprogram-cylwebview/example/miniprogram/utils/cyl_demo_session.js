/*
 * [EN] What the pages of the example share: the address of the page the web-view showed last, and the self-check
 *      results (the `report` of Example-Shared/web/index.html). It belongs to the app, not to a page: WeChat hands
 *      over the web page's messages when the page of the web-view is left, so the report can arrive after that page's
 *      teardown, and the address page reads it later. Plain JavaScript: no wx call.
 * [CN] 示例各页面共享的数据：web-view 最后显示的页面地址，以及自检结果（Example-Shared/web/index.html 的 `report`）。
 *      它属于整个小程序而不是某个页面：微信在离开 web-view 所在页面时才交出网页的消息，因此 report 可能在该页面销毁之后才到达，
 *      地址页面稍后再读取。纯 JavaScript：不调用 wx。
 */
function cylCreateDemoSession() {
  const state = { address: '', report: null }
  const listeners = new Set()
  return {
    state,
    /** [EN] Changes some values and tells the listeners. [CN] 修改部分值并通知监听者。 */
    set(changes) {
      Object.assign(state, changes)
      Array.from(listeners).forEach((listener) => listener(state))
    },
    /** [EN] Returns the function that removes the listener. [CN] 返回用于移除该监听者的函数。 */
    subscribe(listener) {
      listeners.add(listener)
      return () => { listeners.delete(listener) }
    },
    listenerCount() {
      return listeners.size
    },
  }
}

module.exports = { cylCreateDemoSession, cylDemoSession: cylCreateDemoSession() }
