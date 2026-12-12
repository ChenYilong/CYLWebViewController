import { webview } from '@kit.ArkWeb';
import { bundleManager, common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  CYLJSBridgeConfig, CYLJSBridgeEngine, CYLWebViewContainer, cylWebViewAddressBar, cylWebViewPageLifecycle
} from 'cyl-web-view-controller';
import {
  CYLSearchBarPreset, CYLSearchBarView, CYLSearchBarViewDelegate, CYLSearchNavigationTitleBar, CYLSearchResources,
  CYLSearchSuggestionCache, CYLSearchView, CYLSearchViewDelegate
} from 'cyl-search-view-controller';
import {
  CYLIndexPath, CYLMenuDelegate, CYLMenuFoldControl, CYLMenuFoldControlContent, CYLMenuFoldControlPosition, CYLTag,
  CYLTagListState, CYLTagListView
} from 'cyl-collection-view-classify-menu';
import { CYLBadge } from 'cyl-tab-bar-controller';
import { DemoModule } from '../demo/DemoModule';
import {
  CYL_EXAMPLE_DEMO_ROUTE, CYL_EXAMPLE_RAWFILE, CYLExampleSection, CYLExampleSections, CYLExampleTag, cylExampleCatalog,
  cylExamplePopularAddresses, cylExampleTagList, cylTestConfig
} from './CYLExampleShared';

// [EN] The launch view of the address page: a builder that takes the search view (`CYLSearchView.launchView`), so the
//      list it draws is the one of the page that is shown.
// [CN] 地址页的 launch view：以搜索视图为参数的 builder（`CYLSearchView.launchView`），因此它绘制的是当前所显示地址页的列表。
@Builder
function cylExampleAddressLaunchView(searchView: CYLSearchView) {
  CYLTagListView({ tagList: CYLExampleAddressPage.shown?.list })
    .width('100%')
    .height('100%')
}

/**
 * [EN] The second-level page of the Browser tab (docs/instructions/examples.md, rule 4): CYLSearchViewController's own
 *      search page (`CYLSearchView`, drawn by `CYLSearchComponent` over the whole screen in pages/Index). Its field has
 *      the URL keyboard and Go; its history is the library's suggestion cache (a database, kept between launches),
 *      which records every submitted text. While the field is empty the page shows this example's `launchView`: one tag
 *      list (rules 16 and 18) with the sections Recent (the cache, newest first, with the list's clear button) and
 *      Popular (the shared file). A tap on a tag submits it through the page, so it is recorded like a typed address; Go
 *      submits what was typed; Cancel, the back arrow and Back close the page and load nothing. While the person types,
 *      the library lists the matching recent and popular addresses itself.
 *      Limits of the library, not worked around: the launch view is hidden while the field has text, so the page opens
 *      with an empty field, not with the current address selected; the cache records the text as typed, before the
 *      scheme is completed; the HarmonyOS library has no `applyURLFieldInput()`, so the keyboard and the enter key are
 *      set one by one, as the core's own field does (docs/Examples.md).
 * [CN] Browser 页的二级页面（docs/instructions/examples.md 规则 4）：CYLSearchViewController 自带的搜索页（`CYLSearchView`，
 *      由 pages/Index 中的 `CYLSearchComponent` 覆盖整个屏幕绘制）。输入框使用 URL 键盘与“前往”；历史记录使用库的建议缓存
 *      （数据库，重启后仍在），每次提交的文本都会被记录。输入框为空时，页面显示本示例的 `launchView`：一个标签列表
 *      （规则 16 与 18），含 Recent（缓存，最新在前，带列表自带的清除按钮）与 Popular（共用文件）两个分组。点击标签会通过该页面提交，
 *      因此与输入的地址一样被记录；“前往”提交输入的内容；取消、返回箭头与返回键关闭页面且不加载任何内容。输入过程中，
 *      匹配的最近与热门地址由库自行列出。
 *      库的限制（未在示例中绕过）：输入框有文字时 launch view 会隐藏，因此页面打开时输入框为空，而不是选中当前地址；
 *      缓存记录的是输入的原文，即补全协议之前的文本；鸿蒙库没有 `applyURLFieldInput()`，因此键盘与回车键逐项设置，
 *      与核心自带的地址栏相同（见 docs/Examples.md）。
 */
