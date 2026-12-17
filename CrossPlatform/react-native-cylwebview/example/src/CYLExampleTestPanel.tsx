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
 * [CN] Browser 页的测试面板（docs/Example-Test-Panel.md），React Native（Android）：Example-Shared/catalog/cyl_webview_scenarios.json 中每个开关
 *      一个 CollectionViewClassifyMenu 标签（选中即开启；本平台不支持的开关是禁用标签，原因显示在下方，绝不隐藏），开关的输入使用
 *      CYLSearchViewController 的 `CYLSearchBarView`，以及场景：点击后只打开该场景 `runWith` 中的开关、在 Browser 页加载其 URL，再在页面中执行
 *      每个探针，并以标签显示每个探针的通过 / 失败。原生探针（`where: "native"`）被跳过：React Native 没有读取 Cookie 存储的调用。
 *      可用的开关（各自调用的真实接口）：`ajaxHook` -> `CYLWebViewHostControl.setAjaxHook`（`CYLJSBridgeEngine.isAjaxHookEnabled`），
 *      `webViewPool` -> `CYLWebViewHostControl.setUsesWebViewPool`（`CYLWebViewHost.usesWebViewPool`，只对之后创建的 WebView 生效），
 *      `hostMapping` -> `CYLWebViewHttpDns.enable(hostMappings)` / `disable()`。
 */
