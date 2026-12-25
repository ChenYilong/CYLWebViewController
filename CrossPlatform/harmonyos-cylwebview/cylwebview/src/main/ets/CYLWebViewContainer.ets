import { webview } from '@kit.ArkWeb';
import {
  CYLPlaceholderAction,
  CYLPlaceholderActionHandler,
  CYLPlaceholderActions,
  CYLPlaceholderHUD,
  CYLPlaceholderHUDProgressStyle,
  CYLPlaceholderHUDTopBarView,
  CYLPlaceholderScenarioCatalog,
  CYLPlaceholderStackView,
  CYLPlaceholderStackViewModel,
  CYLSearchBarComponent,
  CYLSearchBarPreset,
  CYLSearchBarView,
  CYLSearchBarViewDelegate,
  CYLSearchRefreshComponent,
  CYLSearchURLCompletion,
  CYLSearchView,
  LifecycleRegistry
} from 'cyl-search-view-controller';
import { CYLJSBridgeConfig, CYLJSBridgeEngine } from './CYLJSBridgeEngine';
import { CYLWebView, cylAskToResubmit } from './CYLWebView';
import { cylHistoryStepAllowed } from './CYLWebViewAddress';
import { CYLWebViewPage, CYLWebViewPageCleanups, CYLWebViewPageLifecycle, cylKeepsServerPage } from './CYLWebViewPageLifecycle';

// [EN] The teardown blocks of a page are those of CYLDeallocBlockExecutor's registry for it (`LifecycleRegistry`,
//      re-exported by cyl-search-view-controller).
// [CN] 页面的 teardown block 即 CYLDeallocBlockExecutor 为该页面提供的注册表中的 block（`LifecycleRegistry`，由
//      cyl-search-view-controller 重新导出）。
class CYLWebViewDeallocCleanups implements CYLWebViewPageCleanups {
  count(page: CYLWebViewPage): number {
    return LifecycleRegistry.of(page).blockCount;
  }

  add(page: CYLWebViewPage, cleanup: () => void, key: string | undefined): number {
    return LifecycleRegistry.of(page).addDeallocCallback<CYLWebViewPage>((): void => cleanup(), { key: key });
  }

  cancel(page: CYLWebViewPage, identifier: number): boolean {
    return LifecycleRegistry.of(page).cancelDeallocCallback({ identifier: identifier });
  }

  run(page: CYLWebViewPage): void {
    LifecycleRegistry.of(page).runDealloc();
  }
}

/**
 * [EN] The page lifecycle of a `CYLWebViewContainer`, kept with CYLDeallocBlockExecutor (Android:
 *      `CYLWebViewContainer.pageLifecycle`). Keep the object, give it to the container (`pageLifecycle`), and register what
 *      a page holds: `addPageCleanup(() => { … })`, `cancelPageCleanup(identifier)`.
 * [CN] `CYLWebViewContainer` 的页面生命周期，由 CYLDeallocBlockExecutor 管理（Android：`CYLWebViewContainer.pageLifecycle`）。
 *      保存该对象并传给容器（`pageLifecycle`），然后注册页面持有的内容：`addPageCleanup(() => { … })`、`cancelPageCleanup(identifier)`。
 */
export function cylWebViewPageLifecycle(): CYLWebViewPageLifecycle {
  return new CYLWebViewPageLifecycle(new CYLWebViewDeallocCleanups());
}

/**
 * [EN] The default address field of `CYLWebViewContainer` (Android: `CYLWebViewActivity.createAddressBar()`):
 *      CYLSearchViewController's `CYLSearchBarView` with the navigation preset and the library's URL field preset
 *      (`applyURLFieldInput()`: the URL keyboard, Go as the enter key, the whole text selected on focus, Cancel while
 *      editing), and the library's back and forward buttons (`showsBackForwardButtons`: back before the field, forward
 *      after it, in the library's default look), which the container enables from the history of the web view.
 *      Change the bar it returns (`backForwardButtonStyle`, or `showsBackForwardButtons = false`), or give the container
 *      a bar of your own.
 * [CN] `CYLWebViewContainer` 的默认地址栏（Android：`CYLWebViewActivity.createAddressBar()`）：CYLSearchViewController 的
 *      `CYLSearchBarView`，导航栏预设加上库的 URL 输入框预设（`applyURLFieldInput()`：URL 键盘、回车键为“前往”、
 *      获得焦点时全选、编辑时显示取消），以及库的后退与前进按钮（`showsBackForwardButtons`：后退在输入框之前、前进在其之后，
 *      使用库的默认外观），由容器根据 web view 的历史启用。可修改返回的搜索栏（`backForwardButtonStyle`，或
 *      `showsBackForwardButtons = false`），或给容器传入自己的搜索栏。
 */
