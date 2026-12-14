/*
 * [EN] The data of the tag lists of the example's pages, as the `configuration` of CollectionViewClassifyMenu's
 *      cyl-tag-list: sections, their items with the keys title, subtitle and image. The look is the library's default
 *      style with its default Liquid Glass (tags and section board) and nothing else (docs/instructions/examples.md,
 *      rule 18: a wrong look is fixed in the library). The two glass keys exist only in a configuration's `style`, so the
 *      lists are sectioned lists, not the flat `tags` of the same component. The History section has the library's
 *      clear button (section key `showsClearButton`, event `clearbuttontap`).
 *      TODO: the gradient page of rule 2 (its colours come from the Mac session; none is invented) and the catalog's icons
 *      (SF Symbol names; no library ships an image under those names, docs/Examples.md).
 *      Plain JavaScript: no wx call, no other library.
 * [CN] 示例各页面标签列表的数据，格式为 CollectionViewClassifyMenu 的 cyl-tag-list 的 `configuration`：一个分组，
 *      条目含 title、subtitle、image。外观为库的默认样式加其默认液态玻璃（标签与分组底板），不设置其他任何值
 *      （docs/instructions/examples.md 规则 18：外观不对在库中修复）。这两个玻璃键只存在于 configuration 的 `style` 中，
 *      因此两个列表是分组列表，而不是同一组件的扁平 `tags`。History 分组带库的清空按钮（分组键 `showsClearButton`，事件 `clearbuttontap`）。
 *      TODO：规则 2 的渐变页面（颜色由 Mac 会话提供，不自行设定）与目录图标（SF Symbol 名称；没有库提供这些名称的图片，见 docs/Examples.md）。纯 JavaScript：不调用 wx，不依赖其他库。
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
 * [EN] The configuration of a list with several sections ({title, items} and keys of behaviour); a section without
 *      items is left out, and no section at all gives null (the page then shows no list). `more`: keys of behaviour of the list.
 * [CN] 含多个分组（{title, items} 及行为键）的列表配置；没有条目的分组被省略，一个分组都没有时返回 null（页面此时不显示列表）。`more`：列表的行为键。
 */
function cylTagListSections(sections, more) {
  const shown = sections.filter((section) => section.items && section.items.length)
  if (!shown.length) return null
  return Object.assign({
    style: { backgroundStyle: 'liquidGlass', sectionBackgroundStyle: 'liquidGlass' },
    sections: shown,
  }, more)
}

/**
 * [EN] Rule 2: the shared catalog as sections of tags. A tag keeps its subtitle (shown on a long press) and its page.
 *      The catalog's icons are not passed on (TODO above). Rows with `native` are skipped, and a section left empty is dropped.
 * [CN] 规则 2：把共用目录变为标签分组。标签保留副标题（长按显示）与页面。目录的图标未传入（见上方 TODO）。带 `native` 的行被跳过，空分组被去掉。
 */
function cylCatalogSections(catalog) {
  return ((catalog && catalog.sections) || []).map((section) => ({
    title: section.title,
    // [EN] A row with `native` (`browser.tabBar`, `browser.searchBar`) is a native screen of a platform that has a native browser;
    //      a Mini Program has none, so the row is skipped, never opened as a web page. [CN] 带 `native` 的行（`browser.tabBar`、
    //      `browser.searchBar`）是有原生浏览器的平台的原生页面；小程序没有，因此跳过该行，绝不当作网页打开。
    items: (section.items || []).filter((item) => !item.native).map((item) => ({ title: item.title, subtitle: item.subtitle, page: item.page })),
  })).filter((section) => section.items.length > 0)
}

/**
 * [EN] The About tab's search: every tag of the catalog whose title contains the text, any case (Android: CYLExampleAboutFragment).
 * [CN] About 页的搜索：目录中标题包含该文本（不区分大小写）的全部标签（Android：CYLExampleAboutFragment）。
 */
function cylCatalogMatches(catalog, text) {
  const query = String(text || '').trim().toLowerCase()
  const tags = cylCatalogSections(catalog).reduce((all, section) => all.concat(section.items), [])
  return query ? tags.filter((tag) => String(tag.title).toLowerCase().includes(query)) : tags
}

/** [EN] One tag per event the cyl-web-view reported, in order; the detail is the subtitle. [CN] cyl-web-view 报告的每个事件一个标签，按顺序；detail 为副标题。 */
function cylEventTags(events) {
  return (events || []).map((event, index) => ({ title: (index + 1) + ' ' + event.name, subtitle: event.detail || event.name }))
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

module.exports = { cylTagListConfiguration, cylTagListSections, cylCatalogSections, cylCatalogMatches, cylEventTags, cylReportTags, CYL_CHECK_PASSED_IMAGE, CYL_CHECK_FAILED_IMAGE }
