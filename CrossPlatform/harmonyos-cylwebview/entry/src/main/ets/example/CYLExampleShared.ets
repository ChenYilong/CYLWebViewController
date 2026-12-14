import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';
import { CYLJSBridgeConfig } from 'cyl-web-view-controller';
import {
  CYLIndexPath, CYLMenuDataSource, CYLMenuSelectionMode, CYLMenuStyle, CYLTagBackgroundStyle, CYLTagListState,
  CYLTagLongPressActions
} from 'cyl-collection-view-classify-menu';

/** [EN] The rawfile folder of the app as an address: the files of Example-Shared are below it. [CN] 应用 rawfile 目录对应的地址：Example-Shared 的文件位于其下。 */
export const CYL_EXAMPLE_RAWFILE: string = 'resource://rawfile/';

/** [EN] The route of a pushed demo page (pages/Index); its parameter is the catalog's `page`. [CN] 推入的示例页面的路由（见 pages/Index）；参数为目录中的 `page`。 */
export const CYL_EXAMPLE_DEMO_ROUTE: string = 'demo';

/**
 * [EN] One tag of a list of the example: its title, the subtitle a long press shows and, for a catalog title, its page.
 * [CN] 示例列表中的一个标签：标题、长按显示的副标题，目录标题另有其页面。
 */
export class CYLExampleTag {
  title: string;
  subtitle?: string;
  page?: string;

  constructor(title: string, subtitle?: string, page?: string) {
    this.title = title;
    this.subtitle = subtitle;
    this.page = page;
  }
}

/** [EN] One section of a list of the example. [CN] 示例列表中的一个分组。 */
export class CYLExampleSection {
  title: string;
  tags: CYLExampleTag[];
  /** [EN] The list's own clear button in the header (the Recent section). [CN] 标题栏中列表自带的清除按钮（Recent 分组）。 */
  showsClearButton: boolean;

  constructor(title: string, tags: CYLExampleTag[], showsClearButton: boolean = false) {
    this.title = title;
    this.tags = tags;
    this.showsClearButton = showsClearButton;
  }
}

/**
 * [EN] The data source of every sectioned list of the example (CollectionViewClassifyMenu's `CYLMenuDataSource`): set
 *      `sections`, then call the list's `reloadMenuData()`.
 * [CN] 示例中所有分组列表的数据源（CollectionViewClassifyMenu 的 `CYLMenuDataSource`）：设置 `sections` 后调用列表的
 *      `reloadMenuData()`。
 */
export class CYLExampleSections implements CYLMenuDataSource {
  sections: CYLExampleSection[] = [];

  tag(indexPath: CYLIndexPath): CYLExampleTag {
    return this.sections[indexPath.section].tags[indexPath.item];
  }

  numberOfSectionsInMenu(): number {
    return this.sections.length;
  }

  menuNumberOfItemsInSection(section: number): number {
    return this.sections[section].tags.length;
  }

  menuTitleForSection(section: number): string {
    return this.sections[section].title;
  }

  menuTitleForItem(indexPath: CYLIndexPath): string {
    return this.tag(indexPath).title;
  }

  menuSubtitleForItem: (indexPath: CYLIndexPath) => string | undefined =
    (indexPath: CYLIndexPath): string | undefined => this.tag(indexPath).subtitle;

  menuShowsClearButtonForSection: (section: number) => boolean =
    (section: number): boolean => this.sections[section].showsClearButton;
}

/** [EN] The demo catalog: its sections and the rows shown before the fold. [CN] 示例目录：各分组，以及折叠前显示的行数。 */
export class CYLExampleCatalog {
  foldRows: number = 3;
  sections: CYLExampleSection[] = [];
}

// [EN] A JSON file of Example-Shared, copied into rawfile/ by entry/hvigorfile.ts. [CN] Example-Shared 中的 JSON 文件，由 entry/hvigorfile.ts 拷贝到 rawfile/。
function cylExampleSharedJSON(context: common.Context, path: string): Record<string, Object> {
  const bytes = context.resourceManager.getRawFileContentSync(path);
  return JSON.parse(util.TextDecoder.create('utf-8').decodeToString(bytes)) as Record<string, Object>;
}

/**
 * [EN] The demo catalog every platform shares (Example-Shared/catalog/cyl_webview_catalog.json). TODO: the catalog's
 *      `icon` values are SF Symbol names; no HarmonyOS library ships an image under those names, and none is drawn or
 *      downloaded for the example (docs/Examples.md), so the tags have no icon.
 * [CN] 各平台共用的示例目录（Example-Shared/catalog/cyl_webview_catalog.json）。TODO：目录中的 `icon` 是 SF Symbol 名称；
 *      鸿蒙各库没有以这些名称提供的图片，示例也不自行绘制或下载（见 docs/Examples.md），因此标签没有图标。
 */
