import { webview } from '@kit.ArkWeb';
import { bundleManager, common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  CYLJSBridgeConfig, CYLJSBridgeEngine, CYLWebViewContainer, cylWebViewAddressBar, cylWebViewPageLifecycle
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
import { CYLExampleLocalServer } from './CYLExampleLocalServer';
import {
  CYL_LOAD_FAIL_GRACE_MS, CYL_PROBE_SETTLE_MS, CYL_SCENARIO_TIMEOUT_MS, CYL_VERDICT_FAILED, CYL_VERDICT_NONE, CYLCase, CYLChecklistLine, CYLProbeOutcome,
  CYL_STATUS_FAILED, CYL_STATUS_MANUAL, CYL_STATUS_NOT_AVAILABLE, CYL_STATUS_NOT_PORTED, CYL_STATUS_PASSED,
  cylChecklist, cylCompareState, cylCounts, cylIsAutomated, cylIsChecklist, cylManualVerdict, cylOutcomeLine,
  cylLoadFailVerdict, cylOutcomeMark, cylRunSummary, cylStatusOf, cylVerdictOf
} from './CYLExampleScenarioLogic';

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
  // [EN] The Test panel v2 (docs/Example-Test-Panel.md, "Panel v2"): the shared data, the cards, the verdict of each card
  //      and the card whose detail is open. The logic (status, wording, comparison) is CYLExampleScenarioLogic.ts.
  // [CN] 测试面板 v2（docs/Example-Test-Panel.md「Panel v2」）：共用数据、卡片、每张卡片的结论，以及已展开详情的卡片。
  //      逻辑（状态、措辞、对比）在 CYLExampleScenarioLogic.ts。
  @State private showsPanel: boolean = false;
  @State private buttonTitle: string = 'Test';
  @State private cases: CYLCase[] = [];
  @State private verdicts: Map<string, string> = new Map<string, string>();
  @State private selectedId: string = '';
  @State private outcomes: CYLProbeOutcome[] = [];
  @State private message: string = '';
  @State private running: boolean = false;
  private testData: CYLExampleTestData = new CYLExampleTestData();
  private switchList: CYLTagListState = cylExampleTagList();
  // [EN] The host mapping input: the example's CYLSearch field, prefilled from the case's `mapping`. [CN] 主机映射输入框：示例的 CYLSearch 输入框，按用例的 `mapping` 预填。
  private mappingBar: CYLSearchBarView = new CYLSearchBarView();
  private waiting: CYLCase | undefined = undefined;
  private waitingDone: (() => void) | undefined = undefined;
  private waitingTimer: number = -1;

  aboutToAppear(): void {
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

  // [EN] Opens the detail of a card: the switches it uses as the example's tags (all disabled here, with the reason as
  //      subtitle) and the host mapping field prefilled. [CN] 打开卡片详情：它使用的开关（沿用示例的标签；这里全部不可用，副标题为原因）
  //      与按用例预填的主机映射输入框。
  private open(c: CYLCase): void {
    this.selectedId = c.id;
    this.outcomes = [];
    this.message = '';
    const titles = c.switches.map((id: string): string => this.testData.toggleTitles.get(id) ?? id);
    this.switchList.menuDataSource = cylExampleSwitchSource(titles,
      c.switches.map((id: string): string => this.testData.unserved.get(id) ?? ''),
      c.switches.map((id: string): boolean => !this.testData.unserved.has(id)));
    this.switchList.reloadMenuData();
    this.mappingBar.setText(c.mapping, false);
  }

  // [EN] Loads the card's address in this tab and resolves when its checks have run, its failed load was reported or after
  //      30 s. A "Local server" card starts the example's own server first. HarmonyOS serves no switch, so `switches`
  //      cannot be applied: the page runs as the library is. [CN] 在本标签页加载卡片地址；检查项执行完毕、报告了加载失败或 30 秒后结束。
  //      “Local server”卡片先启动示例自己的服务器。鸿蒙不提供任何开关，因此 `switches` 无法应用：页面按库的现状运行。
  private runOne(c: CYLCase): Promise<void> {
    return new Promise<void>((resolve: () => void): void => {
      this.waiting = c;
      this.waitingDone = resolve;
      this.outcomes = [];
      this.message = c.title + ': loading';
      this.waitingTimer = setTimeout((): void => {
        this.conclude(c, CYL_VERDICT_FAILED, c.title + ': timed out after ' + CYL_SCENARIO_TIMEOUT_MS / 1000 + ' s');
      }, CYL_SCENARIO_TIMEOUT_MS);
      this.startAndLoad(c);
    });
  }

  private async startAndLoad(c: CYLCase): Promise<void> {
    try {
      if (c.group === 'localServer') {
        await CYLExampleLocalServer.start(this.getUIContext().getHostContext() as common.Context);
      }
      const address = cylExampleScenarioAddress(c);
      this.message = c.title + ': loading ' + address;
      this.controller.loadUrl(address);
    } catch (error) {
      this.conclude(c, CYL_VERDICT_FAILED, c.title + ': ' + (error as Error).message);
    }
  }

  // [EN] Ends the run of `c` once: its verdict and message, then the caller's `resolve`. [CN] 结束 `c` 的运行（只执行一次）：结论与说明，然后调用 `resolve`。
  private conclude(c: CYLCase, verdict: string, message: string): void {
    if (this.waiting !== c) {
      return;
    }
    const done = this.waitingDone;
    this.waiting = undefined;
    this.waitingDone = undefined;
    clearTimeout(this.waitingTimer);
    this.setVerdict(c, verdict);
    this.message = message;
    if (done !== undefined) {
      done();
    }
  }

  private pageEnded(): void {
    const c = this.waiting;
    if (c === undefined) {
      return;
    }
    if (c.expectLoadFail) {
      // [EN] The failure is reported before the end of the load; if none came, the page loaded and the card fails. [CN] 失败会在加载结束之前报告；若没有，则页面加载成功，卡片失败。
      clearTimeout(this.waitingTimer);
      this.waitingTimer = setTimeout((): void => {
        this.conclude(c, cylLoadFailVerdict(false), c.title + ': the page loaded, a failed load was expected');
      }, CYL_LOAD_FAIL_GRACE_MS);
      return;
    }
    // [EN] The page's own scripts (fetch, XHR, a form in a frame) answer after the load ended: wait before the checks. [CN] 页面自己的脚本（fetch、XHR、frame 中的表单）在加载结束后才返回：先等待再执行检查。
    setTimeout((): void => {
      if (this.waiting !== c) {
        return;
      }
      cylExampleRunProbes(this.controller, c.probes, c.group).then((outcomes: CYLProbeOutcome[]): void => {
        if (this.waiting !== c) {
          return;
        }
        this.outcomes = outcomes;
        this.conclude(c, cylVerdictOf(outcomes), c.title + ': ' + cylRunSummary(outcomes));
      });
    }, CYL_PROBE_SETTLE_MS);
  }

  // [EN] The container reports the failure of the main frame: a pass for a card that expects it, a failure otherwise. [CN] 容器报告主 frame 的加载失败：对期望失败的卡片是通过，否则是失败。
  private loadFailed(url: string, description: string): void {
    const c = this.waiting;
    if (c === undefined) {
      return;
    }
    if (c.expectLoadFail) {
      this.conclude(c, cylLoadFailVerdict(true), c.title + ': the load failed as this card expects: ' + description);
    } else {
      this.conclude(c, CYL_VERDICT_FAILED, c.title + ': load failed: ' + description);
    }
  }

  private async restartServer(): Promise<void> {
    const before = CYLExampleLocalServer.port;
    try {
      await CYLExampleLocalServer.stop();
      const port = await CYLExampleLocalServer.start(this.getUIContext().getHostContext() as common.Context);
      this.message = 'Server restarted: port ' + before + ' -> ' + port + '. Run the card again.';
    } catch (error) {
      this.message = 'Server restart failed: ' + (error as Error).message;
    }
  }

  private async runAll(): Promise<void> {
    this.running = true;
    for (const c of this.cases.filter(cylIsAutomated)) {
      await this.runOne(c);
    }
    this.running = false;
    this.message = 'Run all automated: finished';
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
    Text(status)
      .fontSize(12)
      .fontColor(Color.White)
      .backgroundColor(this.chipColor(status))
      .borderRadius(10)
      .padding({ left: 8, right: 8, top: 2, bottom: 2 })
  }

  @Builder
  summaryStrip() {
    Row({ space: 12 }) {
      Text('Passed ' + cylCounts(this.cases, this.verdicts).passed).fontColor('#2E9E5B').fontSize(14)
      Text('Failed ' + cylCounts(this.cases, this.verdicts).failed).fontColor('#D64545').fontSize(14)
      Text('Not run ' + cylCounts(this.cases, this.verdicts).notRun).fontSize(14)
        .fontColor($r('sys.color.font_secondary'))
      Blank()
      Button('Run all automated').height(32).fontSize(13).enabled(!this.running).onClick((): void => {
        this.runAll();
      })
    }.width('100%')
  }

  @Builder
  cardList() {
    Column({ space: 8 }) {
      this.summaryStrip()
      Text(this.message).fontSize(12).fontColor($r('sys.color.font_secondary')).width('100%')
      List({ space: 8 }) {
        ForEach(this.cases, (c: CYLCase) => {
          ListItem() {
            Column({ space: 4 }) {
              Row() {
                Text(c.title).fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('sys.color.font_primary'))
                  .layoutWeight(1)
                this.chip(cylStatusOf(c, this.verdictOf(c)))
              }.width('100%')
              Text(c.summary).fontSize(13).fontColor($r('sys.color.font_secondary')).width('100%')
              if (!c.available) {
                Text(c.reason).fontSize(12).fontColor($r('sys.color.font_secondary')).width('100%')
              }
            }
            .padding(12)
            .backgroundColor($r('sys.color.comp_background_primary'))
            .borderRadius(12)
            .onClick((): void => {
              this.open(c);
            })
          }
        }, (c: CYLCase): string => c.id)
      }.layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  section(title: string, body: string) {
    if (body.length > 0) {
      Column({ space: 2 }) {
        Text(title).fontSize(13).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
        Text(body).fontSize(13).fontColor($r('sys.color.font_secondary'))
      }.width('100%').alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  detail(c: CYLCase) {
    Scroll() {
      Column({ space: 10 }) {
        Row({ space: 8 }) {
          Button('Back').height(32).fontSize(13).onClick((): void => {
            this.selectedId = '';
            this.message = '';
          })
          Text(c.title).fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('sys.color.font_primary'))
            .layoutWeight(1)
          this.chip(cylStatusOf(c, this.verdictOf(c)))
        }.width('100%')
        if (!c.available) {
          Text(c.reason).fontSize(13).fontColor($r('sys.color.font_secondary')).width('100%')
        }
        this.section('What happens', c.situation)
        this.section('What you should see', c.expect)
        this.section('What it proves', c.proves)
        if (c.switches.length > 0) {
          Text('Switches it uses').fontSize(13).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
          CYLTagListView({ tagList: this.switchList }).width('100%').height(96)
        }
        if (c.mapping.length > 0) {
          Text('Host mapping').fontSize(13).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
          CYLSearchNavigationTitleBar({ searchBarView: this.mappingBar })
          if (c.mappingHint.length > 0) {
            Text(c.mappingHint).fontSize(12).fontColor($r('sys.color.font_secondary')).width('100%')
          }
        }
        if (c.notPorted) {
          Text('Not ported: no buttons, nothing to run on this platform.').fontSize(13)
            .fontColor($r('sys.color.font_secondary')).width('100%')
        } else if (c.available && cylIsChecklist(c)) {
          this.checklist(c)
        } else if (c.available) {
          this.runner(c)
        }
      }.width('100%').padding({ bottom: 24 })
    }.layoutWeight(1)
  }

  // [EN] The checklist of a manual case: the Do and You should see lines, then the person's verdict. [CN] 手动用例的检查清单：Do 与 You should see 两行，随后是使用者的结论。
  @Builder
  checklist(c: CYLCase) {
    Column({ space: 8 }) {
      ForEach(cylChecklist(c), (line: CYLChecklistLine) => {
        this.section(line.label, line.text)
      })
      Button('Open the page').height(32).fontSize(13).onClick((): void => {
        this.controller.loadUrl(cylExampleScenarioAddress(c));
        this.showsPanel = false;
      })
      Row({ space: 8 }) {
        Button('I saw it').height(32).fontSize(13).onClick((): void => {
          this.setVerdict(c, cylManualVerdict(true));
        })
        Button('I did not').height(32).fontSize(13).onClick((): void => {
          this.setVerdict(c, cylManualVerdict(false));
        })
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  // [EN] Run once, and Compare ON vs OFF: always shown; disabled with the plain reason where the key switch cannot be
  //      flipped (HarmonyOS serves none), so only the single run exists here. [CN] 运行一次，以及 Compare ON vs OFF：始终显示；关键开关
  //      无法切换时禁用并给出明确原因（鸿蒙一个也不提供），因此这里只能单次运行。
  @Builder
  runner(c: CYLCase) {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Button('Run').height(32).fontSize(13).enabled(!this.running).onClick((): void => {
          this.runOne(c);
        })
        Button('Compare ON vs OFF').height(32).fontSize(13).enabled(cylCompareState(c, this.testData.unserved).enabled)
        if (c.group === 'localServer') {
          // [EN] Stops the example's server and starts it again (a new listener): run the card again to see that it answers. [CN] 停止示例的服务器并重新启动（新的监听）：再次运行卡片即可看到它仍能应答。
          Button('Restart server').height(32).fontSize(13).enabled(!this.running).onClick((): void => {
            this.restartServer();
          })
        }
      }
      Text(cylCompareState(c, this.testData.unserved).text).fontSize(12).fontColor($r('sys.color.font_secondary'))
        .width('100%')
      Text(this.message).fontSize(12).fontColor($r('sys.color.font_secondary')).width('100%')
      ForEach(this.outcomes, (o: CYLProbeOutcome) => {
        Row({ space: 6 }) {
          Text(cylOutcomeMark(o)).fontColor(o.passed ? '#2E9E5B' : '#D64545').fontSize(14)
          Text(cylOutcomeLine(o)).fontSize(13).fontColor($r('sys.color.font_primary')).layoutWeight(1)
        }.width('100%')
      })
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
    Column() {
      // [EN] The top-right button of `topRightButton` (the title; its SF Symbol icon has no image here). [CN] 数据文件 `topRightButton` 的右上角按钮（标题；其 SF Symbol 图标在此没有对应图片）。
      Row() {
        Blank()
        Button(this.buttonTitle).height(36).margin({ right: 12 }).onClick((): void => {
          this.showsPanel = true;
        })
      }
      .width('100%')
      this.browser()
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.showsPanel, this.testPanel(), { height: SheetSize.LARGE, showClose: true, title: { title: 'Test' } })
  }

  @Builder
  browser() {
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
        this.pageEnded();
      },
      onAddressChange: (url: string): void => {
        hilog.info(0x0000, 'CYLWebViewDemo', 'address %{public}s', url);
      },
      onPageLoadFailed: (url: string, description: string): void => {
        hilog.info(0x0000, 'CYLWebViewDemo', 'load failed %{public}s %{public}s', url, description);
        this.loadFailed(url, description);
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
