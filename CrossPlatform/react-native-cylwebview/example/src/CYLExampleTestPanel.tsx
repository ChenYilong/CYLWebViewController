/**
 * [EN] The Test panel of the Browser tab (docs/Example-Test-Panel.md), React Native (Android), aligned with the Android panel (PR #61).
 *      Switches: one CollectionViewClassifyMenu tag per switch of Example-Shared/catalog/cyl_webview_scenarios.json (a selected tag is on;
 *      a switch this platform cannot serve is a disabled tag, listed with its reason under "Not available on React Native", never
 *      hidden); the input of a switch is in CYLSearchViewController's `CYLSearchBarView`.
 *      Live switches (the real call each one makes): `ajaxHook` -> `CYLWebViewHostControl.setAjaxHook` (`CYLJSBridgeEngine.isAjaxHookEnabled`),
 *      `webViewPool` -> `CYLWebViewHostControl.setUsesWebViewPool` (`CYLWebViewHost.usesWebViewPool`, applies to web views created afterwards),
 *      `hostMapping` -> `CYLWebViewHttpDns.enable(hostMappings)` / `disable()`,
 *      `eventLog` -> `CYLWebViewHostControl.setAjaxHookEventHandler` (cylEventLog.ts; a run does not change it).
 *      Cards (Panel v2): every scenario, local server scenario and DNS case is a card (title, first sentence, status chip) in three groups.
 *      A card opens a detail view: what happens, what you should see, what it proves, the switches it uses as read-only on / off tags, the
 *      host mapping in a CYLSearch field, Run and "Compare ON vs OFF" (as declared, then the compare switch off; two columns, a tick or a
 *      cross per check with the value found, one verdict line). A run loads about:blank first, then the case's address, waits for the end
 *      of the load, evaluates the checks in the page and is cut off after 30 s. The load itself is always the first row. Manual cases are a
 *      checklist (I saw it / I did not), not ported ones only text. The native checks (`where: "native"`) are skipped: React Native has no
 *      call that reads the cookie store. The sentences, statuses and rules are in cylPanelV2Logic.ts (unit tested), the same as Android.
 * [CN] Browser 页的测试面板（docs/Example-Test-Panel.md），React Native（Android），与 Android 面板（PR #61）对齐。
 *      开关：Example-Shared/catalog/cyl_webview_scenarios.json 中每个开关一个 CollectionViewClassifyMenu 标签（选中即开启；本平台不支持的开关是禁用标签，
 *      原因列在 "Not available on React Native" 下，绝不隐藏）；开关的输入使用 CYLSearchViewController 的 `CYLSearchBarView`。
 *      可用的开关（各自调用的真实接口）：`ajaxHook` -> `CYLWebViewHostControl.setAjaxHook`（`CYLJSBridgeEngine.isAjaxHookEnabled`），
 *      `webViewPool` -> `CYLWebViewHostControl.setUsesWebViewPool`（`CYLWebViewHost.usesWebViewPool`，只对之后创建的 WebView 生效），
 *      `hostMapping` -> `CYLWebViewHttpDns.enable(hostMappings)` / `disable()`，
 *      `eventLog` -> `CYLWebViewHostControl.setAjaxHookEventHandler`（cylEventLog.ts；运行不改变它）。
 *      卡片（面板 v2）：每个场景、本地服务场景与 DNS 用例是一张卡片（标题、第一句、状态标签），分三组。点开卡片进入详情：发生了什么、应该看到什么、
 *      证明了什么、用到的开关（只读的开 / 关标签）、CYLSearch 输入框中的主机映射、Run 与 "Compare ON vs OFF"（先按声明运行，再关掉对比开关；
 *      两列并排，每项检查一个对勾或叉及找到的值，一行结论）。每次运行先加载 about:blank，再加载用例地址，等待加载结束，在页面中执行检查，30 秒后强制结束。
 *      "页面是否加载"始终是第一行。手动用例是检查清单（I saw it / I did not），未移植的只显示文字。原生检查（`where: "native"`）被跳过：
 *      React Native 没有读取 Cookie 存储的调用。句子、状态与规则在 cylPanelV2Logic.ts（有单元测试），与 Android 相同。
 */
import { useEffect, useRef, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, useColorScheme, View, Platform } from 'react-native';
import { CylTagListView } from 'cyl-collection-view-classify-menu-react-native';
import { CYLSearchBarView, cylSearchNavigationBarStandardHeight } from 'cyl-search-view-controller-react-native';
import { CYLLocalServer, CYLWebViewHostControl, CYLWebViewHttpDns } from 'cyl-web-view-controller-react-native';
import { cylExampleTagList, cylExampleTestData } from './CYLExampleShared';
import { cylOrigin, cylParseHostMappings, cylToggleState, type CYLTestToggle } from './cylTestPanelLogic';
import {
  CYL_RUN_LIMIT_MS,
  cylBlocker,
  cylBuildCards,
  cylLocalUrl,
  cylChecklist,
  cylCompare,
  cylCompareBlocker,
  cylDeviceLocale,
  cylFailedRun,
  cylFieldLabel,
  cylResolveUrl,
  cylAskAgain,
  cylRow,
  type CYLProbeDef,
  cylRun,
  cylRunAll,
  cylSettleMs,
  cylShorten,
  cylSingle,
  cylSkippedRow,
  cylStatus0,
  cylStatusOf,
  cylStatusTitle,
  cylSummaryLine,
  cylUnavailableSwitches,
  type CYLCard,
  type CYLOutcome,
  type CYLRow,
  type CYLRun,
  type CYLStatus,
} from './cylPanelV2Logic';
import {
  cylShowcaseCompareLine,
  cylShowcaseDemos,
  cylShowcaseFlipLabel,
  cylShowcaseStateLine,
  cylShowcaseWhere,
  type CYLShowcaseDemo,
} from './cylShowcaseLogic';
import { createCYLEventLog } from './cylEventLog';