export function cylWebViewAddressBar(): CYLSearchBarView {
  const bar = new CYLSearchBarView();
  bar.applyPreset(CYLSearchBarPreset.navigationField);
  bar.applyURLFieldInput();
  bar.showsBackForwardButtons = true;
  return bar;
}

/**
 * [EN] A container that shows one URL in a `CYLWebView` (the counterpart of Android's `CYLWebViewActivity`), with the
 *      parts of docs/instructions/lifecycle.md that CYLSearchViewController's HarmonyOS library (`cyl-search-view-controller`,
 *      the only dependency of this library) exposes, each through its public API only:
 *      - the address field: `CYLSearchBarView`, drawn by `CYLSearchBarComponent` above the page (`addressBar`); while a
 *        page loads its search button is the stop button (`isLoading`, `searchBarViewStopButtonClicked`); its back and
 *        forward buttons (`showsBackForwardButtons`) are enabled from the history of the web view (`canGoBack`,
 *        `canGoForward` from `accessBackward()` / `accessForward()`) and call `backward()` / `forward()`;
 *      - a failed load of the main frame: CYLTableViewPlaceHolder's `PageLoadFailed` scenario
 *        (`CYLPlaceholderScenarioCatalog.componentsForPageLoadFailed`: its icon and localized title, the address and the
 *        error text as the detail, and its Retry button), drawn by `CYLPlaceholderStackView` over the page;
 *      - pull to refresh: CYLRefresh through `CYLSearchView.setRefreshHandler` and `CYLSearchRefreshComponent`; it reloads.
 *        Only a drag that started with the page at its top may become a pull;
 *      - loading progress: CYLTableViewPlaceHolder's HUD (`CYLPlaceholderHUD.showProgress`) with
 *        `CYLPlaceholderHUDProgressStyle.TopBar`: a thin bar at the top edge of the page area, drawn by a
 *        `CYLPlaceholderHUDTopBarView` in this container's own Stack, above the Web component; not during a pull;
 *      - the lifecycle of the page: `pageLifecycle`, kept with CYLDeallocBlockExecutor (`LifecycleRegistry`).
 *      `CYLWebView` stays usable alone. The Back key is the page's: call `controller.accessBackward()` / `backward()` in `onBackPress`.
 * [CN] 用 `CYLWebView` 展示一个 URL 的容器（对应 Android 的 `CYLWebViewActivity`），包含 docs/instructions/lifecycle.md 中
 *      CYLSearchViewController 鸿蒙库（`cyl-search-view-controller`，本库唯一的依赖）已公开的各部分，且只使用其公开 API：
 *      - 地址栏：`CYLSearchBarView`，由 `CYLSearchBarComponent` 绘制在页面上方（`addressBar`）；页面加载期间其搜索按钮为
 *        停止按钮（`isLoading`、`searchBarViewStopButtonClicked`）；其后退与前进按钮（`showsBackForwardButtons`）根据
 *        web view 的历史启用（`canGoBack`、`canGoForward` 取自 `accessBackward()` / `accessForward()`），点击时调用
 *        `backward()` / `forward()`；
 *      - 主 frame 加载失败：CYLTableViewPlaceHolder 的 `PageLoadFailed` 场景
 *        （`CYLPlaceholderScenarioCatalog.componentsForPageLoadFailed`：其图标与本地化标题，地址与错误文字作为说明，以及
 *        “重试”按钮），由 `CYLPlaceholderStackView` 绘制并盖住网页；
 *      - 下拉刷新：CYLRefresh，经由 `CYLSearchView.setRefreshHandler` 与 `CYLSearchRefreshComponent`；触发后重新加载。
 *        只有开始时网页位于顶部的拖动才会成为下拉；
 *      - 加载进度：CYLTableViewPlaceHolder 的 HUD（`CYLPlaceholderHUD.showProgress`），样式为
 *        `CYLPlaceholderHUDProgressStyle.TopBar`：网页区域顶边的细进度条，由本容器自己的 Stack 中、位于 Web 组件之上的
 *        `CYLPlaceholderHUDTopBarView` 绘制；下拉刷新期间不显示；
 *      - 页面生命周期：`pageLifecycle`，由 CYLDeallocBlockExecutor（`LifecycleRegistry`）管理。
 *      `CYLWebView` 仍可单独使用。系统返回键由页面处理：在 `onBackPress` 中调用 `controller.accessBackward()` / `backward()`。
 */
