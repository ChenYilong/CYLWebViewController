/**
 * [EN] The Test panel of the Browser tab (docs/Example-Test-Panel.md), React Native (Android): one CollectionViewClassifyMenu tag per
 *      switch of Example-Shared/catalog/cyl_webview_scenarios.json (a selected tag is on; a switch this platform cannot serve is a
 *      disabled tag with its reason below, never hidden), the input of a switch in CYLSearchViewController's `CYLSearchBarView`, and the
 *      scenarios: a tap switches exactly the scenario's `runWith` switches on, loads its URL in the Browser tab, then evaluates every
 *      probe in the page and shows pass / fail per probe as a tag. The native probes (`where: "native"`) are skipped: React Native has
 *      no call that reads the cookie store.
 *      Live switches (the real call each one makes): `ajaxHook` -> `CYLWebViewHostControl.setAjaxHook` (`CYLJSBridgeEngine.isAjaxHookEnabled`),
 *      `webViewPool` -> `CYLWebViewHostControl.setUsesWebViewPool` (`CYLWebViewHost.usesWebViewPool`, applies to web views created afterwards),
 *      `hostMapping` -> `CYLWebViewHttpDns.enable(hostMappings)` / `disable()`.
 *      Panel v2 (docs/Example-Test-Panel.md): every scenario and DNS case is a card (title, one sentence, status chip); a card opens a
 *      detail view (what happens, what you should see, what it proves, its switches as the same on / off tags, the host mapping in the
 *      CYLSearch field), a plain Run, and "Compare ON vs OFF" (ON as declared, then the key switch off; two columns, a check or a cross per
 *      probe, one verdict line). Manual cases are a checklist (I saw it / I did not), not ported ones only text. The verdict wording,
 *      the comparison, the status model and the locale pick are in cylPanelV2Logic.ts (unit tested, no React Native import).
 * [CN] Browser 页的测试面板（docs/Example-Test-Panel.md），React Native（Android）：Example-Shared/catalog/cyl_webview_scenarios.json 中每个开关
 *      一个 CollectionViewClassifyMenu 标签（选中即开启；本平台不支持的开关是禁用标签，原因显示在下方，绝不隐藏），开关的输入使用
 *      CYLSearchViewController 的 `CYLSearchBarView`，以及场景：点击后只打开该场景 `runWith` 中的开关、在 Browser 页加载其 URL，再在页面中执行
 *      每个探针，并以标签显示每个探针的通过 / 失败。原生探针（`where: "native"`）被跳过：React Native 没有读取 Cookie 存储的调用。
 *      可用的开关（各自调用的真实接口）：`ajaxHook` -> `CYLWebViewHostControl.setAjaxHook`（`CYLJSBridgeEngine.isAjaxHookEnabled`），
 *      `webViewPool` -> `CYLWebViewHostControl.setUsesWebViewPool`（`CYLWebViewHost.usesWebViewPool`，只对之后创建的 WebView 生效），
 *      `hostMapping` -> `CYLWebViewHttpDns.enable(hostMappings)` / `disable()`。
 * [CN] 面板 v2（docs/Example-Test-Panel.md）：每个场景与 DNS 用例是一张卡片（标题、一句话、状态标签）；点开卡片进入详情（发生了什么、应该看到什么、
 *      证明了什么、同样的开 / 关标签、CYLSearch 输入框中的主机映射）、单次 Run 以及 "Compare ON vs OFF"（先按声明开启，再关掉关键开关；两列并排，
 *      每个探针一个对勾或叉，一行结论）。手动用例是检查清单（I saw it / I did not），未移植的只显示文字。结论措辞、对比、状态模型与语言选择在
 */
