/**
 * [EN] The pure logic of the Showcase group of the Test panel (docs/Example-Showcase.md), as `CYLExampleShowcaseModel.kt` of the
 *      Android example: the demos of the shared file, whether each runs here, and the words of the cards and the banner.
 * [CN] 测试面板展示（Showcase）组的纯逻辑（docs/Example-Showcase.md），与 Android 示例的 `CYLExampleShowcaseModel.kt` 相同：
 *      共用文件中的示例、本平台能否运行，以及卡片与横幅上的文字。
 */
type Locale = 'en' | 'cn';
type Text = string | { en?: string; cn?: string } | undefined;
type RawDemo = {
  id: string; title: Text; promise: Text; caption: Text; url: string; switches?: Record<string, boolean>;
  mapping?: Record<string, string>; compare?: string; compareSwitch?: string; platforms: string[];
  sequentialPromise?: Text; sequentialCaption?: Text;
};

export type CYLShowcaseDemo = {
  id: string; title: string; promise: string; caption: string; url: string; isLocal: boolean;
  switchIds: string[]; switchesOn: string[]; mapping: string;
  // [EN] One web view at a time, so `sideBySide` of the file is shown one after the other. [CN] 同时只有一个 WebView，因此文件中的 `sideBySide` 改为先后对比。
  compare: 'sequential' | 'none'; compareSwitch: string;
  /** [EN] Why it does not run here; "" when it does. [CN] 本平台不能运行的原因；可以运行时为 ""。 */
  reason: string;
};

function pick(text: Text, locale: Locale): string {
  return typeof text === 'string' ? text : (text?.[locale] ?? text?.en ?? '');
}

/** [EN] All demos in file order. `androidCore`: the local server and the switches exist. [CN] 按文件顺序返回全部示例。`androidCore`：本地服务与开关是否存在。 */
export function cylShowcaseDemos(data: unknown, locale: Locale, androidCore: boolean): CYLShowcaseDemo[] {
  const list = (data as { showcase?: { demos?: RawDemo[] } }).showcase?.demos ?? [];
  return list.map((raw) => {
    const switches = raw.switches ?? {};
    const switchIds = Object.keys(switches);
    const isLocal = raw.url.includes('{port}');
    const compareSwitch = raw.compareSwitch ?? '';
    let reason = '';
    if (!raw.platforms.includes('reactNative')) {
      reason = 'for the Android example only';
    } else if (isLocal && !androidCore) {
      reason = 'needs the local web server, which the package has on Android only';
    } else if (switchIds.length > 0 && !androidCore) {
      reason = 'needs a switch of the Android core';
    }
    // [EN] One web view shows a side by side demo one after the other: its own words, and the page runs by itself.
    // [CN] 只有一个 WebView 时，并排示例改为先后显示：使用对应的文字，页面自动运行。
    const halves = raw.compare === 'sideBySide';
    const promise = pick(halves ? (raw.sequentialPromise ?? raw.promise) : raw.promise, locale);
    const caption = pick(halves ? (raw.sequentialCaption ?? raw.caption) : raw.caption, locale);
    const separator = raw.url.includes('?') ? '&' : '?';
    const url = halves ? raw.url + separator + 'auto=1' : raw.url;
    return {
      id: raw.id, title: pick(raw.title, locale), promise, caption, url, isLocal,
      switchIds, switchesOn: switchIds.filter((id) => switches[id] === true),
      mapping: Object.entries(raw.mapping ?? {}).map(([host, ip]) => host + '=' + ip).join(','),
      compare: (raw.compare === 'sideBySide' || raw.compare === 'sequential') && compareSwitch !== '' ? 'sequential' : 'none',
      compareSwitch, reason,
    };
  });
}

const words = (en: string, cn: string, locale: Locale): string => (locale === 'cn' ? cn : en);

/** [EN] One line on how ON and OFF are compared. [CN] 一行说明开与关如何对比。 */
export function cylShowcaseCompareLine(demo: CYLShowcaseDemo, locale: Locale): string {
  return demo.compare === 'sequential'
    ? words('Compare: one after the other, with a button that flips the switch and reloads.', '对比：先后各一次，用按钮切换开关并刷新。', locale)
    : words('Compare: none here, the page shows its own result.', '对比：这里没有，页面自己显示结果。', locale);
}

/** [EN] The label of the banner button, given whether the switch is on now. [CN] 横幅按钮的文字（参数为开关当前是否开启）。 */
export function cylShowcaseFlipLabel(on: boolean, locale: Locale): string {
  return on ? words('Turn OFF and reload', '关闭并刷新', locale) : words('Turn ON and reload', '开启并刷新', locale);
}

/** [EN] The state line of the banner, e.g. `Ajax hook: ON`. [CN] 横幅的状态行，如 `Ajax hook：开启`。 */
export function cylShowcaseStateLine(switchTitle: string, on: boolean, locale: Locale): string {
  return words(switchTitle + ': ' + (on ? 'ON' : 'OFF'), switchTitle + '：' + (on ? '开启' : '关闭'), locale);
}

/** [EN] Where the page of a demo comes from. [CN] 示例页面来自哪里。 */
export function cylShowcaseWhere(demo: CYLShowcaseDemo, locale: Locale): string {
  return demo.isLocal
    ? words('on the phone, no internet needed', '在手机上，不需要联网', locale)
    : words('real site, needs internet', '真实网站，需要联网', locale);
}
