/*
 * [EN] What every tab page of the example does when it is shown: each tab page has its own instance of the custom tab
 *      bar (WeChat creates one per tab page), and tells it which page is on screen, so the selection follows the page.
 * [CN] 示例的每个 Tab 页面在显示时所做的事：每个 Tab 页面都有自己的自定义 TabBar 实例（微信为每个 Tab 页面各创建一个），
 *      页面告诉它当前显示的是哪个页面，使选中状态跟随页面。
 */
const { cylDemoSession } = require('./cyl_demo_session')

function cylSyncTabBar(page) {
  const tabBar = typeof page.getTabBar === 'function' ? page.getTabBar() : null
  if (tabBar && tabBar.cyl_syncWithRoute) tabBar.cyl_syncWithRoute(page.route)
}

/**
 * [EN] Opens the page of the web-view with this address. The check list of the Self-check page belongs to one page: the
 *      report of the page shown before is dropped, and the list shows the report of this one when it arrives.
 * [CN] 用该地址打开 web-view 所在页面。Self-check 页的检查列表只属于一个页面：丢弃之前页面的 report，新页面的 report 到达后列表显示它。
 */
function cylOpenWebPage(address) {
  cylDemoSession.set({ report: null })
  wx.navigateTo({ url: '/pages/index/index?url=' + encodeURIComponent(address) })
}

module.exports = { cylSyncTabBar, cylOpenWebPage }