import { useEffect, useState, type ReactNode } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, useColorScheme, View } from 'react-native';
import { CylTagListView } from 'cyl-collection-view-classify-menu-react-native';
import { CYLSearchBarView, cylSearchNavigationBarStandardHeight } from 'cyl-search-view-controller-react-native';
import { CYLWebViewHostControl, CYLWebViewHttpDns } from 'cyl-web-view-controller-react-native';
import { cylExampleTagList, cylExampleTestData } from './CYLExampleShared';
import { cylOrigin, cylParseHostMappings, cylToggleState, type CYLTestToggle } from './cylTestPanelLogic';
import {
  cylBlocker,
  cylBuildCards,
  cylCardStatus,
  cylChecklist,
  cylCompare,
  cylDeviceLocale,
  cylHalves,
  cylJudge,
  cylResolveUrl,
  cylRunAllIds,
  cylSummary,
  cylSummaryText,
  type CYLCard,
  type CYLJudged,
  type CYLOutcome,
  type CYLStatus,
} from './cylPanelV2Logic';

type Toggle = CYLTestToggle & { default: boolean };

const toggles = cylExampleTestData.toggles as unknown as Toggle[];
const cards = cylBuildCards(cylExampleTestData as unknown as Parameters<typeof cylBuildCards>[0], cylDeviceLocale(Intl.DateTimeFormat().resolvedOptions().locale));

/** [EN] The real call of each live switch: read now, set. [CN] 每个可用开关的真实调用：读取当前值、设置。 */
const actions: Record<string, { get: () => Promise<boolean>; set: (on: boolean, input: string) => Promise<void> }> = {
  ajaxHook: { get: async () => (await CYLWebViewHostControl.getState()).ajaxHook, set: (on) => CYLWebViewHostControl.setAjaxHook(on) },
  webViewPool: { get: async () => (await CYLWebViewHostControl.getState()).webViewPool, set: (on) => CYLWebViewHostControl.setUsesWebViewPool(on) },
  hostMapping: {
    get: () => CYLWebViewHttpDns.isEnabled(),
    set: async (on, input) => {
      if (!on) {
        await CYLWebViewHttpDns.disable();
      } else if (!(await CYLWebViewHttpDns.enable(cylParseHostMappings(input)))) {
        throw new Error('HTTPDNS did not start: this web view has no proxy override');
      }
    },
  },
};
const callable = new Set(Object.keys(actions));
const states = toggles.map((toggle) => cylToggleState(toggle, callable));
const switchStates = Object.fromEntries(toggles.map((toggle, index) => [toggle.id, states[index]]));

/** [EN] 30 s for one scenario (one half of a comparison). [CN] 一个场景（对比的一半）30 秒。 */
const SCENARIO_TIMEOUT_MS = 30000;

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

/** [EN] The on / off tags of some switches: the live switches of v1 (a selected tag is on). [CN] 若干开关的开 / 关标签：v1 的实时开关（选中即开启）。 */
function SwitchTags({ title, indexes, on, busy, apply }: { title: string; indexes: number[]; on: Record<string, boolean>; busy: boolean; apply: (id: string, value: boolean) => void }) {
  const [height, setHeight] = useState(1);
  return (
    <CylTagListView
      style={{ height }}
      configuration={{
        ...cylExampleTagList([
          {
            title,
            items: indexes.map((index) => {
              const toggle = toggles[index] as Toggle;
              return { id: toggle.id, title: toggle.title, subtitle: states[index]?.enabled ? toggle.subtitle : states[index]?.reason, enabled: states[index]?.enabled };
            }),
          },
        ]),
        selectionMode: 'multiple',
        selectedItems: indexes.flatMap((index, position) => (on[(toggles[index] as Toggle).id] ? [{ section: 0, item: position }] : [])),
      }}
      onSelectionChange={(items) => {
        if (busy) {
          return;
        }
        const selected = new Set(items.filter((item) => item.section === 0).map((item) => item.item));
        indexes.forEach((index, position) => {
          const toggle = toggles[index] as Toggle;
          if (states[index]?.enabled && selected.has(position) !== (on[toggle.id] ?? false)) {
            apply(toggle.id, selected.has(position));
          }
        });
      }}
      onContentHeightChange={setHeight}
    />
  );
}

