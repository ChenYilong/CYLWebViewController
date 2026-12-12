import { webview } from '@kit.ArkWeb';
import {
  CYLSearchBarComponent,
  CYLSearchBarPreset,
  CYLSearchBarView,
  CYLSearchBarViewDelegate,
  CYLSearchRefreshComponent,
  CYLSearchTableComponent,
  CYLSearchTableView,
  CYLSearchView
} from 'cyl-search-view-controller';
import { CYLJSBridgeConfig, CYLJSBridgeEngine } from './CYLJSBridgeEngine';
import { CYLWebView } from './CYLWebView';
import { cylAddressForInput } from './CYLWebViewAddress';

/**
 * [EN] The default address field of `CYLWebViewContainer` (Android: `CYLWebViewActivity.createAddressBar()`):
 *      CYLSearchViewController's `CYLSearchBarView` with the navigation preset, the URL keyboard (`InputType.URL`), Go as
 *      the enter key and Cancel while editing. Change the bar it returns, or give the container a bar of your own.
 * [CN] `CYLWebViewContainer` 的默认地址栏（Android：`CYLWebViewActivity.createAddressBar()`）：CYLSearchViewController 的
 *      `CYLSearchBarView`，导航栏预设、URL 键盘（`InputType.URL`）、回车键为“前往”、编辑时显示取消。可修改返回的搜索栏，
 *      或给容器传入自己的搜索栏。
 */
export function cylWebViewAddressBar(): CYLSearchBarView {
  const bar = new CYLSearchBarView();
  bar.applyPreset(CYLSearchBarPreset.navigationField);
  bar.keyboardType = InputType.URL;
  bar.returnKeyType = EnterKeyType.Go;
  bar.showsCancelButtonWhenEditing = true;
  return bar;
}

/**
 * [EN] A container that shows one URL in a `CYLWebView` (the counterpart of Android's `CYLWebViewActivity`), with the
 *      parts of docs/instructions/lifecycle.md that CYLSearchViewController's HarmonyOS library (`cyl-search-view-controller`,
 *      the only dependency of this library) exposes, each through its public API only:
 *      - the address field: `CYLSearchBarView`, drawn by `CYLSearchBarComponent` above the page (`addressBar`);
 *      - a failed load of the main frame: the empty view of `CYLSearchTableView` (`showEmptyView`: CYLTableViewPlaceHolder's
 *        placeholder with a Retry button), drawn by `CYLSearchTableComponent` over the page;
 *      - pull to refresh: CYLRefresh through `CYLSearchView.setRefreshHandler` and `CYLSearchRefreshComponent`; it reloads.
 *      Not here, because that library does not expose them (docs/Lifecycle.md, HarmonyOS gaps): the progress HUD
 *      (`CYLPlaceholderHUD`) and the page lifecycle through CYLDeallocBlockExecutor (`LifecycleRegistry`). The load
 *      progress is still reported (`onProgressChange`); nothing is drawn for it.
 *      `CYLWebView` stays usable alone. Back is the page's: call `controller.accessBackward()` / `backward()` in `onBackPress`.
 * [CN] 用 `CYLWebView` 展示一个 URL 的容器（对应 Android 的 `CYLWebViewActivity`），包含 docs/instructions/lifecycle.md 中
 *      CYLSearchViewController 鸿蒙库（`cyl-search-view-controller`，本库唯一的依赖）已公开的各部分，且只使用其公开 API：
 *      - 地址栏：`CYLSearchBarView`，由 `CYLSearchBarComponent` 绘制在页面上方（`addressBar`）；
 *      - 主 frame 加载失败：`CYLSearchTableView` 的空视图（`showEmptyView`：CYLTableViewPlaceHolder 带“重试”按钮的占位页），
 *        由 `CYLSearchTableComponent` 绘制并盖住网页；
 *      - 下拉刷新：CYLRefresh，经由 `CYLSearchView.setRefreshHandler` 与 `CYLSearchRefreshComponent`；触发后重新加载。
 *      未包含（该库未公开，见 docs/Lifecycle.md 的鸿蒙缺口）：进度 HUD（`CYLPlaceholderHUD`）与经由 CYLDeallocBlockExecutor
 *      （`LifecycleRegistry`）的页面生命周期。加载进度仍通过 `onProgressChange` 报告，但不绘制任何内容。
 *      `CYLWebView` 仍可单独使用。返回键由页面处理：在 `onBackPress` 中调用 `controller.accessBackward()` / `backward()`。
 */
@Component
export struct CYLWebViewContainer {
  @Prop src: string | Resource = '';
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
   * [EN] Turns what the user typed into the address to load. The default is `cylAddressForInput` (scheme completion).
   * [CN] 把用户输入的文本变为要加载的地址。默认是 `cylAddressForInput`（补全协议）。
   */
  addressForInput: (text: string) => string = cylAddressForInput;

