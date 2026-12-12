const { withLifecycle } = require('cyl-dealloc-block-executor-miniprogram/index')
const { cylAddressOfPage } = require('cyl-web-view-controller-miniprogram')
const { cylDemoModule } = require('./demo_module')
const { cylDemoSession } = require('../../utils/cyl_demo_session')
const { CYL_DEMO_URL } = require('../../utils/cyl_demo_url')

/*
 * [EN] The page of the web-view. The web-view fills it: the address field, the check list and the error page are on
 *      other pages (pages/browser, pages/selfcheck, pages/error). What the cyl-web-view reports (bridgeready, load, message,
 *      error) is recorded in the session for the Events tab. The query parameter url is the address to show.
 * [CN] web-view 所在页面。web-view 铺满该页面：地址栏、检查列表与错误页都在其他页面（pages/browser、pages/selfcheck、pages/error）。cyl-web-view 报告的事件（bridgeready、load、message、error）记录在会话中，供 Events 页显示。查询参数 url 为要显示的地址。
 */
Page(withLifecycle({
  data: {
    url: '',
  },

  onLoad(query) {
    // [EN] Modules are registered in code, before the page is shown. [CN] 在显示页面之前，用代码注册模块。
    const engine = this.selectComponent('#web').engine
    engine.moduleRegister.registerModule(cylDemoModule(engine, () => {
      const info = wx.getSystemInfoSync()
      return { model: info.model, system: info.system, sdk: info.SDKVersion }
    }, (text) => console.info(text), (report) => cylDemoSession.set({ report })))
    // [EN] When this page goes away, the engine forgets the messages it kept for the web page (Android: releasePageResources()).
    //      The modules stay registered: a queue WeChat hands over after this still reaches `report`.
    // [CN] 本页面离开时，引擎丢弃为网页保留的消息（Android：releasePageResources()）。模块保持注册：此后微信交出的消息仍能到达 `report`。
    this.cylController.registry.addDeallocCallback(() => engine.reset())
    this.setData({ url: query && query.url ? decodeURIComponent(query.url) : CYL_DEMO_URL })
  },

  onBridgeReady() {
    console.info('CYLWebViewDemo bridge ready')
    cylDemoSession.addEvent('bridgeready', this.data.url)
  },

  onPageMessage(event) {
    console.info('CYLWebViewDemo message ' + JSON.stringify(event.detail.data))
    cylDemoSession.addEvent('message', JSON.stringify(event.detail.data))
  },

  // [EN] bindload: the web-view shows a page (also after the user followed a link). The address field follows it when the user returns.
  // [CN] bindload：web-view 显示了一个页面（用户点击链接跳转后也会触发）。用户返回后地址栏显示该地址。
  onPageLoad(event) {
    if (!event.detail || !event.detail.src) return
    cylDemoSession.set({ address: cylAddressOfPage(event.detail.src) })
    cylDemoSession.addEvent('load', cylAddressOfPage(event.detail.src))
  },

  // [EN] binderror: the page could not be loaded. Nothing can be drawn over a web-view, so this page is replaced by the
  //      error page; Back from there returns to the tab the page was opened from.
  // [CN] binderror：页面加载失败。web-view 之上无法绘制任何内容，因此用错误页替换本页面；从错误页后退会回到打开该页面的 Tab。
  onPageError(event) {
    // [EN] Which field of the detail names the address was not verified (README, "Unverified"). [CN] detail 中哪个字段是地址尚未验证（见 README“未验证”）。
    const detail = event.detail || {}
    const url = cylAddressOfPage(detail.url || detail.fullUrl || detail.src || this.data.url)
    cylDemoSession.addEvent('error', url)
    wx.redirectTo({ url: '/pages/error/index?url=' + encodeURIComponent(url) })
  },

  // [EN] Sharing is what makes WeChat hand over the page's queued messages while the page is still shown.
  // [CN] 分享会让微信在页面仍然显示时交出页面排队的消息。
  onShareAppMessage() {
    return { title: 'CYLWebViewController', path: '/pages/browser/index' }
  },
}))
