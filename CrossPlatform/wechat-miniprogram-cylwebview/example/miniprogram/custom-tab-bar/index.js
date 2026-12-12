const { cylDemoSession } = require('../utils/cyl_demo_session')
const cylShared = require('../shared/cyl_shared')

/*
 * [EN] The root of the example (docs/instructions/examples.md, rules 1 and 3): the Mini Program's custom tab bar
 *      (app.json: "tabBar": {"custom": true}) is CYLTabBarController's cyl-tab-bar, built from the configuration file
 *      every platform shares (Example-Shared/Configurations/cyl_tabbar_configuration.json, copied into
 *      shared/cyl_shared.js by scripts/cyl_install_components.js): four tabs and the plus button with its own page
 *      (Self-check). The page of a page identifier is pages/<pageIdentifier>/index; WeChat needs the same pages in
 *      app.json's tabBar.list (test/cyl_example_pages.test.js checks that the two agree).
 *      WeChat creates one instance per tab page, so what the bar shows beyond the configuration (the unread count on
 *      the Events tab) lives in the session, and every instance follows it.
 *      TODO: the configuration names nine images (tab_browser, ...). Neither Example-Shared nor a library ships them,
 *      and none is drawn or downloaded here (docs/Examples.md): the bar has no icons until the owner's images exist.
 * [CN] 示例的根（docs/instructions/examples.md 规则 1 与 3）：小程序的自定义 TabBar（app.json："tabBar": {"custom": true}）
 *      是 CYLTabBarController 的 cyl-tab-bar，由各平台共用的配置文件构建（Example-Shared/Configurations/cyl_tabbar_configuration.json，
 *      由 scripts/cyl_install_components.js 复制到 shared/cyl_shared.js）：四个 Tab 与带独立页面（Self-check）的加号按钮。
 *      页面标识对应的页面为 pages/<pageIdentifier>/index；微信要求 app.json 的 tabBar.list 中有相同的页面（test/cyl_example_pages.test.js 检查两者一致）。
 *      微信为每个 Tab 页面各创建一个实例，因此配置之外的显示内容（Events 的未读数）保存在会话中，每个实例跟随它。
 *      TODO：配置中写有九个图片名（tab_browser 等）。Example-Shared 与各库均未提供，这里也不自行绘制或下载（见 docs/Examples.md）：在所有者提供图片之前 TabBar 没有图标。
 */
Component({
  data: {
    configuration: cylShared.tabBar,
  },

  lifetimes: {
    attached() {
      this.cylStop = cylDemoSession.subscribe(() => this.cyl_showUnread())
    },
    ready() {
      this.cyl_applyPendingPage()
      this.cyl_showUnread()
    },
    detached() {
      if (this.cylStop) this.cylStop()
    },
  },

  methods: {
    // [EN] A tab page is shown (its onShow): select its tab. A bar that has no configuration yet (the first visit) keeps the page until ready.
    // [CN] 某个 Tab 页面显示（其 onShow）：选中它的 Tab。尚无配置的 TabBar（首次访问）把页面保留到 ready。
    cyl_syncWithRoute(route) {
      const match = /^pages\/([^/]+)\/index$/.exec(String(route))
      this.cylPendingPage = match ? match[1] : ''
      this.cyl_applyPendingPage()
    },

    cyl_applyPendingPage() {
      const bar = this.cylPendingPage ? this.selectComponent('#bar') : null
      if (bar && bar.cylSelectPage(this.cylPendingPage)) this.cylPendingPage = ''
    },

    // [EN] The badge of the Events tab: the events not yet seen (Android: cylShowBadgeValue / cylClearBadge). [CN] Events 的角标：尚未查看的事件数（Android：cylShowBadgeValue / cylClearBadge）。
    cyl_showUnread() {
      const bar = this.selectComponent('#bar')
      if (!bar) return
      const unread = cylDemoSession.state.unreadEvents
      // [EN] The session also tells about addresses and reports: only a new count draws the bar again. [CN] 会话也会通知地址与 report 的变化：只有数量变化才重绘 TabBar。
      if (unread === this.cylUnread) return
      this.cylUnread = unread
      if (unread > 0) bar.cylShowBadgeValue('events', String(unread))
      else bar.cylClearBadge('events')
    },

    // [EN] select: a tab or the plus button (it has a page, so the bar selects it too) was tapped. [CN] select：点击了某个 Tab 或加号按钮（它有自己的页面，因此 TabBar 同样选中它）。
    cyl_onSelect(event) {
      wx.switchTab({ url: '/pages/' + event.detail.pageIdentifier + '/index' })
    },
  },
})
