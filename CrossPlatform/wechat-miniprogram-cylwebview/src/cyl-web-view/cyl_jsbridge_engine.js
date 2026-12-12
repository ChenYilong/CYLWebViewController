/*
 * [EN] The JSBridge engine of one cyl-web-view: owns the modules, takes the messages the web-view queued, and keeps
 *      the messages for the page (see cyl_jsbridge_hash.js). It uses no Mini Program API; the component connects it
 *      to the web-view.
 *      What differs from the other platforms, because of the web-view component:
 *      - the page's messages arrive late and together: bindmessage fires only when the user goes back, shares, or the
 *        component is destroyed. After a back or a destroy the page is gone, so only the answers to a batch that
 *        arrived on a share can reach the page. What works when it is used is therefore: events from the Mini Program
 *        to the page, and one-way messages from the page to the Mini Program. A call with a callback is not something
 *        to build on;
 *      - isBridgeReady therefore means "the first queued batch of the shown page arrived", not "the page has just loaded";
 *      - there is no sync call from the page.
 * [CN] 一个 cyl-web-view 的 JSBridge 引擎：管理模块、接收 web-view 排队的消息、保存发给页面的消息（见 cyl_jsbridge_hash.js）。
 *      不使用任何小程序 API，由组件把它接到 web-view 上。受 web-view 组件所限，与其他平台的不同：
 *      - 页面的消息延迟且成批到达：bindmessage 只在用户后退、分享或组件销毁时触发。后退或销毁后页面已不存在，
 *        因此只有在分享时到达的那批消息，其应答才能回到页面。所以实际可用的是：小程序发给页面的事件，以及页面发给小程序的单向消息；
 *        带回调的调用不宜作为功能依赖；
 *      - 所以 isBridgeReady 的含义是“当前页面第一批排队的消息已到达”，而不是“页面刚加载完”；
 *      - 页面无法发起同步调用。
 */
const { CYLJSBridgeModuleRegister } = require('./cyl_jsbridge_module')
const { CYLJSBridgeMessageDispatcher } = require('./cyl_jsbridge_message_dispatcher')
const { cylEncodeHash } = require('./cyl_jsbridge_hash')

/**
 * [EN] How many messages the hash carries. Older ones are dropped; the page has handled them unless more than this
 *      many updates of src were merged into one.
 * [CN] hash 中携带的消息条数。更早的会被丢弃；除非超过这个数量的 src 更新被合并为一次，否则页面早已处理过它们。
 */
const CYL_MAX_PENDING = 16

class CYLJSBridgeEngine {
  constructor() {
    this.moduleRegister = new CYLJSBridgeModuleRegister()
    /** [EN] True after the first batch of the page's messages. [CN] 收到页面第一批消息后为 true。 */
    this.isBridgeReady = false
    /** [EN] bridgeReadyCallback(engine), called once per page. [CN] bridgeReadyCallback(engine)，每个页面调用一次。 */
    this.bridgeReadyCallback = null
    /**
     * [EN] onHashChange(hash): the hash (without "#") the web-view's src must get now. Set by the component.
     * [CN] onHashChange(hash)：web-view 的 src 现在应带的 hash（不含 "#"）。由组件设置。
     */
    this.onHashChange = null
    this._outbox = []
    this._seq = 0
    // [EN] Tells the page file which engine a seq belongs to: a new engine starts at 1 again, and the page remembers
    //      the last seq it handled across reloads.
    // [CN] 让页面端文件知道 seq 属于哪个引擎：新引擎的 seq 重新从 1 开始，而页面会跨重载记住已处理的最后一个 seq。
    this._sid = Date.now().toString(36) + Math.random().toString(36).slice(2, 8)
    this._batching = false
    this._changed = false
    this._dispatcher = new CYLJSBridgeMessageDispatcher(this.moduleRegister, (run) => run(), (message) => this._send(message))
    this._dispatcher.onFirstMessage = () => {
      this.isBridgeReady = true
      if (this.bridgeReadyCallback) this.bridgeReadyCallback(this)
    }
  }

  /** [EN] The hash (without "#") that carries the pending messages; '' when there are none. [CN] 携带待送消息的 hash（不含 "#"）；没有消息时为 ''。 */
  get hash() {
    return this._outbox.length ? cylEncodeHash(this._outbox) : ''
  }

  /** [EN] Sends an event to the page. [CN] 向页面发送事件。 */
  dispatchEvent(eventName, data) {
    this._dispatcher.dispatchEvent(eventName, data)
  }

  /** [EN] Calls a module method from Mini Program code. [CN] 从小程序代码调用模块方法。 */
  dispatchCall(module, method, data, callback) {
    this._dispatcher.dispatchCall(module, method, data, callback)
  }

  /**
   * [EN] The detail.data of the web-view's bindmessage: the list of everything the page gave to
   *      wx.miniProgram.postMessage since the last time. The items {cyljsbridge: "<JSON text>"} (written by
   *      h5/CYLJSBridgeMiniProgram.js) go to the modules, in order; all their immediate answers leave in one change of
   *      the hash. Returns the other items, which are the page's own messages.
   * [CN] web-view 的 bindmessage 的 detail.data：页面自上次以来传给 wx.miniProgram.postMessage 的全部数据。其中
   *      {cyljsbridge: "<JSON 文本>"}（由 h5/CYLJSBridgeMiniProgram.js 写入）按顺序交给模块；它们的即时应答合并为一次 hash 变化。
   *      返回其余的项，即页面自己的消息。
   */
  handleWebViewMessages(items) {
    const others = []
    this._batching = true
    try {
      (Array.isArray(items) ? items : []).forEach((item) => {
        if (item && typeof item.cyljsbridge === 'string') {
          this._dispatcher.dispatchMessageFromJS(item.cyljsbridge)
        } else {
          others.push(item)
        }
      })
    } finally {
      this._batching = false
    }
    if (this._changed) this._flush()
    return others
  }

  /**
   * [EN] Forgets the pending messages: the web-view shows another page. The seq goes on, so the new page, which shares
   *      the remembered seq of this engine with the old one, takes the next messages. The first batch of the new page
   *      makes the bridge ready again.
   * [CN] 丢弃待送消息：web-view 已显示另一个页面。seq 继续递增，因此与旧页面共用“本引擎已处理 seq”记录的新页面能收到后续消息。
   *      新页面的第一批消息会再次触发桥就绪。
   */
  reset() {
    this._outbox = []
    this._changed = false
    this.isBridgeReady = false
    this._dispatcher.pageStarted()
  }

  _send(message) {
    this._seq += 1
    this._outbox.push({ seq: this._seq, sid: this._sid, message })
    if (this._outbox.length > CYL_MAX_PENDING) this._outbox.shift()
    this._changed = true
    if (!this._batching) this._flush()
  }

  _flush() {
    this._changed = false
    if (this.onHashChange) this.onHashChange(this.hash)
  }
}

module.exports = { CYLJSBridgeEngine, CYL_MAX_PENDING }
