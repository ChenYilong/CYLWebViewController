const { CYLPlaceholderScenarioCatalog, CYLPlaceholderAction } = require('cyl-placeholder-miniprogram/cyl-placeholder/cyl_placeholder')

/*
 * [EN] The error page: shown in place of the page of the web-view when its binderror fires (nothing can be drawn over
 *      a web-view). The query parameter url is the address that failed. Retry, or a pull down, opens the page of the
 *      web-view again in place of this one.
 * [CN] 错误页：web-view 触发 binderror 时，用它替换 web-view 所在页面（web-view 之上无法绘制任何内容）。查询参数 url 为加载失败的地址。
 *      点击“重试”或下拉，会用 web-view 所在页面再次替换本页面。
 */
Page({
  data: {
    url: '',
    components: [],
  },

  onLoad(query) {
    const url = query && query.url ? decodeURIComponent(query.url) : ''
    // [EN] The library has no scenario that names the address (docs/Lifecycle.md, gaps): its "Something went wrong"
    //      scenario, with the address as a hint component between the icon and the button.
    // [CN] 库中没有能显示地址的场景（见 docs/Lifecycle.md 的缺口）：使用其“出错了”场景，并在图标与按钮之间加入显示地址的 hint 组件。
    const components = CYLPlaceholderScenarioCatalog.componentsForScenario('RetryOutlinedButton')
    if (url) components.splice(1, 0, { type: 'hint', text: url })
    this.setData({ url, components })
  },

  onAction(event) {
    if (event.detail.action === CYLPlaceholderAction.Retry) this.onRetry()
  },

  onRetry() {
    wx.redirectTo({ url: '/pages/index/index?url=' + encodeURIComponent(this.data.url) })
  },
})