type Toggle = CYLTestToggle & { default: boolean };

const toggles = cylExampleTestData.toggles as unknown as Toggle[];
const cards = cylBuildCards(cylExampleTestData as unknown as Parameters<typeof cylBuildCards>[0], cylDeviceLocale(Intl.DateTimeFormat().resolvedOptions().locale), Platform.OS === 'android');

const locale = cylDeviceLocale(Intl.DateTimeFormat().resolvedOptions().locale);
const demos = cylShowcaseDemos(cylExampleTestData, locale, Platform.OS === 'android');

// [EN] One token for the app's JavaScript; the server answers only requests that carry it. `Math.random` is not a cryptographic source: what the
//      server serves here is test data only. [CN] JavaScript 进程内使用同一个令牌，服务只应答带它的请求。`Math.random` 不是密码学随机源：这里
//      提供的只是测试数据。
// eslint-disable-next-line sonarjs/pseudo-random
const serverToken = Array.from({ length: 32 }, () => Math.floor(Math.random() * 16).toString(16)).join('');
// [EN] Beside the token on purpose: Fast Refresh runs this module again (a new token) and keeps a component's refs, so the server of
//      the old token has to be stopped once per module. [CN] 特意与令牌放在一起：Fast Refresh 会重新执行本模块（令牌改变）而保留组件的
//      ref，因此旧令牌的服务要按模块停止一次。
let serverStopped = false;

/** [EN] The log of the switch `eventLog`; `App` starts it. [CN] 开关 `eventLog` 的日志；由 `App` 启动。 */
export const cylExampleEventLog = createCYLEventLog(CYLWebViewHostControl);

/** [EN] The real call of each live switch: read now, set. [CN] 每个可用开关的真实调用：读取当前值、设置。 */
const actions: Record<string, { get: () => Promise<boolean>; set: (on: boolean, input: string) => Promise<void> }> = {
  ajaxHook: { get: async () => (await CYLWebViewHostControl.getState()).ajaxHook, set: (on) => CYLWebViewHostControl.setAjaxHook(on) },
  webViewPool: { get: async () => (await CYLWebViewHostControl.getState()).webViewPool, set: (on) => CYLWebViewHostControl.setUsesWebViewPool(on) },
  hostMapping: {
    get: () => CYLWebViewHttpDns.isEnabled(),
    set: async (on, input) => {
      if (!on) {
        await CYLWebViewHttpDns.disable();
        return;
      }
      const mappings = cylParseHostMappings(input);
      if (mappings === null) {
        throw new Error('type host=ip pairs, separated by commas');
      }
      if (!(await CYLWebViewHttpDns.enable(mappings))) {
        throw new Error('this WebView has no proxy override');
      }
    },
  },
};
actions.eventLog = { get: async () => cylExampleEventLog.isOn(), set: (on) => cylExampleEventLog.set(on) };
const callable = new Set(Object.keys(actions));
const states = toggles.map((toggle) => cylToggleState(toggle, callable));
const switchStates = Object.fromEntries(toggles.map((toggle, index) => [toggle.id, states[index]]));
const switchTitles = Object.fromEntries(toggles.map((toggle) => [toggle.id, toggle.title]));
const titleOf = (id: string) => switchTitles[id] ?? id;

/** [EN] The section titles of the three groups, as on Android. [CN] 三个分组的标题，与 Android 相同。 */
const groups = [
  { group: 'Real page', title: 'Real pages' },
  { group: 'Local server', title: "Local server (the app's own web server, offline)" },
  { group: 'DNS pollution', title: 'DNS pollution cases' },
] as const;

/** [EN] One tag as a button (the Test button, Close, Run). [CN] 作为按钮的单个标签（测试按钮、关闭、运行）。 */
export function CYLExampleTagButton({ title, onPress, width = 120, enabled = true }: { title: string; onPress: () => void; width?: number; enabled?: boolean }) {
  const [height, setHeight] = useState(1);
  return (
    <View style={styles.buttonRow}>
      <CylTagListView
        style={{ width, height }}
        configuration={cylExampleTagList([{ title: '', items: [{ title, enabled }] }])}
        onTagTap={() => (enabled ? onPress() : undefined)}
        onContentHeightChange={setHeight}
      />
    </View>
  );
}