export class CYLExampleAddressPage {
  /** [EN] The page that is shown, for the launch view's builder. [CN] 当前显示的页面，供 launch view 的 builder 使用。 */
  static shown: CYLExampleAddressPage | undefined = undefined;
  readonly searchView: CYLSearchView = new CYLSearchView();
  readonly list: CYLTagListState = cylExampleTagList();
  private source: CYLExampleSections = new CYLExampleSections();
  private popular: string[] = [];
  private addressChosen: (text: string) => void = (text: string): void => {};
  private closed: () => void = (): void => {};

  /** [EN] Reads the shared popular addresses and sets the page up; once, before the first `show`. [CN] 读取共用的热门地址并配置页面；在首次 `show` 之前调用一次。 */
  configure(context: common.Context): void {
    this.popular = cylExamplePopularAddresses(context);
    const bar = this.searchView.searchBarView;
    bar.keyboardType = InputType.URL;
    bar.returnKeyType = EnterKeyType.Go;
    bar.placeholder = 'Enter an address';
    this.searchView.suggestionCacheName = 'CYLWebViewExampleAddresses';
    this.searchView.suggestions = this.popular;
    this.searchView.submitsOnSuggestionSelection = true;
    // [EN] The next visit starts with an empty field, so with the two sections. [CN] 下次进入时输入框为空，因而显示两个分组。
    this.searchView.clearsQueryOnClose = true;
    this.searchView.launchView = wrapBuilder(cylExampleAddressLaunchView);
    const delegate: CYLSearchViewDelegate = {
      // [EN] Go, or a tag: the page has recorded the text; false lets it close. [CN] “前往”或点击标签：页面已记录该文本；返回 false 让页面关闭。
      searchViewDidSubmitText: (searchView: CYLSearchView, text: string): boolean => {
        this.addressChosen(text.trim());
        return false;
      },
      searchViewDidClose: (searchView: CYLSearchView): void => {
        this.closed();
      }
    };
    this.searchView.delegate = delegate;
    // [EN] The list is the page under the field: it scrolls by itself. [CN] 列表即输入框下方的页面：自行滚动。
    this.list.isScrollEnabled = true;
    this.list.menuDataSource = this.source;
    const listDelegate: CYLMenuDelegate = {
      menuDidSelectItem: (menu: Object, indexPath: CYLIndexPath): void => {
        this.searchView.setQuery(this.source.tag(indexPath).title, true);
      },
      menuDidTapClearButtonInSection: (menu: Object, section: number): void => {
        this.searchView.clearSuggestionCache();
        this.reloadSections();
      }
    };
    this.list.menuDelegate = listDelegate;
    // [EN] The history changed (a submitted address, a clear, the stored addresses read at the start). [CN] 历史记录发生变化（提交地址、清除、启动时读出已保存的地址）。
    CYLSearchResources.observeHistory((): CYLSearchSuggestionCache | undefined => this.searchView.suggestionCache, (): void => {
      this.reloadSections();
    });
  }

  /**
   * [EN] Opens the page. `addressChosen` gets the submitted text, then the page closes; `closed` is called after it closed.
   * [CN] 打开页面。`addressChosen` 接收提交的文本，随后页面关闭；页面关闭后调用 `closed`。
   */
  show(addressChosen: (text: string) => void, closed: () => void): void {
    this.addressChosen = addressChosen;
    this.closed = closed;
    CYLExampleAddressPage.shown = this;
    this.reloadSections();
    this.searchView.showSearch(true);
  }

