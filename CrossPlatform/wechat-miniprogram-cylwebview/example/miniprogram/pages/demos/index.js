const { cylTagListSections, cylCatalogSections } = require('../../utils/cyl_demo_tags')
const { cylSharedPageAddress } = require('../../utils/cyl_demo_url')
const { cylSyncTabBar, cylOpenWebPage } = require('../../utils/cyl_tab_page')
const cylShared = require('../../shared/cyl_shared')

/*
 * [EN] The Demos tab (rule 2): Example-Shared/catalog/cyl_webview_catalog.json as a tag list, one section per catalog
 *      section, folded after `foldRows` rows behind the tail control. A long press shows the subtitle in a callout; a tap
 *      opens the item's page in the page of the web-view (pages/index), as Android's CYLExampleDemosFragment does.
 * [CN] Demos 页（规则 2）：把 Example-Shared/catalog/cyl_webview_catalog.json 显示为标签列表，目录的每个分组对应一个分组，
 *      超过 `foldRows` 行后折叠，尾部为折叠控件。长按以气泡显示副标题；点击在 web-view 所在页面（pages/index）打开该项的页面，与 Android 的 CYLExampleDemosFragment 相同。
 */
const sections = cylCatalogSections(cylShared.catalog)

Page({
  data: {
    catalogList: cylTagListSections(sections, { defaultVisibleRows: cylShared.catalog.foldRows, foldControl: 'tail', longPressAction: 'callout' }),
  },

  onShow() {
    cylSyncTabBar(this)
  },

  // [EN] tagtap {section, item, title}. [CN] tagtap {section, item, title}。
  onDemoTap(event) {
    const tag = (sections[event.detail.section] || { items: [] }).items[event.detail.item]
    if (tag) cylOpenWebPage(cylSharedPageAddress(tag.page))
  },
})