/** [EN] The on / off tags of the live switches (a selected tag is on). [CN] 可用开关的开 / 关标签（选中即开启）。 */
function SwitchTags({ on, busy, apply }: { on: Record<string, boolean>; busy: boolean; apply: (id: string, value: boolean) => void }) {
  const [height, setHeight] = useState(1);
  const indexes = toggles.map((_, index) => index);
  return (
    <CylTagListView
      style={{ height }}
      configuration={{
        ...cylExampleTagList([
          {
            title: 'Switches',
            items: indexes.map((index) => {
              const toggle = toggles[index] as Toggle;
              return { id: toggle.id, title: toggle.title, subtitle: states[index]?.enabled ? toggle.subtitle : states[index]?.reason, enabled: states[index]?.enabled };
            }),
          },
        ]),
        selectionMode: 'multiple',
        selectedItems: indexes.flatMap((index) => (on[(toggles[index] as Toggle).id] ? [{ section: 0, item: index }] : [])),
      }}
      onSelectionChange={(items) => {
        if (busy) {
          return;
        }
        const selected = new Set(items.filter((item) => item.section === 0).map((item) => item.item));
        indexes.forEach((index) => {
          const toggle = toggles[index] as Toggle;
          if (states[index]?.enabled && selected.has(index) !== (on[toggle.id] ?? false)) {
            apply(toggle.id, selected.has(index));
          }
        });
      }}
      onContentHeightChange={setHeight}
    />
  );
}

/** [EN] The hooked requests of the switch `eventLog`, one tag each. [CN] 开关 `eventLog` 的被接管请求，每个一个标签。 */
function EventTags() {
  const [height, setHeight] = useState(1);
  const [lines, setLines] = useState(cylExampleEventLog.lines());
  useEffect(() => {
    setLines(cylExampleEventLog.lines());
    return cylExampleEventLog.subscribe(() => setLines(cylExampleEventLog.lines()));
  }, []);
  if (lines.length === 0) {
    return null;
  }
  return (
    <CylTagListView
      style={{ height }}
      configuration={cylExampleTagList([{ title: '', items: lines.map((title, index) => ({ id: String(index), title })) }])}
      onContentHeightChange={setHeight}
    />
  );
}

/** [EN] On / off tags that only show a state: a tap puts the selection back (the view is rebuilt). [CN] 只显示状态的开 / 关标签：点击后选中状态被恢复（重建视图）。 */
function ReadOnlyTags({ ids, on }: { ids: string[]; on: string[] }) {
  const [height, setHeight] = useState(1);
  const [version, setVersion] = useState(0);
  return (
    <CylTagListView
      key={version}
      style={{ height }}
      configuration={{
        ...cylExampleTagList([{ title: '', items: ids.map((id) => ({ id, title: titleOf(id) })) }]),
        selectionMode: 'multiple',
        selectedItems: ids.flatMap((id, index) => (on.includes(id) ? [{ section: 0, item: index }] : [])),
      }}
      onSelectionChange={() => setVersion((current) => current + 1)}
      onContentHeightChange={setHeight}
    />
  );
}

type Palette = { text: string; sub: string; card: string; border: string; ok: string; bad: string };
const lightPalette: Palette = { text: '#111111', sub: '#666666', card: '#F2F2F7', border: '#D1D1D6', ok: '#1E8E3E', bad: '#D93025' };
const darkPalette: Palette = { text: '#F2F2F7', sub: '#A0A0A8', card: '#1C1C1E', border: '#38383A', ok: '#4CD964', bad: '#FF6B6B' };

/**
 * [EN] The status of a card is one read-only CVCM tag, as in the Android panel (rule 16: a state is a tag, never a chip of my own); its title carries the
 *      tick or the cross. The wrapper takes no touches, so a tap on the tag opens the card like a tap anywhere else on it.
 * [CN] 卡片状态是一个只读的 CVCM 标签，与 Android 面板相同（规则 16：状态就是标签，不自己画 chip）；标题带对勾或叉号。外层不接收触摸，
 *      点在标签上与点在卡片其他位置一样打开卡片。
 */
function StatusTag({ status }: { status: CYLStatus }) {
  const [height, setHeight] = useState(1);
  return (
    <View pointerEvents="none">
      <CylTagListView style={{ height }} configuration={cylExampleTagList([{ title: '', items: [{ title: cylStatusTitle(status) }] }])} onContentHeightChange={setHeight} />
    </View>
  );
}

/** [EN] One column of a result: `header  score`, then a tick or a cross per check with its label and the value found. [CN] 结果的一列：`标题  得分`，然后每项检查一个对勾或叉、名称与找到的值。 */
function Column({ header, run, palette }: { header: string; run: CYLRun; palette: Palette }) {
  const score = run.rows.filter((row) => row.skipped !== true);
  return (
    <View style={[styles.column, { backgroundColor: palette.card, borderColor: palette.border }]}>
      <Text style={[styles.heading, { color: palette.text }]}>{header + '  ' + score.filter((row) => row.ok).length + '/' + score.length}</Text>
      {run.rows.map((row: CYLRow) => (
        <View key={row.id} style={styles.checkRow}>
          <Text style={[styles.mark, { color: row.skipped ? palette.sub : row.ok ? palette.ok : palette.bad }]}>{row.skipped ? '-' : row.ok ? '✓' : '✗'}</Text>
          <View style={styles.fill}>
            <Text style={[styles.cell, { color: palette.text }]}>{row.label}</Text>
            {row.value !== '' ? (
              <Text numberOfLines={2} style={[styles.value, { color: palette.sub }]}>
                {row.value}
              </Text>
            ) : null}
          </View>
        </View>
      ))}
    </View>
  );
}

function Block({ title, text, palette }: { title: string; text: string; palette: Palette }) {
  return text.trim() === '' ? null : (
    <View style={styles.section}>
      <Text style={[styles.label, { color: palette.sub }]}>{title}</Text>
      <Text style={[styles.body, { color: palette.text }]}>{text}</Text>
    </View>
  );
}

