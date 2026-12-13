/*
 * [EN] What the pages of the example share: the address of the page the web-view showed last, and the self-check
 *      results (the `report` of Example-Shared/web/index.html). It belongs to the app, not to a page: WeChat hands
 *      over the web page's messages when the page of the web-view is left, so the report can arrive after that page's
 *      teardown, and the Self-check page reads it later. It also keeps the events the cyl-web-view reported (bridgeready,
 *      load, message, error), which the Events tab lists, and how many of them are unread (the badge of that tab).
 *      Plain JavaScript: no wx call.
 * [CN] 示例各页面共享的数据：web-view 最后显示的页面地址，以及自检结果（Example-Shared/web/index.html 的 `report`）。
 *      它属于整个小程序而不是某个页面：微信在离开 web-view 所在页面时才交出网页的消息，因此 report 可能在该页面销毁之后才到达，
 *      Self-check 页面稍后再读取。它还保存 cyl-web-view 报告的事件（bridgeready、load、message、error），供 Events 页列出，以及其中未读的数量（该 Tab 的角标）。
 *      纯 JavaScript：不调用 wx。
 */
function cylCreateDemoSession() {
  const state = { address: '', report: null, events: [], unreadEvents: 0 }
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
    /** [EN] Records an event the cyl-web-view reported: its name and a short text of its detail. [CN] 记录 cyl-web-view 报告的一个事件：名称与其 detail 的简短文本。 */
    addEvent(name, detail) {
      this.set({ events: state.events.concat({ name: String(name), detail: detail == null ? '' : String(detail) }), unreadEvents: state.unreadEvents + 1 })
    },
    /** [EN] The Events tab was opened. [CN] Events 页已打开。 */
    markEventsRead() {
      if (state.unreadEvents) this.set({ unreadEvents: 0 })
    },
    clearEvents() {
      this.set({ events: [], unreadEvents: 0 })
    },
    listenerCount() {
      return listeners.size
    },
  }
}

module.exports = { cylCreateDemoSession, cylDemoSession: cylCreateDemoSession() }
