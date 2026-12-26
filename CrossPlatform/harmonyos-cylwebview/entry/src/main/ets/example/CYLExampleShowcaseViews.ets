import { webview } from '@kit.ArkWeb';
import {
  CYLJSBridgeConfig, CYLWebViewContainer, cylWebViewPageLifecycle
} from 'cyl-web-view-controller';
import { CYLIndexPath, CYLMenuDelegate, CYLMenuSelectionMode, CYLTagListState, CYLTagListView } from 'cyl-collection-view-classify-menu';
import { cylExampleTagList, cylTestConfig } from './CYLExampleShared';
import { cylExampleSwitchSource } from './CYLExampleTestPanel';

/**
 * [EN] The views of the Showcase (docs/Example-Showcase.md), as the Android example's `CYLExampleShowcase.kt`: the card, the
 *      banner above a demo page, and the two halves of a side by side demo. The logic is `CYLExampleShowcaseLogic.ts`.
 * [CN] 展示（Showcase）的视图（docs/Example-Showcase.md），对应 Android 示例的 `CYLExampleShowcase.kt`：卡片、示例页面上方的横幅，
 *      以及并排示例的两半。逻辑见 `CYLExampleShowcaseLogic.ts`。
 */

/** [EN] CVCM tags that only show the state of switches: a tap puts the selection back. [CN] 只显示开关状态的 CVCM 标签：点击后选中状态会被恢复。 */
export function cylExampleReadOnlyTags(titles: string[], on: number[]): CYLTagListState {
  const list = cylExampleTagList();
  list.selectionMode = CYLMenuSelectionMode.multiple;
  list.isScrollEnabled = true;
  list.menuDataSource = cylExampleSwitchSource(titles, titles.map((title: string): string => ''),
    titles.map((title: string): boolean => true));
  list.reloadMenuData();
  const wanted = on.map((item: number): CYLIndexPath => {
    const path: CYLIndexPath = { section: 0, item: item };
    return path;
  });
  list.selectedIndexPaths = wanted;
  const delegate: CYLMenuDelegate = {
    menuDidChangeSelectedItems: (menu: Object, indexPaths: CYLIndexPath[]): void => {
      const same = indexPaths.length === wanted.length &&
        indexPaths.every((p: CYLIndexPath): boolean => on.includes(p.item));
      if (!same) {
        setTimeout((): void => {
          list.selectedIndexPaths = wanted;
        }, 0);
      }
    }
  };
  list.menuDelegate = delegate;
  return list;
}

/** [EN] One card of the Showcase. [CN] 展示的一张卡片。 */
@Component
export struct CYLExampleShowcaseCard {
  title: string = '';
  where: string = '';
  promise: string = '';
  switchesTitle: string = '';
  noSwitchesText: string = '';
  compareLine: string = '';
  openTitle: string = 'Open demo';
  tags: CYLTagListState | undefined = undefined;
  @Prop busy: boolean = false;
  onOpen: () => void = (): void => {};

  build() {
    Column({ space: 4 }) {
      Text(this.title).fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary')).width('100%')
      Text(this.where).fontSize(12).fontColor($r('sys.color.font_secondary')).width('100%')
      Text(this.promise).fontSize(14).fontColor($r('sys.color.font_primary')).width('100%')
      Text(this.switchesTitle).fontSize(12).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_secondary'))
        .width('100%')
      if (this.tags === undefined) {
        Text(this.noSwitchesText).fontSize(13).fontColor($r('sys.color.font_primary')).width('100%')
      } else {
        CYLTagListView({ tagList: this.tags }).width('100%').height(56)
      }
      Text(this.compareLine).fontSize(12).fontColor($r('sys.color.font_secondary')).width('100%')
      Button(this.openTitle).height(32).fontSize(13).width('100%').enabled(!this.busy).onClick((): void => {
        this.onOpen();
      })
    }
    .padding(12)
    .backgroundColor($r('sys.color.comp_background_primary'))
    .borderRadius(12)
  }
}

/** [EN] The caption above a demo page: what to do and see, the compared switch, the button that flips it, and Hide. [CN] 示例页面上方的说明：做什么、看什么、所比较的开关、切换按钮与“隐藏”。 */
@Component
export struct CYLExampleShowcaseBanner {
  @Prop title: string = '';
  @Prop caption: string = '';
  @Prop hideTitle: string = 'Hide';
  @Prop stateLine: string = '';
  @Prop flipLabel: string = '';
  @Prop busy: boolean = false;
  onHide: () => void = (): void => {};
  onFlip: () => void = (): void => {};