/** [EN] A line of a checklist: a box, then one sentence. [CN] 清单的一行：方框加一句话。 */
function Checklist({ title, lines, palette }: { title: string; lines: string[]; palette: Palette }) {
  return (
    <View style={styles.section}>
      <Text style={[styles.label, { color: palette.sub }]}>{title}</Text>
      {lines.map((line, index) => (
        <Text key={index} style={[styles.body, { color: palette.text }]}>
          {'☐  ' + line}
        </Text>
      ))}
    </View>
  );
}

/**
 * [EN] The banner above a running demo: what to look at, and for a compared demo the state of the switch and the button that flips it.
 * [CN] 示例运行时上方的横幅：看什么；对比示例还显示开关状态和切换按钮。
 */
export function CYLExampleShowcaseBanner({ demo, onReload, onHide }: { demo: CYLShowcaseDemo; onReload: () => void; onHide: () => void }) {
  const palette = useColorScheme() === 'dark' ? darkPalette : lightPalette;
  const [on, setOn] = useState(demo.switchesOn.includes(demo.compareSwitch));
  const [problem, setProblem] = useState('');
  async function flip() {
    try {
      await actions[demo.compareSwitch]?.set(!on, demo.mapping);
      setOn(!on);
      setProblem('');
      onReload();
    } catch (error) {
      setProblem(error instanceof Error ? error.message : String(error));
    }
  }
  return (
    <View style={[styles.strip, { backgroundColor: palette.card, borderColor: palette.border }]}>
      <Text style={[styles.heading, { color: palette.text }]}>What to look at</Text>
      <Text style={[styles.body, { color: palette.text }]}>{demo.caption}</Text>
      {demo.compare === 'sequential' ? (
        <>
          <Text style={[styles.body, { color: palette.text }]}>{cylShowcaseStateLine(titleOf(demo.compareSwitch), on, locale)}</Text>
          <CYLExampleTagButton title={cylShowcaseFlipLabel(on, locale)} width={220} onPress={() => void flip()} />
        </>
      ) : null}
      {problem !== '' ? <Text style={[styles.line, { color: palette.bad }]}>{problem}</Text> : null}
      <CYLExampleTagButton title="Hide" onPress={onHide} />
    </View>
  );
}

/**
 * @param onOpenDemo [EN] Shows a Showcase demo in the Browser tab, under its banner. [CN] 在 Browser 页横幅下方显示展示示例。
 * @param loadAndWait [EN] Loads the address in the Browser tab and resolves when that page finished (`loaded`) or failed (`error` says why), after `limit` ms at the latest. [CN] 在 Browser 页加载地址，页面加载结束（`loaded`）或失败（`error` 为原因）时 resolve，最迟 `limit` 毫秒。
 */
