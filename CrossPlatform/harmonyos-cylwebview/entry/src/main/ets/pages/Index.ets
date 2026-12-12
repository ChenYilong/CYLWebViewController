import { webview } from '@kit.ArkWeb';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  CYLJSBridgeConfig, CYLJSBridgeEngine, CYLWebViewContainer, cylWebViewAddressBar, cylWebViewPageLifecycle
} from 'cyl-web-view-controller';
import {
  CYLImage, CYLIndexPath, CYLMenuDataSource, CYLMenuDelegate, CYLMenuSelectionMode, CYLMenuStyle, CYLTagBackgroundStyle,
  CYLTagListState, CYLTagListView, CYLTagLongPressActions
} from 'cyl-collection-view-classify-menu';
import { DemoModule } from '../demo/DemoModule';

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
function cylTestConfig(origins: string | undefined): CYLJSBridgeConfig {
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

/**
 * [EN] The data of the check list: one tag per check of the page's `report`; its state is the icon and the subtitle
 *      (shown on a long press).
 * [CN] 检查列表的数据：页面 `report` 中的每项检查对应一个标签；状态体现在图标与副标题（长按显示）上。
 */
class CYLCheckListSource implements CYLMenuDataSource {
  names: string[] = [];
  passed: boolean[] = [];

  numberOfSectionsInMenu(): number {
    return 1;
  }

  menuNumberOfItemsInSection(section: number): number {
    return this.names.length;
  }

  menuTitleForSection(section: number): string {
    return '';
  }

  menuTitleForItem(indexPath: CYLIndexPath): string {
    return this.names[indexPath.item];
  }

  menuSubtitleForItem = (indexPath: CYLIndexPath): string | undefined =>
  this.passed[indexPath.item] ? 'passed' : 'failed';

  menuImageForItem = (indexPath: CYLIndexPath): CYLImage | undefined =>
  this.passed[indexPath.item] ? $r('app.media.cyl_check_passed') : $r('app.media.cyl_check_failed');
}

/**
 * [EN] The demo's one screen (docs/instructions/examples.md, rules 10, 11 and 14). The address field, the error page and
 *      pull to refresh are the library's (`CYLWebViewContainer`); this page only sets the field's placeholder text and
 *      shows the page's self-check results below the web view as CollectionViewClassifyMenu's `CYLTagListView`, set up
 *      through its public API only. Back goes back in the page's history first. The page is rawfile/web/index.html, a
 *      copy of Example-Shared/web/index.html.
 * [CN] 演示应用的唯一页面（docs/instructions/examples.md 规则 10、11、14）。地址栏、错误页与下拉刷新都来自库
 *      （`CYLWebViewContainer`）；本页面只设置地址栏的占位文字，并在 WebView 下方用 CollectionViewClassifyMenu 的
 *      `CYLTagListView` 展示页面的自检结果（只通过其公开 API 配置）。返回键先在网页历史中后退。页面为
 *      rawfile/web/index.html，即 Example-Shared/web/index.html 的拷贝。
 */
@Entry
@Component
struct Index {
  @State checkListHeight: number = 0;
  private controller: webview.WebviewController = new webview.WebviewController();
  // [EN] Set by EntryAbility from the test parameters of a debug build; undefined otherwise. [CN] 由 EntryAbility 根据调试版的测试参数设置；否则为 undefined。
  private testUrl: string | undefined = AppStorage.get<string>('cylTestUrl');
  private config: CYLJSBridgeConfig = cylTestConfig(AppStorage.get<string>('cylTestOrigins'));
  // [EN] The library's address field, with the demo's placeholder text. [CN] 库提供的地址栏，加上演示应用的占位文字。
  private addressBar = cylWebViewAddressBar();
  // [EN] The library's page lifecycle (CYLDeallocBlockExecutor): the demo registers one cleanup per page, which logs. [CN] 库提供的页面生命周期（CYLDeallocBlockExecutor）：演示应用为每个页面注册一个清理动作，执行时写日志。
  private pageLifecycle = cylWebViewPageLifecycle();
  private checkSource: CYLCheckListSource = new CYLCheckListSource();
  private checkList: CYLTagListState = new CYLTagListState();

  aboutToAppear(): void {
    this.addressBar.placeholder = 'Enter an address';
    // [EN] Rule 18: CollectionViewClassifyMenu's default style with its Liquid Glass, and nothing else of the look.
    // [CN] 规则 18：CollectionViewClassifyMenu 的默认样式加上它的液态玻璃，不设置任何其他外观。
    const style = CYLMenuStyle.defaultStyle();
    style.backgroundStyle = CYLTagBackgroundStyle.liquidGlass;
    style.sectionBackgroundStyle = CYLTagBackgroundStyle.liquidGlass;
    this.checkList.style = style;
    // [EN] Content, not look: the one section has no header, so the list's title is the header of its board.
    // [CN] 属于内容而非外观：唯一的分组没有标题栏，因此列表标题就是其面板的标题。
    this.checkList.showsSectionHeaders = false;
    this.checkList.selectionMode = CYLMenuSelectionMode.none;
    this.checkList.isScrollEnabled = false;
    this.checkList.longPressAction = CYLTagLongPressActions.callout;
    this.checkList.menuDataSource = this.checkSource;
    const delegate: CYLMenuDelegate = {
      menuDidChangeContentHeight: (menu: Object, height: number): void => {
        this.checkListHeight = this.checkSource.names.length > 0 ? height : 0;
      }
    };
    this.checkList.menuDelegate = delegate;
  }

  onBackPress(): boolean {
    if (this.controller.accessBackward()) {
      this.controller.backward();
      return true;
    }
    return false;
  }

  // [EN] Rule 14: one tag per check. The probe pages of scripts/origin-test-server.js also call `report`, with values
  //      that are not check results: those are not shown.
  // [CN] 规则 14：每项检查一个标签。scripts/origin-test-server.js 的探测页面也会调用 `report`，但其值不是检查结果，这里不展示。
  private showReport(results: Record<string, Object>): void {
    const names: string[] = Object.keys(results).filter((name: string): boolean => typeof results[name] === 'boolean');
    if (names.length === 0) {
      return;
    }
    const passed: boolean[] = names.map((name: string): boolean => results[name] === true);
    this.checkSource.names = names;
    this.checkSource.passed = passed;
    this.checkList.title = 'Self-check: ' + passed.filter((value: boolean): boolean => value).length + ' of ' + names.length + ' passed';
    this.checkList.reloadMenuData();
  }

  // [EN] The check list belongs to one page. [CN] 检查列表只属于当前页面。
  private clearReport(): void {
    this.checkSource.names = [];
    this.checkSource.passed = [];
    this.checkList.title = undefined;
    this.checkList.reloadMenuData();
    this.checkListHeight = 0;
  }

  build() {
    Column() {
      CYLWebViewContainer({
        src: this.testUrl ?? $rawfile('web/index.html'),
        controller: this.controller,
        config: this.config,
        addressBar: this.addressBar,
        pageLifecycle: this.pageLifecycle,
        onEngineCreated: (engine: CYLJSBridgeEngine): void => {
          engine.moduleRegister.registerModule(new DemoModule(engine, (results: Record<string, Object>): void => {
            this.showReport(results);
          }));
          engine.bridgeReadyCallback = (ready: CYLJSBridgeEngine): void => {
            hilog.info(0x0000, 'CYLWebViewDemo', 'bridge ready');
          };
        },
        onPageBegin: (url: string): void => {
          hilog.info(0x0000, 'CYLWebViewDemo', 'page begin %{public}s', url);
          // [EN] Runs once, when this page is left: a navigation, a reload, or the end of this screen. [CN] 在离开该页面时执行一次：导航、刷新，或本页面结束。
          const index = this.pageLifecycle.currentPage.index;
          this.pageLifecycle.addPageCleanup((): void => {
            hilog.info(0x0000, 'CYLWebViewDemo', 'page cleanup %{public}d %{public}s', index, url);
          });
          this.clearReport();
        },
        onPageEnd: (url: string): void => {
          hilog.info(0x0000, 'CYLWebViewDemo', 'page end %{public}s', url);
        },
        onAddressChange: (url: string): void => {
          hilog.info(0x0000, 'CYLWebViewDemo', 'address %{public}s', url);
        },
        onPageLoadFailed: (url: string, description: string): void => {
          hilog.info(0x0000, 'CYLWebViewDemo', 'load failed %{public}s %{public}s', url, description);
        },
        onProgressChange: (progress: number): void => {
          hilog.info(0x0000, 'CYLWebViewDemo', 'progress %{public}d', progress);
        }
      })
        .layoutWeight(1)
      CYLTagListView({ tagList: this.checkList })
        .width('100%')
        .height(this.checkListHeight)
    }
    .width('100%')
    .height('100%')
  }
}
