const { withLifecycle } = require('cyl-dealloc-block-executor-miniprogram/index')
const { cylDemoSession } = require('../../utils/cyl_demo_session')
const { cylTagListSections, cylEventTags } = require('../../utils/cyl_demo_tags')
const { cylSyncTabBar } = require('../../utils/cyl_tab_page')

/*
 * [EN] The Events tab: the events the core's cyl-web-view reported to the page of the web-view (bridgeready, load,
 *      message, error), one tag each, in order; a long press shows the detail. The tab's badge (CYLTabBarController)
 *      counts the events since the tab was last opened: showing this page marks them read. The section's clear button
 *      empties the list. On Android this tab has the shared page and a button that dispatches an event from native; a
 *      <web-view> fills its page, so here the events come from the pages opened from the other tabs.
 * [CN] Events 页：核心的 cyl-web-view 向 web-view 所在页面报告的事件（bridgeready、load、message、error），每个事件一个标签，按顺序排列；
 *      长按显示 detail。该 Tab 的角标（CYLTabBarController）显示自上次打开该 Tab 以来的事件数：显示本页即视为已读。分组的清空按钮清空列表。
 *      在 Android 上该 Tab 有共用页面和一个从原生派发事件的按钮；<web-view> 铺满所在页面，因此这里的事件来自从其他 Tab 打开的页面。
 */
Page(withLifecycle({
  data: {
    eventList: null,
  },

  onLoad() {
    const stop = cylDemoSession.subscribe(() => this.showEvents())
    this.cylController.registry.addDeallocCallback(stop)
    this.showEvents()
  },

  onShow() {
    cylSyncTabBar(this)
    cylDemoSession.markEventsRead()
  },

  showEvents() {
    const events = cylDemoSession.state.events
    if (events === this.shownEvents) return
    this.shownEvents = events
    this.setData({
      eventList: cylTagListSections([{ title: 'Events', items: cylEventTags(events), showsClearButton: true }], { longPressAction: 'callout' }),
    })
  },

  // [EN] clearbuttontap {section, sectionTitle}. [CN] clearbuttontap {section, sectionTitle}。
  onClearEvents() {
    cylDemoSession.clearEvents()
  },
}))
