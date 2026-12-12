const { cylAddressForInput } = require('cyl-web-view-controller-miniprogram')
const { cylDemoSession } = require('../../utils/cyl_demo_session')
const { cylSharedPageAddress } = require('../../utils/cyl_demo_url')
const { cylOpenWebPage } = require('../../utils/cyl_tab_page')
const cylShared = require('../../shared/cyl_shared')

/*
 * [EN] The second-level page of the Browser tab (docs/instructions/examples.md, rule 4), as on the other platforms:
 *      CYLSearchViewController's search page, cyl-search, opened over the whole page as soon as the page is ready. Its field is the
 *      library's URL field (urlFieldInput: Go as the return key, the whole text selected on focus, Cancel while editing,
 *      and the history records the completed address). The launch view is the library's own, with two sections
 *      (showsHistoryAndSuggestionsLaunchView): its history as Recent, with the clear button, and the shared file
 *      (Example-Shared/catalog/cyl_webview_addresses.json) as Popular, each a CollectionViewClassifyMenu tag list in the
 *      library's default style; the example builds no list and sets nothing of the look (rules 16 and 18). The page
 *      opens with the current address in the field, over the launch view (showsLaunchViewUntilTextChanges: the library's
 *      order, setQuery, then showSearch).
 *      Go opens the page of the web-view (pages/index) in this page's place, so Back from it returns to the Browser tab
 *      (closesOnSubmit is off: the page is replaced, not closed). The back arrow of the bar, Cancel and the Back gesture
 *      close the search (the library's own handling); this page then goes back to the Browser tab and loads nothing.
 *      A tap on a tag is submitted through the library (setQuery(text, true)), so it is recorded like a typed address.
 *      Not here: the loading state with the stop button (isLoading). A <web-view> fills its page, so no field is on
 *      screen while a page loads.
 * [CN] Browser 页的二级页面（docs/instructions/examples.md 规则 4），与其他平台相同：CYLSearchViewController 的搜索页 cyl-search，
 *      页面就绪后立即覆盖整个页面打开。输入框是库的 URL 输入框（urlFieldInput：回车键为“前往”、获得焦点时全选、编辑时显示取消，
 *      历史记录补全后的地址）。launch view 是库自带的两分组视图（showsHistoryAndSuggestionsLaunchView）：库的历史为 Recent（带清空按钮），
 *      共用文件（Example-Shared/catalog/cyl_webview_addresses.json）为 Popular，每个分组都是库默认样式的 CollectionViewClassifyMenu 标签列表；
 *      示例不自建列表，也不设置任何外观（规则 16 与 18）。页面打开时输入框中是当前地址，launch view 仍然显示（showsLaunchViewUntilTextChanges：按库规定的顺序，先 setQuery 再 showSearch）。
 *      “前往”用 web-view 所在页面（pages/index）替换本页，因此从该页后退会回到 Browser 页（closesOnSubmit 关闭：页面被替换而不是被关闭）。
 *      搜索栏的返回箭头、取消与返回手势会关闭搜索（由库处理）；本页随即返回 Browser 页，不加载任何内容。点击标签时通过库提交（setQuery(text, true)），
 *      因此与输入的地址一样被记录。本页没有带停止按钮的加载状态（isLoading）：<web-view> 铺满所在页面，页面加载期间屏幕上没有输入框。
 */
Page({
  data: {
    popular: cylShared.addresses.popular.map(cylSharedPageAddress),
  },

  onLoad(query) {
    this.address = decodeURIComponent((query && query.address) || '')
  },

  onReady() {
    // [EN] The text first, then the search: the launch view stays over a text the search opened with. [CN] 先设置文本，再打开搜索：launch view 会保留在打开时已有的文本之上。
    const search = this.selectComponent('#search')
    if (this.address) search.setQuery(this.address, false)
    search.showSearch(false)
  },

  // [EN] close: the search closed without an address (the back arrow, Cancel, the Back gesture). [CN] close：搜索在未选择地址的情况下关闭（返回箭头、取消、返回手势）。
  onClose() {
    wx.navigateBack()
  },

  // [EN] submit {text}: Go, the search button, or a submitted tag. The library has recorded the completed address.
  // [CN] submit {text}：“前往”、搜索按钮或被提交的标签。库已记录补全后的地址。
  onSubmit(event) {
    const address = cylAddressForInput(event.detail.text)
    if (!address) return
    cylDemoSession.set({ address })
    cylOpenWebPage(address, true)
  },

  // [EN] suggestionselect {suggestion, index}: a tag of Recent or Popular, or a suggestion while typing. [CN] suggestionselect {suggestion, index}：Recent 或 Popular 的标签，或输入过程中的建议。
  onSuggestionSelect(event) {
    this.selectComponent('#search').setQuery(event.detail.suggestion, true)
  },
})
