import { cylPickText } from './CYLExampleScenarioLogic';

/**
 * [EN] The pure logic of the Showcase group of the Test panel (docs/Example-Showcase.md), as `CYLExampleShowcaseModel.kt` of the
 *      Android example: the demos of this platform from the shared file, the address of a demo, and the words of the cards and
 *      the banner.
 * [CN] 测试面板展示（Showcase）组的纯逻辑（docs/Example-Showcase.md），与 Android 示例的 `CYLExampleShowcaseModel.kt` 相同：
 *      从共用文件读取本平台的示例、示例的地址，以及卡片与横幅上的文字。
 */

/**
 * [EN] One demo of `showcase.demos`. `switchIds` are the switches it uses, `switchesOn` those it turns on; `mapping` is the
 *      `host=ip` text of the input field. `compare`: `sideBySide` = two web views at once (the switch is per web view),
 *      `sequential` = one after the other with a button, anything else = nothing to compare.
 * [CN] `showcase.demos` 的一个示例。`switchIds` 是用到的开关，`switchesOn` 是其中开启的；`mapping` 是输入框中的 `host=ip` 文字。
 *      `compare`：`sideBySide` = 同时两个 WebView（开关属于单个 WebView），`sequential` = 先后各一次并配一个按钮，其他 = 没有可对比之处。
 */
export class CYLShowcaseDemo {
  id: string = '';
/* eslint-disable @typescript-eslint/no-wrapper-object-types -- [EN] ArkTS callers have no `unknown`, and `object` excludes strings and numbers. [CN] ArkTS 调用方没有 `unknown`，`object` 不含字符串与数字。 */
  title: Object = '';
  promise: Object = '';
  caption: Object = '';
/* eslint-enable @typescript-eslint/no-wrapper-object-types */
  url: string = '';
  isLocal: boolean = false;
  switchIds: string[] = [];
  switchesOn: string[] = [];
  mapping: string = '';
  compare: string = 'none';
  compareSwitch: string = '';
}

/** [EN] The demos of `platform`, in file order. [CN] `platform` 的示例，按文件顺序。 */
/* eslint-disable @typescript-eslint/no-wrapper-object-types -- [EN] ArkTS callers have no `unknown`, and `object` excludes strings and numbers. [CN] ArkTS 调用方没有 `unknown`，`object` 不含字符串与数字。 */
export function cylShowcaseParse(root: Record<string, Object>, platform: string = 'harmonyOS'): CYLShowcaseDemo[] {
  const showcase = root['showcase'] as Record<string, Object> | undefined;
  const list = (showcase === undefined ? [] : showcase['demos'] ?? []) as Record<string, Object>[];
  return list.filter((entry: Record<string, Object>): boolean => (entry['platforms'] as string[]).includes(platform))
    .map((entry: Record<string, Object>): CYLShowcaseDemo => {
/* eslint-enable @typescript-eslint/no-wrapper-object-types */
      const demo = new CYLShowcaseDemo();
      demo.id = entry['id'] as string;
      demo.title = entry['title'];
      demo.promise = entry['promise'];
      demo.caption = entry['caption'];
      demo.url = entry['url'] as string;
      demo.isLocal = demo.url.includes('{port}');
      const switches = (entry['switches'] ?? {}) as Record<string, boolean>;
      demo.switchIds = Object.keys(switches);
      demo.switchesOn = demo.switchIds.filter((id: string): boolean => switches[id] === true);
      const mapping = (entry['mapping'] ?? {}) as Record<string, string>;
      demo.mapping = Object.keys(mapping).map((host: string): string => host + '=' + mapping[host]).join(',');
      demo.compare = (entry['compare'] ?? 'none') as string;
      demo.compareSwitch = (entry['compareSwitch'] ?? '') as string;
      return demo;
    });
}

export function cylShowcaseIsSideBySide(demo: CYLShowcaseDemo): boolean {
  return demo.compare === 'sideBySide' && demo.compareSwitch.length > 0;
}

export function cylShowcaseIsSequential(demo: CYLShowcaseDemo): boolean {
  return demo.compare === 'sequential' && demo.compareSwitch.length > 0;
}

/** [EN] The address to load: `resolve` fills in a local demo's port and token, a real site is unchanged. [CN] 要加载的地址：本地示例由 `resolve` 填入端口与令牌，真实网站不变。 */
export function cylShowcaseAddress(demo: CYLShowcaseDemo, resolve: (url: string) => string): string {
  return demo.isLocal ? resolve(demo.url) : demo.url;
}

