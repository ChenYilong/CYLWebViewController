const { cylTagListSections } = require('../../utils/cyl_demo_tags')
const { cylToggleItems, cylScenarioItems, cylProbeItems } = require('../../utils/cyl_test_panel')
const { cylDemoSession } = require('../../utils/cyl_demo_session')
const { cylSharedPageAddress } = require('../../utils/cyl_demo_url')
const { cylOpenWebPage } = require('../../utils/cyl_tab_page')
const cylShared = require('../../shared/cyl_shared')

/*
 * [EN] The Test panel (docs/Example-Test-Panel.md), opened by the Test tag of the Browser tab. Section 1: one tag per
 *      switch; none can be used on this platform, so each is disabled and its subtitle (long press) is the reason.
 *      Section 2: the scenarios; a tap opens the scenario's url in the page of the web-view (the switches cannot be set, so
 *      `runWith` is not applied). Section 3, after a run: the probes, each unavailable with the reason (no evaluateJavaScript
 *      for a web-view). The `localSelfCheck` page reports its own 23 cases through the bridge: see the Self-check tab.
 * [CN] 测试面板（docs/Example-Test-Panel.md），由 Browser 页的“Test”标签打开。分组 1：每个开关一个标签；本平台没有可用开关，
 *      所以都不可用，副标题（长按）为原因。分组 2：场景；点击在 web-view 所在页面打开场景的 url（开关无法设置，因此不应用 `runWith`）。
 *      分组 3（运行之后）：探针，每项都为“不可用”并给出原因（web-view 没有 evaluateJavaScript）。`localSelfCheck` 页面通过桥自行报告其 23 项检查：见 Self-check 页。
 */
const data = cylShared.scenarios

Page({
  data: { testList: null },

  onShow() {
    this.show()
  },

  show() {
    const sections = [
      { title: 'Switches', items: cylToggleItems(data) },
      { title: 'Scenarios', items: cylScenarioItems(data) },
    ]
    if (this.last) sections.push({ title: 'Last run: ' + this.last.title, items: cylProbeItems(this.last) })
    this.setData({ testList: cylTagListSections(sections, { longPressAction: 'callout' }) })
  },

  // [EN] tagtap {section, item}: only the scenarios section does something. [CN] tagtap {section, item}：只有场景分组有动作。
  onTagTap(event) {
    const scenario = event.detail.section === 1 ? data.scenarios[event.detail.item] : null
    if (!scenario || scenario.status === 'todo') return
    this.last = scenario
    const address = cylSharedPageAddress(scenario.url)
    cylDemoSession.set({ address })
    cylOpenWebPage(address)
  },
})
