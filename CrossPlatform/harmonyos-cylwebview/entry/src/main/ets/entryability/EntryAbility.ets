import { UIAbility } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

/**
 * [EN] The example's ability: one window showing pages/Index (the shared demo page in a CYLWebView).
 * [CN] 示例的 Ability：一个窗口显示 pages/Index（CYLWebView 中的共用演示页面）。
 */
export default class EntryAbility extends UIAbility {
  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index');
  }
}