@Component
export struct CYLWebViewContainer {
  @Prop src: string | Resource = '';
  /**
   * [EN] True keeps the page the server sent with a main frame answer of 401, 403 or 404: it counts as loaded. Default false:
   *      every status of 400 or more shows the error page. An answer with `Content-Length: 0` shows the error page. A change
   *      counts for the next answer, not for the page on screen.
   * [CN] 为 true 时保留主 frame 的 401、403、404 应答中服务器发来的页面，视为加载成功。默认 false：任何不小于 400 的状态码都显示错误页。
   *      `Content-Length: 0` 的应答仍显示错误页。修改从下一个应答起生效，不影响屏幕上的页面。
   */
  @Prop keepsServerErrorPage: boolean = false;
  controller: webview.WebviewController = new webview.WebviewController();
  config: CYLJSBridgeConfig = new CYLJSBridgeConfig();
  onEngineCreated: (engine: CYLJSBridgeEngine) => void = (engine: CYLJSBridgeEngine): void => {};
  onTitleChange: (title: string) => void = (title: string): void => {};
  onProgressChange: (progress: number) => void = (progress: number): void => {};

  /**
   * [EN] The address field; null for a page without one. The default is `cylWebViewAddressBar()`. The container sets
   *      itself as the bar's delegate.
   * [CN] 地址栏；为 null 时不显示。默认是 `cylWebViewAddressBar()`。容器会把自己设为该搜索栏的 delegate。
   */
  addressBar: CYLSearchBarView | null = cylWebViewAddressBar();

  /**
   * [EN] Turns what the user typed into the address to load. The default is CYLSearchViewController's scheme completion
   *      (`CYLSearchURLCompletion.completedURL`, as on Android): a text without a scheme gets http for `localhost` and
   *      IP literals, https otherwise. It is the rule a `CYLSearchView` records a URL field's history with.
   * [CN] 把用户输入的文本变为要加载的地址。默认使用 CYLSearchViewController 的协议补全
   *      （`CYLSearchURLCompletion.completedURL`，与 Android 相同）：没有协议的文本，`localhost` 与 IP 字面量补 http，
   *      其余补 https。`CYLSearchView` 记录 URL 输入框的历史时用的也是这条规则。
   */
  addressForInput: (text: string) => string = (text: string): string => CYLSearchURLCompletion.completedURL(text);

  /** [EN] A page starts to load (a reload too). [CN] 页面开始加载（刷新也是）。 */
  onPageBegin: (url: string) => void = (url: string): void => {};
  /** [EN] The load ended. [CN] 加载结束。 */
  onPageEnd: (url: string) => void = (url: string): void => {};
  /** [EN] The address of the page changed (a navigation was committed). [CN] 页面地址发生变化（导航已提交）。 */
  onAddressChange: (url: string) => void = (url: string): void => {};
  /** [EN] The main frame could not be loaded; the error page is shown. [CN] 主 frame 加载失败；已显示错误页。 */
  onPageLoadFailed: (url: string, description: string) => void = (url: string, description: string): void => {};
  /** [EN] `CYLWebView.onRenderProcessGone`. [CN] 即 `CYLWebView.onRenderProcessGone`。 */
  onRenderProcessGone: () => void = (): void => {};

  /**
   * [EN] The lifecycle of the page that is shown, kept with CYLDeallocBlockExecutor. A page start (a navigation or a
   *      reload) and the end of this component run the cleanups of the page that goes away, once. Whoever keeps
   *      something for a page registers its release here: `pageLifecycle.addPageCleanup(() => { … })`. The default is
   *      `cylWebViewPageLifecycle()`; give the container one you keep to reach it from outside. One per container: it ends with
   *      the component.
   * [CN] 当前页面的生命周期，由 CYLDeallocBlockExecutor 管理。页面开始加载（导航或刷新）以及本组件消失时，离开的页面的清理动作
   *      各执行一次。凡为某个页面保存了内容，都在这里注册释放动作：`pageLifecycle.addPageCleanup(() => { … })`。默认是
   *      `cylWebViewPageLifecycle()`；需要在外部访问时，给容器传入自己保存的对象。每个容器一个：它随组件结束。
   */
  pageLifecycle: CYLWebViewPageLifecycle = cylWebViewPageLifecycle();