import { useEffect, useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { CylTagListView } from 'cyl-collection-view-classify-menu-react-native';
import { CYLSearchBarView, cylSearchNavigationBarStandardHeight } from 'cyl-search-view-controller-react-native';
import { CYLWebViewHostControl, CYLWebViewHttpDns } from 'cyl-web-view-controller-react-native';
import { cylExampleTagList, cylExampleTestData } from './CYLExampleShared';
import { cylOrigin, cylParseHostMappings, cylProbeMatches, cylToggleState, type CYLTestToggle } from './cylTestPanelLogic';

type Toggle = CYLTestToggle & { default: boolean };
type Probe = { id: string; where: string; js?: string; expect: { op: string; value: unknown } };
type Scenario = { id: string; title: string; why: string; url: string; runWith: string[]; probes: Probe[] };
type ProbeResult = { id: string; status: 'pass' | 'fail' | 'skipped'; detail: string };

const toggles = cylExampleTestData.toggles as unknown as Toggle[];
const scenarios = cylExampleTestData.scenarios as unknown as Scenario[];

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

/** [EN] One tag as a button (the Test button, Close). [CN] 作为按钮的单个标签（测试按钮、关闭）。 */
export function CYLExampleTagButton({ title, onPress }: { title: string; onPress: () => void }) {
  const [height, setHeight] = useState(1);
  return (
    <View style={styles.buttonRow}>
      <CylTagListView
        style={{ width: 120, height }}
        configuration={cylExampleTagList([{ title: '', items: [{ title }] }])}
        onTagTap={onPress}
        onContentHeightChange={setHeight}
      />
    </View>
  );
}

/**
 * @param loadAndWait [EN] Loads the address in the Browser tab and resolves when that page finished (or failed). [CN] 在 Browser 页加载地址，页面加载结束（或失败）时 resolve。
 */
export function CYLExampleTestPanel({ loadAndWait, onClose }: { loadAndWait: (url: string) => Promise<string>; onClose: () => void }) {
  const [on, setOn] = useState<Record<string, boolean>>({});
  const [inputs, setInputs] = useState<Record<string, string>>({});
  const [results, setResults] = useState<{ title: string; probes: ProbeResult[] } | null>(null);
  const [status, setStatus] = useState('');
  const [busy, setBusy] = useState(false);
  const [heights, setHeights] = useState({ switches: 1, scenarios: 1 });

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

  async function run(index: number) {
    const scenario = scenarios[index];
    if (!scenario || busy) {
      return;
    }
    setBusy(true);
    setStatus('Running ' + scenario.title + ' ...');
    for (const [i, toggle] of toggles.entries()) {
      if (states[i]?.enabled) {
        await apply(toggle.id, scenario.runWith.includes(toggle.id));
      }
    }
    const loaded = await loadAndWait(scenario.url);
    const probes: ProbeResult[] = [];
    for (const probe of scenario.probes) {
      if (probe.where !== 'page' || probe.js === undefined) {
        probes.push({ id: probe.id, status: 'skipped', detail: 'native probe: React Native has no call that reads the cookie store' });
        continue;
      }
      try {
        const actual = await CYLWebViewHostControl.evaluateJavaScript(cylOrigin(scenario.url), probe.js);
        const pass = cylProbeMatches(probe.expect, actual);
        probes.push({ id: probe.id, status: pass ? 'pass' : 'fail', detail: probe.js + ' = ' + JSON.stringify(actual) + ' (expected ' + probe.expect.op + ' ' + JSON.stringify(probe.expect.value) + ')' });
      } catch (error) {
        probes.push({ id: probe.id, status: 'fail', detail: String(error) });
      }
    }
    setResults({ title: scenario.title + (loaded === 'finished' ? '' : ' (page ' + loaded + ')'), probes });
    setStatus('');
    setBusy(false);
  }

  const passed = results?.probes.filter((probe) => probe.status === 'pass').length ?? 0;
  const ran = results?.probes.filter((probe) => probe.status !== 'skipped').length ?? 0;
  return (
    <ScrollView style={styles.fill} contentContainerStyle={styles.content}>
      <CYLExampleTagButton title="Close" onPress={onClose} />
      <CylTagListView
        style={{ height: heights.switches }}
        configuration={{
          ...cylExampleTagList([
            {
              title: 'Switches',
              items: toggles.map((toggle, index) => ({ id: toggle.id, title: toggle.title, subtitle: states[index]?.enabled ? toggle.subtitle : states[index]?.reason, enabled: states[index]?.enabled })),
            },
          ]),
          selectionMode: 'multiple',
          selectedItems: toggles.flatMap((toggle, index) => (on[toggle.id] ? [{ section: 0, item: index }] : [])),
        }}
        onSelectionChange={(items) => {
          if (busy) {
            return;
          }
          const selected = new Set(items.filter((item) => item.section === 0).map((item) => item.item));
          toggles.forEach((toggle, index) => {
            if (states[index]?.enabled && selected.has(index) !== (on[toggle.id] ?? false)) {
              void apply(toggle.id, selected.has(index));
            }
          });
        }}
        onContentHeightChange={(height) => setHeights((current) => ({ ...current, switches: height }))}
      />
      {toggles.map((toggle, index) =>
        states[index]?.enabled ? null : (
          <Text key={toggle.id} style={styles.reason}>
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
      <CylTagListView
        style={{ height: heights.scenarios }}
        configuration={cylExampleTagList([
          { title: 'Scenarios (tap to run)', items: scenarios.map((scenario) => ({ id: scenario.id, title: scenario.title, subtitle: scenario.why })) },
          ...(results
            ? [
                {
                  title: results.title + ': ' + passed + ' of ' + ran + ' passed',
                  items: results.probes.map((probe) => ({
                    title: probe.id,
                    subtitle: probe.detail,
                    ...(probe.status === 'skipped' ? {} : { image: probe.status === 'pass' ? 'cyl_check_passed' : 'cyl_check_failed' }),
                  })),
                },
              ]
            : []),
        ])}
        onTagTap={(tag) => {
          if (tag.section === 0) {
            void run(tag.item);
          }
        }}
        onContentHeightChange={(height) => setHeights((current) => ({ ...current, scenarios: height }))}
      />
      {status !== '' ? <Text style={styles.reason}>{status}</Text> : null}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  fill: { flex: 1 },
  content: { paddingBottom: 24 },
  buttonRow: { alignItems: 'flex-end' },
  reason: { paddingHorizontal: 16, paddingVertical: 4, fontSize: 12, color: '#888888' },
});
