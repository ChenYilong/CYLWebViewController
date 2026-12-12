/*
 * [EN] The data of the two tag lists of the address page, as flat tags of CollectionViewClassifyMenu's cyl-tag-list
 *      (the fields of its tag-model.makeTag: identifier, title, isEnabled, isDeletable, and image, subtitle).
 *      Plain JavaScript: no wx call, no other library.
 * [CN] 地址页面两个标签列表的数据，格式为 CollectionViewClassifyMenu 的 cyl-tag-list 的扁平标签
 *      （其 tag-model.makeTag 的字段：identifier、title、isEnabled、isDeletable，以及 image、subtitle）。纯 JavaScript：不调用 wx，不依赖其他库。
 */
const CYL_CHECK_PASSED_IMAGE = '/assets/cyl_check_passed.svg'
const CYL_CHECK_FAILED_IMAGE = '/assets/cyl_check_failed.svg'

function cylTag(identifier, title, more) {
  return Object.assign({ identifier, title: String(title), isEnabled: true, isDeletable: false }, more)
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
    tags: names.map((name, index) => cylTag(index, name, {
      subtitle: report[name] ? 'passed' : 'failed',
      image: report[name] ? CYL_CHECK_PASSED_IMAGE : CYL_CHECK_FAILED_IMAGE,
    })),
  }
}

/** [EN] One tag per address of the history; the title is the address. [CN] 历史中每个地址一个标签；标题即地址。 */
function cylHistoryTags(addresses) {
  return (addresses || []).map((address, index) => cylTag(index, address))
}

module.exports = { cylReportTags, cylHistoryTags, CYL_CHECK_PASSED_IMAGE, CYL_CHECK_FAILED_IMAGE }