  // [EN] The error page while a load has failed, else null: CYLTableViewPlaceHolder's `PageLoadFailed` components with
  //      the address and the error text as the detail. The title and Retry are the library's localized texts.
  // [CN] 加载失败期间的错误页，否则为 null：CYLTableViewPlaceHolder 的 `PageLoadFailed` 组件，地址与错误文字作为说明。
  //      标题与“重试”为库的本地化文字。
  @State private failure: CYLPlaceholderStackViewModel | null = null;
  // [EN] Bound to the Scroll around the page: CYLSearchView keeps the refresh state per scroller. [CN] 绑定到网页外层的 Scroll：CYLSearchView 按 scroller 保存刷新状态。
  private scroller: Scroller = new Scroller();
  private currentAddress: string = '';
  private pageAtTop: boolean = true;
  // [EN] Whether the page was at its top when the finger went down: only such a drag may become a pull.
  // [CN] 手指按下时网页是否位于顶部：只有这样的拖动才可以成为下拉。
  private dragStartedAtTop: boolean = true;
  // [EN] CYLTableViewPlaceHolder's HUD, one per container, with the top bar style: the `CYLPlaceholderHUDTopBarView` of
  //      build() draws its bar, so it needs no window (`containerView`).
  // [CN] CYLTableViewPlaceHolder 的 HUD，每个容器一个，样式为顶部进度条：进度条由 build() 中的
  //      `CYLPlaceholderHUDTopBarView` 绘制，因此不需要窗口（`containerView`）。
  private progressHUD: CYLPlaceholderHUD = new CYLPlaceholderHUD(null);
  // [EN] A load failed and has not ended yet: ArkWeb then loads its own error page, whose progress is not shown.
  // [CN] 加载已失败但尚未结束：此后 ArkWeb 会加载它自己的错误页，其进度不显示。
  private failedLoadEnding: boolean = false;
  // [EN] The address whose failure was reported before its onPageBegin: that page start keeps the error page.
  // [CN] 在 onPageBegin 之前就已报告失败的地址：该次页面开始须保留错误页。
  private failedBeforeBegin: string | undefined = undefined;
  // [EN] The render process ended and no page has started since: Retry then loads the failed address.
  // [CN] 渲染进程已退出且此后没有页面开始加载：此时“重试”加载失败的地址。
  private renderLost: boolean = false;
  /**
   * [EN] A page that came from a form POST is loaded again (reload, pull to refresh): resolve true to send the form again. The default is the
   *      container's dialog; an app gives its own here. The refresh header ends when the question is asked; after a no the page stays.
   * [CN] 由表单 POST 得到的页面被再次加载（刷新、下拉刷新）：返回 true 则重新发送表单。默认为容器的对话框；应用可在此提供自己的实现。
   *      询问时刷新头即收起；选择否后页面保持不变。
   */
  confirmFormResubmission: () => Promise<boolean> = (): Promise<boolean> => cylAskToResubmit(this.getUIContext());
  // [EN] The engine of the web view, for what it keeps per page. [CN] WebView 的引擎，用于释放它按页面保存的内容。
  private engine: CYLJSBridgeEngine | null = null;
  private failedAddress: string = '';