export function cylExampleCatalog(context: common.Context): CYLExampleCatalog {
  const root = cylExampleSharedJSON(context, 'catalog/cyl_webview_catalog.json');
  const catalog = new CYLExampleCatalog();
  const foldRows = root['foldRows'];
  if (typeof foldRows === 'number') {
    catalog.foldRows = foldRows as number;
  }
  // [EN] A row with `native` (`browser.tabBar`, `browser.searchBar`) is a native screen of a platform that has a native browser;
  //      this module has none, so the row is skipped, never opened as a web page, and a section left without rows is dropped.
  // [CN] 带 `native` 的行（`browser.tabBar`、`browser.searchBar`）是有原生浏览器的平台的原生页面；本模块没有，因此跳过该行，
  //      绝不当作网页打开；没有剩余行的分组整体去掉。
  (root['sections'] as Record<string, Object>[]).forEach((section: Record<string, Object>): void => {
    const tags: CYLExampleTag[] = [];
    (section['items'] as Record<string, Object>[]).forEach((item: Record<string, Object>): void => {
      if (item['native'] === undefined) {
        tags.push(new CYLExampleTag(item['title'] as string, item['subtitle'] as string | undefined, item['page'] as string | undefined));
      }
    });
    if (tags.length > 0) {
      catalog.sections.push(new CYLExampleSection(section['title'] as string, tags));
    }
  });
  return catalog;
}

/**
 * [EN] The popular addresses every platform shares (Example-Shared/catalog/cyl_webview_addresses.json, key `popular`).
 *      An entry without a scheme is a file of Example-Shared, as the catalog's `page` is: here it is in the app's rawfile folder.
 * [CN] 各平台共用的热门地址（Example-Shared/catalog/cyl_webview_addresses.json 的 `popular` 键）。不带协议的条目是
 *      Example-Shared 中的文件（与目录的 `page` 相同）：在这里它位于应用的 rawfile 目录中。
 */
export function cylExamplePopularAddresses(context: common.Context): string[] {
  const popular = cylExampleSharedJSON(context, 'catalog/cyl_webview_addresses.json')['popular'] as string[];
  return popular.map((address: string): string => address.includes('://') ? address : CYL_EXAMPLE_RAWFILE + address);
}

/**
 * [EN] A tag list with the look every list of the example has: CollectionViewClassifyMenu's default style with its
 *      default Liquid Glass (tags and section board), nothing else changed, so what the library shows by default is what
 *      the example shows (docs/instructions/examples.md, rule 18: a wrong look is fixed in the library's core, never
 *      here). No selection; a long press shows the subtitle in a callout. The page background is the library's default:
 *      the gradient is TODO (its colours come from the Mac session, rule 2).
 * [CN] 示例中所有列表共用外观的标签列表：CollectionViewClassifyMenu 的默认样式加其默认液态玻璃（标签与分组底板），不改其他任何值，
 *      库默认显示什么示例就显示什么（docs/instructions/examples.md 规则 18：外观不对应在库的核心中修复，绝不在这里修）。
 *      不可选中；长按以气泡显示副标题。页面背景为库的默认值：渐变色为 TODO（颜色由 Mac 会话提供，规则 2）。
 */
export function cylExampleTagList(): CYLTagListState {
  const list = new CYLTagListState();
  const style = CYLMenuStyle.defaultStyle();
  style.backgroundStyle = CYLTagBackgroundStyle.liquidGlass;
  style.sectionBackgroundStyle = CYLTagBackgroundStyle.liquidGlass;
  list.style = style;
  list.selectionMode = CYLMenuSelectionMode.none;
  list.isScrollEnabled = false;
  list.longPressAction = CYLTagLongPressActions.callout;
  return list;
}

/**
 * [EN] The config for the test parameter `origins` (EntryAbility; debug builds only): a comma list such as
 *      `http://localhost:8765`. The origins become `scriptRules` (bridge script, sync calls) and the `permission`
 *      JSON of `registerJavaScriptProxy` (`proxyPermission`: who may call `window.CYLJSBridgeNative`); both are
 *      needed to limit the bridge. Without the parameter, or with `*`, the config is the default: every page.
 *      The JSON takes whole hosts only, so a wildcard origin (`https://*.example.com`) is not handled here: an origin
 *      that is not exactly scheme://host or scheme://host:port (a trailing slash, a wildcard) is left out of the JSON.
 * [CN] 测试参数 `origins`（见 EntryAbility，仅调试版）对应的配置：逗号分隔的来源，如 `http://localhost:8765`。这些来源同时成为
 *      `scriptRules`（桥接脚本、同步调用）与 `registerJavaScriptProxy` 的 `permission` JSON（`proxyPermission`：谁可以调用
 *      `window.CYLJSBridgeNative`）；限制桥需要两者。未传参数或含 `*` 时为默认配置：所有页面。
 *      该 JSON 只接受完整主机名，这里不处理通配来源（`https://*.example.com`）：不是 scheme://host 或 scheme://host:port
 *      形式的来源（带末尾斜杠、通配符）不会写入该 JSON。
 */
export function cylTestConfig(origins: string | undefined): CYLJSBridgeConfig {
  const config = new CYLJSBridgeConfig();
  if (origins === undefined || origins === '') {
    return config;
  }
  config.scriptRules = origins.split(',');
  if (config.scriptRules.includes('*')) {
    return config;
  }
  const urls: Array<Record<string, string>> = [];
  for (const origin of config.scriptRules) {
    const parts = /^([a-z]+):\/\/([^:\/]+)(?::(\d+))?$/.exec(origin);
    if (parts !== null) {
      const url: Record<string, string> = { 'scheme': parts[1], 'host': parts[2], 'port': parts[3] ?? '', 'path': '' };
      urls.push(url);
    }
  }
  const permission: Record<string, Object> = { 'urlPermissionList': urls };
  const root: Record<string, Object> = { 'javascriptProxyPermission': permission };
  config.proxyPermission = JSON.stringify(root);
  return config;
}
