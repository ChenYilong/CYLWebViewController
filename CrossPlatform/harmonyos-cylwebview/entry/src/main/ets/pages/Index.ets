import { webview } from '@kit.ArkWeb';
import { bundleManager, common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { CYLSearchComponent } from 'cyl-search-view-controller';
import {
  CYLBadge, CYLConfiguredPlusButton, CYLConfiguredTabBarItem, CYLPlusButtonPageIndex, CYLTabBarConfiguration,
  CYLTabBarConfigurationResult, CYLTabBarController
} from 'cyl-tab-bar-controller';
import { CYL_EXAMPLE_DEMO_ROUTE } from '../example/CYLExampleShared';
import {
  CYLExampleAboutPage, CYLExampleAddressPage, CYLExampleBrowserPage, CYLExampleDemoPage, CYLExampleDemosPage,
  CYLExampleEvents, CYLExampleEventsPage, CYLExampleSelfCheckPage
} from '../example/CYLExamplePages';
import { CYLExampleBack } from '../example/CYLExampleShowcaseLogic';

/**
 * [EN] The demo (docs/Examples.md; docs/instructions/examples.md, rules 1 to 4): a CYLTabBarController built from
 *      Example-Shared/Configurations/cyl_tabbar_configuration.json (the tabs Browser, Demos, Events, About and the plus
 *      button with its Self-check page). The HarmonyOS library reads the file (`CYLTabBarConfiguration.configurationWithRawFile`,
 *      `resultWithConfiguration`) and draws the bar (`CYLTabBarController`); the pages are found here by the page
 *      identifiers of the file, each in its own navigation stack, as in CYLSearchViewController's HarmonyOS example.
 *      They are in example/CYLExamplePages.ets and use the public API of the libraries only.
 *      The file names nine images (`tab_browser` and the like): Example-Shared/images has them, entry/hvigorfile.ts
 *      copies their SVG files into rawfile/images on every build, and the library's image resolver
 *      (`CYLTabBarConfiguration.imageResolver`) is set here to read them by name.
 *      The second-level page of the Browser tab (`CYLExampleAddressPage`) is drawn over the whole screen, tab bar included.
 * [CN] 演示应用（docs/Examples.md；docs/instructions/examples.md 规则 1 至 4）：由
 *      Example-Shared/Configurations/cyl_tabbar_configuration.json 创建的 CYLTabBarController（Browser、Demos、Events、About 四个 Tab，
 *      以及带 Self-check 页面的 PlusButton）。鸿蒙库读取该文件（`CYLTabBarConfiguration.configurationWithRawFile`、
 *      `resultWithConfiguration`）并绘制 TabBar（`CYLTabBarController`）；各页面在此按文件中的页面标识查找，每个页面有自己的导航栈，
 *      与 CYLSearchViewController 的鸿蒙示例相同。页面都在 example/CYLExamplePages.ets 中，且只使用各库的公开 API。
 *      该文件指定了九张图片（`tab_browser` 等）：它们在 Example-Shared/images 中，entry/hvigorfile.ts 每次构建时把其 SVG 文件
 *      拷贝到 rawfile/images，这里把库的图片解析器（`CYLTabBarConfiguration.imageResolver`）设为按名称读取这些文件。
 *      Browser 页的二级页面（`CYLExampleAddressPage`）覆盖整个屏幕绘制，包括 TabBar。
 */
@Entry
@Component
struct Index {
  @State selectedIndex: number = 0;
  @State private items: CYLConfiguredTabBarItem[] = [];
  @State private plusButton: CYLConfiguredPlusButton | undefined = undefined;
  @State private errorText: string = '';
  private result: CYLTabBarConfigurationResult | undefined = undefined;
  private badges: CYLBadge[] = [];
  private stacks: Record<string, NavPathStack> = {};
  private browserController: webview.WebviewController = new webview.WebviewController();
  private browserBack: CYLExampleBack = new CYLExampleBack();
  private addressPage: CYLExampleAddressPage = new CYLExampleAddressPage();
  private events: CYLExampleEvents = new CYLExampleEvents();

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    this.addressPage.configure(context);
    try {
      // [EN] Copied from Example-Shared by entry/hvigorfile.ts: the shared file itself. [CN] 由 entry/hvigorfile.ts 从 Example-Shared 拷贝：即共用文件本身。
      const configuration = CYLTabBarConfiguration.configurationWithRawFile(context, 'Configurations/cyl_tabbar_configuration.json');
      // [EN] The library's route for a named image: the names of the file are the shared images in rawfile/images.
      // [CN] 库为按名称取图片提供的途径：文件中的名称即 rawfile/images 中的共用图片。
      CYLTabBarConfiguration.imageResolver = (name: string): ResourceStr => $rawfile('images/' + name + '.svg');
      const version = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT).versionName;
      const result = CYLTabBarConfiguration.resultWithConfiguration(configuration, version, false);
      this.result = result;
      // [EN] The badge of the Events tab is the one the Events page counts with. [CN] Events 页计数所用的角标就是该 Tab 的角标。
      this.badges = result.items.map((item: CYLConfiguredTabBarItem): CYLBadge =>
        item.pageIdentifier === 'events' ? this.events.badge : new CYLBadge());
      this.plusButton = result.plusButton;
      this.items = result.items;
    } catch (error) {
      this.errorText = (error as Error).message;
      hilog.error(0x0000, 'CYLWebViewDemo', 'tab bar configuration: %{public}s', this.errorText);
    }
    // [EN] The test parameter `tab` of a debug build (EntryAbility) selects a tab, for screenshots. [CN] 调试版的测试参数 `tab`（见 EntryAbility）用于截图时选中某个 Tab。
    const tab = AppStorage.get<number>('cylTestTab');
    if (tab !== undefined && tab >= 0 && tab < this.items.length) {
      this.selectedIndex = tab;
    }
  }

  // [EN] The page identifier (CYLTabBarItemPageIdentifier) of a tab, or of the plus button. [CN] 某个 Tab 或 PlusButton 的页面标识（CYLTabBarItemPageIdentifier）。
  private pageIdentifier(index: number, identifier: string): string {
    if (index === CYLPlusButtonPageIndex) {
      return this.plusButton?.pageIdentifier ?? identifier;
    }
    return this.items[index]?.pageIdentifier ?? identifier;
  }

  private stack(pageIdentifier: string): NavPathStack {
    if (this.stacks[pageIdentifier] === undefined) {
      this.stacks[pageIdentifier] = new NavPathStack();
    }
    return this.stacks[pageIdentifier];
  }

  // [EN] The pages, by the page identifiers of the configuration file. [CN] 各页面，按配置文件中的页面标识查找。
  @Builder
  rootPage(pageIdentifier: string) {
    if (pageIdentifier === 'browser') {
      CYLExampleBrowserPage({ controller: this.browserController, addressPage: this.addressPage, back: this.browserBack })
    } else if (pageIdentifier === 'demos') {
      CYLExampleDemosPage({ stack: this.stack(pageIdentifier) })
    } else if (pageIdentifier === 'events') {
      CYLExampleEventsPage({ events: this.events })
    } else if (pageIdentifier === 'about') {
      CYLExampleAboutPage({ stack: this.stack(pageIdentifier) })
    } else if (pageIdentifier === 'selfcheck') {
      CYLExampleSelfCheckPage()
    }
  }

  @Builder
  route(name: string, param: Object) {
    if (name === CYL_EXAMPLE_DEMO_ROUTE) {
      CYLExampleDemoPage({ page: param as string })
    }
  }

  @Builder
  page(index: number, identifier: string) {
    Navigation(this.stack(this.pageIdentifier(index, identifier))) {
      this.rootPage(this.pageIdentifier(index, identifier))
    }
    .hideTitleBar(true)
    .hideToolBar(true)
    .mode(NavigationMode.Stack)
    .navDestination(this.route)
  }

  build() {
    Stack() {
      if (this.items.length > 0) {
        // [EN] Rule 18: nothing of the bar's look is set here; the shared file sets no colour either.
        // [CN] 规则 18：这里不设置 TabBar 的任何外观；共用文件也没有设置颜色。
        CYLTabBarController({
          tabBarItemsAttributes: this.items,
          plusButton: this.plusButton,
          selectedIndex: $selectedIndex,
          badges: this.badges,
          titlePositionAdjustment: this.result?.titlePositionAdjustment ?? { horizontal: 0, vertical: 0 },
          didSelect: (index: number, identifier: string): void => {
            // [EN] Opening the Events tab marks its events read. [CN] 打开 Events 页即把其事件标为已读。
            if (this.pageIdentifier(index, identifier) === 'events') {
              this.events.markRead();
            }
          },
          pageBuilder: (index: number, identifier: string) => {
            this.page(index, identifier)
          }
        })
      } else {
        Text(this.errorText)
      }
      // [EN] The second-level page of the Browser tab: nothing while it is closed. [CN] Browser 页的二级页面：关闭时不绘制任何内容。
      CYLSearchComponent({ searchView: this.addressPage.searchView })
    }
    .width('100%')
    .height('100%')
  }

  // [EN] Back closes the address page, then pops the tab's pushed page, then goes back in the Browser tab's history.
  // [CN] 返回键依次：关闭地址页、弹出当前 Tab 推入的页面、在 Browser 页的网页历史中后退。
  onBackPress(): boolean {
    if (this.addressPage.searchView.isSearchOpen) {
      this.addressPage.searchView.closeSearch(true);
      return true;
    }
    const pageIdentifier = this.pageIdentifier(this.selectedIndex, '');
    const stack = this.stacks[pageIdentifier];
    if (stack !== undefined && stack.size() > 0) {
      stack.pop();
      return true;
    }
    if (pageIdentifier === 'browser' && this.browserBack.close()) {
      return true;
    }
    if (pageIdentifier === 'browser' && this.browserController.accessBackward()) {
      this.browserController.backward();
      return true;
    }
    return false;
  }
}