  aboutToAppear(): void {
    const delegate: CYLSearchBarViewDelegate = {
      // [EN] Go (the enter key) and the search button: load the text. [CN] “前往”（回车键）与搜索按钮：加载输入的文本。
      searchBarViewSearchButtonClicked: (bar: CYLSearchBarView): void => {
        this.loadTypedAddress(bar);
      },
      // [EN] The stop button the field shows while a page loads (`isLoading`): stops the load and puts the address of
      //      the page that is still shown back.
      // [CN] 页面加载期间地址栏显示的停止按钮（`isLoading`）：停止加载，并把地址栏恢复为仍在显示的页面的地址。
      searchBarViewStopButtonClicked: (bar: CYLSearchBarView): void => {
        this.stopLoad();
      },
      // [EN] The back and forward buttons of the field (`showsBackForwardButtons`) go through the history of the web
      //      view. The library does not call these while `canGoBack` / `canGoForward` is false.
      // [CN] 地址栏的后退与前进按钮（`showsBackForwardButtons`）在 web view 的历史中后退与前进。`canGoBack` /
      //      `canGoForward` 为 false 时库不会调用它们。
      searchBarViewBackButtonClicked: (bar: CYLSearchBarView): void => {
        if (cylHistoryStepAllowed((): boolean => this.controller.accessBackward())) {
          this.controller.backward();
        }
      },
      searchBarViewForwardButtonClicked: (bar: CYLSearchBarView): void => {
        if (cylHistoryStepAllowed((): boolean => this.controller.accessForward())) {
          this.controller.forward();
        }
      },
      // [EN] Cancel, or leaving the field in any other way, puts the address of the current page back.
      // [CN] 点击取消或以其他方式离开输入框时，恢复当前页面的地址。
      searchBarViewCancelButtonClicked: (bar: CYLSearchBarView): void => {
        bar.setText(this.currentAddress, false);
      },
      searchBarViewDidEndEditing: (bar: CYLSearchBarView): void => {
        bar.setText(this.currentAddress, false);
      }
    };
    if (this.addressBar !== null) {
      this.addressBar.delegate = delegate;
    }
    this.updateRefreshHandler();
    this.progressHUD.progressStyle = CYLPlaceholderHUDProgressStyle.TopBar;
    // [EN] Nothing is loaded yet: both buttons start disabled (the library's default for both is true).
    // [CN] 此时尚未加载任何页面：两个按钮初始为不可用（库中二者的默认值均为 true）。
    this.updateBackForwardButtons();
  }

  aboutToDisappear(): void {
    this.pageLifecycle.destroy();
    this.progressHUD.dismiss();
    CYLSearchView.setRefreshHandler(undefined, this.scroller);
  }

  /** [EN] Loads again what failed (the Retry button of the error page). [CN] 重新加载失败的地址（错误页的“重试”按钮）。 */
  retryLoad(): void {
    if (!this.renderLost) {
      this.controller.refresh();
    } else if (this.failedAddress !== '') {
      this.controller.loadUrl(this.failedAddress);
    } else {
      this.controller.loadUrl(this.src);
    }
  }

  // [EN] The loading state of the address field (CYLSearchViewController's `isLoading`): its search button is a stop button.
  // [CN] 地址栏的加载状态（CYLSearchViewController 的 `isLoading`）：其搜索按钮变为停止按钮。
  private setLoading(loading: boolean): void {
    if (this.addressBar !== null && this.addressBar.isLoading !== loading) {
      this.addressBar.isLoading = loading;
    }
  }

  // [EN] Enables the back and forward buttons of the field from the history of the web view (Android:
  //      `updateBackForwardButtons`); both are disabled while the controller cannot be asked.
  // [CN] 根据 web view 的历史启用地址栏的后退与前进按钮（Android：`updateBackForwardButtons`）；无法询问 controller 时二者均不可用。
  private updateBackForwardButtons(): void {
    if (this.addressBar === null) {
      return;
    }
    const canGoBack = cylHistoryStepAllowed((): boolean => this.controller.accessBackward());
    const canGoForward = cylHistoryStepAllowed((): boolean => this.controller.accessForward());
    if (this.addressBar.canGoBack !== canGoBack) {
      this.addressBar.canGoBack = canGoBack;
    }
    if (this.addressBar.canGoForward !== canGoForward) {
      this.addressBar.canGoForward = canGoForward;
    }
  }

  private stopLoad(): void {
    this.controller.stop();
    this.setLoading(false);
    this.updateBackForwardButtons();
    this.progressHUD.dismiss();
    this.endRefreshing();
    try {
      this.showAddress(this.controller.getUrl());
    } catch (error) {
      // [EN] The controller is not attached: the field keeps its text. [CN] controller 尚未绑定：地址栏保持原有文本。
    }
  }

  private loadTypedAddress(bar: CYLSearchBarView): void {
    const text = bar.text.trim();
    if (text.length === 0) {
      return;
    }
    const address = this.addressForInput(text);
    // [EN] Before the keyboard goes: the end of editing puts `currentAddress` back. [CN] 须在收起键盘之前：结束编辑时会恢复 `currentAddress`。
    this.currentAddress = address;
    bar.hideKeyboard();
    bar.setText(address, false);
    this.controller.loadUrl(address);
  }

