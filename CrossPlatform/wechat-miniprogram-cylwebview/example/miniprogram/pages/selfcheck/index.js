const { withLifecycle } = require('cyl-dealloc-block-executor-miniprogram/index')
const { cylDemoSession } = require('../../utils/cyl_demo_session')
const { cylTagListSections, cylReportTags } = require('../../utils/cyl_demo_tags')
const { CYL_DEMO_URL } = require('../../utils/cyl_demo_url')
const { cylSyncTabBar, cylOpenWebPage } = require('../../utils/cyl_tab_page')

/*
 * [EN] The Self-check page, behind the plus button of the tab bar (rules 1 and 14). On Android the shared page runs on
 *      this page with the check list below it; a <web-view> fills its page, so here the first section has one tag that
 *      opens the shared page (Example-Shared/web/index.html, hosted at CYL_DEMO_URL) in the page of the web-view, and the
 *      second section is the check list: one tag per check of the page's `report`, its state in the image and the
 *      subtitle (a long press shows it), the pass count in the section title. WeChat hands the report over when the page
 *      of the web-view is left (or shared), so the list appears after the return. A page opened from another tab reports
 *      too: the list always shows the report of the page opened last.
 * [CN] Self-check 页，位于 TabBar 加号按钮之后（规则 1 与 14）。在 Android 上共用页面就运行在本页，检查列表在其下方；
 *      <web-view> 铺满所在页面，因此这里第一个分组只有一个标签，用于在 web-view 所在页面打开共用页面
 *      （Example-Shared/web/index.html，托管于 CYL_DEMO_URL）；第二个分组是检查列表：页面 `report` 的每项检查一个标签，
 *      状态体现在图标与副标题（长按显示）上，分组标题含通过数。微信在离开（或分享）web-view 所在页面时才交出 report，因此列表在返回后出现。从其他 Tab 打开的页面同样会报告：列表始终显示最后打开的页面的 report。
 */
const CYL_RUN_TAG = { title: 'Run the self-check', subtitle: 'Opens the shared page; its results are listed here after you come back' }

Page(withLifecycle({
  data: {
    checkList: null,
  },

  onLoad() {
    // [EN] The report can arrive after this page is shown again (WeChat decides when): listen, and stop when the page unloads.
    // [CN] report 可能在本页面重新显示之后才到达（时机由微信决定）：监听它，并在页面卸载时停止。
    const stop = cylDemoSession.subscribe(() => this.showReport())
    this.cylController.registry.addDeallocCallback(stop)
    this.showReport()
  },

  onShow() {
    cylSyncTabBar(this)
  },

  showReport() {
    const report = cylDemoSession.state.report
    if (this.data.checkList && report === this.shownReport) return
    this.shownReport = report
    const checks = cylReportTags(report)
    this.setData({
      checkList: cylTagListSections([{ title: 'Self-check', items: [CYL_RUN_TAG] }].concat(checks ? [{ title: checks.title, items: checks.tags }] : []),
        { longPressAction: 'callout' }),
    })
  },

  // [EN] tagtap {section, item, title}: the first section's tag runs the self-check (cylOpenWebPage drops the report shown before). [CN] tagtap {section, item, title}：第一个分组的标签运行自检（cylOpenWebPage 会丢弃之前显示的 report）。
  onCheckTap(event) {
    if (event.detail.section !== 0) return
    cylOpenWebPage(CYL_DEMO_URL)
  },
}))
