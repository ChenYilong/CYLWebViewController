import { webview } from '@kit.ArkWeb';
import { bundleManager, common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  CYLJSBridgeConfig, CYLJSBridgeEngine, CYLWebHostMapping, CYLWebViewContainer, CYLWebViewPreloader, cylWebViewAddressBar, cylWebViewPageLifecycle
} from 'cyl-web-view-controller';
import {
  CYLSearchBarPreset, CYLSearchBarView, CYLSearchBarViewDelegate, CYLSearchNavigationTitleBar, CYLSearchView,
  CYLSearchViewDelegate
} from 'cyl-search-view-controller';
import {
  CYLIndexPath, CYLMenuDelegate, CYLMenuFoldControl, CYLMenuSelectionMode, CYLMenuFoldControlContent, CYLMenuFoldControlPosition, CYLTag,
  CYLTagListState, CYLTagListView
} from 'cyl-collection-view-classify-menu';
import { CYLBadge } from 'cyl-tab-bar-controller';
import { DemoModule } from '../demo/DemoModule';
import {
  CYL_EXAMPLE_DEMO_ROUTE, CYL_EXAMPLE_RAWFILE, CYLExampleSection, CYLExampleSections, CYLExampleTag, cylExampleCatalog,
  cylExamplePopularAddresses, cylExampleTagList, cylTestConfig
} from './CYLExampleShared';
import {
  CYLExampleTestData, cylExampleRunProbes, cylExampleScenarioAddress, cylExampleSwitchSource, cylExampleTestData
} from './CYLExampleTestPanel';
import { CYLExampleEventHandler, CYLExampleEventLog } from './CYLExampleEventLog';
import { CYLExampleLocalServer } from './CYLExampleLocalServer';
import {
  CYL_BLANK_URL, CYL_LOAD_FAIL_GRACE_MS, CYL_NO_PROBE_SETTLE_MS, CYL_NOT_PORTED_TEXT, CYL_PROBE_SETTLE_MS,
  CYL_SCENARIO_TIMEOUT_MS, CYL_STATUS_FAILED, CYL_STATUS_MANUAL, CYL_STATUS_NOT_AVAILABLE, CYL_STATUS_NOT_PORTED,
  CYL_STATUS_PASSED, CYL_VERDICT_NONE, CYLCase, CYLCaseProbe, CYLChecklistLine, CYLRunRow, cylChecklist, cylCompareLine,
  cylCompareState, cylCompareSwitch, cylCoveredText, cylDefaultFieldText, cylFieldLabel, cylHasField, cylIsChecklist,
  cylManualVerdict, cylPickText, cylProbeRow, cylRefusal, cylRunHostMapping, cylRowsPassed, cylRunAllDone, cylRunAllProgress, cylRunAllQueue, cylRunRows, cylWithoutVerdict,
  cylRunningText, cylScore, cylSectionTitle, cylSingleSummary, cylStatusOf, cylStatusTitle, cylSummaryOf, cylSwitchUse,
  cylUnservedLine, cylUnservedText, cylVerdictOf, cylMappingOutcome, cylSwitchFlags, cylRunMapping, cylSelectedPositions, cylMergedSwitches,
  CYL_PAGE_RULE_SWITCHES, CYLPageRuleSet, CYLPageRulesTap, cylPageRuleOn, cylPageRulesTap
} from './CYLExampleScenarioLogic';
import { CYLDemoState, CYLDemoSwitches, CYLExampleBack,
  CYLShowcaseDemo, cylShowcaseAddress, cylShowcaseCompareLine, cylShowcaseFlipLabel, cylShowcaseHalfTitles,
  cylShowcaseHalfUrl, cylShowcaseIsSequential, cylShowcaseIsSideBySide, cylShowcaseStateLine, cylShowcaseSwitchesFor,
  cylShowcaseWhere
} from './CYLExampleShowcaseLogic';
import {
  CYLExampleShowcaseBanner, CYLExampleShowcaseCard, CYLExampleShowcaseCompare, cylExampleReadOnlyTags
} from './CYLExampleShowcaseViews';

/**
 * [EN] The second-level page of the Browser tab (docs/instructions/examples.md, rule 4): CYLSearchViewController's own
 *      search page (`CYLSearchView`, drawn by `CYLSearchComponent` over the whole screen in pages/Index), as in the
 *      Android example. Its field is the library's URL field (`applyURLFieldInput()`: the URL keyboard, Go, the whole
 *      text selected on focus, Cancel while editing); its history is the library's suggestion cache (a database, kept
 *      between launches), which records every submitted text as the completed address. The launch view is the library's
 *      own, with two sections (`showsHistoryAndSuggestionsLaunchView`): the history as Recent, with the list's clear
 *      button, and the shared file as Popular; the example builds no list and sets nothing of the look (rules 16 and
 *      18). The page opens with the current address in the field, over the launch view
 *      (`showsLaunchViewUntilTextChanges`). A tap on a tag submits it (`submitsOnSuggestionSelection`), so it is
 *      recorded like a typed address; Go submits what was typed; Cancel, the back arrow and Back close the page and load
 *      nothing. While the person types, the library lists the matching recent and popular addresses itself.
 * [CN] Browser 页的二级页面（docs/instructions/examples.md 规则 4）：CYLSearchViewController 自带的搜索页（`CYLSearchView`，
 *      由 pages/Index 中的 `CYLSearchComponent` 覆盖整个屏幕绘制），与 Android 示例相同。输入框是库的 URL 输入框
 *      （`applyURLFieldInput()`：URL 键盘、“前往”、获得焦点时全选、编辑时显示取消）；历史记录使用库的建议缓存
 *      （数据库，重启后仍在），每次提交的文本都按补全后的地址记录。launch view 是库自带的两分组视图
 *      （`showsHistoryAndSuggestionsLaunchView`）：历史记录为 Recent（带列表自带的清除按钮），共用文件为 Popular；
 *      示例不自建列表，也不设置任何外观（规则 16 与 18）。页面打开时输入框中是当前地址，launch view 仍然显示
 *      （`showsLaunchViewUntilTextChanges`）。点击标签即提交（`submitsOnSuggestionSelection`），因此与输入的地址一样被记录；
 *      “前往”提交输入的内容；取消、返回箭头与返回键关闭页面且不加载任何内容。输入过程中，匹配的最近与热门地址由库自行列出。
 */
export class CYLExampleAddressPage {
  readonly searchView: CYLSearchView = new CYLSearchView();
  private addressChosen: (text: string) => void = (text: string): void => {};
  private closed: () => void = (): void => {};

  /** [EN] Reads the shared popular addresses and sets the page up; once, before the first `show`. [CN] 读取共用的热门地址并配置页面；在首次 `show` 之前调用一次。 */
  configure(context: common.Context): void {
    const bar = this.searchView.searchBarView;
    bar.applyURLFieldInput();
    bar.placeholder = 'Enter an address';
    this.searchView.suggestionCacheName = 'CYLWebViewExampleAddresses';
    this.searchView.suggestions = cylExamplePopularAddresses(context);
    this.searchView.submitsOnSuggestionSelection = true;
    this.searchView.suggestionCacheTitle = 'Recent';
    this.searchView.suggestionsSectionTitle = 'Popular';
    this.searchView.showsHistoryAndSuggestionsLaunchView = true;
    this.searchView.showsLaunchViewUntilTextChanges = true;
    const delegate: CYLSearchViewDelegate = {
      // [EN] Go, or a tag: the page has recorded the address; false lets it close. [CN] “前往”或点击标签：页面已记录该地址；返回 false 让页面关闭。
      searchViewDidSubmitText: (searchView: CYLSearchView, text: string): boolean => {
        this.addressChosen(text.trim());
        return false;
      },
      // [EN] Closed, with or without an address: the bar under the page is on screen again. [CN] 页面已关闭（无论是否选择了地址）：页面下方的搜索栏重新出现在屏幕上。
      searchViewDidClose: (searchView: CYLSearchView): void => {
        this.closed();
      }
    };
    this.searchView.delegate = delegate;
  }