  // [EN] The field shows the address, unless the user is typing. [CN] 地址栏显示该地址，用户正在输入时除外。
  private showAddress(url: string): void {
    this.currentAddress = url;
    if (this.addressBar !== null && !this.addressBar.isActive) {
      this.addressBar.setText(url, false);
    }
  }

  // [EN] The load progress, 0 to 100 (`Web.onProgressChange`): the HUD's top bar while a page loads; at 100 the HUD
  //      fills the bar and fades it out. Not during a pull to refresh, which has its own indicator, and not for
  //      ArkWeb's own error page after a failure.
  // [CN] 加载进度，0 到 100（`Web.onProgressChange`）：页面加载期间显示 HUD 的顶部进度条；到 100 时 HUD 把进度条填满并淡出。
  //      下拉刷新期间不显示（它有自己的指示），失败之后 ArkWeb 自己的错误页也不显示。
  private showProgress(progress: number): void {
    if (progress >= 100) {
      this.progressHUD.dismiss();
      this.setLoading(false);
    } else if (!this.failedLoadEnding) {
      this.setLoading(true);
      if (!CYLSearchView.isRefreshingIn(this.scroller)) {
        this.progressHUD.showProgress(progress / 100);
      }
    }
  }

  // [EN] The finger went down on the page: is the page at its top? `WebviewController.getScrollOffset()` (API 13; on the
  //      emulator `y` was 0 at the top and 157 after scrolling down) where it exists, else the last `Web.onScroll` offset.
  // [CN] 手指在网页上按下：网页是否位于顶部？有 `WebviewController.getScrollOffset()`（API 13；顶部时 `y` 为 0）时用它，
  //      否则用最近一次 `Web.onScroll` 的偏移。
  private dragBegan(): void {
    let atTop = this.pageAtTop;
    try {
      atTop = Math.abs(this.controller.getScrollOffset().y) < 1;
    } catch (error) {
      // [EN] No such API on this system: the onScroll value stays. [CN] 该系统没有此 API：沿用 onScroll 的值。
    }
    this.dragStartedAtTop = atTop;
    this.updateRefreshHandler();
  }

  // [EN] CYLRefresh lets a pull start whenever its scroller is at the top, and the scroller here never moves (the page
  //      scrolls inside the Web component). So the header exists only while the page itself is at its top, and only
  //      for a drag that started there: a drag that starts lower and reaches the top scrolls the page and nothing else.
  // [CN] 只要 scroller 位于顶部，CYLRefresh 就允许开始下拉，而这里的 scroller 从不移动（网页在 Web 组件内部滚动）。
  //      因此只有网页自身位于顶部、且拖动开始时就在顶部，才设置下拉头：从下方开始并到达顶部的拖动只滚动网页。
  private updateRefreshHandler(): void {
    if (CYLSearchView.isRefreshingIn(this.scroller)) {
      return;
    }
    CYLSearchView.setRefreshHandler(this.pageAtTop && this.dragStartedAtTop ? (): void => {
      this.controller.refresh();
    } : undefined, this.scroller);
  }

  private endRefreshing(): void {
    if (CYLSearchView.isRefreshingIn(this.scroller)) {
      CYLSearchView.endRefreshingIn(this.scroller);
      this.updateRefreshHandler();
    }
  }

  private pageBegan(url: string): void {
    // [EN] The page before this one is gone: its cleanups run, then the app hears of the new page. [CN] 上一个页面已离开：先执行其清理动作，再通知应用新页面开始。
    this.pageLifecycle.pageStarted();
    this.registerEngineCleanup();
    this.renderLost = false;
    if (url !== this.failedBeforeBegin) {
      this.failure = null;
    }
    this.failedBeforeBegin = undefined;
    this.pageAtTop = true;
    this.updateRefreshHandler();
    // [EN] The field shows the address that loads; a load that fails may never be committed. [CN] 地址栏显示正在加载的地址；加载失败时导航可能不会提交。
    this.showAddress(url);
    this.updateBackForwardButtons();
    this.onPageBegin(url);
  }

