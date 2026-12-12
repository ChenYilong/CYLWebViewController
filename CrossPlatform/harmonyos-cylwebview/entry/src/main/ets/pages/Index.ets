import { webview } from '@kit.ArkWeb';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { CYLJSBridgeEngine, CYLWebView } from 'cyl-web-view-controller';
import { DemoModule } from '../demo/DemoModule';

/**
 * [EN] The container of the example: the page's title, a progress bar while loading, and Back goes back in the
 *      page's history first. The page is rawfile/web/index.html, a copy of Example-Shared/web/index.html.
 * [CN] 示例的容器：网页标题、加载时的进度条，返回键先在网页历史中后退。页面为 rawfile/web/index.html，
 *      即 Example-Shared/web/index.html 的拷贝。
 */
@Entry
@Component
struct Index {
  @State pageTitle: string = 'CYLWebView';
  @State progress: number = 0;
  private controller: webview.WebviewController = new webview.WebviewController();

  onBackPress(): boolean {
    if (this.controller.accessBackward()) {
      this.controller.backward();
      return true;
    }
    return false;
  }

  build() {
    Column() {
      Text(this.pageTitle)
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .height(44)
        .padding({ left: 16, right: 16 })
      Progress({ value: this.progress, total: 100, type: ProgressType.Linear })
        .width('100%')
        .visibility(this.progress >= 100 ? Visibility.Hidden : Visibility.Visible)
      CYLWebView({
        src: $rawfile('web/index.html'),
        controller: this.controller,
        onEngineCreated: (engine: CYLJSBridgeEngine): void => {
          engine.moduleRegister.registerModule(new DemoModule(engine));
          engine.bridgeReadyCallback = (ready: CYLJSBridgeEngine): void => {
            hilog.info(0x0000, 'CYLWebViewDemo', 'bridge ready');
          };
        },
        onTitleChange: (title: string): void => {
          this.pageTitle = title;
        },
        onProgressChange: (progress: number): void => {
          this.progress = progress;
        }
      })
        .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }
}