  /** [EN] A page starts to load (a reload too). [CN] 页面开始加载（刷新也是）。 */
  onPageBegin: (url: string) => void = (url: string): void => {};
  /** [EN] The load ended. [CN] 加载结束。 */
  onPageEnd: (url: string) => void = (url: string): void => {};
  /** [EN] The address of the page changed (a navigation was committed). [CN] 页面地址发生变化（导航已提交）。 */
  onAddressChange: (url: string) => void = (url: string): void => {};
  /** [EN] The main frame could not be loaded; the error page is shown. [CN] 主 frame 加载失败；已显示错误页。 */
  onPageLoadFailed: (url: string, description: string) => void = (url: string, description: string): void => {};

  /** [EN] The title of the error page. [CN] 错误页的标题。 */
  loadFailedTitle: string = 'The page could not be loaded';
  /** [EN] The title of the button of the error page. [CN] 错误页按钮的标题。 */
  retryTitle: string = 'Retry';

  @State private failed: boolean = false;
  private errorTable: CYLSearchTableView = new CYLSearchTableView();
  // [EN] Bound to the Scroll around the page: CYLSearchView keeps the refresh state per scroller. [CN] 绑定到网页外层的 Scroll：CYLSearchView 按 scroller 保存刷新状态。
  private scroller: Scroller = new Scroller();
  private currentAddress: string = '';
  private pageAtTop: boolean = true;
  // [EN] The address whose failure was reported before its onPageBegin: that page start keeps the error page.
  // [CN] 在 onPageBegin 之前就已报告失败的地址：该次页面开始须保留错误页。
  private failedBeforeBegin: string | undefined = undefined;

  aboutToAppear(): void {
    const delegate: CYLSearchBarViewDelegate = {
      // [EN] Go (the enter key) and the search button: load the text. [CN] “前往”（回车键）与搜索按钮：加载输入的文本。
      searchBarViewSearchButtonClicked: (bar: CYLSearchBarView): void => {
        this.loadTypedAddress(bar);
      },
      // [EN] Focus selects the whole text. The bar has no property for it; `textField` is its public controller
      //      (docs/Lifecycle.md, gaps). Later, not now: the tap that gave the focus then puts the caret under the finger,
      //      which drops a selection made at once (seen on the emulator).
      // [CN] 获得焦点时全选。搜索栏没有对应属性；`textField` 是它公开的 controller（见 docs/Lifecycle.md 的缺口）。
      //      需稍后执行：带来焦点的那次点击随后会把光标放到手指位置，立即设置的选区会被取消（模拟器上确认）。
      searchBarViewDidBeginEditing: (bar: CYLSearchBarView): void => {
        setTimeout((): void => {
          if (bar.isEditing) {
            bar.textField.setTextSelection(0, bar.text.length);
          }
        }, 100);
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
  }

  aboutToDisappear(): void {
    CYLSearchView.setRefreshHandler(undefined, this.scroller);
  }

  /** [EN] Loads again what failed (the Retry button of the error page). [CN] 重新加载失败的地址（错误页的“重试”按钮）。 */
  retryLoad(): void {
    this.controller.refresh();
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

  // [EN] CYLRefresh lets a pull start whenever its scroller is at the top, and the scroller here never moves (the page
  //      scrolls inside the Web component). So the header exists only while the page itself is at its top.
  // [CN] 只要 scroller 位于顶部，CYLRefresh 就允许开始下拉，而这里的 scroller 从不移动（网页在 Web 组件内部滚动）。
  //      因此只有网页自身位于顶部时才设置下拉头。
  private updateRefreshHandler(): void {
    if (CYLSearchView.isRefreshingIn(this.scroller)) {
      return;
    }
    CYLSearchView.setRefreshHandler(this.pageAtTop ? (): void => {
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
    if (url !== this.failedBeforeBegin) {
      this.failed = false;
      this.errorTable.hideEmptyView();
    }
    this.failedBeforeBegin = undefined;
    this.pageAtTop = true;
    this.updateRefreshHandler();
    // [EN] The field shows the address that loads; a load that fails may never be committed. [CN] 地址栏显示正在加载的地址；加载失败时导航可能不会提交。
    this.showAddress(url);
    this.onPageBegin(url);
  }

  private pageFailed(url: string, description: string): void {
    this.failedBeforeBegin = url;
    this.endRefreshing();
    this.errorTable.showEmptyView(this.loadFailedTitle, description, this.retryTitle, (): void => {
      this.retryLoad();
    });
    this.failed = true;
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
              onEngineCreated: this.onEngineCreated,
              onTitleChange: this.onTitleChange,
              onProgressChange: this.onProgressChange,
              onPageBegin: (url: string): void => {
                this.pageBegan(url);
              },
              onPageEnd: (url: string): void => {
                this.failedBeforeBegin = undefined;
                this.endRefreshing();
                this.onPageEnd(url);
              },
              onAddressChange: (url: string, isReload: boolean): void => {
                this.showAddress(url);
                this.onAddressChange(url);
              },
              onPageLoadFailed: (url: string, description: string): void => {
                this.pageFailed(url, description);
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
        if (this.failed) {
          Column() {
            CYLSearchTableComponent({ searchTable: this.errorTable })
          }
          .width('100%')
          .height('100%')
          .backgroundColor($r('sys.color.background_primary'))
        }
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }
}
