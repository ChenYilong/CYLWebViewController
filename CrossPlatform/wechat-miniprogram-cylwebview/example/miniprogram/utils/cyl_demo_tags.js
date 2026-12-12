/*
 * [EN] The data of the two tag lists of the address page, as the `configuration` of CollectionViewClassifyMenu's
 *      cyl-tag-list: one section, its items with the keys title, subtitle and image. The look is the library's default
 *      style with its default Liquid Glass (tags and section board) and nothing else (docs/instructions/examples.md,
 *      rule 18: a wrong look is fixed in the library). The two glass keys exist only in a configuration's `style`, so the
 *      lists are sectioned lists, not the flat `tags` of the same component. The History section has the library's
 *      clear button (section key `showsClearButton`, event `clearbuttontap`).
 *      Plain JavaScript: no wx call, no other library.
 * [CN] 地址页面两个标签列表的数据，格式为 CollectionViewClassifyMenu 的 cyl-tag-list 的 `configuration`：一个分组，
 *      条目含 title、subtitle、image。外观为库的默认样式加其默认液态玻璃（标签与分组底板），不设置其他任何值
 *      （docs/instructions/examples.md 规则 18：外观不对在库中修复）。这两个玻璃键只存在于 configuration 的 `style` 中，
 *      因此两个列表是分组列表，而不是同一组件的扁平 `tags`。History 分组带库的清空按钮（分组键 `showsClearButton`，事件 `clearbuttontap`）。纯 JavaScript：不调用 wx，不依赖其他库。
 */
const CYL_CHECK_PASSED_IMAGE = '/assets/cyl_check_passed.svg'
const CYL_CHECK_FAILED_IMAGE = '/assets/cyl_check_failed.svg'

/**
 * [EN] The configuration of a list with one section. `more`: keys of behaviour of the list (fold, long press);
 *      `section`: keys of behaviour of the section (`showsClearButton`). Never keys of the look.
 * [CN] 只有一个分组的列表配置。`more`：列表的行为键（折叠、长按）；`section`：分组的行为键（`showsClearButton`）。都不含外观。
 */
function cylTagListConfiguration(title, items, more, section) {
  return Object.assign({
    style: { backgroundStyle: 'liquidGlass', sectionBackgroundStyle: 'liquidGlass' },
    sections: [Object.assign({ title, items }, section)],
  }, more)
}

/**
 * [EN] Rule 14 of docs/instructions/examples.md: one tag per check of the page's `report`; the state is the image and
 *      the subtitle (shown on a long press), the title has the pass count. As on Android, only true / false values are
 *      checks; null when the report has none.
 * [CN] docs/instructions/examples.md 规则 14：页面 `report` 中每项检查一个标签；状态体现在图标与副标题（长按显示）上，标题含通过数。
 *      与 Android 相同，只有 true / false 的值才是检查项；report 中没有检查项时返回 null。
 */
function cylReportTags(report) {
  const names = Object.keys(report || {}).filter((name) => typeof report[name] === 'boolean')
  if (!names.length) return null
  return {
    title: 'Self-check: ' + names.filter((name) => report[name]).length + ' of ' + names.length + ' passed',
    tags: names.map((name) => ({
      title: name,
      subtitle: report[name] ? 'passed' : 'failed',
      image: report[name] ? CYL_CHECK_PASSED_IMAGE : CYL_CHECK_FAILED_IMAGE,
    })),
  }
}

/** [EN] One tag per address of the history; the title is the address. [CN] 历史中每个地址一个标签；标题即地址。 */
function cylHistoryTags(addresses) {
  return (addresses || []).map((address) => ({ title: String(address) }))
}

module.exports = { cylTagListConfiguration, cylReportTags, cylHistoryTags, CYL_CHECK_PASSED_IMAGE, CYL_CHECK_FAILED_IMAGE }