  // [EN] What the engine keeps for a page is released with that page, as on Android. [CN] 引擎为页面保留的内容随该页面一起释放，与 Android 相同。
  private registerEngineCleanup(): void {
    const engine = this.engine;
    if (engine !== null) {
      this.pageLifecycle.addPageCleanup((): void => engine.releasePageResources(), 'com.cyl.webview.engine');
    }
  }

  private pageFailed(url: string, description: string): void {
    this.failedBeforeBegin = url;
    this.failedAddress = url;
    this.failedLoadEnding = true;
    this.setLoading(false);
    this.progressHUD.dismiss();
    this.endRefreshing();
    const actions: Map<CYLPlaceholderAction, CYLPlaceholderActionHandler> = new Map();
    actions.set(CYLPlaceholderActions.Retry, (placeholder: CYLPlaceholderStackViewModel, action: CYLPlaceholderAction): void => {
      this.retryLoad();
    });
    this.failure = CYLPlaceholderStackViewModel.initWithComponents(
      CYLPlaceholderScenarioCatalog.componentsForPageLoadFailed(url + '\n' + description), actions);
    this.updateBackForwardButtons();
    this.onPageLoadFailed(url, description);
  }

  build() {
    Column() {
      if (this.addressBar !== null) {
        CYLSearchBarComponent({ searchBarView: this.addressBar as CYLSearchBarView })
      }
      Stack() {
        CYLSearchRefreshComponent({ scroller: this.scroller }) {
          Scroll(this.scroller) {
            CYLWebView({
              src: this.src,
              controller: this.controller,
              config: this.config,
              onEngineCreated: (engine: CYLJSBridgeEngine): void => {
                this.engine = engine;
                this.onEngineCreated(engine);
              },
              onTitleChange: this.onTitleChange,
              onProgressChange: (progress: number): void => {
                this.showProgress(progress);
                this.onProgressChange(progress);
              },
              onPageBegin: (url: string): void => {
                this.pageBegan(url);
              },
              onPageEnd: (url: string): void => {
                this.failedBeforeBegin = undefined;
                this.failedLoadEnding = false;
                this.setLoading(false);
                this.progressHUD.dismiss();
                this.endRefreshing();
                this.updateBackForwardButtons();
                this.onPageEnd(url);
              },
              onAddressChange: (url: string, isReload: boolean): void => {
                this.showAddress(url);
                this.updateBackForwardButtons();
                this.onAddressChange(url);
              },
              onPageLoadFailed: (url: string, description: string): void => {
                this.pageFailed(url, description);
              },
              keepsServerPage: (status: number, contentLength: string | undefined): boolean =>
                cylKeepsServerPage(this.keepsServerErrorPage, status, contentLength),
              confirmFormResubmission: this.confirmFormResubmission,
              onFormResubmissionAsked: (): void => {
                // [EN] What a reload had started ends now; after a yes the new load starts it again. [CN] 刷新已开始的状态现在结束；选“是”后新的加载会重新开始。
                this.setLoading(false);
                this.progressHUD.dismiss();
                this.endRefreshing();
                this.updateBackForwardButtons();
              },
              onRenderProcessGone: (): void => {
                this.renderLost = true;
                this.onRenderProcessGone();
              },
              onPageScroll: (xOffset: number, yOffset: number): void => {
                const atTop = yOffset <= 0;
                if (atTop !== this.pageAtTop) {
                  this.pageAtTop = atTop;
                  this.updateRefreshHandler();
                }
              }
            })
          }
          .edgeEffect(EdgeEffect.None)
          .scrollBar(BarState.Off)
          .width('100%')
          .height('100%')
        }
        if (this.failure !== null) {
          Column() {
            CYLPlaceholderStackView({ model: this.failure })
          }
          .width('100%')
          .height('100%')
          .backgroundColor($r('sys.color.background_primary'))
        }
        // [EN] Last, so above the page and the error page: the HUD's bar at the top edge of this Stack; it takes no touch.
        // [CN] 放在最后，位于网页与错误页之上：HUD 的进度条画在该 Stack 的顶边；它不拦截触摸。
        CYLPlaceholderHUDTopBarView({ hud: this.progressHUD })
      }
      .width('100%')
      .layoutWeight(1)
      .onTouch((event: TouchEvent): void => {
        if (event.type === TouchType.Down) {
          this.dragBegan();
        }
      })
    }
    .width('100%')
    .height('100%')
  }
}
