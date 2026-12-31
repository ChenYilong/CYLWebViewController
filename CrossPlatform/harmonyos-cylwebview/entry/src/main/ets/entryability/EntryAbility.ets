import { AbilityConstant, Configuration, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { cyl_updateColorMode } from 'cyl-tab-bar-controller';

/**
 * [EN] The example's ability: one window showing pages/Index (the tab bar and its pages, docs/Examples.md).
 *      For tests on a debug build only (scripts/origin-test-server.js): `hdc shell "aa start -a EntryAbility
 *      -b com.cyl.webview.harmony --ps url http://localhost:8765/index.html --ps origins http://localhost:8765"`.
 *      `url` is the page the Browser tab loads, `origins` a comma list of origins that get the bridge there
 *      (example/CYLExamplePages), and `--pi tab 2` selects a tab for a screenshot. A build that is not debuggable
 *      (`applicationInfo.debug` false) ignores the parameters. Stop the app before the next start (`aa force-stop`):
 *      they are read in `onCreate` only.
 * [CN] 示例的 Ability：一个窗口显示 pages/Index（TabBar 及其各页面，见 docs/Examples.md）。
 *      仅供调试版测试使用（scripts/origin-test-server.js）的启动参数：`url` 为 Browser 页要加载的页面，`origins` 为在该页可使用桥的来源
 *      （逗号分隔，见 example/CYLExamplePages），`--pi tab 2` 用于截图时选中某个 Tab。非调试版（`applicationInfo.debug` 为 false）
 *      忽略这些参数。参数只在 `onCreate` 中读取，下次启动前先停止应用（`aa force-stop`）。
 */
export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    // [EN] CYLTabBarController draws its bar for the color mode the app reports to it: here and on every change.
    // [CN] CYLTabBarController 按应用上报的颜色模式绘制 TabBar：在此处以及每次变化时上报。
    cyl_updateColorMode(this.context.config.colorMode);
    if (!this.context.applicationInfo.debug) {
      return;
    }
    const url = want.parameters?.['url'];
    const origins = want.parameters?.['origins'];
    const tab = want.parameters?.['tab'];
    // [EN] `--pb ajaxHook true` (or `--ps ajaxHook true`) starts with the Ajax hook ON, as Android's `--ez ajaxHook true`.
    // [CN] `--pb ajaxHook true`（或 `--ps ajaxHook true`）以 Ajax hook 开启状态启动，与 Android 的 `--ez ajaxHook true` 相同。
    // [EN] `--ps hostMappings "github.com=140.82.113.4"`: the mapping of the `hostMapping` switch (used on the emulator, 2026-12-19).
    // [CN] `--ps hostMappings "github.com=140.82.113.4"`：`hostMapping` 开关使用的映射（2026-12-19 在模拟器上使用过）。
    const hostMappings = want.parameters?.['hostMappings'];
    if (typeof hostMappings === 'string') {
      AppStorage.setOrCreate<string>('cylHostMappings', hostMappings);
    }
    const ajaxHook = want.parameters?.['ajaxHook'];
    if (ajaxHook === true || ajaxHook === 'true') {
      AppStorage.setOrCreate<boolean>('cylTestAjaxHook', true);
    }
    if (typeof url === 'string') {
      AppStorage.setOrCreate<string>('cylTestUrl', url);
    }
    if (typeof origins === 'string') {
      AppStorage.setOrCreate<string>('cylTestOrigins', origins);
    }
    if (typeof tab === 'number') {
      AppStorage.setOrCreate<number>('cylTestTab', tab);
    }
    hilog.info(0x0000, 'CYLWebViewDemo', 'debug build, test parameters: url %{public}s origins %{public}s',
      typeof url === 'string' ? url : '(none)', typeof origins === 'string' ? origins : '(none)');
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    cyl_updateColorMode(newConfig.colorMode);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index');
  }
}
