const { withLifecycle } = require('cyl-dealloc-block-executor-miniprogram/index')
const { CYLSearchResources, CYLSearchSuggestionCachePolicy } = require('cyl-search-view-controller-miniprogram')
const { CYLWebAddressHistory } = require('cyl-web-view-controller-miniprogram')
const { cylDemoSession } = require('../../utils/cyl_demo_session')
const { cylTagListConfiguration, cylReportTags, cylHistoryTags } = require('../../utils/cyl_demo_tags')
const { CYL_DEMO_URL } = require('../../utils/cyl_demo_url')

/*
 * [EN] The first page: the address field, the history of addresses, and, after the return from the page of the
 *      web-view, the self-check results. A <web-view> fills its page, so none of this can be on that page.
 *      withLifecycle (CYLDeallocBlockExecutor) gives the page its controller, this.cylController, and runs the teardown
 *      blocks of its registry in onUnload.
 * [CN] 第一个页面：地址栏、地址历史，以及从 web-view 所在页面返回后显示的自检结果。<web-view> 铺满所在页面，这些内容都无法放在那个页面上。
 *      withLifecycle（CYLDeallocBlockExecutor）为页面提供控制器 this.cylController，并在 onUnload 时执行其 registry 中的销毁回调。
 */
Page(withLifecycle({
  data: {
    address: CYL_DEMO_URL,
    // [EN] The configurations of the two tag lists; null: the list is not shown. [CN] 两个标签列表的配置；null 表示不显示该列表。
    historyList: null,
    checkList: null,
  },

  onLoad() {
    // [EN] The history is kept by CYLSearch's suggestion cache (wx storage). [CN] 历史由 CYLSearch 的建议缓存保存（wx storage）。
    this.history = new CYLWebAddressHistory(CYLSearchResources.suggestionCache(CYLSearchSuggestionCachePolicy.database, 'CYLWebViewAddress'))
    // [EN] The report can arrive after this page is shown again (WeChat decides when): listen, and stop when the page unloads.
    // [CN] report 可能在本页面重新显示之后才到达（时机由微信决定）：监听它，并在页面卸载时停止。
    const stop = cylDemoSession.subscribe(() => this.showSession())
    this.cylController.registry.addDeallocCallback(stop)
    this.showHistory()
  },

  onShow() {
    this.showSession()
  },

  showSession() {
    const state = cylDemoSession.state
    const checks = cylReportTags(state.report)
    this.setData({
      // [EN] The text follows the page: the address the web-view reported last. [CN] 文本跟随页面：web-view 最后报告的地址。
      address: state.address || this.data.address,
      checkList: checks ? cylTagListConfiguration(checks.title, checks.tags, { longPressAction: 'callout' }) : null,
    })
  },

  showHistory() {
    // [EN] Folds at 3 rows with the tail control (rule 2). The section's clear button (section key showsClearButton) fires clearbuttontap.
    // [CN] 超过 3 行时折叠，尾部为折叠控件（规则 2）。分组的清空按钮（分组键 showsClearButton）触发 clearbuttontap。
    const tags = cylHistoryTags(this.history.addresses())
    this.setData({
      historyList: tags.length ? cylTagListConfiguration('History', tags, { defaultVisibleRows: 3, foldControl: 'tail' }, { showsClearButton: true }) : null,
    })
  },

  onGo(event) {
    this.open(event.detail.url)
  },

  onHistoryTap(event) {
    this.open(event.detail.title)
  },

  // [EN] clearbuttontap {section, sectionTitle}: the list has one section, the history. [CN] clearbuttontap {section, sectionTitle}：列表只有一个分组，即历史。
  onClearHistory() {
    this.history.clear()
    this.showHistory()
  },

  open(text) {
    const address = this.history.add(text)
    if (!address) return
    this.showHistory()
    // [EN] The check list belongs to one page. [CN] 检查列表只属于一个页面。
    cylDemoSession.set({ address, report: null })
    wx.navigateTo({ url: '/pages/index/index?url=' + encodeURIComponent(address) })
  },
}))