  build() {
    Column({ space: 4 }) {
      Row({ space: 8 }) {
        Text(this.title).fontSize(13).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_secondary'))
          .layoutWeight(1)
        Button(this.hideTitle).height(28).fontSize(13).onClick((): void => {
          this.onHide();
        })
      }.width('100%')
      Text(this.caption).fontSize(13).fontColor($r('sys.color.font_primary')).width('100%')
      if (this.stateLine.length > 0 || this.flipLabel.length > 0) {
        Row({ space: 8 }) {
          Text(this.stateLine).fontSize(13).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
            .layoutWeight(1)
          if (this.flipLabel.length > 0) {
            Button(this.flipLabel).height(28).fontSize(13).enabled(!this.busy).onClick((): void => {
              this.onFlip();
            })
          }
        }.width('100%')
      }
    }
    .width('100%')
    .padding(10)
    .backgroundColor($r('sys.color.comp_background_primary'))
    .borderRadius(12)
  }
}

/**
 * [EN] A side by side demo: the same page in two web views at once, the Ajax hook ON above and OFF below (the hook is per
 *      web view). Each half has its own controller, config and lifecycle, and no address field.
 * [CN] 并排示例：同一页面同时显示在两个 WebView 中，上面 Ajax hook 开启、下面关闭（该开关属于单个 WebView）。每一半有自己的
 *      controller、config 与生命周期，没有地址栏。
 */
@Component
export struct CYLExampleShowcaseCompare {
  url: string = '';
  title: string = '';
  caption: string = '';
  bannerTitle: string = '';
  hideTitle: string = 'Hide';
  closeTitle: string = 'Close';
  halfTitles: string[] = [];
  origins: string | undefined = undefined;
  onClose: () => void = (): void => {};
  @State private showsCaption: boolean = true;
  private onController: webview.WebviewController = new webview.WebviewController();
  private offController: webview.WebviewController = new webview.WebviewController();
  private onConfig: CYLJSBridgeConfig = new CYLJSBridgeConfig();
  private offConfig: CYLJSBridgeConfig = new CYLJSBridgeConfig();
  private onLifecycle = cylWebViewPageLifecycle();
  private offLifecycle = cylWebViewPageLifecycle();
  private onTags: CYLTagListState = cylExampleTagList();
  private offTags: CYLTagListState = cylExampleTagList();

  aboutToAppear(): void {
    this.onConfig = cylTestConfig(this.origins);
    this.onConfig.enableAjaxHook = true;
    this.offConfig = cylTestConfig(this.origins);
    this.offConfig.enableAjaxHook = false;
    this.onTags = cylExampleReadOnlyTags([this.halfTitles[0]], [0]);
    this.offTags = cylExampleReadOnlyTags([this.halfTitles[1]], []);
  }

  build() {
    Column({ space: 4 }) {
      Row({ space: 8 }) {
        Text(this.title).fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary')).layoutWeight(1)
        Button(this.closeTitle).height(32).fontSize(13).onClick((): void => {
          this.onClose();
        })
      }.width('100%').padding({ left: 12, right: 12 })
      if (this.showsCaption) {
        CYLExampleShowcaseBanner({
          title: this.bannerTitle, caption: this.caption, hideTitle: this.hideTitle,
          onHide: (): void => {
            this.showsCaption = false;
          }
        })
      }
      Column() {
        CYLTagListView({ tagList: this.onTags }).width('100%').height(56)
        Column() {
          CYLWebViewContainer({
            src: this.url, controller: this.onController, config: this.onConfig, addressBar: null,
            pageLifecycle: this.onLifecycle
          })
        }.layoutWeight(1)
      }.layoutWeight(1)
      Column() {
        CYLTagListView({ tagList: this.offTags }).width('100%').height(56)
        Column() {
          CYLWebViewContainer({
            src: this.url, controller: this.offController, config: this.offConfig, addressBar: null,
            pageLifecycle: this.offLifecycle
          })
        }.layoutWeight(1)
      }.layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('sys.color.background_primary'))
  }
}