type Palette = { text: string; sub: string; card: string; border: string; ok: string; bad: string };
const lightPalette: Palette = { text: '#111111', sub: '#666666', card: '#F2F2F7', border: '#D1D1D6', ok: '#1E8E3E', bad: '#D93025' };
const darkPalette: Palette = { text: '#F2F2F7', sub: '#A0A0A8', card: '#1C1C1E', border: '#38383A', ok: '#4CD964', bad: '#FF6B6B' };

/** [EN] The status chip's colours (a plain view). [CN] 状态标签的颜色（普通视图）。 */
function chipColors(status: CYLStatus, dark: boolean): { background: string; color: string } {
  switch (status) {
    case 'Passed':
      return { background: dark ? '#14532D' : '#D7F0DD', color: dark ? '#BBF7D0' : '#14532D' };
    case 'Failed':
      return { background: dark ? '#7F1D1D' : '#FAD4D0', color: dark ? '#FECACA' : '#7F1D1D' };
    case 'Manual':
      return { background: dark ? '#78350F' : '#FDE9C8', color: dark ? '#FDE68A' : '#78350F' };
    default:
      return { background: dark ? '#3A3A3C' : '#E5E5EA', color: dark ? '#D1D1D6' : '#48484A' };
  }
}

function Chip({ status, dark }: { status: CYLStatus; dark: boolean }) {
  const colors = chipColors(status, dark);
  return (
    <View style={[styles.chip, { backgroundColor: colors.background }]}>
      <Text style={[styles.chipText, { color: colors.color }]}>{status}</Text>
    </View>
  );
}

/** [EN] One column of the comparison: a green check or a red cross per probe. [CN] 对比的一列：每个探针一个绿色对勾或红色叉。 */
function Column({ title, results, palette }: { title: string; results: CYLJudged[]; palette: Palette }) {
  const ran = results.filter((result) => !result.skipped);
  return (
    <View style={styles.column}>
      <Text style={[styles.heading, { color: palette.text }]}>{title + ' ' + ran.filter((result) => result.ok).length + '/' + ran.length}</Text>
      {results.map((result) => (
        <Text key={result.id} style={[styles.line, { color: result.skipped ? palette.sub : result.ok ? palette.ok : palette.bad }]}>
          {(result.skipped ? '- ' : result.ok ? '\u2713 ' : '\u2717 ') + result.label}
        </Text>
      ))}
    </View>
  );
}

function Section({ title, text, palette }: { title: string; text: string; palette: Palette }): ReactNode {
  return text === '' ? null : (
    <View style={styles.section}>
      <Text style={[styles.heading, { color: palette.text }]}>{title}</Text>
      <Text style={[styles.body, { color: palette.sub }]}>{text}</Text>
    </View>
  );
}

/**
 * @param loadAndWait [EN] Loads the address in the Browser tab and resolves when that page finished (or failed). [CN] 在 Browser 页加载地址，页面加载结束（或失败）时 resolve。
 */