  /**
   * [EN] Opens the page with `currentAddress` in the field. `addressChosen` gets the submitted text, then the page closes.
   *      `closed` runs each time the page has closed.
   * [CN] 打开页面，输入框中为 `currentAddress`。`addressChosen` 接收提交的文本，随后页面关闭。每次页面关闭后调用 `closed`。
   */
  show(currentAddress: string, addressChosen: (text: string) => void, closed: () => void): void {
    this.addressChosen = addressChosen;
    this.closed = closed;
    this.searchView.setQuery(currentAddress, false);
    this.searchView.showSearch(true);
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
// [EN] One log for the app: the library has one handler. [CN] 整个应用一个日志：库只有一个处理器。
const eventLog: CYLExampleEventLog = new CYLExampleEventLog((handler: CYLExampleEventHandler | null): void => {
  CYLJSBridgeConfig.ajaxHookEventHandler = handler;
});

@Component
export struct CYLExampleBrowserPage {
  controller: webview.WebviewController = new webview.WebviewController();
  addressPage: CYLExampleAddressPage = new CYLExampleAddressPage();
  // [EN] Back asks this page first: it closes the side by side demo. [CN] 后退先询问本页面：它关闭并排示例。
  back: CYLExampleBack = new CYLExampleBack();
  private remakeTimer: number = -1;
  // [EN] Set by EntryAbility from the test parameters of a debug build; undefined otherwise. [CN] 由 EntryAbility 根据调试版的测试参数设置；否则为 undefined。
  private testUrl: string | undefined = AppStorage.get<string>('cylTestUrl');
  private config: CYLJSBridgeConfig = cylTestConfig(AppStorage.get<string>('cylTestOrigins'));
  // [EN] The library's address field, with the demo's placeholder text. [CN] 库提供的地址栏，加上演示应用的占位文字。
  private addressBar: CYLSearchBarView = cylWebViewAddressBar();
  // [EN] The library's page lifecycle (CYLDeallocBlockExecutor): the demo registers one cleanup per page, which logs. [CN] 库提供的页面生命周期（CYLDeallocBlockExecutor）：演示应用为每个页面注册一个清理动作，执行时写日志。
  private pageLifecycle = cylWebViewPageLifecycle();
  // [EN] Test panel v2 (docs/Example-Test-Panel.md, "Panel v2"; wording and rules as the Android panel, PR #61): shared data, cards, the
  //      verdict of every card and the card whose detail is open. The logic (status, wording, comparison) is in CYLExampleScenarioLogic.ts.
  // [CN] 测试面板 v2（docs/Example-Test-Panel.md「Panel v2」；措辞与规则同 Android 面板，PR #61）：共用数据、卡片、每张卡片的结论，
  //      以及已展开详情的卡片。逻辑（状态、措辞、对比）在 CYLExampleScenarioLogic.ts。
  @State private showsPanel: boolean = false;
  @State private buttonTitle: string = 'Test';
  @State private cases: CYLCase[] = [];
  @State private verdicts: Map<string, string> = new Map<string, string>();
  @State private selectedId: string = '';
  @State private rows: CYLRunRow[] = [];
  @State private summary: string = '';
  @State private summaryOk: boolean = true;
  @State private message: string = '';
  @State private running: boolean = false;
  private testData: CYLExampleTestData = new CYLExampleTestData();
  private switchList: CYLTagListState = cylExampleTagList();
  // [EN] The host mapping input: the example's CYLSearch field, prefilled from the case's `mapping` (or `<real IP>`). [CN] 主机映射输入框：示例的 CYLSearch 输入框，按用例的 `mapping`（或 `<real IP>`）预填。
  private mappingBar: CYLSearchBarView = new CYLSearchBarView();
  // [EN] The page-rule switches of the Ajax hook: tags and one CYLSearch field each, under "Switches" of the card list. [CN] Ajax hook 的页面规则开关：卡片列表“Switches”下的标签，以及每个开关一个 CYLSearch 输入框。
  private pageRuleList: CYLTagListState = cylExampleTagList();
  private includedBar: CYLSearchBarView = new CYLSearchBarView();
  private excludedBar: CYLSearchBarView = new CYLSearchBarView();
  @State private pageRuleMessage: string = '';
  // [EN] The switch `eventLog`: its tag, the lines as read-only tags, and how many lines there are. [CN] 开关 `eventLog`：它的标签、以只读标签显示的各行，以及行数。
  private eventSwitchList: CYLTagListState = cylExampleTagList();
  private eventLineList: CYLTagListState = cylExampleTagList();
  @State private eventLineCount: number = 0;
  private waiting: CYLCase | undefined = undefined;
  private waitingDone: (() => void) | undefined = undefined;
  private waitingTimer: number = -1;
  private runDeadline: number = 0;
  private blankTimer: number = -1;
  private blankFirst: boolean = false;
  // [EN] Why the last card could not start; '' when it ran. [CN] 上一张卡片无法启动的原因；运行了则为 ''。
  private notRun: string = '';
  private pendingUrl: string = '';
  private runId: number = 0;
  // [EN] Settles when the last `hostMapping` switch is in place; a run loads its page only then. [CN] 最近一次 `hostMapping` 开关生效时完成；运行在此之后才加载页面。
  private mappingReady: Promise<void> = Promise.resolve();
  // [EN] The switch tags of the open detail and which are selected, to take back one that failed to come on. [CN] 已打开详情的开关标签及其选中项，用于撤回打开失败的开关。
  private switchServed: string[] = [];
  // [EN] The `hostMapping` switch as it was before the running card set its own (null: nothing to put back). [CN] 运行中的卡片设置自己的 `hostMapping` 开关之前的状态（null：无需恢复）。
  private mappingBeforeRun: boolean | null = null;
  private fallbackBeforeRun: boolean = true;
  private switchSelected: string[] = [];
  // [EN] The browser is made again when the Ajax hook is switched: the engine reads the script when it is created (seen on
  //      the emulator, 2026-12-19). [CN] 切换 Ajax hook 时重新创建浏览器：引擎在创建时读取脚本（2026-12-19 在模拟器上确认）。
  @State private browserVisible: boolean = true;
  // [EN] The Showcase: the page the browser is made again with ('' = the usual start page), the banner of the open demo ('' id:
  //      none), and the page of a side by side demo ('' = closed). [CN] 展示（Showcase）：重新创建浏览器时加载的页面（'' 为通常的起始页）、
  //      当前示例的横幅（id 为 '' 表示没有），以及并排示例的页面（'' 表示已关闭）。
  @State private showcaseStartUrl: string = '';
  private showcaseTags: Map<string, CYLTagListState> = new Map<string, CYLTagListState>();
  private bannerCompareOn: boolean = true;
  @State private bannerId: string = '';
  @State private bannerCaption: string = '';
  @State private bannerState: string = '';
  @State private bannerFlip: string = '';
  @State private compareUrl: string = '';
  private compareDemo: CYLShowcaseDemo = new CYLShowcaseDemo();
  private demoSwitches: CYLDemoSwitches = new CYLDemoSwitches();
  // [EN] Settles when a browser that is being made again is there: a card run waits for it. [CN] 重新创建的浏览器就绪后完成：卡片运行会等待它。
  private browserReady: Promise<void> = Promise.resolve();
  private browserReadyDone: (() => void) | null = null;

  aboutToAppear(): void {
    this.back.handler = (): boolean => {
      if (this.compareUrl.length === 0) {
        return false;
      }
      this.endShowcase();
      return true;
    };
    this.config.enableAjaxHook = AppStorage.get<boolean>('cylTestAjaxHook') === true;
    this.setUpTestPanel();
    this.addressBar.placeholder = 'Enter an address';
    this.addressBar.pushesOnTap = true;
    this.addressBar.onFirstLevelTap = (): void => {
      this.addressPage.show(this.addressBar.text, (text: string): void => {
        // [EN] The same path as Go in the field: scheme completion, the field's text, the load. [CN] 与在地址栏中按“前往”相同的路径：补全协议、更新地址栏文本、加载。
        this.addressBar.setText(text, true);
      }, (): void => {
        // [EN] The library's own call for "the bar is on screen again" (a host calls it, as from onPageShow): the
        //      component hears of it only through onVisibleAreaChange, which a page drawn over the bar in the same
        //      page does not fire, and without it the next tap opens nothing (seen on the emulator, 2026-12-13).
        //      TODO (CYLSearchViewController, CYLSearchBarView.ets, resetBackButtonOnReappear and the
        //      onVisibleAreaChange of the component): reset when the search view the tap opened closes.
        // [CN] 库自带的“搜索栏重新出现在屏幕上”调用（由宿主调用，如在 onPageShow 中）：组件只通过 onVisibleAreaChange 得知，
        //      而同一页面内覆盖在搜索栏之上的页面不会触发它；不调用则下一次点击打不开任何页面（2026-12-13 在模拟器上见到）。
        //      TODO（CYLSearchViewController，CYLSearchBarView.ets 的 resetBackButtonOnReappear 与组件的
        //      onVisibleAreaChange）：点击所打开的搜索视图关闭时自动复位。
        this.addressBar.resetBackButtonOnReappear();
      });
    };
  }

  private setUpTestPanel(): void {
    this.testData = cylExampleTestData(this.getUIContext().getHostContext() as common.Context);
    this.buttonTitle = this.testData.buttonTitle;
    this.cases = this.testData.cases;
    this.mappingBar.applyPreset(CYLSearchBarPreset.navigationField);
    this.mappingBar.placeholder = 'host=ip';
    this.switchList.selectionMode = CYLMenuSelectionMode.multiple;
    this.switchList.isScrollEnabled = true;
    this.setUpPageRules();
    this.setUpEventLog();
    this.testData.showcase.forEach((demo: CYLShowcaseDemo): void => {
      if (demo.switchIds.length > 0) {
        const titles = demo.switchIds.map((id: string): string => this.testData.toggleTitles.get(id) ?? id);
        const on: number[] = [];
        demo.switchIds.forEach((id: string, index: number): void => {
          if (demo.switchesOn.includes(id)) {
            on.push(index);
          }
        });
        this.showcaseTags.set(demo.id, cylExampleReadOnlyTags(titles, on));
      }
    });
  }

  // [EN] The Showcase's own two words per language, as the Android example. [CN] 展示自己的中英文字，与 Android 示例相同。
  private showcaseWord(en: string, cn: string): string {
    return this.testData.locale.startsWith('zh') ? cn : en;
  }

  // [EN] The new browser comes only after the old one is gone (both changes in one frame would keep the old one), with a page
  //      lifecycle of its own: the old one ends with the old container.
  // [CN] 旧浏览器移除之后才创建新的（两次改变落在同一帧会保留旧的），并使用自己的页面生命周期：旧对象随旧容器结束。
  private remakeBrowser(): void {
    if (this.browserReadyDone === null) {
      this.browserReady = new Promise<void>((resolve: () => void): void => {
        this.browserReadyDone = resolve;
        // [EN] A browser that never attaches must not stop a run. [CN] 一直未挂载的浏览器不能让运行停住。
        setTimeout((): void => this.browserAttached(resolve), 3000);
      });
    }
    this.browserVisible = false;
    clearTimeout(this.remakeTimer);
    this.remakeTimer = setTimeout((): void => {
      this.pageLifecycle = cylWebViewPageLifecycle();
      this.browserVisible = true;
    }, 100);
  }

  private browserAttached(done: (() => void) | null): void {
    if (done !== null && done === this.browserReadyDone) {
      this.browserReadyDone = null;
      done();
    }
  }

  private closeShowcase(): void {
    this.bannerId = '';
    this.compareUrl = '';
  }

  // [EN] The demo is over (Hide, Close, a card run): the switches from before the first demo come back. [CN] 示例结束（隐藏、关闭、运行卡片）：恢复第一个示例之前的开关。
  private endShowcase(): void {
    this.closeShowcase();
    const before: CYLDemoState | null = this.demoSwitches.take();
    if (before === null) {
      return;
    }
    if (before.pool !== CYLWebViewPreloader.isEnabled) {
      this.applyPoolAndMapping(before.pool, CYLWebHostMapping.isEnabled);
    }
    // [EN] The demo's table goes even when the mapping was on before. [CN] 即使此前映射已开启，也要换掉示例的映射表。
    this.mappingReady = this.mappingReady.then(async (): Promise<void> => {
      if (CYLWebHostMapping.isEnabled) {
        await CYLWebHostMapping.disable();
        await this.restartLocalServerIfRunning();
      }
      if (before.mapping) {
        await CYLWebHostMapping.enable(AppStorage.get<string>('cylHostMappings') ?? '');
      }
      this.showSwitches(this.switchServed, this.liveSwitches());
    });
    if (this.config.enableAjaxHook !== before.hook) {
      this.config.enableAjaxHook = before.hook;
      this.showcaseStartUrl = '';
      this.remakeBrowser();
    }
  }

  // [EN] Sets the demo's switches (every other live one off), starts the local server for a local demo and resolves the address
  //      to load. The mapping is set before the server starts, as a card run does (closing one TCP server may end the others).
  // [CN] 设置示例的开关（其他可用开关一律关闭），本地示例启动本地服务器，返回要加载的地址。映射在服务器启动前设置，与卡片运行相同
  //      （关闭一个 TCP 服务器可能连带结束其他服务器）。
  private async prepareShowcase(demo: CYLShowcaseDemo, on: string[]): Promise<string> {
    // [EN] A demo's hook means every page: rules set on the panel would leave its "Ajax hook ON" side without it. [CN] 示例的 hook 指每个页面：面板上设置的规则会使其“Ajax hook ON”一侧没有 hook。
    CYLJSBridgeConfig.ajaxHookIncludedPageRules = ['*'];
    CYLJSBridgeConfig.ajaxHookExcludedPageRules = [];
    this.pageRuleMessage = '';
    this.showPageRuleTags();
    try {
      await this.mappingReady;
    } catch (error) {
      this.mappingReady = Promise.resolve();
    }
    const before: CYLDemoState = { hook: this.config.enableAjaxHook, pool: CYLWebViewPreloader.isEnabled, mapping: CYLWebHostMapping.isEnabled };
    this.demoSwitches.remember(before);
    if (CYLWebViewPreloader.isEnabled) {
      CYLWebViewPreloader.disable();
    }
    await cylRunHostMapping(CYLWebHostMapping.isEnabled, on.includes('hostMapping') ? demo.mapping : null,
      async (): Promise<void> => {
        await CYLWebHostMapping.disable();
        await this.restartLocalServerIfRunning();
      }, async (wanted: string): Promise<void> => {
        const reason: string | null = await CYLWebHostMapping.enable(wanted);
        if (reason !== null) {
          throw new Error('host mapping: ' + reason);
        }
      });
    if (demo.isLocal) {
      await CYLExampleLocalServer.start(this.getUIContext().getHostContext() as common.Context);
    }
    return cylShowcaseAddress(demo, (url: string): string => CYLExampleLocalServer.resolve(url));
  }

  // [EN] Open demo, and the banner's flip button: the whole setup runs again, since a changed mapping can move the server to
  //      another port; the demo's start page is loaded. `running` keeps card runs and a second open out meanwhile.
  // [CN] “Open demo”以及横幅的切换按钮：整个设置过程重新执行（映射改变可能使服务器换端口），加载示例的起始页。
  //      期间 `running` 阻止卡片运行与再次打开。
  private async openShowcase(demo: CYLShowcaseDemo, compareOn: boolean): Promise<void> {
    if (this.running || this.waiting !== undefined) {
      this.message = 'a run is in progress';
      return;
    }
    this.running = true;
    this.message = '';
    try {
      const on = cylShowcaseSwitchesFor(demo, compareOn);
      const url = await this.prepareShowcase(demo, on);
      this.closeShowcase();
      this.showsPanel = false;
      if (cylShowcaseIsSideBySide(demo)) {
        this.compareDemo = demo;
        this.compareUrl = cylShowcaseHalfUrl(url);
      } else {
        this.config.enableAjaxHook = on.includes('ajaxHook');
        this.showcaseStartUrl = url;
        this.bannerCompareOn = compareOn;
        const title = this.testData.toggleTitles.get(demo.compareSwitch) ?? demo.compareSwitch;
        const locale = this.testData.locale;
        this.bannerCaption = cylPickText(demo.caption, locale);
        this.bannerState = cylShowcaseIsSequential(demo) ? cylShowcaseStateLine(title, compareOn, locale) : '';
        this.bannerFlip = cylShowcaseIsSequential(demo) ? cylShowcaseFlipLabel(compareOn, locale) : '';
        this.bannerId = demo.id;
        this.remakeBrowser();
      }
    } catch (error) {
      this.message = (error as Error).message;
      if (this.bannerId === demo.id) {
        this.bannerState = this.message;
      } else {
        this.endShowcase();
      }
    } finally {
      this.running = false;
    }
  }

  private setUpPageRules(): void {
    this.pageRuleList.selectionMode = CYLMenuSelectionMode.multiple;
    this.pageRuleList.isScrollEnabled = true;
    CYL_PAGE_RULE_SWITCHES.forEach((id: string): void => {
      const bar = this.pageRuleBar(id);
      bar.applyPreset(CYLSearchBarPreset.navigationField);
      bar.placeholder = (this.testData.toggleTitles.get(id) ?? id) + ': origin rule';
      // [EN] Go applies the field to a switch that is on. [CN] “前往”把输入应用到已开启的开关。
      const delegate: CYLSearchBarViewDelegate = {
        searchBarViewSearchButtonClicked: (searched: CYLSearchBarView): void => {
          if (!this.running && cylPageRuleOn(this.pageRules(), id)) {
            this.applyPageRules(this.selectedPageRules(), id);
          }
        }
      };
      bar.delegate = delegate;
    });
    const menuDelegate: CYLMenuDelegate = {
      menuDidChangeSelectedItems: (menu: Object, indexPaths: CYLIndexPath[]): void => {
        this.applyPageRules(indexPaths.map((p: CYLIndexPath): string => CYL_PAGE_RULE_SWITCHES[p.item]), '');
      }
    };
    this.pageRuleList.menuDelegate = menuDelegate;
    this.showPageRuleTags();
  }

  private pageRuleBar(id: string): CYLSearchBarView {
    return id === 'hookIncludedPages' ? this.includedBar : this.excludedBar;
  }

  private pageRules(): CYLPageRuleSet {
    const rules = new CYLPageRuleSet();
    rules.included = CYLJSBridgeConfig.ajaxHookIncludedPageRules;
    rules.excluded = CYLJSBridgeConfig.ajaxHookExcludedPageRules;
    return rules;
  }

  private selectedPageRules(): string[] {
    return CYL_PAGE_RULE_SWITCHES.filter((id: string): boolean => cylPageRuleOn(this.pageRules(), id));
  }

  // [EN] Before the first page, so its requests are listed. [CN] 在第一个页面之前，使其请求能被列出。
  private setUpEventLog(): void {
    this.eventSwitchList.selectionMode = CYLMenuSelectionMode.multiple;
    this.eventLineList.isScrollEnabled = true;
    eventLog.onChange = (): void => {
      this.showEventLines();
    };
    eventLog.start();
    this.showEventSwitch();
    const delegate: CYLMenuDelegate = {
      menuDidChangeSelectedItems: (menu: Object, indexPaths: CYLIndexPath[]): void => {
        const on = indexPaths.length > 0;
        if (on !== eventLog.isOn) {
          eventLog.set(on);
        }
      }
    };
    this.eventSwitchList.menuDelegate = delegate;
  }

  private showEventSwitch(): void {
    this.eventSwitchList.menuDataSource = cylExampleSwitchSource(
      [this.testData.toggleTitles.get('eventLog') ?? 'eventLog'], [''], [true]);
    this.eventSwitchList.reloadMenuData();
    const path: CYLIndexPath = { section: 0, item: 0 };
    this.eventSwitchList.selectedIndexPaths = eventLog.isOn ? [path] : [];
    this.showEventLines();
  }

  private showEventLines(): void {
    this.eventLineList.menuDataSource = cylExampleSwitchSource(eventLog.lines,
      eventLog.lines.map((line: string): string => ''), eventLog.lines.map((line: string): boolean => true));
    this.eventLineList.reloadMenuData();
    this.eventLineCount = eventLog.lines.length;
  }

  private showPageRuleTags(): void {
    this.pageRuleList.menuDataSource = cylExampleSwitchSource(
      CYL_PAGE_RULE_SWITCHES.map((id: string): string => this.testData.toggleTitles.get(id) ?? id),
      CYL_PAGE_RULE_SWITCHES.map((id: string): string => ''), CYL_PAGE_RULE_SWITCHES.map((id: string): boolean => true));
    this.pageRuleList.reloadMenuData();
    this.pageRuleList.selectedIndexPaths = cylSelectedPositions(CYL_PAGE_RULE_SWITCHES, this.selectedPageRules()).map((item: number): CYLIndexPath => {
      const path: CYLIndexPath = { section: 0, item: item };
      return path;
    });
  }

  // [EN] A tap on a switch, or Go in the field of `pressed` (cylPageRulesTap). The rules are read when a web view is created, so the browser is
  //      made again after a change and loads its start page. [CN] 点按开关，或在 `pressed` 的输入框按“前往”（cylPageRulesTap）。规则在创建
  //      WebView 时读取，因此变化后重新创建浏览器并加载起始页。
  private applyPageRules(selected: string[], pressed: string): void {
    // [EN] A run owns the switches: a tap is put back. [CN] 运行期间开关归运行所有：点击会被撤销。
    if (this.running) {
      this.showPageRuleTags();
      return;
    }
    const before = this.pageRules();
    const tap: CYLPageRulesTap = cylPageRulesTap(before, selected, pressed, (id: string): string => this.pageRuleBar(id).text);
    const rules = tap.rules;
    const refused: string[] = tap.refused.map((id: string): string => this.testData.toggleTitles.get(id) ?? id);
    const changed = rules.included.join(',') !== before.included.join(',') || rules.excluded.join(',') !== before.excluded.join(',');
    CYLJSBridgeConfig.ajaxHookIncludedPageRules = rules.included;
    CYLJSBridgeConfig.ajaxHookExcludedPageRules = rules.excluded;
    this.pageRuleMessage = refused.length > 0 ? refused.join(', ') + ': type an origin rule, for example https://github.com' :
      (changed ? 'Page rules set: the start page is loaded' : '');
    this.showPageRuleTags();
    if (changed) {
      this.endShowcase();
      this.showcaseStartUrl = '';
      this.remakeBrowser();
    }
  }

  private verdictOf(c: CYLCase): string {
    return this.verdicts.get(c.id) ?? CYL_VERDICT_NONE;
  }

  private setVerdict(c: CYLCase, verdict: string): void {
    const next = new Map<string, string>(this.verdicts);
    next.set(c.id, verdict);
    this.verdicts = next;
  }

  private selected(): CYLCase | undefined {
    return this.cases.find((c: CYLCase): boolean => c.id === this.selectedId);
  }

  // [EN] Opens the detail of a card: the switches it uses that this platform serves as the example's tags, and
  //      the field prefilled from the file. [CN] 打开卡片详情：它使用的、本平台可提供的开关以示例的标签显示，以及按文件预填的输入框。
  private open(c: CYLCase): void {
    this.selectedId = c.id;
    this.rows = [];
    this.summary = '';
    this.message = '';
    const served = cylSwitchUse(c, this.testData.unserved).served;
    this.switchServed = served;
    this.showSwitches(served, this.liveSwitches());
    // [EN] `ajaxHook`, `webViewPool` and `hostMapping` are live on HarmonyOS, so the tags of the case are selectable and change
    //      the switches (`menuDidChangeSelectedItems` is the name of the Android port). Run on the emulator for `ajaxHook` and
    //      `hostMapping`; `webViewPool` was never run. [CN] `ajaxHook`、`webViewPool`、`hostMapping` 在鸿蒙上可用，因此用例的标签
    //      可选并会改变开关（`menuDidChangeSelectedItems` 是 Android 版的名称）。`ajaxHook` 与 `hostMapping` 已在模拟器上运行；
    //      `webViewPool` 从未运行过。
    const switchDelegate: CYLMenuDelegate = {
      menuDidChangeSelectedItems: (menu: Object, indexPaths: CYLIndexPath[]): void => {
        this.applySwitches(cylMergedSwitches(served, indexPaths.map((p: CYLIndexPath): string => served[p.item]), this.liveSwitches()));
      }
    };
    this.switchList.menuDelegate = switchDelegate;
    this.mappingBar.setText(cylDefaultFieldText(c), false);
  }

  // [EN] The switches that are on now. [CN] 当前已开启的开关。
  private liveSwitches(): string[] {
    const on: string[] = [];
    if (this.config.enableAjaxHook) {
      on.push('ajaxHook');
    }
    if (CYLWebViewPreloader.isEnabled) {
      on.push('webViewPool');
    }
    if (CYLWebHostMapping.isEnabled) {
      on.push('hostMapping');
    }
    return on;
  }

  // [EN] Every served tag stays selectable; the selection is set after the reload (the setter refuses a position the menu does not have yet).
  //      [CN] 所有可提供的标签保持可选；重新加载后再设置选中状态（setter 会拒绝菜单中尚不存在的位置）。
  private showSwitches(served: string[], on: string[]): void {
    this.switchList.menuDataSource = cylExampleSwitchSource(
      served.map((id: string): string => this.testData.toggleTitles.get(id) ?? id),
      served.map((id: string): string => ''), served.map((id: string): boolean => true));
    this.switchList.reloadMenuData();
    this.switchList.selectedIndexPaths = cylSelectedPositions(served, on).map((item: number): CYLIndexPath => {
      const path: CYLIndexPath = { section: 0, item: item };
      return path;
    });
  }

  // [EN] The text of the field of the open detail, else the file's. [CN] 已打开详情的输入框文字，否则取文件中的值。
  private fieldText(c: CYLCase): string {
    return this.selectedId === c.id && cylHasField(c) ? this.mappingBar.text : cylDefaultFieldText(c);
  }

  // [EN] Runs a card once: loads about:blank first (the end of the previous page is over before the target loads, so a stale event
  //      cannot end this run), then the address; waits for the end of the load (30 s at most), runs the checks and stores the verdict.
  //      Of the card's `switches` only `hostMapping` is applied by the run; the Ajax hook and the pool stay as the tags are set.
  // [CN] 运行一张卡片：先加载 about:blank（上一页在目标加载前已结束，过期事件无法结束本次运行），再加载地址；等待加载结束（最多 30 秒），
  //      执行检查并保存结论。卡片的 `switches` 中只有 `hostMapping` 由运行过程应用；Ajax hook 与池保持标签的现状。
  private runOne(c: CYLCase): Promise<void> {
    return new Promise<void>((resolve: () => void): void => {
      // [EN] A run changes the mapping under an open demo. [CN] 运行卡片会改变已打开示例所用的映射。
      this.endShowcase();
      const fieldText = this.fieldText(c);
      const refusal = cylRefusal(c, fieldText);
      this.notRun = '';
      if (refusal.length > 0) {
        this.drop(c, refusal);
        this.message = refusal;
        resolve();
        return;
      }
      this.runId++;
      const id = this.runId;
      this.rows = [];
      this.summary = '';
      this.waiting = c;
      this.waitingDone = resolve;
      this.blankFirst = true;
      this.pendingUrl = '';
      // [EN] One second before the run is cut off. [CN] 在运行被中断前一秒。
      this.runDeadline = Date.now() + CYL_SCENARIO_TIMEOUT_MS - 1000;
      this.waitingTimer = setTimeout((): void => {
        if (this.runId === id && this.waiting === c) {
          this.finish(c, cylRunRows(c.expectLoadFail, false, 'did not finish loading in ' + CYL_SCENARIO_TIMEOUT_MS / 1000 + ' s',
            c.probes.map((p: CYLCaseProbe): CYLRunRow => cylProbeRow(p.id, false, '')), true));
        }
      }, CYL_SCENARIO_TIMEOUT_MS);
      this.startAndLoad(c, fieldText, id);
    });
  }

  // [EN] A "Local server" card starts the example's own server first (the port is only known then); then about:blank, then the address. [CN] “Local server”卡片先启动示例自己的服务器（此时才知道端口）；然后加载 about:blank，再加载地址。
  private async startAndLoad(c: CYLCase, fieldText: string, id: number): Promise<void> {
    try {
      await this.browserReady;
      try {
        // [EN] A switch change still under way; it restarts the local server, which can fail. [CN] 尚未完成的开关切换；它会重启本地服务器，可能失败。
        await this.mappingReady;
      } catch (error) {
        this.mappingReady = Promise.resolve();
        if (this.runId === id && this.waiting === c) {
          this.abandon(c, (error as Error).message);
        }
        return;
      }
      if (this.runId !== id || this.waiting !== c) {
        return;
      }
      // [EN] The card runs with its own `hostMapping` switch: on with the text of its field, or off. Set before the local server starts, since closing
      //      one TCP server may end the others (OpenHarmony 6.0): after a `disable` a running local server is started again.
      // [CN] 卡片按自己的 `hostMapping` 开关运行：开启时用其输入框文字，否则关闭。在本地服务器启动前设置，因为关闭一个 TCP 服务器可能
      //      连带结束其他服务器（OpenHarmony 6.0）：`disable` 之后重新启动正在运行的本地服务器。
      const mapping = cylRunMapping(c, fieldText, AppStorage.get<string>('cylHostMappings') ?? '');
      if (this.mappingBeforeRun === null) {
        this.mappingBeforeRun = CYLWebHostMapping.isEnabled;
        this.fallbackBeforeRun = CYLWebHostMapping.fallbackToSystemDns;
      }
      CYLWebHostMapping.fallbackToSystemDns = c.fallbackToSystemDns;
      try {
        await cylRunHostMapping(CYLWebHostMapping.isEnabled, mapping, async (): Promise<void> => {
          await CYLWebHostMapping.disable();
          await this.restartLocalServerIfRunning();
        }, async (wanted: string): Promise<void> => {
          const reason: string | null = await CYLWebHostMapping.enable(wanted);
          if (reason !== null) {
            throw new Error('host mapping: ' + reason);
          }
        });
        if (c.group === 'localServer' || c.url.includes('{port}')) {
          await CYLExampleLocalServer.start(this.getUIContext().getHostContext() as common.Context);
        }
      } catch (error) {
        if (this.runId === id && this.waiting === c) {
          this.abandon(c, (error as Error).message);
        }
        return;
      }
      if (this.runId !== id || this.waiting !== c) {
        return;
      }
      this.pendingUrl = cylExampleScenarioAddress(c, fieldText);
      if (CYLWebViewPreloader.isEnabled) {
        const prefetch = CYLWebViewPreloader.prefetch(this.controller, this.pendingUrl);
        this.message = prefetch === null ? 'prefetched' : 'no prefetch: ' + prefetch;
      }
      // [EN] A blank page that never reports its end must not stop the run. [CN] 空白页若一直不上报结束，也不能让运行停住。
      this.blankTimer = setTimeout((): void => {
        if (this.runId === id && this.waiting === c && this.blankFirst) {
          this.blankFirst = false;
          this.loadPending(c);
        }
      }, 3000);
      this.controller.loadUrl(CYL_BLANK_URL);
    } catch (error) {
      if (this.runId === id && this.waiting === c) {
        this.finish(c, cylRunRows(c.expectLoadFail, false, (error as Error).message,
          c.probes.map((p: CYLCaseProbe): CYLRunRow => cylProbeRow(p.id, false, ''))));
      }
    }
  }

  private async restartServer(): Promise<void> {
    try {
      const ports = await CYLExampleLocalServer.restart(this.getUIContext().getHostContext() as common.Context);
      this.message = 'Server restarted: port ' + ports.before + ' -> ' + ports.after + '. Run the card again.';
    } catch (error) {
      this.message = 'Server restart failed: ' + (error as Error).message;
    }
  }

  // [EN] The proxy or the local server did not start: the card did not run. No verdict (a failed row would pass an expectLoadFail card),
  //      an older one is dropped, and the reason is shown.
  // [CN] 代理或本地服务器未能启动：卡片没有运行。不给结论（失败的行会让 expectLoadFail 卡片通过），删除旧结论，并显示原因。
  private abandon(c: CYLCase, reason: string): void {
    clearTimeout(this.waitingTimer);
    clearTimeout(this.blankTimer);
    const done = this.waitingDone;
    this.waiting = undefined;
    this.waitingDone = undefined;
    this.blankFirst = false;
    this.drop(c, reason);
    this.message = c.id + ': ' + reason;
    if (done !== undefined) {
      done();
    }
  }

  // [EN] A card that did not run keeps no rows and no older verdict. [CN] 未运行的卡片不保留结果行与旧结论。
  private drop(c: CYLCase, reason: string): void {
    this.rows = [];
    this.summary = '';
    this.verdicts = cylWithoutVerdict(this.verdicts, c.id);
    this.notRun = reason;
  }

  private finish(c: CYLCase, rows: CYLRunRow[]): void {
    clearTimeout(this.waitingTimer);
    clearTimeout(this.blankTimer);
    const done = this.waitingDone;
    this.waiting = undefined;
    this.waitingDone = undefined;
    this.blankFirst = false;
    this.rows = rows;
    this.summary = cylSingleSummary(rows, c.expectLoadFail);
    this.summaryOk = cylRowsPassed(rows);
    this.setVerdict(c, cylVerdictOf(rows));
    if (done !== undefined) {
      done();
    }
  }

  private async restartLocalServerIfRunning(): Promise<void> {
    if (CYLExampleLocalServer.port > 0) {
      await CYLExampleLocalServer.restart(this.getUIContext().getHostContext() as common.Context);
    }
  }

  // [EN] Puts the `hostMapping` switch back after a run or the whole queue; the next run waits for it. [CN] 单次运行或整个队列结束后恢复 `hostMapping` 开关；下一次运行会等待完成。
  private restoreMapping(): void {
    const before = this.mappingBeforeRun;
    if (before === null) {
      return;
    }
    this.mappingBeforeRun = null;
    CYLWebHostMapping.fallbackToSystemDns = this.fallbackBeforeRun;
    if (before) {
      this.mappingReady = CYLWebHostMapping.enable(AppStorage.get<string>('cylHostMappings') ?? '').then((reason: string | null): void => {});
    } else if (CYLWebHostMapping.isEnabled) {
      this.mappingReady = CYLWebHostMapping.disable().then((): Promise<void> => this.restartLocalServerIfRunning());
    }
  }

  // [EN] `ajaxHook` on or off: the config is set and the browser is made again (the page is loaded again from its start address).
  // [CN] `ajaxHook` 开或关：设置 config 并重新创建浏览器（页面从起始地址重新加载）。
  private applySwitches(selected: string[]): void {
    this.switchSelected = selected;
    // [EN] A changed tag ends the demo's banner; the switches are the person's now. [CN] 改动标签即关闭示例横幅；开关从此归使用者所有。
    if (selected.includes('ajaxHook') !== this.config.enableAjaxHook || selected.includes('webViewPool') !== CYLWebViewPreloader.isEnabled ||
      selected.includes('hostMapping') !== CYLWebHostMapping.isEnabled) {
      this.demoSwitches.forget();
      this.closeShowcase();
    }
    this.applyPoolAndMapping(selected.includes('webViewPool'), selected.includes('hostMapping'));
    const ajaxHook = selected.includes('ajaxHook');
    if (this.config.enableAjaxHook === ajaxHook) {
      return;
    }
    this.config.enableAjaxHook = ajaxHook;
    this.message = 'Ajax hook ' + (ajaxHook ? 'ON' : 'OFF') + ': the start page is loaded';
    this.showcaseStartUrl = '';
    this.remakeBrowser();
  }

  // [EN] `webViewPool` (UNVERIFIED, never run; docs/HarmonyOS-Pool-HostMapping.md): the preload calls of
  //      `CYLWebViewPreloader` (a scenario is prefetched before it loads). `hostMapping`: the local proxy of
  //      `CYLWebHostMapping`, with the mapping of the debug start parameter `--ps hostMappings "host=ip"` (empty: every host
  //      goes through the proxy and the system resolver, which shows the proxy path alone); run on the emulator.
  // [CN] `webViewPool`（未验证，从未运行）：`CYLWebViewPreloader` 的预加载调用（场景加载前先预取）。`hostMapping`：`CYLWebHostMapping`
  //      的本地代理，映射取自调试启动参数 `--ps hostMappings "host=ip"`（为空时所有主机经代理并由系统解析，只展示代理路径）；已在模拟器上运行。
  private applyPoolAndMapping(pool: boolean, mapping: boolean): void {
    if (pool !== CYLWebViewPreloader.isEnabled) {
      if (pool) {
        CYLWebViewPreloader.isEnabled = true;
        const reason = CYLWebViewPreloader.warmUp();
        this.message = reason === null ? 'Pool ON: engine warmed up' : 'Pool ON: ' + reason;
      } else {
        CYLWebViewPreloader.disable();
        this.message = 'Pool OFF';
      }
    }
    if (mapping !== CYLWebHostMapping.isEnabled) {
      if (mapping) {
        this.mappingReady = CYLWebHostMapping.enable(AppStorage.get<string>('cylHostMappings') ?? '').then((reason: string | null): void => {
          this.mappingSettled(true, reason);
        });
      } else {
        this.mappingReady = CYLWebHostMapping.disable().then((): void => {
          this.mappingSettled(false, null);
        });
      }
    }
  }

  // [EN] A changed mapping reloads the page; a failed `enable` takes its tag back. [CN] 映射改变后刷新页面；`enable` 失败则撤回其标签。
  private mappingSettled(on: boolean, reason: string | null): void {
    const outcome = cylMappingOutcome(on, reason, CYLWebHostMapping.proxyPort, CYLWebHostMapping.isEnabled,
      this.running || this.waiting !== undefined);
    this.message = outcome.message;
    if (outcome.untag && this.switchServed.includes('hostMapping')) {
      const flags = cylSwitchFlags(this.switchServed, this.switchSelected, 'hostMapping');
      this.showSwitches(this.switchServed, this.switchServed.filter((id: string, index: number): boolean => flags[index]));
    }
    if (outcome.reload) {
      try {
        this.controller.refresh();
      } catch (error) {
        // [EN] No page attached yet: the next load uses the new setting. [CN] 尚未挂载页面：下次加载使用新设置。
      }
    }
  }

  // [EN] The container reports the end of a load. [CN] 容器上报加载结束。
  // [EN] The end of a demo can make the browser again and change the mapping: both first. [CN] 示例结束可能重新创建浏览器并改变映射：先等两者完成。
  private async openCase(c: CYLCase): Promise<void> {
    try {
      await this.browserReady;
      await this.mappingReady;
      this.controller.loadUrl(cylExampleScenarioAddress(c));
    } catch (error) {
      this.mappingReady = Promise.resolve();
      this.message = (error as Error).message;
    }
  }

  // [EN] A load that throws ends the card as "did not run". [CN] 抛出异常的加载使卡片以“未运行”结束。
  private loadPending(c: CYLCase): void {
    try {
      this.controller.loadUrl(this.pendingUrl);
    } catch (error) {
      this.abandon(c, (error as Error).message);
    }
  }

  private pageEnded(url: string): void {
    const c = this.waiting;
    if (c === undefined) {
      return;
    }
    if (this.blankFirst) {
      if (url === CYL_BLANK_URL) {
        this.blankFirst = false;
        clearTimeout(this.blankTimer);
        this.loadPending(c);
      }
      return;
    }
    if (url === CYL_BLANK_URL) {
      return;
    }
    const id = this.runId;
    // [EN] A second for scripts that build the page after the load event; a card whose pass is a failed load waits for the failure to be reported.
    // [CN] 留一秒给 load 事件之后才构建页面的脚本；以加载失败为通过的卡片则等待失败被上报。
    const wait = c.expectLoadFail ? CYL_LOAD_FAIL_GRACE_MS : (c.probes.length === 0 ? CYL_NO_PROBE_SETTLE_MS : CYL_PROBE_SETTLE_MS);
    setTimeout((): void => {
      if (this.runId !== id || this.waiting !== c) {
        return;
      }
      if (c.expectLoadFail || c.probes.length === 0) {
        this.finish(c, cylRunRows(c.expectLoadFail, true, '', []));
        return;
      }
      cylExampleRunProbes(this.controller, c.probes, (): boolean => Date.now() < this.runDeadline).then((rows: CYLRunRow[]): void => {
        if (this.runId === id && this.waiting === c) {
          this.finish(c, cylRunRows(false, true, '', rows));
        }
      });
    }, wait);
  }

  // [EN] The container reports a failed load. [CN] 容器上报加载失败。
  private pageFailed(url: string, description: string): void {
    const c = this.waiting;
    if (c === undefined || this.blankFirst || url === CYL_BLANK_URL) {
      return;
    }
    this.finish(c, cylRunRows(c.expectLoadFail, false, description.length > 0 ? description : 'load failed',
      c.probes.map((p: CYLCaseProbe): CYLRunRow => cylProbeRow(p.id, false, ''))));
  }

  private async runSingle(c: CYLCase): Promise<void> {
    if (this.running) {
      return;
    }
    this.running = true;
    this.message = cylRunningText(c.title, false);
    await this.runOne(c);
    if (this.message.startsWith('Running')) {
      this.message = '';
    }
    this.restoreMapping();
    this.running = false;
  }

  private async runAll(): Promise<void> {
    if (this.running) {
      return;
    }
    this.running = true;
    const queue = cylRunAllQueue(this.cases);
    const others: string[] = [];
    for (let i = 0; i < queue.length; i++) {
      this.message = cylRunAllProgress(i, queue.length, queue[i].title);
      await this.runOne(queue[i]);
      if (this.notRun.length > 0) {
        others.push(queue[i].title + ': ' + this.notRun);
      }
    }
    this.restoreMapping();
    this.running = false;
    this.message = cylRunAllDone(queue.length, others);
  }

  private chipColor(status: string): string {
    if (status === CYL_STATUS_PASSED) {
      return '#2E9E5B';
    }
    if (status === CYL_STATUS_FAILED) {
      return '#D64545';
    }
    if (status === CYL_STATUS_MANUAL) {
      return '#C98A12';
    }
    if (status === CYL_STATUS_NOT_PORTED || status === CYL_STATUS_NOT_AVAILABLE) {
      return '#6F7B8B';
    }
    return '#4A7FD1';
  }

  @Builder
  chip(status: string) {
    Text(cylStatusTitle(status))
      .fontSize(12)
      .fontColor(Color.White)
      .backgroundColor(this.chipColor(status))
      .borderRadius(10)
      .padding({ left: 8, right: 8, top: 2, bottom: 2 })
  }

  @Builder
  summaryStrip() {
    Row({ space: 12 }) {
      Text(cylSummaryOf(this.cases, this.verdicts)).fontSize(14).fontWeight(FontWeight.Bold)
        .fontColor($r('sys.color.font_primary')).layoutWeight(1)
      Button('Run all automated').height(32).fontSize(13).enabled(!this.running).onClick((): void => {
        this.runAll();
      })
    }.width('100%')
  }

  @Builder
  cardList() {
    Column({ space: 8 }) {
      this.summaryStrip()
      if (this.message.length > 0) {
        Text(this.message).fontSize(12).fontColor($r('sys.color.font_secondary')).width('100%')
      }
      List({ space: 8 }) {
        ListItem() {
          Column({ space: 8 }) {
            Text(this.showcaseWord('Showcase', '展示')).fontSize(13).fontWeight(FontWeight.Bold)
              .fontColor($r('sys.color.font_secondary')).width('100%').margin({ top: 8 })
            ForEach(this.testData.showcase, (demo: CYLShowcaseDemo) => {
              CYLExampleShowcaseCard({
                title: cylPickText(demo.title, this.testData.locale),
                where: cylShowcaseWhere(demo, this.testData.locale),
                promise: cylPickText(demo.promise, this.testData.locale),
                switchesTitle: this.showcaseWord('Switches used (highlighted = on)', '用到的开关（高亮 = 开启）'),
                noSwitchesText: this.showcaseWord('None: nothing to turn on or off', '无：没有需要开关的功能'),
                compareLine: cylShowcaseCompareLine(demo, this.testData.locale),
                openTitle: this.showcaseWord('Open demo', '打开示例'),
                tags: this.showcaseTags.get(demo.id),
                busy: this.running,
                onOpen: (): void => {
                  this.openShowcase(demo, true);
                }
              })
            }, (demo: CYLShowcaseDemo): string => demo.id)
          }
        }
        ForEach(this.cases, (c: CYLCase, index: number) => {
          ListItem() {
            Column({ space: 4 }) {
              if (cylSectionTitle(this.cases, index).length > 0) {
                Text(cylSectionTitle(this.cases, index)).fontSize(13).fontWeight(FontWeight.Bold)
                  .fontColor($r('sys.color.font_secondary')).width('100%').margin({ top: 8 })
              }
              Column({ space: 4 }) {
                Row() {
                  Text(c.title).fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('sys.color.font_primary'))
                    .layoutWeight(1)
                  this.chip(cylStatusOf(c, this.verdictOf(c)))
                }.width('100%')
                Text(c.summary).fontSize(13).fontColor($r('sys.color.font_secondary')).width('100%')
              }
              .padding(12)
              .backgroundColor($r('sys.color.comp_background_primary'))
              .borderRadius(12)
              .onClick((): void => {
                this.open(c);
              })
            }
          }
        }, (c: CYLCase): string => c.id + ':' + this.verdictOf(c))  // [EN] The verdict is in the key: `chip` takes its status by value and is not redrawn otherwise. [CN] 结论写进 key：`chip` 按值接收状态，否则不会重绘。
        ListItem() {
          Column({ space: 4 }) {
            Text('Switches').fontSize(13).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_secondary'))
              .width('100%').margin({ top: 8 })
            CYLTagListView({ tagList: this.pageRuleList }).width('100%').height(56)
            CYLSearchNavigationTitleBar({ searchBarView: this.includedBar })
            CYLSearchNavigationTitleBar({ searchBarView: this.excludedBar })
            if (this.pageRuleMessage.length > 0) {
              Text(this.pageRuleMessage).fontSize(12).fontColor($r('sys.color.font_secondary')).width('100%')
            }
            CYLTagListView({ tagList: this.eventSwitchList }).width('100%').height(56)
            if (this.eventLineCount > 0) {
              CYLTagListView({ tagList: this.eventLineList }).width('100%').height(200)
            }
            Text(cylUnservedText(this.testData.toggleTitles, this.testData.unserved)).fontSize(12)
              .fontColor($r('sys.color.font_secondary')).width('100%')
          }
        }
      }.layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  section(title: string, body: string) {
    if (body.length > 0) {
      Column({ space: 2 }) {
        Text(title).fontSize(13).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_secondary'))
        Text(body).fontSize(15).fontColor($r('sys.color.font_primary'))
      }.width('100%').alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  detail(c: CYLCase) {
    Scroll() {
      Column({ space: 10 }) {
        Button('< Back').height(32).fontSize(13).onClick((): void => {
          this.selectedId = '';
          this.message = '';
        })
        Text(c.title).fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary')).width('100%')
        Row() {
          this.chip(cylStatusOf(c, this.verdictOf(c)))
        }.width('100%')
        if (cylIsChecklist(c)) {
          // [EN] A manual case is a checklist: do this, then look for that. [CN] 手动用例是清单：先做这些，再看那些。
          ForEach(cylChecklist(c), (line: CYLChecklistLine) => {
            Column({ space: 2 }) {
              Text(line.label).fontSize(13).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_secondary'))
              ForEach(line.items, (item: string) => {
                Text('\u2610  ' + item).fontSize(15).fontColor($r('sys.color.font_primary'))
              })
            }.width('100%').alignItems(HorizontalAlign.Start)
          })
          this.section('What it proves', c.proves)
        } else {
          this.section('What happens', c.situation)
          this.section('What you should see', c.expect)
          this.section('What it proves', c.proves)
        }
        if (c.automatedBy.length > 0) {
          Text(cylCoveredText(c.automatedBy)).fontSize(13).fontWeight(FontWeight.Bold)
            .fontColor($r('sys.color.font_secondary')).width('100%')
        } else if (c.notPorted) {
          Text(CYL_NOT_PORTED_TEXT).fontSize(13).fontWeight(FontWeight.Bold)
            .fontColor($r('sys.color.font_secondary')).width('100%')
        } else if (cylIsChecklist(c)) {
          this.checklistButtons(c)
        } else if (c.todo.length > 0) {
          Text('Cannot run yet: ' + c.todo).fontSize(13).fontColor($r('sys.color.font_secondary')).width('100%')
        } else {
          this.switchesBlock(c)
          if (!c.available) {
            Text('Cannot run yet: ' + c.reason).fontSize(13).fontColor($r('sys.color.font_secondary')).width('100%')
          } else {
            if (cylHasField(c)) {
              Text(cylFieldLabel(c)).fontSize(13).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_secondary'))
              CYLSearchNavigationTitleBar({ searchBarView: this.mappingBar })
            }
            this.runner(c)
          }
        }
      }.width('100%').padding({ bottom: 24 })
    }.layoutWeight(1)
  }

  // [EN] The switches a card uses: the ones this platform serves as tags, the others named as not available (never shown as on). [CN] 卡片用到的开关：本平台可提供的显示为标签，其余列为不可用（绝不显示为开启）。
  @Builder
  switchesBlock(c: CYLCase) {
    Column({ space: 4 }) {
      Text('Switches it uses (on = highlighted)').fontSize(13).fontWeight(FontWeight.Bold)
        .fontColor($r('sys.color.font_secondary'))
      if (cylSwitchUse(c, this.testData.unserved).all.length === 0) {
        Text('None: every switch is off for this scenario.').fontSize(14).fontColor($r('sys.color.font_primary'))
      }
      if (cylSwitchUse(c, this.testData.unserved).served.length > 0) {
        CYLTagListView({ tagList: this.switchList }).width('100%').height(96)
      }
      if (cylSwitchUse(c, this.testData.unserved).unserved.length > 0) {
        Text(cylUnservedLine(cylSwitchUse(c, this.testData.unserved), this.testData.toggleTitles)).fontSize(12)
          .fontColor($r('sys.color.font_secondary'))
      }
      if (cylCompareSwitch(c).length > 0) {
        Text(cylCompareLine(c, this.testData.toggleTitles)).fontSize(13).fontColor($r('sys.color.font_secondary'))
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  // [EN] The buttons of a manual case: I saw it / I did not set the status. 'Open the page' is only this example's helper. [CN] 手动用例的按钮：I saw it / I did not 设置状态。“Open the page”只是本示例的辅助。
  @Builder
  checklistButtons(c: CYLCase) {
    Column({ space: 8 }) {
      Button('Open the page').height(32).fontSize(13).onClick((): void => {
        this.endShowcase();
        this.showsPanel = false;
        this.openCase(c);
      })
      Row({ space: 8 }) {
        Button('I saw it').height(32).fontSize(13).layoutWeight(1).onClick((): void => {
          this.setVerdict(c, cylManualVerdict(true));
        })
        Button('I did not').height(32).fontSize(13).layoutWeight(1).onClick((): void => {
          this.setVerdict(c, cylManualVerdict(false));
        })
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  // [EN] Run once, and Compare ON vs OFF when the case has a compare switch; the compare button is disabled with the plain reason
  //      where it cannot run. [CN] 运行一次；用例有对比开关时显示 Compare ON vs OFF，无法运行时禁用并给出明确原因。
  // [EN] The compare switch counts as not flippable until the compare run (flip, load again, run twice) is written for HarmonyOS: the
  //      tags can be switched by hand and Run pressed twice. [CN] 在鸿蒙的对比运行（切换、重新加载、运行两次）写好之前，对比开关视为不可切换：
  //      可手动切换标签并按两次 Run。
  private compareBlocked(c: CYLCase): Map<string, string> {
    const blocked = new Map<string, string>(this.testData.unserved);
    const key = cylCompareSwitch(c);
    if (key.length > 0 && !blocked.has(key)) {
      blocked.set(key, 'the compare run is not written for HarmonyOS yet: switch the tag by hand and press Run twice');
    }
    return blocked;
  }

  @Builder
  runner(c: CYLCase) {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Button('Run').height(32).fontSize(13).enabled(!this.running).onClick((): void => {
          this.runSingle(c);
        })
        if (cylCompareSwitch(c).length > 0) {
          Button('Compare ON vs OFF').height(32).fontSize(13).enabled(cylCompareState(c, this.compareBlocked(c)).enabled)
        }
        if (c.group === 'localServer') {
          // [EN] Stops the example's server and starts it again (a new listener): run the card again to see that it answers. [CN] 停止示例的服务器并重新启动（新的监听）：再次运行卡片即可看到它仍能应答。
          Button('Restart server').height(32).fontSize(13).enabled(!this.running).onClick((): void => {
            this.restartServer();
          })
        }
      }
      if (cylCompareState(c, this.compareBlocked(c)).text.length > 0) {
        Text(cylCompareState(c, this.compareBlocked(c)).text).fontSize(12).fontColor($r('sys.color.font_secondary'))
          .width('100%')
      }
      if (this.message.length > 0) {
        Text(this.message).fontSize(12).fontColor($r('sys.color.font_secondary')).width('100%')
      }
      if (this.summary.length > 0) {
        Text(this.summary).fontSize(16).fontWeight(FontWeight.Bold)
          .fontColor(this.summaryOk ? '#2E9E5B' : '#D64545').width('100%')
        Text('Result  ' + cylScore(this.rows)).fontSize(14).fontWeight(FontWeight.Bold)
          .fontColor($r('sys.color.font_primary')).width('100%')
        ForEach(this.rows, (o: CYLRunRow) => {
          Row({ space: 6 }) {
            Text(o.ok ? '\u2713' : '\u2717').fontColor(o.ok ? '#2E9E5B' : '#D64545').fontSize(16).width(22)
            Column() {
              Text(o.label).fontSize(13).fontColor($r('sys.color.font_primary'))
              if (o.value.length > 0) {
                Text(o.value).fontSize(11).fontColor($r('sys.color.font_secondary')).maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          }.width('100%')
        })
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  testPanel() {
    Column() {
      if (this.selectedId.length === 0) {
        this.cardList()
      } else {
        this.detail(this.selected() as CYLCase)
      }
    }
    .padding(16)
    .width('100%')
    .height('100%')
  }

  build() {
    Stack() {
    Column() {
      // [EN] The top-right button of `topRightButton` (the title; its SF Symbol icon has no image here). [CN] 数据文件 `topRightButton` 的右上角按钮（标题；其 SF Symbol 图标在此没有对应图片）。
      Row() {
        Blank()
        Button(this.buttonTitle).height(36).margin({ right: 12 }).onClick((): void => {
          this.showsPanel = true;
        })
      }
      .width('100%')
      if (this.bannerId.length > 0) {
        CYLExampleShowcaseBanner({
          title: this.showcaseWord('What to look at', '看什么'),
          caption: this.bannerCaption,
          hideTitle: this.showcaseWord('Hide', '隐藏'),
          stateLine: this.bannerState,
          flipLabel: this.bannerFlip,
          busy: this.running,
          onHide: (): void => {
            this.endShowcase();
          },
          onFlip: (): void => {
            const demo = this.testData.showcase.find((d: CYLShowcaseDemo): boolean => d.id === this.bannerId);
            if (demo !== undefined) {
              this.openShowcase(demo, !this.bannerCompareOn);
            }
          }
        })
      }
      Column() {
        if (this.browserVisible) {
          this.browser()
        }
      }.layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    // [EN] Over the browser, which stays attached for later card runs. [CN] 覆盖在浏览器之上；浏览器保持挂载，供之后运行卡片使用。
    if (this.compareUrl.length > 0) {
      CYLExampleShowcaseCompare({
        url: this.compareUrl,
        title: cylPickText(this.compareDemo.title, this.testData.locale),
        caption: cylPickText(this.compareDemo.caption, this.testData.locale),
        bannerTitle: this.showcaseWord('What to look at', '看什么'),
        hideTitle: this.showcaseWord('Hide', '隐藏'),
        closeTitle: this.showcaseWord('Close', '关闭'),
        halfTitles: cylShowcaseHalfTitles(this.testData.toggleTitles.get(this.compareDemo.compareSwitch) ??
          this.compareDemo.compareSwitch),
        origins: AppStorage.get<string>('cylTestOrigins'),
        onClose: (): void => {
          this.endShowcase();
        }
      })
    }
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.showsPanel, this.testPanel(), { height: SheetSize.LARGE, showClose: true, title: { title: 'Test' } })
  }

  @Builder
  browser() {
    CYLWebViewContainer({
      src: this.showcaseStartUrl.length > 0 ? this.showcaseStartUrl : (this.testUrl ?? $rawfile('web/index.html')),
      controller: this.controller,
      config: this.config,
      addressBar: this.addressBar,
      pageLifecycle: this.pageLifecycle,
      onEngineCreated: (engine: CYLJSBridgeEngine): void => {
        // [EN] After the start page's load was asked for. [CN] 在起始页的加载请求发出之后。
        const ready = this.browserReadyDone;
        setTimeout((): void => this.browserAttached(ready), 100);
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
        this.pageEnded(url);
      },
      onAddressChange: (url: string): void => {
        hilog.info(0x0000, 'CYLWebViewDemo', 'address %{public}s', url);
      },
      onPageLoadFailed: (url: string, description: string): void => {
        hilog.info(0x0000, 'CYLWebViewDemo', 'load failed %{public}s %{public}s', url, description);
        this.pageFailed(url, description);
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
