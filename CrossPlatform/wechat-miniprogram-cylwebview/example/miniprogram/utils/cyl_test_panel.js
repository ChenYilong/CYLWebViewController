/*
 * [EN] The data of the Test panel (docs/Example-Test-Panel.md) for this platform, from Example-Shared/catalog/cyl_webview_scenarios.json
 *      (shared/cyl_shared.js, `scenarios`). A Mini Program page shows a page in a <web-view> and cannot script it, and the
 *      library has no switch of the hooks, cookies, host mapping, offline package or pool (they are WKWebView / Android
 *      WebView features), so: every switch is a DISABLED tag with its `notReady` reason (never hidden), and a probe has no way
 *      to be evaluated here, so it is listed as unavailable with the reason, never as passed. What a scenario does run: it
 *      opens its `url` in the page of the web-view. Plain JavaScript: no wx call.
 * [CN] 本平台“测试”面板的数据，取自 Example-Shared/catalog/cyl_webview_scenarios.json（shared/cyl_shared.js 的 `scenarios`）。
 *      小程序页面在 <web-view> 中显示网页，无法对其执行脚本；库也没有 Hook、Cookie、主机映射、离线包、复用池的开关
 *      （它们是 WKWebView / Android WebView 的功能），所以：每个开关都是带 `notReady` 原因的不可用标签（不隐藏）；探针在这里无法求值，
 *      因此显示为“不可用”并给出原因，绝不显示为通过。场景实际执行的是：在 web-view 所在页面打开其 `url`。纯 JavaScript：不调用 wx。
 */
const PLATFORM = 'miniProgram'
const PAGE_PROBE_REASON = 'a web-view page cannot be scripted from the host page: no evaluateJavaScript in a Mini Program'
const NATIVE_PROBE_REASON = 'the Mini Program has no app cookie store to read'

/** [EN] The reason a switch cannot be used here, or '' when the platform names an `api` for it. [CN] 该开关在此不可用的原因；平台给出 `api` 时返回 ''。 */
function cylToggleReason(toggle) {
  if (toggle.status === 'todo') return toggle.todo || 'TODO'
  if (toggle.api && toggle.api[PLATFORM]) return ''
  return (toggle.notReady && toggle.notReady[PLATFORM]) || 'TODO: no api named for this platform'
}

/** [EN] One tag per switch: the title, the reason as the subtitle, `enabled` false when there is a reason. [CN] 每个开关一个标签：标题、原因为副标题；有原因时 `enabled` 为 false。 */
function cylToggleItems(data) {
  return (data.toggles || []).map((toggle) => {
    const reason = cylToggleReason(toggle)
    return { title: toggle.title, subtitle: reason || toggle.subtitle, enabled: !reason }
  })
}

/** [EN] One tag per scenario; a `status: todo` scenario is disabled with its `verified` text. [CN] 每个场景一个标签；`status: todo` 的场景不可用，副标题为其 `verified` 文本。 */
function cylScenarioItems(data) {
  return (data.scenarios || []).map((scenario) => ({
    title: scenario.title,
    subtitle: scenario.status === 'todo' ? 'TODO: ' + scenario.verified : scenario.why || scenario.url,
    enabled: scenario.status !== 'todo',
  }))
}

/** [EN] One tag per probe of a scenario, every one unavailable with the reason. [CN] 场景的每个探针一个标签，全部为“不可用”并给出原因。 */
function cylProbeItems(scenario) {
  return ((scenario && scenario.probes) || []).map((probe) => ({
    title: probe.id + ': unavailable',
    subtitle: probe.where === 'native' ? NATIVE_PROBE_REASON : PAGE_PROBE_REASON,
  }))
}

module.exports = { cylToggleReason, cylToggleItems, cylScenarioItems, cylProbeItems }
