const { withLifecycle } = require('cyl-dealloc-block-executor-miniprogram/index')
const { CYLSearchResources, CYLSearchSuggestionCachePolicy } = require('cyl-search-view-controller-miniprogram')
const { CYLWebAddressHistory } = require('cyl-web-view-controller-miniprogram')
const { cylDemoSession } = require('../../utils/cyl_demo_session')
const { cylTagListSections, cylHistoryTags } = require('../../utils/cyl_demo_tags')
const { CYL_DEMO_URL, cylSharedPageAddress } = require('../../utils/cyl_demo_url')
const { cylSyncTabBar, cylOpenWebPage } = require('../../utils/cyl_tab_page')
const cylShared = require('../../shared/cyl_shared')

/*
 * [EN] The Browser tab (docs/Examples.md): the address page. A <web-view> fills its page, tab bar included, so the tab
 *      cannot hold the web view as on Android: it holds the address field (the core's cyl-web-address-bar, CYLSearch's
 *      cyl-search-bar) and, as one tag list, the recent addresses (the core's history in CYLSearch's suggestion cache,
 *      with the list's clear button) and the popular ones (Example-Shared/catalog/cyl_webview_addresses.json). Go, or a
 *      tap on a tag, opens the page of the web-view (pages/index).
 *      TODO (rule 4): the second-level page. On Android the tab holds the web view and a tap on the field opens
 *      CYLSearch's page with the two lists; here the tab has no web view, so the two lists are on this page and the
 *      field is edited in place. CYLSearch's page component, cyl-search, could be opened from the field (cyl-search-bar
 *      has editable and tapwhilenoteditable; cyl-search has a launch-view slot), but its field is not a URL field: it
 *      has no returnKeyType, so no Go (docs/Examples.md, "Mini Program example design": the owner's decision).
 *      withLifecycle (CYLDeallocBlockExecutor) gives the page its controller, this.cylController, and runs the teardown
 *      blocks of its registry in onUnload.
 * [CN] Browser 页（docs/Examples.md）：地址页面。<web-view> 铺满所在页面（包括 TabBar），因此该 Tab 无法像 Android 那样放置 web view：
 *      它放置地址栏（核心的 cyl-web-address-bar，即 CYLSearch 的 cyl-search-bar），并以一个标签列表显示最近地址
 *      （核心的历史，保存在 CYLSearch 的建议缓存中，带列表自带的清空按钮）与热门地址（Example-Shared/catalog/cyl_webview_addresses.json）。
 *      按“前往”或点击标签会打开 web-view 所在页面（pages/index）。
 *      TODO（规则 4）：二级页面。在 Android 上该 Tab 放置 web view，点击地址栏打开 CYLSearch 的页面并显示两个列表；这里该 Tab 没有 web view，
 *      因此两个列表放在本页，输入框原地编辑。CYLSearch 的页面组件 cyl-search 可以从地址栏打开（cyl-search-bar 有 editable 与 tapwhilenoteditable；
 *      cyl-search 有 launch-view 插槽），但其输入框不是 URL 输入框：没有 returnKeyType，因而没有“前往”（见 docs/Examples.md “Mini Program example design”：由所有者决定）。
 *      withLifecycle（CYLDeallocBlockExecutor）为页面提供控制器 this.cylController，并在 onUnload 时执行其 registry 中的销毁回调。
 */
const CYL_RECENT = 'Recent'
const CYL_POPULAR = 'Popular'

Page(withLifecycle({
  data: {
    address: CYL_DEMO_URL,
    // [EN] The configuration of the tag list; null: no list. [CN] 标签列表的配置；null 表示不显示列表。
    addressList: null,
  },

  onLoad() {
    // [EN] The history is kept by CYLSearch's suggestion cache (wx storage). [CN] 历史由 CYLSearch 的建议缓存保存（wx storage）。
    this.history = new CYLWebAddressHistory(CYLSearchResources.suggestionCache(CYLSearchSuggestionCachePolicy.database, 'CYLWebViewAddress'))
    // [EN] The page of the web-view reports the address it shows: listen, and stop when the page unloads.
    // [CN] web-view 所在页面会报告它显示的地址：监听它，并在页面卸载时停止。
    const stop = cylDemoSession.subscribe(() => this.showSession())
    this.cylController.registry.addDeallocCallback(stop)
    this.showAddresses()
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

  showAddresses() {
    // [EN] Folds at 3 rows with the tail control (rule 2). The Recent section's clear button (section key showsClearButton) fires clearbuttontap.
    // [CN] 超过 3 行时折叠，尾部为折叠控件（规则 2）。Recent 分组的清空按钮（分组键 showsClearButton）触发 clearbuttontap。
    this.setData({
      addressList: cylTagListSections([
        { title: CYL_RECENT, items: cylHistoryTags(this.history.addresses()), showsClearButton: true },
        { title: CYL_POPULAR, items: cylHistoryTags(cylShared.addresses.popular.map(cylSharedPageAddress)) },
      ], { defaultVisibleRows: cylShared.catalog.foldRows, foldControl: 'tail' }),
    })
  },

  onGo(event) {
    this.open(event.detail.url)
  },

  // [EN] tagtap {section, item, title}: the title of a tag is its address. [CN] tagtap {section, item, title}：标签的标题即其地址。
  onAddressTap(event) {
    this.open(event.detail.title)
  },

  // [EN] clearbuttontap {section, sectionTitle}: only the Recent section has the button. [CN] clearbuttontap {section, sectionTitle}：只有 Recent 分组有该按钮。
  onClearHistory() {
    this.history.clear()
    this.showAddresses()
  },

  open(text) {
    const address = this.history.add(text)
    if (!address) return
    this.showAddresses()
    cylDemoSession.set({ address })
    cylOpenWebPage(address)
  },
}))
