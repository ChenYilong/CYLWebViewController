const { cylTagListSections, cylCatalogMatches } = require('../../utils/cyl_demo_tags')
const { cylSharedPageAddress } = require('../../utils/cyl_demo_url')
const { cylSyncTabBar, cylOpenWebPage } = require('../../utils/cyl_tab_page')
const cylShared = require('../../shared/cyl_shared')

/*
 * [EN] The About tab: a search field (CYLSearch's cyl-search-bar, rule 15) above one tag list. With an empty field the
 *      list has the section About (the example's version, the platform id the demo module reports, and what stands for
 *      the origin rules on this platform) and the section Catalog (every title of the shared catalog). While the person
 *      types, only the catalog titles that contain the text (any case) are listed; with no match there is no list. A
 *      long press shows the subtitle; a tap on a catalog title opens its page, as on the Demos tab (Android: CYLExampleAboutFragment).
 * [CN] About 页：搜索框（CYLSearch 的 cyl-search-bar，规则 15）位于一个标签列表之上。输入框为空时，列表含 About 分组
 *      （示例版本、演示模块报告的平台标识，以及本平台上相当于来源规则的内容）与 Catalog 分组（共用目录的全部标题）。输入时只列出标题包含该文本
 *      （不区分大小写）的目录项；没有匹配时不显示列表。长按显示副标题；点击目录标题打开其页面，与 Demos 页相同（Android：CYLExampleAboutFragment）。
 */
const CYL_ABOUT_TAGS = [
  { title: 'version ' + cylShared.version, subtitle: 'The version of the example (example/package.json)' },
  { title: 'platform wechat-miniprogram', subtitle: 'The platform id the demo module reports (deviceInfo)' },
  // [EN] No allowedOriginRules here: WeChat itself limits a web-view to the business domains of the Mini Program. [CN] 这里没有 allowedOriginRules：微信自身把 web-view 限制在小程序的业务域名内。
  { title: 'origin business domains', subtitle: 'A web-view loads only pages of the business domains of the Mini Program; the package has no origin rules of its own' },
]

function cylAboutList(text) {
  const matches = cylCatalogMatches(cylShared.catalog, text)
  const searching = String(text || '').trim() !== ''
  return cylTagListSections([{ title: 'About', items: searching ? [] : CYL_ABOUT_TAGS }, { title: 'Catalog', items: matches }], { longPressAction: 'callout' })
}

Page({
  data: {
    aboutList: cylAboutList(''),
  },

  onShow() {
    cylSyncTabBar(this)
  },

  // [EN] textchange {text}. [CN] textchange {text}。
  onSearchText(event) {
    this.setData({ aboutList: cylAboutList(event.detail.text) })
  },

  // [EN] The search button and the return key: the list already shows the matches. [CN] 搜索按钮与回车键：列表已显示匹配项。
  onSearchSubmit() {
    this.selectComponent('#bar').hideKeyboard()
  },

  // [EN] tagtap {section, item, title}: only a catalog tag has a page. [CN] tagtap {section, item, title}：只有目录标签有页面。
  onTagTap(event) {
    const section = this.data.aboutList.sections[event.detail.section]
    const tag = section && section.items[event.detail.item]
    if (tag && tag.page) cylOpenWebPage(cylSharedPageAddress(tag.page))
  },
})
