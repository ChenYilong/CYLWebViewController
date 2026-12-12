import { webview } from '@kit.ArkWeb';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { CYLJSBridgeConfig, CYLJSBridgeEngine, CYLWebView } from 'cyl-web-view-controller';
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
  // [EN] Set by EntryAbility from the test parameters of a debug build; undefined otherwise. [CN] 由 EntryAbility 根据调试版的测试参数设置；否则为 undefined。
  private testUrl: string | undefined = AppStorage.get<string>('cylTestUrl');
  private config: CYLJSBridgeConfig = cylTestConfig(AppStorage.get<string>('cylTestOrigins'));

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
        src: this.testUrl ?? $rawfile('web/index.html'),
        controller: this.controller,
        config: this.config,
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
