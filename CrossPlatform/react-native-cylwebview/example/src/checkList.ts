import type { CylTagListConfiguration } from 'cyl-collection-view-classify-menu-react-native';

/**
 * [EN] The configuration of the tag list for the page's `report` data (docs/instructions/examples.md, rule 14): one tag
 *      per check, its state in the icon (the app's drawables `cyl_check_passed` and `cyl_check_failed`) and in the
 *      subtitle, which a long press shows; the section title has the pass count. The look is the library's default style
 *      with its default Liquid Glass (tags and section board) and nothing else (rule 18: a wrong look is fixed in the library).
 * [CN] 由页面 `report` 数据生成的标签列表配置（docs/instructions/examples.md 规则 14）：每项检查一个标签，状态体现在图标
 *      （App 的 drawable `cyl_check_passed` 与 `cyl_check_failed`）与副标题（长按显示）中；分区标题含通过数量。
 *      外观为库的默认样式加其默认液态玻璃（标签与分组底板），不设置其他任何值（规则 18：外观不对在库中修复）。
 */
export function cylCheckListConfiguration(report: Record<string, unknown>): CylTagListConfiguration {
  const names = Object.keys(report);
  const passed = names.filter((name) => report[name] === true).length;
  return {
    selectionMode: 'none',
    longPressAction: 'callout',
    style: { backgroundStyle: 'liquidGlass', sectionBackgroundStyle: 'liquidGlass' },
    sections: [
      {
        title: 'Self-check: ' + passed + ' of ' + names.length + ' passed',
        items: names.map((name) => ({
          title: name,
          subtitle: name + (report[name] === true ? ': passed' : ': failed'),
          image: report[name] === true ? 'cyl_check_passed' : 'cyl_check_failed',
        })),
      },
    ],
  };
}