export function CYLExampleTestPanel({ loadAndWait, onClose, onOpenDemo }: { loadAndWait: (url: string, limit?: number) => Promise<{ loaded: boolean; error: string | null; timedOut?: boolean }>; onClose: () => void; onOpenDemo?: (url: string, demo: CYLShowcaseDemo) => void }) {
  const dark = useColorScheme() === 'dark';
  const palette = dark ? darkPalette : lightPalette;
  const [on, setOn] = useState<Record<string, boolean>>({});
  // [EN] What the switches really are now (read inside a run, where the state of the render is stale). [CN] 开关的真实当前状态（运行中读取，此时渲染状态已过期）。
  const onRef = useRef<Record<string, boolean>>({});
  // [EN] The text of the inputs of the switches (the live ones, e.g. the host mapping), and of the field of each card; read at run time, so typing needs no re-render. [CN] 开关输入框的文本（可用的开关，如主机映射），以及每张卡片输入框的文本；运行时读取，输入无需重新渲染。
  const inputsRef = useRef<Record<string, string>>({});
  const fieldsRef = useRef<Record<string, string>>({});
  const [statuses, setStatuses] = useState<Record<string, CYLStatus>>({});
  const [outcomes, setOutcomes] = useState<Record<string, CYLOutcome>>({});
  const [openId, setOpenId] = useState<string | null>(null);
  const [message, setMessage] = useState('');
  const [busy, setBusy] = useState(false);
  // [EN] False once the panel is closed: a late answer opens nothing. [CN] 面板关闭后为 false：迟到的结果不再打开任何内容。
  const mountedRef = useRef(true);
  useEffect(() => {
    mountedRef.current = true;
    return () => { mountedRef.current = false; };
  }, []);

  // [EN] The switches start from what the app really is now. [CN] 开关的初值取自应用当前的真实状态。
  useEffect(() => {
    toggles.forEach((toggle, index) => {
      if (states[index]?.enabled) {
        actions[toggle.id]?.get().then((value) => {
          onRef.current = { ...onRef.current, [toggle.id]: value };
          setOn(onRef.current);
        });
      }
    });
  }, []);

  /** [EN] Sets one switch with its real call; returns the error text, or null. [CN] 用真实调用设置一个开关；返回错误文字或 null。 */
  async function setSwitch(id: string, value: boolean, input: string): Promise<string | null> {
    try {
      await actions[id]?.set(value, input);
      onRef.current = { ...onRef.current, [id]: value };
      setOn(onRef.current);
      return null;
    } catch (error) {
      return titleOf(id) + ': ' + (error instanceof Error ? error.message : String(error));
    }
  }

  async function applyTag(id: string, value: boolean) {
    const error = await setSwitch(id, value, inputsRef.current[id] ?? '');
    setMessage(error ?? '');
  }

  const fieldOf = (card: CYLCard) => fieldsRef.current[card.id] ?? card.mapping;

  // [EN] Starts the server, or gets the running one. The first time a server left from before a Fast Refresh is stopped: it has another
  //      token. [CN] 启动服务或取得运行中的服务。第一次时先停止 Fast Refresh 之前遗留的服务：它使用另一个令牌。
  async function localUrl(url: string): Promise<string> {
    if (!serverStopped) {
      await CYLLocalServer.stop();
      serverStopped = true;
    }
    const server = await CYLLocalServer.start({ token: serverToken, exampleRoutes: true, allowedHosts: ['api.cyl.test'] });
    if (server === null) {
      throw new Error('no local web server on this platform');
    }
    return cylLocalUrl(url, server.port, serverToken);
  }

  /** [EN] Exactly the card's switches on, except `off`; false when one failed (the text says which). [CN] 恰好开启卡片的开关（`off` 除外）；有失败时返回错误文字。 */
  async function applySwitches(card: CYLCard, off: string | null): Promise<string | null> {
    const errors: string[] = [];
    for (const [index, toggle] of toggles.entries()) {
      // [EN] `eventLog` only watches: it stays as the user left it. [CN] `eventLog` 只做观察：保持用户的选择。
      if (!states[index]?.enabled || toggle.id === 'eventLog') {
        continue;
      }
      const want = card.switches.includes(toggle.id) && toggle.id !== off;
      const mapping = toggle.id === 'hostMapping' && card.hasMapping ? fieldOf(card) : (inputsRef.current[toggle.id] ?? '');
      // [EN] The host mapping is set again on every run that wants it: the field may have changed. The proxy starts anew, so
      //      no tunnel of the run before is used. [CN] 需要主机映射的每次运行都重新设置：输入框可能已更改。代理重新启动，避免沿用上一次运行的隧道。
      if (want && toggle.id === 'hostMapping') {
        const stopped = await setSwitch(toggle.id, false, '');
        if (stopped !== null) {
          errors.push(stopped);
          continue;
        }
      }
      if (onRef.current[toggle.id] !== want || (want && toggle.id === 'hostMapping')) {
        const error = await setSwitch(toggle.id, want, mapping);
        if (error !== null) {
          errors.push(error);
        }
      }
    }
    return errors.length > 0 ? errors.join('; ') : null;
  }

  /** [EN] Loads the address and evaluates the checks. [CN] 加载地址并执行检查。 */
  async function loadAndProbe(card: CYLCard, url: string, deadline: number): Promise<CYLRun> {
    // [EN] about:blank first: the end of the previous page (or its late events) is over before the target loads, so a stale event cannot end this run. [CN] 先加载 about:blank：上一个页面（及其迟到的事件）在目标加载前已结束，因此过期事件不会结束本次运行。
    await loadAndWait('about:blank', 5000);
    const result = await loadAndWait(url, CYL_RUN_LIMIT_MS);
    if (!result.loaded) {
      return cylFailedRun(card, result.error ?? 'load failed', result.timedOut === true);
    }
    // [EN] A moment for scripts that build the page after the load event. [CN] 留一点时间给 load 事件之后才构建页面的脚本。
    await new Promise<void>((resolve) => setTimeout(() => resolve(), cylSettleMs(card)));
    if (card.expectLoadFail || card.probes.length === 0) {
      return cylRun(card.expectLoadFail, true, null, []);
    }
    const ask = async (probe: CYLProbeDef): Promise<CYLRow> => {
      if (probe.where === 'native' || probe.js === undefined) {
        return cylSkippedRow(probe);
      }
      try {
        return cylRow(probe, await CYLWebViewHostControl.evaluateJavaScript(cylOrigin(url), probe.js));
      } catch (error) {
        return { ...cylRow(probe, undefined), ok: false, value: cylShorten(String(error)) };
      }
    };
    const rows = await cylAskAgain(card.probes, ask, (ms) => new Promise<void>((resolve) => setTimeout(() => resolve(), ms)),
      () => Date.now() < deadline);
    return cylRun(false, true, null, rows);
  }

  /**
   * [EN] Runs `card` once: exactly its `runWith` switches on, except `off` (the Compare button turns one off), then loads its address, waits
   *      for the end of the load (30 s at most) and evaluates the checks. A text in `problem` means the run could not start.
   * [CN] 运行 `card` 一次：恰好开启其 `runWith` 开关，但 `off` 除外（"对比"按钮关闭其中一个），然后加载地址，等待加载结束（最多 30 秒）并执行检查。
   *      `problem` 有内容表示无法开始。
   */
  async function execute(card: CYLCard, off: string | null): Promise<{ run: CYLRun | null; problem: string | null }> {
    const text = fieldOf(card);
    const refused = cylBlocker(card, text, off);
    if (refused !== null) {
      return { run: null, problem: refused };
    }
    let timer: ReturnType<typeof setTimeout> | undefined;
    const previousFallback = await CYLWebViewHttpDns.fallbackToSystemDns();
    try {
      // [EN] The case's system-DNS setting holds for this run only: every way out puts the previous value back (review of #63). [CN] 用例的系统 DNS 设置只在本次运行有效：任何出口都会恢复之前的值（#63 评审）。
      await CYLWebViewHttpDns.setFallbackToSystemDns(card.fallbackToSystemDns ?? true);
      const errors = await applySwitches(card, off);
      if (errors !== null) {
        return { run: null, problem: errors };
      }
      let address = cylResolveUrl(card.url, text);
      if (address.includes('{port}')) {
        try {
          address = await localUrl(address);
        } catch (error) {
          // [EN] The card did not run: a failed load would pass a case that expects it. [CN] 卡片没有运行：否则期望加载失败的用例会误判通过。
          return { run: null, problem: 'Local server: ' + (error instanceof Error ? error.message : String(error)) };
        }
      }
      const late = new Promise<CYLRun>((resolve) => {
        timer = setTimeout(() => resolve(cylFailedRun(card, 'did not finish loading in 30 s', true)), CYL_RUN_LIMIT_MS);
      });
      // [EN] One second before the run is cut off. [CN] 在运行被中断前一秒。
      const deadline = Date.now() + CYL_RUN_LIMIT_MS - 1000;
      return { run: await Promise.race([loadAndProbe(card, address, deadline), late]), problem: null };
    } finally {
      clearTimeout(timer);
      await CYLWebViewHttpDns.setFallbackToSystemDns(previousFallback);
    }
  }

  function record(card: CYLCard, outcome: CYLOutcome, declared: CYLRun) {
    setOutcomes((current) => ({ ...current, [card.id]: outcome }));
    setStatuses((current) => ({ ...current, [card.id]: cylStatusOf(declared) }));
  }

  /** [EN] A card that could not start keeps no older status: it would read as the result of this run. [CN] 未能启动的卡片不保留旧状态：否则会被当成本次结果。 */
  function notRun(card: CYLCard, problem: string | null): string {
    const without = <T,>(current: Record<string, T>): Record<string, T> => Object.fromEntries(Object.entries(current).filter(([id]) => id !== card.id));
    setOutcomes(without);
    setStatuses(without);
    setMessage(problem ?? '');
    return problem ?? '';
  }

  /** [EN] Run once, as declared; why it could not start, else null. [CN] 按声明运行一次；返回无法开始的原因，否则为 null。 */
  async function runOnce(card: CYLCard): Promise<string | null> {
    const { run, problem } = await execute(card, null);
    if (run === null) {
      return notRun(card, problem);
    }
    record(card, cylSingle(run, card.expectLoadFail), run);
    return null;
  }

  /** [EN] Run as declared, then with the compare switch off; the switch is put back afterwards. [CN] 先按声明运行，再关闭对比开关运行；之后把开关恢复。 */
  async function runCompare(card: CYLCard) {
    const key = card.compareSwitch;
    if (key === null) {
      return;
    }
    const blocked = cylCompareBlocker(card, switchTitles, switchStates);
    if (blocked !== null) {
      setMessage(blocked);
      return;
    }
    const first = await execute(card, null);
    if (first.run === null) {
      notRun(card, first.problem);
      return;
    }
    const second = await execute(card, key);
    if (second.run === null) {
      notRun(card, second.problem);
    } else {
      record(card, cylCompare(first.run, second.run), first.run);
    }
    const declared = card.switches.includes(key);
    if (onRef.current[key] !== declared) {
      await setSwitch(key, declared, key === 'hostMapping' && card.hasMapping ? fieldOf(card) : (inputsRef.current[key] ?? ''));
    }
  }

  async function startRun(card: CYLCard, compare: boolean) {
    if (busy) {
      return;
    }
    setBusy(true);
    setMessage(compare ? 'Running ' + card.title + ' with the switch ON, then OFF...' : 'Running ' + card.title + '...');
    if (compare) {
      await runCompare(card);
    } else {
      await runOnce(card);
    }
    setMessage((current) => (current.startsWith('Running') ? '' : current));
    setBusy(false);
  }

  /** [EN] Runs every automated card in turn; each one is bounded by the 30 s of `execute`, so the queue always ends. [CN] 依次运行所有可自动运行的卡片；每张最多 30 秒，因此队列一定会结束。 */
  async function runAll() {
    if (busy) {
      return;
    }
    const queue = cylRunAll(cards);
    setBusy(true);
    const others: string[] = [];
    for (const [index, card] of queue.entries()) {
      setMessage('Running ' + (index + 1) + ' of ' + queue.length + ': ' + card.title);
      const problem = await runOnce(card);
      if (problem !== null) {
        others.push('\nNot run: ' + card.title + ': ' + problem);
      }
    }
    setMessage('Run all finished: ' + (queue.length - others.length) + ' scenarios run' + others.join(''));
    setBusy(false);
  }

  /** [EN] Exactly the demo's switches on, its page served when it is local, then the Browser tab takes over. [CN] 恰好开启示例的开关，本地页面由本地服务提供，然后交给 Browser 页。 */
  async function openDemo(demo: CYLShowcaseDemo) {
    if (busy) {
      return;
    }
    setBusy(true);
    try {
      const card = { id: 'showcase-' + demo.id, switches: demo.switchesOn, hasMapping: demo.mapping !== '', mapping: demo.mapping } as CYLCard;
      const errors = await applySwitches(card, null);
      if (errors !== null) {
        setMessage(demo.title + ': ' + errors);
        return;
      }
      const address = demo.isLocal ? await localUrl(demo.url) : demo.url;
      setMessage('');
      if (mountedRef.current) {
        onOpenDemo?.(address, demo);
      }
    } catch (error) {
      setMessage(demo.title + ': ' + (error instanceof Error ? error.message : String(error)));
    } finally {
      setBusy(false);
    }
  }

  const statusOf = (card: CYLCard): CYLStatus => statuses[card.id] ?? cylStatus0(card);
  const open = cards.find((card) => card.id === openId);

  const unavailable = toggles.filter((_, index) => !states[index]?.enabled);
  const unavailableBlock =
    unavailable.length > 0 ? (
      <Text style={[styles.line, { color: palette.sub }]}>
        {'Not available on React Native:\n' + toggles.flatMap((toggle, index) => (states[index]?.enabled ? [] : ['- ' + toggle.title + ': ' + states[index]?.reason])).join('\n')}
      </Text>
    ) : null;

  if (open) {
    return renderDetail(open);
  }
  return (
    <ScrollView style={styles.fill} contentContainerStyle={styles.content}>
      <CYLExampleTagButton title="Close" onPress={onClose} />
      {message !== '' ? <Text style={[styles.line, { color: palette.text }]}>{message}</Text> : null}
      <View style={[styles.strip, { backgroundColor: palette.card, borderColor: palette.border }]}>
        <Text style={[styles.heading, { color: palette.text }]}>{cylSummaryLine(cards.map(statusOf))}</Text>
      </View>
      <CYLExampleTagButton title="Run all automated" width={200} enabled={!busy} onPress={() => void runAll()} />
      <Text style={[styles.sectionTitle, { color: palette.text }]}>{'Showcase (' + demos.length + ')'}</Text>
      {demos.map((demo) => (
        <View key={demo.id} testID={'showcase-' + demo.id} style={[styles.card, { backgroundColor: palette.card, borderColor: palette.border }]}>
          <Text style={[styles.cardTitle, { color: palette.text }]}>{demo.title}</Text>
          <Text style={[styles.body, { color: palette.sub }]}>{cylShowcaseWhere(demo, locale)}</Text>
          <Text style={[styles.body, { color: palette.text }]}>{demo.promise}</Text>
          {demo.switchIds.length > 0 ? <ReadOnlyTags ids={demo.switchIds} on={demo.switchesOn} /> : null}
          <Text style={[styles.body, { color: palette.sub }]}>{cylShowcaseCompareLine(demo, locale)}</Text>
          {demo.reason !== '' ? (
            <Text style={[styles.body, { color: palette.sub }]}>{'Cannot run here: ' + demo.reason}</Text>
          ) : (
            <CYLExampleTagButton title="Open demo" width={160} enabled={!busy} onPress={() => void openDemo(demo)} />
          )}
        </View>
      ))}
      {groups.map(({ group, title }) => {
        const inGroup = cards.filter((card) => card.group === group);
        return (
          <View key={group}>
            <Text style={[styles.sectionTitle, { color: palette.text }]}>{title + ' (' + inGroup.length + ')'}</Text>
            {inGroup.map((card) => (
              <Pressable key={card.id} onPress={() => setOpenId(card.id)} style={[styles.card, { backgroundColor: palette.card, borderColor: palette.border }]}>
                <View style={styles.cardHead}>
                  <Text style={[styles.cardTitle, { color: palette.text }]}>{card.title}</Text>
                </View>
                <Text numberOfLines={3} style={[styles.body, { color: palette.sub }]}>
                  {card.summary}
                </Text>
                <StatusTag status={statusOf(card)} />
              </Pressable>
            ))}
          </View>
        );
      })}
      <Text style={[styles.sectionTitle, { color: palette.text }]}>Switches</Text>
      <SwitchTags on={on} busy={busy} apply={(id, value) => void applyTag(id, value)} />
      <EventTags />
      {toggles.map((toggle, index) =>
        toggle.input && states[index]?.enabled ? (
          <CYLSearchBarView
            key={toggle.id}
            style={{ height: cylSearchNavigationBarStandardHeight() }}
            embedsInNavigationBar
            preset="navigationField"
            placeholder={toggle.title + ': ' + toggle.input}
            onTextChange={(event) => {
              inputsRef.current = { ...inputsRef.current, [toggle.id]: event.nativeEvent.text };
            }}
            onSubmit={(event) => {
              const text = event.nativeEvent.text;
              inputsRef.current = { ...inputsRef.current, [toggle.id]: text };
              if (onRef.current[toggle.id]) {
                void applyTag(toggle.id, true);
              }
            }}
          />
        ) : null
      )}
      {unavailableBlock}
    </ScrollView>
  );

  /** [EN] The detail view of the open card, in the order of Android's. [CN] 打开的卡片的详情页，顺序与 Android 相同。 */
  function renderDetail(card: CYLCard) {
    const outcome = outcomes[card.id];
    const used = [...new Set([...card.switches, ...(card.compareSwitch === null ? [] : [card.compareSwitch])])];
    const usedHere = used.filter((id) => switchStates[id]?.enabled === true);
    const notHere = cylUnavailableSwitches(card, switchStates);
    const done = (
      <>
        {outcome !== undefined ? (
          <View style={styles.result}>
            <Text style={[styles.summary, { color: outcome.good === true ? palette.ok : outcome.good === false ? palette.bad : palette.text }]}>{outcome.summary}</Text>
            <View style={styles.columns}>
              {outcome.columns.map(([header, run]) => (
                <Column key={header} header={header} run={run} palette={palette} />
              ))}
            </View>
          </View>
        ) : null}
      </>
    );
    return (
      <ScrollView style={styles.fill} contentContainerStyle={styles.content}>
        <CYLExampleTagButton
          title="< Back"
          onPress={() => {
            setOpenId(null);
            setMessage('');
          }}
        />
        {message !== '' ? <Text style={[styles.line, { color: palette.text }]}>{message}</Text> : null}
        <View style={styles.cardHead}>
          <Text style={[styles.cardTitle, { color: palette.text }]}>{card.title}</Text>
        </View>
        <StatusTag status={statusOf(card)} />
        {card.kind === 'manual' ? (
          <>
            {cylChecklist(card).map((part) => (
              <Checklist key={part.title} title={part.title} lines={part.lines} palette={palette} />
            ))}
            <Block title="What it proves" text={card.proves} palette={palette} />
          </>
        ) : (
          <>
            <Block title="What happens" text={card.situation} palette={palette} />
            <Block title="What you should see" text={card.expect} palette={palette} />
            <Block title="What it proves" text={card.proves} palette={palette} />
          </>
        )}
        {card.kind === 'covered' ? <Text style={[styles.note, { color: palette.sub }]}>{card.reason}</Text> : null}
        {card.kind === 'notPorted' ? <Text style={[styles.note, { color: palette.sub }]}>Not ported: there is nothing to run on this platform.</Text> : null}
        {card.kind === 'manual' ? (
          <View style={styles.columns}>
            <CYLExampleTagButton title="I saw it" onPress={() => setStatuses((current) => ({ ...current, [card.id]: 'Passed' }))} />
            <CYLExampleTagButton title="I did not" onPress={() => setStatuses((current) => ({ ...current, [card.id]: 'Failed' }))} />
          </View>
        ) : null}
        {card.kind === 'cannotRun' ? <Text style={[styles.note, { color: palette.sub }]}>{'Cannot run yet: ' + card.reason}</Text> : null}
        {card.kind === 'auto' ? (
          <>
            <Text style={[styles.note, { color: palette.sub }]}>Switches it uses (on = highlighted)</Text>
            {usedHere.length === 0 ? <Text style={[styles.body, styles.indent, { color: palette.text }]}>None: every switch is off for this scenario.</Text> : <ReadOnlyTags ids={usedHere} on={card.switches} />}
            {notHere.length > 0 ? <Text style={[styles.line, { color: palette.sub }]}>{'Not available on React Native: ' + notHere.map(titleOf).join(', ')}</Text> : null}
            {card.compareSwitch !== null ? <Text style={[styles.line, { color: palette.sub }]}>{'Compare turns off: ' + titleOf(card.compareSwitch)}</Text> : null}
            {card.hasMapping ? (
              <View>
                <Text style={[styles.note, { color: palette.sub }]}>{cylFieldLabel(card)}</Text>
                <CYLSearchBarView
                  key={card.id}
                  style={{ height: cylSearchNavigationBarStandardHeight() }}
                  embedsInNavigationBar
                  preset="navigationField"
                  text={fieldOf(card)}
                  placeholder="host=ip"
                  onTextChange={(event) => {
                    fieldsRef.current = { ...fieldsRef.current, [card.id]: event.nativeEvent.text };
                  }}
                  onSubmit={(event) => {
                    fieldsRef.current = { ...fieldsRef.current, [card.id]: event.nativeEvent.text };
                  }}
                />
              </View>
            ) : null}
            <View style={styles.columns}>
              <CYLExampleTagButton title="Run" enabled={!busy} onPress={() => void startRun(card, false)} />
              {card.compareSwitch !== null ? <CYLExampleTagButton title="Compare ON vs OFF" width={220} enabled={!busy} onPress={() => void startRun(card, true)} /> : null}
            </View>
          </>
        ) : null}
        {done}
      </ScrollView>
    );
  }
}

