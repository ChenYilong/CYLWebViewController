import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

/**
 * [EN] The example's ability: one window showing pages/Index (the shared demo page in a CYLWebView).
 *      For tests on a debug build only (scripts/origin-test-server.js): `hdc shell "aa start -a EntryAbility
 *      -b com.cyl.webview.harmony --ps url http://localhost:8765/index.html --ps origins http://localhost:8765"`.
 *      `url` is the page to load, `origins` a comma list of origins that get the bridge (pages/Index). A build that
 *      is not debuggable (`applicationInfo.debug` false) ignores both parameters. Stop the app before the next start
 *      (`aa force-stop`): they are read in `onCreate` only.
 * [CN] 示例的 Ability：一个窗口显示 pages/Index（CYLWebView 中的共用演示页面）。
 *      仅供调试版测试使用（scripts/origin-test-server.js）的启动参数：`url` 为要加载的页面，`origins` 为可使用桥的来源（逗号分隔，
 *      见 pages/Index）。非调试版（`applicationInfo.debug` 为 false）忽略这两个参数。参数只在 `onCreate` 中读取，
 *      下次启动前先停止应用（`aa force-stop`）。
 */
export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    if (!this.context.applicationInfo.debug) {
      return;
    }
    const url = want.parameters?.['url'];
    const origins = want.parameters?.['origins'];
    if (typeof url === 'string') {
      AppStorage.setOrCreate<string>('cylTestUrl', url);
    }
    if (typeof origins === 'string') {
      AppStorage.setOrCreate<string>('cylTestOrigins', origins);
    }
    hilog.info(0x0000, 'CYLWebViewDemo', 'debug build, test parameters: url %{public}s origins %{public}s',
      typeof url === 'string' ? url : '(none)', typeof origins === 'string' ? origins : '(none)');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index');
  }
}