  private reloadSections(): void {
    const recent: string[] = this.searchView.suggestionCache?.cachedQueries() ?? [];
    const tags = (addresses: string[]): CYLExampleTag[] => addresses.map((address: string): CYLExampleTag => new CYLExampleTag(address));
    this.source.sections = [new CYLExampleSection('Recent', tags(recent), true), new CYLExampleSection('Popular', tags(this.popular))]
      .filter((section: CYLExampleSection): boolean => section.tags.length > 0);
    this.list.reloadMenuData();
  }
}

/**
 * [EN] The Browser tab (docs/Examples.md): the core's container, with its address field. On a debug build the test
 *      parameters `url` and `origins` (EntryAbility) choose the first page and the origins that get the bridge.
 *      Rule 4: a tap on the field does not edit it in place; the field is a first-level bar of CYLSearchViewController
 *      (`pushesOnTap`, `onFirstLevelTap`) that opens the second-level page (`CYLExampleAddressPage`), and the address
 *      chosen or typed there is loaded here by the core's own Go handling (`setText(text, true)`).
 * [CN] Browser 页（docs/Examples.md）：核心的容器及其地址栏。调试版中，测试参数 `url` 与 `origins`（见 EntryAbility）决定首个页面
 *      与可以使用桥的来源。规则 4：点击地址栏不再原地编辑；地址栏是 CYLSearchViewController 的一级搜索栏（`pushesOnTap`、
 *      `onFirstLevelTap`），点击后打开二级页面（`CYLExampleAddressPage`）；在那里选择或输入的地址由核心自身的“前往”逻辑
 *      在此加载（`setText(text, true)`）。
 */
@Component
export struct CYLExampleBrowserPage {
  controller: webview.WebviewController = new webview.WebviewController();
  addressPage: CYLExampleAddressPage = new CYLExampleAddressPage();
  // [EN] Set by EntryAbility from the test parameters of a debug build; undefined otherwise. [CN] 由 EntryAbility 根据调试版的测试参数设置；否则为 undefined。
  private testUrl: string | undefined = AppStorage.get<string>('cylTestUrl');
  private config: CYLJSBridgeConfig = cylTestConfig(AppStorage.get<string>('cylTestOrigins'));
  // [EN] The library's address field, with the demo's placeholder text. [CN] 库提供的地址栏，加上演示应用的占位文字。
  private addressBar: CYLSearchBarView = cylWebViewAddressBar();
  // [EN] The library's page lifecycle (CYLDeallocBlockExecutor): the demo registers one cleanup per page, which logs. [CN] 库提供的页面生命周期（CYLDeallocBlockExecutor）：演示应用为每个页面注册一个清理动作，执行时写日志。
  private pageLifecycle = cylWebViewPageLifecycle();

  aboutToAppear(): void {
    this.addressBar.placeholder = 'Enter an address';
    this.addressBar.pushesOnTap = true;
    this.addressBar.onFirstLevelTap = (): void => {
      this.addressPage.show((text: string): void => {
        // [EN] The same path as Go in the field: scheme completion, the field's text, the load. [CN] 与在地址栏中按“前往”相同的路径：补全协议、更新地址栏文本、加载。
        this.addressBar.setText(text, true);
      }, (): void => {
        // [EN] A first-level bar takes the next tap only when its back button is out again; in a navigation bar the
        //      title bar does this from the stack, here the page closed without one.
        // [CN] 一级搜索栏只有在返回按钮收回之后才响应下一次点击；在导航栏中由标题栏根据导航栈完成，这里的页面关闭时没有导航栈。
        this.addressBar.hideBackButton(false);
      });
    };
  }