/**
 * [EN] The switches that are on for `demo` (every other one is off): its own, with the compared one set to `compareOn`.
 * [CN] `demo` 打开时开启的开关（其余一律关闭）：它自己的开关，其中被对比的开关按 `compareOn` 设置。
 */
export function cylShowcaseSwitchesFor(demo: CYLShowcaseDemo, compareOn: boolean): string[] {
  const on = demo.switchesOn.filter((id: string): boolean => id !== demo.compareSwitch);
  if (compareOn && demo.compareSwitch.length > 0) {
    on.push(demo.compareSwitch);
  }
  return on;
}

/** [EN] The address of one half of a side by side demo: the compact page that runs by itself. [CN] 并排示例每一半的地址：紧凑且自动运行的页面。 */
export function cylShowcaseHalfUrl(url: string): string {
  return url + (url.includes('?') ? '&' : '?') + 'compact=1&auto=1';
}

export function cylShowcaseHalfTitles(switchTitle: string): string[] {
  return [switchTitle + ' ON', switchTitle + ' OFF'];
}

function cylWords(en: string, cn: string, locale: string): string {
  const pair: Record<string, string> = { 'en': en, 'cn': cn };
  return cylPickText(pair, locale);
}

/** [EN] One line on how ON and OFF are compared. [CN] 一行说明开与关如何对比。 */
export function cylShowcaseCompareLine(demo: CYLShowcaseDemo, locale: string): string {
  if (cylShowcaseIsSideBySide(demo)) {
    return cylWords('Compare: side by side, ON above and OFF below, at the same time.', '对比：并排，上面开启、下面关闭，同时显示。', locale);
  }
  if (cylShowcaseIsSequential(demo)) {
    return cylWords('Compare: one after the other, with a button that flips the switch and reloads.', '对比：先后各一次，用按钮切换开关并刷新。', locale);
  }
  return cylWords('Compare: none here, the page shows its own result.', '对比：这里没有，页面自己显示结果。', locale);
}

/** [EN] The label of the banner button, given whether the switch is on now. [CN] 横幅按钮的文字（参数为开关当前是否开启）。 */
export function cylShowcaseFlipLabel(on: boolean, locale: string): string {
  return on ? cylWords('Turn OFF and reload', '关闭并刷新', locale) : cylWords('Turn ON and reload', '开启并刷新', locale);
}

/** [EN] The state line of the banner, e.g. `Ajax hook: ON`. [CN] 横幅的状态行，如 `Ajax hook：开启`。 */
export function cylShowcaseStateLine(switchTitle: string, on: boolean, locale: string): string {
  return cylWords(switchTitle + ': ' + (on ? 'ON' : 'OFF'), switchTitle + '：' + (on ? '开启' : '关闭'), locale);
}

/** [EN] Where the page of a demo comes from. [CN] 示例页面来自哪里。 */
export function cylShowcaseWhere(demo: CYLShowcaseDemo, locale: string): string {
  return demo.isLocal ? cylWords('on the phone, no internet needed', '在手机上，不需要联网', locale) :
    cylWords('real site, needs internet', '真实网站，需要联网', locale);
}

/** [EN] What Back closes in the Browser tab before its history: the page sets [handler], `pages/Index` calls [close]. [CN] Browser 页中后退先于历史关闭的内容：页面设置 [handler]，`pages/Index` 调用 [close]。 */
// [EN] The three switches a demo changes. [CN] 示例会改动的三个开关。
export interface CYLDemoState {
  hook: boolean;
  pool: boolean;
  mapping: boolean;
}

// [EN] The switches as they were before the first demo, given back once when the banner closes. A tag the person taps makes
//      the present switches theirs: forgotten. [CN] 第一个示例打开之前的开关状态，横幅关闭时归还一次。使用者点击标签后当前开关即归其所有：遗忘。
export class CYLDemoSwitches {
  private before: CYLDemoState | null = null;

  remember(state: CYLDemoState): void {
    if (this.before === null) {
      this.before = state;
    }
  }

  take(): CYLDemoState | null {
    const state = this.before;
    this.before = null;
    return state;
  }

  forget(): void {
    this.before = null;
  }
}

export class CYLExampleBack {
  handler: () => boolean = (): boolean => false;

  close(): boolean {
    return this.handler();
  }
}
