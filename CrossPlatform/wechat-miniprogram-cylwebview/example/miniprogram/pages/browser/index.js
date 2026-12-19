const { withLifecycle } = require('cyl-dealloc-block-executor-miniprogram/index')
const { cylDemoSession } = require('../../utils/cyl_demo_session')
const { CYL_DEMO_URL } = require('../../utils/cyl_demo_url')
const { cylTagListSections } = require('../../utils/cyl_demo_tags')
const cylShared = require('../../shared/cyl_shared')
const { cylSyncTabBar, cylOpenWebPage } = require('../../utils/cyl_tab_page')

/*
 * [EN] The Browser tab (docs/Examples.md). A <web-view> fills its page, tab bar included, so the tab cannot hold the web
 *      view as on Android: it holds the address field (the core's cyl-web-address-bar, CYLSearch's cyl-search-bar), whose
 *      text is the address of the page the web-view showed last. Rule 4: the field is a first-level field (editable
 *      false); a tap on it opens the second-level page (pages/address) with the recent and popular addresses. The
 *      field's search button opens the page of the web-view (pages/index) with the address in the field again.
 *      withLifecycle (CYLDeallocBlockExecutor) gives the page its controller, this.cylController, and runs the teardown
 *      blocks of its registry in onUnload.
 * [CN] Browser 页（docs/Examples.md）。<web-view> 铺满所在页面（包括 TabBar），因此该 Tab 无法像 Android 那样放置 web view：
 *      它放置地址栏（核心的 cyl-web-address-bar，即 CYLSearch 的 cyl-search-bar），其文本是 web-view 最后显示的页面地址。
 *      规则 4：地址栏是一级输入框（editable 为 false）；点击它打开二级页面（pages/address），其中有最近与热门地址。
 *      地址栏的搜索按钮用栏中的地址再次打开 web-view 所在页面（pages/index）。
 *      withLifecycle（CYLDeallocBlockExecutor）为页面提供控制器 this.cylController，并在 onUnload 时执行其 registry 中的销毁回调。
 */
Page(withLifecycle({
  data: {
    address: CYL_DEMO_URL,
    testButton: cylTagListSections([{ title: '', items: [{ title: cylShared.scenarios.topRightButton.title }] }]),
  },

  onLoad() {
    // [EN] The page of the web-view reports the address it shows: listen, and stop when the page unloads.
    // [CN] web-view 所在页面会报告它显示的地址：监听它，并在页面卸载时停止。
    const stop = cylDemoSession.subscribe(() => this.showSession())
    this.cylController.registry.addDeallocCallback(stop)
  },

  onShow() {
    cylSyncTabBar(this)
    this.showSession()
  },

  showSession() {
    // [EN] The text follows the page: the address the web-view reported last. [CN] 文本跟随页面：web-view 最后报告的地址。
    const address = cylDemoSession.state.address || this.data.address
    if (address !== this.data.address) this.setData({ address })
  },

  // [EN] fieldtap: the second-level page opens with the current address in its field. [CN] fieldtap：打开二级页面，其输入框中为当前地址。
  onFieldTap() {
    wx.navigateTo({ url: '/pages/address/index?address=' + encodeURIComponent(this.data.address) })
  },

  // [EN] tagtap: the Test button opens the Test panel. [CN] tagtap：测试按钮打开测试面板。
  onTestTap() {
    wx.navigateTo({ url: '/pages/test/index' })
  },

  // [EN] go {url}: the search button of the field. [CN] go {url}：地址栏的搜索按钮。
  onGo(event) {
    cylDemoSession.set({ address: event.detail.url })
    cylOpenWebPage(event.detail.url)
  },
}))