  build() {
    CYLWebViewContainer({
      src: this.testUrl ?? $rawfile('web/index.html'),
      controller: this.controller,
      config: this.config,
      addressBar: this.addressBar,
      pageLifecycle: this.pageLifecycle,
      onEngineCreated: (engine: CYLJSBridgeEngine): void => {
        engine.moduleRegister.registerModule(new DemoModule(engine));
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
  }
}

/**
 * [EN] The Demos tab (rule 2): Example-Shared/catalog/cyl_webview_catalog.json as a tag list, one section per catalog
 *      section, folded after `foldRows` rows behind the tail control. A long press shows the subtitle; a tap pushes the
 *      item's page (`CYLExampleDemoPage`) on the tab's navigation stack. The list is the page: it fills the tab and
 *      scrolls by itself, so its background is the page's background.
 * [CN] Demos 页（规则 2）：把 Example-Shared/catalog/cyl_webview_catalog.json 展示为标签列表，目录的每个分组对应一个 section，
 *      超过 `foldRows` 行后折叠，末尾为展开控件。长按显示副标题；点击把该项的页面（`CYLExampleDemoPage`）推入本 Tab 的导航栈。
 *      列表即页面：铺满整个标签页并自行滚动，列表的背景就是页面的背景。
 */
@Component
export struct CYLExampleDemosPage {
  stack: NavPathStack = new NavPathStack();
  private list: CYLTagListState = cylExampleTagList();
  private source: CYLExampleSections = new CYLExampleSections();

  aboutToAppear(): void {
    const catalog = cylExampleCatalog(this.getUIContext().getHostContext() as common.Context);
    this.source.sections = catalog.sections;
    this.list.foldControl = new CYLMenuFoldControl(CYLMenuFoldControlPosition.tail, CYLMenuFoldControlContent.icon);
    this.list.defaultVisibleRows = catalog.foldRows;
    this.list.isScrollEnabled = true;
    this.list.menuDataSource = this.source;
    const delegate: CYLMenuDelegate = {
      menuDidSelectItem: (menu: Object, indexPath: CYLIndexPath): void => {
        this.stack.pushPath({ name: CYL_EXAMPLE_DEMO_ROUTE, param: this.source.tag(indexPath).page });
      }
    };
    this.list.menuDelegate = delegate;
    this.list.reloadMenuData();
  }

  build() {
    CYLTagListView({ tagList: this.list })
      .width('100%')
      .height('100%')
  }
}

/**
 * [EN] One demo of the catalog, pushed from the Demos or the About tab: the core's container with the demo module. The
 *      shared page does not read `location.hash`, so `index.html#<id>` runs every check, not one demo (the page stays
 *      unchanged, rule 7).
 * [CN] 示例目录中的单个示例，从 Demos 页或 About 页推入：核心的容器加上演示模块。共用页面不读取 `location.hash`，
 *      因此 `index.html#<id>` 会执行全部检查而不是单个示例（页面保持不变，规则 7）。
 */
@Component
export struct CYLExampleDemoPage {
  page: string = '';

  build() {
    NavDestination() {
      CYLWebViewContainer({
        src: CYL_EXAMPLE_RAWFILE + this.page,
        onEngineCreated: (engine: CYLJSBridgeEngine): void => {
          engine.moduleRegister.registerModule(new DemoModule(engine));
        }
      })
    }
    .hideTitleBar(true)
  }
}

/**
 * [EN] What the Events page and the tab bar share: the tab's badge (CYLTabBarController's `CYLBadge`) and the count of
 *      the events dispatched since the tab was last opened. Opening the tab marks them read and clears the badge.
 * [CN] Events 页与 TabBar 共用的内容：该 Tab 的角标（CYLTabBarController 的 `CYLBadge`），以及自上次打开该 Tab 以来派发的事件数。
 *      打开该 Tab 即视为已读并清除角标。
 */
export class CYLExampleEvents {
  badge: CYLBadge = new CYLBadge();
  dispatched: number = 0;
  private unread: number = 0;

  eventDispatched(): void {
    this.dispatched += 1;
    this.unread += 1;
    this.badge.showBadgeValue(this.unread.toString());
  }

  markRead(): void {
    this.unread = 0;
    this.badge.clearBadge();
  }
}

/**
 * [EN] The Events tab: a tag list above the shared page. The tag of the section Dispatch dispatches `demoEvent` from
 *      native (`engine.dispatchEvent`) when it is tapped; the section Page events lists what the core reported for the
 *      page that is shown (page begin, address, bridge ready, page end, each dispatched event), one tag each, with the
 *      detail in the subtitle (long press). The shared page below writes what its `on()` listener got into its log, and
 *      the tab's badge counts the events dispatched since the tab was last opened (`CYLExampleEvents`). Reading of
 *      "Events" (this session's, 2026-12-13): the Android page has a platform button for the dispatch; here it is a
 *      tag (rule 16), and the events are listed as tags.
 * [CN] Events 页：共用页面上方是一个标签列表。点击 Dispatch 分组的标签即从原生派发 `demoEvent`（`engine.dispatchEvent`）；
 *      Page events 分组列出核心为当前页面上报的内容（页面开始、地址、桥就绪、页面结束、每次派发的事件），每项一个标签，
 *      详情在副标题中（长按显示）。下方的共用页面把 `on()` 监听到的内容写入其日志，Tab 的角标显示自上次打开该 Tab 以来派发的
 *      事件数（`CYLExampleEvents`）。对 “Events” 的理解（本会话，2026-12-13）：Android 页面用平台按钮派发；这里改为标签
 *      （规则 16），事件也以标签列出。
 */
@Component
export struct CYLExampleEventsPage {
  events: CYLExampleEvents = new CYLExampleEvents();
  @State listHeight: number = 0;
  private list: CYLTagListState = cylExampleTagList();
  private source: CYLExampleSections = new CYLExampleSections();
  private log: CYLExampleTag[] = [];
  private engine: CYLJSBridgeEngine | undefined = undefined;

  aboutToAppear(): void {
    // [EN] The list scrolls inside its share of the page (build()). [CN] 列表在其占据的区域内滚动（见 build()）。
    this.list.isScrollEnabled = true;
    this.list.menuDataSource = this.source;
    const delegate: CYLMenuDelegate = {
      menuDidSelectItem: (menu: Object, indexPath: CYLIndexPath): void => {
        if (indexPath.section === 0) {
          this.dispatch();
        }
      },
      menuDidChangeContentHeight: (menu: Object, height: number): void => {
        this.listHeight = height;
      }
    };
    this.list.menuDelegate = delegate;
    this.showEvents();
  }

  private dispatch(): void {
    const data: Record<string, Object> = { 'from': 'native', 'count': this.events.dispatched + 1 };
    this.engine?.dispatchEvent('demoEvent', data);
    this.eventDispatched(JSON.stringify(data));
  }

  private eventDispatched(detail: string): void {
    this.events.eventDispatched();
    this.addEvent('demoEvent ' + this.events.dispatched, detail);
  }

  private addEvent(title: string, detail: string): void {
    this.log.push(new CYLExampleTag(title, detail));
    this.showEvents();
  }

  private showEvents(): void {
    const sections: CYLExampleSection[] = [new CYLExampleSection('Dispatch',
      [new CYLExampleTag('dispatchEvent("demoEvent")', 'Tap: native dispatches demoEvent to the page below')])];
    if (this.log.length > 0) {
      sections.push(new CYLExampleSection('Page events', this.log));
    }
    this.source.sections = sections;
    this.list.reloadMenuData();
  }

  build() {
    Column() {
      // [EN] Layout only: the list is as tall as its content, up to 40% of the page; the web page has the rest.
      // [CN] 仅为布局：列表高度随内容而定，最多占页面的 40%；其余留给网页。
      CYLTagListView({ tagList: this.list })
        .width('100%')
        .height(this.listHeight)
        .constraintSize({ maxHeight: '40%' })
      CYLWebViewContainer({
        src: $rawfile('web/index.html'),
        // [EN] No address field on this page. [CN] 本页不显示地址栏。
        addressBar: null,
        onEngineCreated: (engine: CYLJSBridgeEngine): void => {
          this.engine = engine;
          // [EN] The page asks for one event when it loads; its report is the Self-check page's business, not logged here.
          // [CN] 页面加载时会请求一次事件；其自检报告由 Self-check 页负责，这里不写日志。
          engine.moduleRegister.registerModule(new DemoModule(engine, (results: Record<string, Object>): void => {}, false, (): void => {
            this.eventDispatched('asked for by the page (demo.sendEvent)');
          }));
          engine.bridgeReadyCallback = (ready: CYLJSBridgeEngine): void => {
            this.addEvent('bridge ready', 'bridgeReadyCallback');
          };
        },
        onPageBegin: (url: string): void => {
          // [EN] The list belongs to one page. [CN] 列表只属于当前页面。
          this.log = [];
          this.addEvent('page begin', url);
        },
        onPageEnd: (url: string): void => {
          this.addEvent('page end', url);
        },
        onAddressChange: (url: string): void => {
          this.addEvent('address', url);
        },
        onPageLoadFailed: (url: string, description: string): void => {
          this.addEvent('load failed', url + ' ' + description);
        }
      })
        .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }
}

/**
 * [EN] The Self-check page, behind the plus button: the shared page runs every check, and its `report` data is shown
 *      below it as a tag list (rule 14): one tag per check, its state in the icon and the subtitle, the pass count in
 *      the title.
 * [CN] Self-check 页（PlusButton 的页面）：共用页面执行全部检查，其 `report` 数据在下方以标签列表展示（规则 14）：
 *      每项检查一个标签，状态体现在图标与副标题上，标题为通过数量。
 */
@Component
export struct CYLExampleSelfCheckPage {
  @State checkListHeight: number = 0;
  private checkList: CYLTagListState = cylExampleTagList();

  aboutToAppear(): void {
    const delegate: CYLMenuDelegate = {
      menuDidChangeContentHeight: (menu: Object, height: number): void => {
        this.checkListHeight = this.checkList.tags.length > 0 ? height : 0;
      }
    };
    this.checkList.menuDelegate = delegate;
  }

  // [EN] Rule 14: one tag per check; its state is the icon and the subtitle (shown on a long press). The list is filled as
  //      in the Android example: the title and `replaceTags`, so the title is the header of the board. Values that are
  //      not check results are not shown.
  // [CN] 规则 14：每项检查一个标签；状态体现在图标与副标题（长按显示）上。与 Android 示例相同，用标题加 `replaceTags` 填充列表，
  //      因此列表标题就是面板的标题。不是检查结果的值不展示。
  private showReport(results: Record<string, Object>): void {
    const names: string[] = Object.keys(results).filter((name: string): boolean => typeof results[name] === 'boolean');
    if (names.length === 0) {
      return;
    }
    const passedCount: number = names.filter((name: string): boolean => results[name] === true).length;
    this.checkList.title = 'Self-check: ' + passedCount + ' of ' + names.length + ' passed';
    this.checkList.replaceTags(names.map((name: string): CYLTag => {
      const passed: boolean = results[name] === true;
      const tag = new CYLTag(0, name);
      tag.subtitle = passed ? 'passed' : 'failed';
      tag.image = passed ? $r('app.media.cyl_check_passed') : $r('app.media.cyl_check_failed');
      return tag;
    }));
  }

  // [EN] The check list belongs to one page. [CN] 检查列表只属于当前页面。
  private clearReport(): void {
    this.checkList.title = undefined;
    this.checkList.replaceTags([]);
    this.checkListHeight = 0;
  }

  build() {
    Column() {
      CYLWebViewContainer({
        src: $rawfile('web/index.html'),
        // [EN] No address field on this page. [CN] 本页不显示地址栏。
        addressBar: null,
        onEngineCreated: (engine: CYLJSBridgeEngine): void => {
          engine.moduleRegister.registerModule(new DemoModule(engine, (results: Record<string, Object>): void => {
            this.showReport(results);
          }));
        },
        onPageBegin: (url: string): void => {
          this.clearReport();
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

/**
 * [EN] The About tab: a search field (CYLSearchBarView, rule 15) above one tag list that is the page. With an empty field
 *      the list has the section About (the app's version, the platform id, the origin rules in force on the Browser tab)
 *      and the section Catalog (every title of the shared catalog). While the person types, only the catalog titles that
 *      contain the text (any case) are listed; with no match the list has no section and shows what the library shows
 *      for an empty list. A long press shows the subtitle; a tap on a catalog title pushes its page, as on the Demos tab.
 * [CN] About 页：搜索框（CYLSearchBarView，规则 15）位于作为页面的标签列表上方。搜索框为空时，列表包含 About 分组
 *      （应用版本、平台标识、Browser 页当前生效的来源规则）与 Catalog 分组（共用目录的全部标题）。输入时只列出包含该文本
 *      （不区分大小写）的目录标题；没有匹配时列表没有分组，显示库对空列表的默认表现。长按显示副标题；
 *      点击目录标题推入其页面，与 Demos 页相同。
 */
@Component
export struct CYLExampleAboutPage {
  stack: NavPathStack = new NavPathStack();
  private searchBar: CYLSearchBarView = new CYLSearchBarView();
  private list: CYLTagListState = cylExampleTagList();
  private source: CYLExampleSections = new CYLExampleSections();
  private about: CYLExampleTag[] = [];
  private catalog: CYLExampleTag[] = [];

  aboutToAppear(): void {
    const version = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT).versionName;
    this.about = [
      new CYLExampleTag('version ' + version, 'The version of the example app'),
      new CYLExampleTag('platform harmonyos', 'The platform id the demo module reports (deviceInfo)')
    ].concat(cylTestConfig(AppStorage.get<string>('cylTestOrigins')).scriptRules.map((origin: string): CYLExampleTag =>
      new CYLExampleTag('origin ' + origin, 'scriptRules: pages of this origin get the bridge')));
    cylExampleCatalog(this.getUIContext().getHostContext() as common.Context).sections.forEach((section: CYLExampleSection): void => {
      this.catalog = this.catalog.concat(section.tags);
    });
    // [EN] The list is the page: it takes the space under the field and scrolls by itself. [CN] 列表即页面：占据搜索框下方的空间并自行滚动。
    this.list.isScrollEnabled = true;
    this.list.menuDataSource = this.source;
    const listDelegate: CYLMenuDelegate = {
      menuDidSelectItem: (menu: Object, indexPath: CYLIndexPath): void => {
        const page = this.source.tag(indexPath).page;
        if (page !== undefined) {
          this.stack.pushPath({ name: CYL_EXAMPLE_DEMO_ROUTE, param: page });
        }
      }
    };
    this.list.menuDelegate = listDelegate;
    this.searchBar.applyPreset(CYLSearchBarPreset.navigationField);
    this.searchBar.placeholder = 'Search the catalog';
    const delegate: CYLSearchBarViewDelegate = {
      searchBarViewTextDidChange: (bar: CYLSearchBarView, text: string): void => {
        this.showTags(text);
      },
      // [EN] The search button and the enter key: the list already shows the matches. [CN] 搜索按钮与回车键：列表已显示匹配项。
      searchBarViewSearchButtonClicked: (bar: CYLSearchBarView): void => {
        bar.hideKeyboard();
      }
    };
    this.searchBar.delegate = delegate;
    this.showTags('');
  }

  private showTags(query: string): void {
    const text = query.trim().toLowerCase();
    const sections: CYLExampleSection[] = text.length === 0
      ? [new CYLExampleSection('About', this.about), new CYLExampleSection('Catalog', this.catalog)]
      : [new CYLExampleSection('Catalog', this.catalog.filter((tag: CYLExampleTag): boolean => tag.title.toLowerCase().includes(text)))];
    this.source.sections = sections.filter((section: CYLExampleSection): boolean => section.tags.length > 0);
    this.list.reloadMenuData();
  }

  build() {
    Column() {
      // [EN] The field, in CYLSearchViewController's title bar above the list. [CN] 搜索框放在列表上方 CYLSearchViewController 的标题栏中。
      CYLSearchNavigationTitleBar({ searchBarView: this.searchBar })
      CYLTagListView({ tagList: this.list })
        .width('100%')
        .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }
}
