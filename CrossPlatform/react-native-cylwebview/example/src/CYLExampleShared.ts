/**
 * [EN] The data every platform's example shares (Example-Shared, docs/Examples.md), read from the shared files themselves:
 *      Metro watches the folder (metro.config.js), so there is no second copy. The native tab bar reads the same
 *      configuration file from the app's assets (android/app/build.gradle makes Example-Shared the assets root).
 * [CN] 各平台示例共用的数据（Example-Shared，见 docs/Examples.md），直接读取共用文件本身：Metro 监视该目录（metro.config.js），
 *      没有第二份副本。原生标签栏从 App 的 assets 读取同一个配置文件（android/app/build.gradle 把 Example-Shared 作为 assets 根目录）。
 */
import type { CylTagListConfiguration } from 'cyl-collection-view-classify-menu-react-native';
import addresses from '../../../../Example-Shared/catalog/cyl_webview_addresses.json';
import catalog from '../../../../Example-Shared/catalog/cyl_webview_catalog.json';
import scenariosData from '../../../../Example-Shared/catalog/cyl_webview_scenarios.json';
import tabBar from '../../../../Example-Shared/Configurations/cyl_tabbar_configuration.json';

/** [EN] One demo of the catalog. [CN] 示例目录中的一项。 */
export type CYLExampleCatalogItem = { id: string; title: string; icon: string; subtitle: string; page: string };

/**
 * [EN] The demo catalog (Example-Shared/catalog/cyl_webview_catalog.json) without its `native` rows (`browser.tabBar`,
 *      `browser.searchBar`): they are native screens of a platform that has a native browser, React Native has none, so
 *      the rows are skipped, never opened as a web page, and a section left without rows is dropped (no empty header, no
 *      fold count). [CN] 示例目录，去掉带 `native` 的行（`browser.tabBar`、`browser.searchBar`）：它们是有原生浏览器的平台的原生页面，
 *      React Native 没有，因此跳过这些行，绝不当作网页打开；没有剩余行的分组整体去掉（不留空标题，也不影响折叠行数）。
 */
export const cylExampleCatalog: { foldRows: number; sections: { id: string; title: string; items: CYLExampleCatalogItem[] }[] } = {
  foldRows: catalog.foldRows,
  sections: catalog.sections
    .map((section) => ({
      id: section.id,
      title: section.title,
      items: section.items.filter((item): item is typeof item & { page: string } => !('native' in item) && 'page' in item),
    }))
    .filter((section) => section.items.length > 0),
};

/**
 * [EN] The address of a file of Example-Shared (the catalog's `page`, an address without a scheme): it is in the app's assets.
 * [CN] Example-Shared 中文件的地址（目录的 `page`、不带协议的地址）：它位于 App 的 assets 中。
 */
export function cylExampleAssetAddress(path: string): string {
  return 'file:///android_asset/' + path;
}

/** [EN] The shared demo page. [CN] 共用演示页面。 */
export const CYL_EXAMPLE_PAGE = cylExampleAssetAddress('web/index.html');

/**
 * [EN] The popular addresses of the Browser tab's second-level page (Example-Shared/catalog/cyl_webview_addresses.json,
 *      key `popular`), in order. An entry without a scheme is a file of Example-Shared.
 * [CN] Browser 页二级页面的热门地址（Example-Shared/catalog/cyl_webview_addresses.json 的 `popular` 键），保持顺序。
 *      不带协议的条目是 Example-Shared 中的文件。
 */
export const cylExamplePopularAddresses: string[] = addresses.popular.map((address) =>
  address.includes('://') ? address : cylExampleAssetAddress(address)
);

/**
 * [EN] The page identifiers of the tabs, in the order of the shared tab bar configuration: the index of a tab (its badge)
 *      is looked up here, not written in code.
 * [CN] 各 Tab 的页面标识，顺序与共用标签栏配置一致：Tab 的下标（用于角标）从这里查找，而不是写在代码里。
 */
export const cylExampleTabPageIdentifiers: string[] = tabBar.CYLTabBarControllerTabBarItemsAttributes.map(
  (item) => item.CYLTabBarItemPageIdentifier
);

/**
 * [EN] The route of the shared tab bar configuration in the app's assets (CYLTabBarController's resource routes).
 * [CN] 共用标签栏配置在 App assets 中的路由（CYLTabBarController 的资源路由）。
 */
export const CYL_EXAMPLE_TAB_BAR_ROUTE = 'bundle:Configurations?name=cyl_tabbar_configuration';

/** [EN] The page identifier of the plus button's page, from the shared configuration. [CN] PlusButton 页面的页面标识，取自共用配置。 */
export const cylExamplePlusButtonPageIdentifier: string = tabBar.CYLTabBarControllerPlusButton.CYLTabBarItemPageIdentifier;

/**
 * [EN] The configuration every tag list of the example starts from: CollectionViewClassifyMenu's default style with its
 *      default Liquid Glass (tags and section board) and nothing else of the look (docs/instructions/examples.md, rule 18:
 *      a wrong look is fixed in the library's core, never here). No selection; a long press shows the subtitle in a callout.
 *      TODO: the gradient page of rule 2 (its colours come from the Mac session; none is invented).
 * [CN] 示例中所有标签列表的起始配置：CollectionViewClassifyMenu 的默认样式加其默认液态玻璃（标签与分组底板），不设置其他任何外观
 *      （docs/instructions/examples.md 规则 18：外观不对应在库的核心中修复，绝不在这里修）。不可选中；长按以气泡显示副标题。
 *      TODO：规则 2 的渐变页面（颜色由 Mac 会话提供，不自行编造）。
 */
export function cylExampleTagList(sections: CylTagListConfiguration['sections']): CylTagListConfiguration {
  return {
    selectionMode: 'none',
    longPressAction: 'callout',
    style: { backgroundStyle: 'liquidGlass', sectionBackgroundStyle: 'liquidGlass' },
    sections,
  };
}

/**
 * [EN] The Test panel's data (Example-Shared/catalog/cyl_webview_scenarios.json, docs/Example-Test-Panel.md): `topRightButton`,
 *      the switches and the scenarios, read from the shared file itself like the catalog above.
 * [CN] 测试面板的数据（Example-Shared/catalog/cyl_webview_scenarios.json，见 docs/Example-Test-Panel.md）：`topRightButton`、开关与场景，
 *      与上面的目录一样直接读取共用文件。
 */
export const cylExampleTestData = scenariosData;