export function CYLExampleTestPanel({ loadAndWait, onClose }: { loadAndWait: (url: string) => Promise<string>; onClose: () => void }) {
  const dark = useColorScheme() === 'dark';
  const palette = dark ? darkPalette : lightPalette;
  const [on, setOn] = useState<Record<string, boolean>>({});
  const [inputs, setInputs] = useState<Record<string, string>>({});
  // [EN] The host mapping typed per card (prefilled from the case's `mapping`). [CN] 每张卡片的主机映射输入（用用例的 `mapping` 预填）。
  const [mappings, setMappings] = useState<Record<string, string>>({});
  const [outcomes, setOutcomes] = useState<Record<string, CYLOutcome>>({});
  const [openId, setOpenId] = useState<string | null>(null);
  const [status, setStatus] = useState('');
  const [busy, setBusy] = useState(false);

  // [EN] The switches start from what the app really is now. [CN] 开关的初值取自应用当前的真实状态。
  useEffect(() => {
    toggles.forEach((toggle, index) => {
      if (states[index]?.enabled) {
        actions[toggle.id]?.get().then((value) => setOn((current) => ({ ...current, [toggle.id]: value })));
      }
    });
  }, []);

  async function apply(id: string, value: boolean, input = inputs[id] ?? '') {
    try {
      await actions[id]?.set(value, input);
      setOn((current) => ({ ...current, [id]: value }));
      setStatus('');
    } catch (error) {
      setStatus(id + ': ' + String(error));
    }
  }

  const mappingOf = (card: CYLCard) => mappings[card.id] ?? card.mapping;

  /** [EN] One run: exactly `switchesOn` on (the others off), load, evaluate the probes. [CN] 一次运行：只开启 `switchesOn`（其余关闭），加载，执行探针。 */
  async function runHalf(card: CYLCard, switchesOn: Set<string>): Promise<CYLJudged[]> {
    const mapping = mappingOf(card);
    const url = cylResolveUrl(card.url, mapping);
    for (const [index, toggle] of toggles.entries()) {
      if (states[index]?.enabled) {
        await apply(toggle.id, switchesOn.has(toggle.id), toggle.id === 'hostMapping' ? mapping : (inputs[toggle.id] ?? ''));
      }
    }
    const loaded = await loadAndWait(url);
    const judged: CYLJudged[] = [];
    for (const probe of card.probes) {
      if (probe.where === 'load') {
        judged.push(cylJudge(probe, loaded));
      } else if (probe.where === 'page' && probe.js !== undefined) {
        try {
          judged.push(cylJudge(probe, await CYLWebViewHostControl.evaluateJavaScript(cylOrigin(url), probe.js)));
        } catch (error) {
          judged.push(cylJudge(probe, undefined, String(error)));
        }
      } else {
        judged.push(cylJudge(probe, undefined));
      }
    }
    return judged;
  }

  async function runWithTimeout(card: CYLCard, switchesOn: Set<string>): Promise<CYLJudged[]> {
    let timer: ReturnType<typeof setTimeout> | undefined;
    const late = new Promise<CYLJudged[]>((resolve) => {
      timer = setTimeout(() => resolve(card.probes.map((probe) => cylJudge(probe, undefined, 'timed out after 30 s'))), SCENARIO_TIMEOUT_MS);
    });
    try {
      return await Promise.race([runHalf(card, switchesOn), late]);
    } finally {
      clearTimeout(timer);
    }
  }

  /** [EN] Runs a card once, or as ON then OFF. [CN] 运行一张卡片一次，或先开后关各一次。 */
  async function execute(card: CYLCard, compare: boolean) {
    const blocker = cylBlocker(card, mappingOf(card));
    if (blocker !== null) {
      setStatus(card.title + ': ' + blocker);
      return;
    }
    setStatus('Running ' + card.title + ' ...');
    const declared = new Set(card.switches);
    const onResults = await runWithTimeout(card, declared);
    const outcome: CYLOutcome = { type: 'run', on: onResults };
    if (compare) {
      const without = new Set(card.switches.filter((id) => id !== card.keySwitch));
      outcome.off = await runWithTimeout(card, without);
    }
    setOutcomes((current) => ({ ...current, [card.id]: outcome }));
    setStatus('');
  }

  async function runOne(card: CYLCard, compare: boolean) {
    if (!busy) {
      setBusy(true);
      await execute(card, compare);
      setBusy(false);
    }
  }

  async function runAll() {
    if (busy) {
      return;
    }
    setBusy(true);
    for (const id of cylRunAllIds(cards)) {
      const card = cards.find((candidate) => candidate.id === id);
      if (card && cylHalves(card, switchStates).on.ok) {
        await execute(card, false);
      }
    }
    setBusy(false);
  }

  const statusOf = (card: CYLCard) => cylCardStatus(card, outcomes[card.id]);
  const summary = cylSummary(cards.map(statusOf));
  const open = cards.find((card) => card.id === openId);

  if (open) {
    return renderDetail();
  }
  return (
    <ScrollView style={styles.fill} contentContainerStyle={styles.content}>
      <CYLExampleTagButton title="Close" onPress={onClose} />
      <View style={[styles.strip, { backgroundColor: palette.card, borderColor: palette.border }]}>
        <Text style={[styles.heading, { color: palette.text }]}>{cylSummaryText(summary)}</Text>
      </View>
      <CYLExampleTagButton title={busy ? 'Running ...' : 'Run all automated'} width={200} enabled={!busy} onPress={() => void runAll()} />
      {cards.map((card) => (
        <Pressable key={card.id} onPress={() => setOpenId(card.id)} style={[styles.card, { backgroundColor: palette.card, borderColor: palette.border }]}>
          <View style={styles.cardHead}>
            <Text style={[styles.cardTitle, { color: palette.text }]}>{card.title}</Text>
            <Chip status={statusOf(card)} dark={dark} />
          </View>
          <Text numberOfLines={3} style={[styles.body, { color: palette.sub }]}>
            {card.sentence}
          </Text>
        </Pressable>
      ))}
      <SwitchTags title="Switches" indexes={toggles.map((_, index) => index)} on={on} busy={busy} apply={(id, value) => void apply(id, value)} />
      {toggles.map((toggle, index) =>
        states[index]?.enabled ? null : (
          <Text key={toggle.id} style={[styles.line, { color: palette.sub }]}>
            {toggle.title + ' (disabled): ' + states[index]?.reason}
          </Text>
        )
      )}
      {toggles.map((toggle, index) =>
        toggle.input && states[index]?.enabled ? (
          <CYLSearchBarView
            key={toggle.id}
            style={{ height: cylSearchNavigationBarStandardHeight() }}
            embedsInNavigationBar
            preset="navigationField"
            placeholder={toggle.title + ': ' + toggle.input}
            onSubmit={(event) => {
              const text = event.nativeEvent.text;
              setInputs((current) => ({ ...current, [toggle.id]: text }));
              if (on[toggle.id]) {
                void apply(toggle.id, true, text);
              }
            }}
          />
        ) : null
      )}
      {status !== '' ? <Text style={[styles.line, { color: palette.sub }]}>{status}</Text> : null}
    </ScrollView>
  );

  /** [EN] The detail view of the open card. [CN] 打开的卡片的详情页。 */
  function renderDetail() {
    const card = open as CYLCard;
    const outcome = outcomes[card.id];
    const halves = cylHalves(card, switchStates);
    const shownIndexes = toggles.flatMap((toggle, index) => (card.switches.includes(toggle.id) || toggle.id === card.keySwitch ? [index] : []));
    const answers = outcome?.type === 'manual' ? outcome.answers : [];
    const compare = outcome?.type === 'run' && outcome.off ? cylCompare(outcome.on, outcome.off) : null;
    return (
      <ScrollView style={styles.fill} contentContainerStyle={styles.content}>
        <CYLExampleTagButton title="Back" onPress={() => setOpenId(null)} />
        <View style={styles.cardHead}>
          <Text style={[styles.cardTitle, { color: palette.text }]}>{card.title}</Text>
          <Chip status={statusOf(card)} dark={dark} />
        </View>
        <Section title="What happens" text={card.situation} palette={palette} />
        <Section title="What you should see" text={card.expect} palette={palette} />
        <Section title="What it proves" text={card.proves} palette={palette} />
        {card.kind === 'notPorted' ? <Section title="Not ported" text={card.reason} palette={palette} /> : null}
        {card.kind === 'unavailable' ? <Section title="Not available here" text={card.reason} palette={palette} /> : null}
        {card.kind === 'auto' || card.kind === 'manual' ? (
          <>
            <SwitchTags title="Switches this case uses" indexes={shownIndexes} on={on} busy={busy} apply={(id, value) => void apply(id, value)} />
            {shownIndexes.flatMap((index) => (states[index]?.enabled ? [] : [<Text key={index} style={[styles.line, { color: palette.sub }]}>{(toggles[index] as Toggle).title + ' (disabled): ' + states[index]?.reason}</Text>]))}
            {card.mapping !== '' ? (
              <CYLSearchBarView
                key={card.id}
                style={{ height: cylSearchNavigationBarStandardHeight() }}
                embedsInNavigationBar
                preset="navigationField"
                text={mappingOf(card)}
                placeholder="Host mapping: host=ip"
                onSubmit={(event) => {
                  const text = event.nativeEvent.text;
                  setMappings((current) => ({ ...current, [card.id]: text }));
                }}
              />
            ) : null}
          </>
        ) : null}
        {card.kind === 'auto' ? (
          <>
            <CYLExampleTagButton title={busy ? 'Running ...' : 'Run'} enabled={!busy} onPress={() => void runOne(card, false)} />
            <CYLExampleTagButton title={halves.compareLabel} width={320} enabled={!busy && halves.compareOk} onPress={() => void runOne(card, true)} />
            {halves.missing.length > 0 ? <Text style={[styles.line, { color: palette.sub }]}>{'Runs without: ' + halves.missing.join('; ')}</Text> : null}
            {outcome?.type === 'run' ? (
              <View style={styles.columns}>
                <Column title={compare ? 'ON' : 'Result'} results={outcome.on} palette={palette} />
                {outcome.off ? <Column title="OFF" results={outcome.off} palette={palette} /> : null}
              </View>
            ) : null}
            {compare ? <Text style={[styles.heading, { color: compare.matters ? palette.bad : palette.text }]}>{compare.text}</Text> : null}
          </>
        ) : null}
        {card.kind === 'manual'
          ? cylChecklist(card).map((line, index) => (
              <View key={line.kind} style={[styles.card, { backgroundColor: palette.card, borderColor: palette.border }]}>
                <Text style={[styles.heading, { color: palette.text }]}>{line.kind + ': ' + line.text}</Text>
                <Text style={[styles.line, { color: answers[index] === true ? palette.ok : answers[index] === false ? palette.bad : palette.sub }]}>
                  {answers[index] === true ? '\u2713 I saw it' : answers[index] === false ? '\u2717 I did not' : 'Not answered'}
                </Text>
                <View style={styles.columns}>
                  <CYLExampleTagButton title="I saw it" onPress={() => answer(card, index, true)} />
                  <CYLExampleTagButton title="I did not" onPress={() => answer(card, index, false)} />
                </View>
              </View>
            ))
          : null}
        {status !== '' ? <Text style={[styles.line, { color: palette.sub }]}>{status}</Text> : null}
      </ScrollView>
    );
  }

  function answer(card: CYLCard, index: number, value: boolean) {
    setOutcomes((current) => {
      const previous = current[card.id];
      const answers = previous?.type === 'manual' ? [...previous.answers] : [];
      answers[index] = value;
      return { ...current, [card.id]: { type: 'manual', answers } };
    });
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
  chip: { borderRadius: 10, paddingHorizontal: 8, paddingVertical: 2 },
  chipText: { fontSize: 12, fontWeight: '600' },
  section: { paddingHorizontal: 16, paddingVertical: 6 },
  heading: { fontSize: 14, fontWeight: '600' },
  body: { fontSize: 14, marginTop: 2 },
  columns: { flexDirection: 'row', paddingHorizontal: 16, gap: 12 },
  column: { flex: 1 },
  line: { paddingHorizontal: 16, paddingVertical: 2, fontSize: 12 },
});
