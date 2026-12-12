const { cylDemoModule } = require('./demo_module')

/*
 * [EN] Replace with the address where you host the demo page (see the README: the page, the JSSDK tag,
 *      CYLJSBridgeMiniProgram.js and CYLJSBridge.js). The domain must be a business domain of the Mini Program.
 * [CN] 请替换为你托管演示页面的地址（见 README：页面、JSSDK 标签、CYLJSBridgeMiniProgram.js 与 CYLJSBridge.js）。
 *      该域名必须是小程序的业务域名。
 */
const CYL_DEMO_URL = 'https://example.com/cylwebview/index.html'

Page({
  data: {
    url: '',
  },

  onLoad() {
    // [EN] Modules are registered in code, before the page is shown. [CN] 在显示页面之前，用代码注册模块。
    const engine = this.selectComponent('#web').engine
    engine.moduleRegister.registerModule(cylDemoModule(engine, () => {
      const info = wx.getSystemInfoSync()
      return { model: info.model, system: info.system, sdk: info.SDKVersion }
    }, (text) => console.info(text)))
    this.setData({ url: CYL_DEMO_URL })
  },

  onBridgeReady() {
    console.info('CYLWebViewDemo bridge ready')
  },

  onPageMessage(event) {
    console.info('CYLWebViewDemo message ' + JSON.stringify(event.detail.data))
  },

  // [EN] Sharing is what makes WeChat hand over the page's queued messages while the page is still shown.
  // [CN] 分享会让微信在页面仍然显示时交出页面排队的消息。
  onShareAppMessage() {
    return { title: 'CYLWebViewController', path: '/pages/index/index' }
  },
})