const styles = StyleSheet.create({
  fill: { flex: 1 },
  content: { paddingBottom: 24 },
  buttonRow: { alignItems: 'flex-end' },
  strip: { marginHorizontal: 16, marginVertical: 8, padding: 12, borderRadius: 12, borderWidth: StyleSheet.hairlineWidth },
  card: { marginHorizontal: 16, marginVertical: 6, padding: 12, borderRadius: 12, borderWidth: StyleSheet.hairlineWidth },
  cardHead: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', paddingHorizontal: 16, paddingVertical: 4 },
  cardTitle: { flex: 1, fontSize: 16, fontWeight: '600', paddingRight: 8 },
  section: { paddingHorizontal: 16, paddingVertical: 6 },
  sectionTitle: { fontSize: 16, fontWeight: '700', paddingHorizontal: 16, paddingTop: 16, paddingBottom: 4 },
  heading: { fontSize: 14, fontWeight: '600' },
  label: { fontSize: 13, fontWeight: '600' },
  note: { fontSize: 13, fontWeight: '600', paddingHorizontal: 16, paddingTop: 14 },
  indent: { paddingHorizontal: 16 },
  body: { fontSize: 14, marginTop: 2 },
  summary: { fontSize: 16, fontWeight: '600' },
  result: { paddingHorizontal: 16, paddingTop: 16 },
  columns: { flexDirection: 'row', paddingHorizontal: 16, gap: 8, marginTop: 10 },
  column: { flex: 1, padding: 10, borderRadius: 12, borderWidth: StyleSheet.hairlineWidth },
  checkRow: { flexDirection: 'row', paddingTop: 6 },
  mark: { width: 22, fontSize: 16, fontWeight: '700' },
  line: { paddingHorizontal: 16, paddingVertical: 2, fontSize: 12 },
  cell: { fontSize: 13 },
  value: { fontSize: 11 },
});
