/*
 * [EN] The Test panel's run flow (CYLExampleTestPanel.tsx) rendered with react-test-renderer: Run, Compare, a timeout and Run all. The native views and
 *      modules are stubs; the cards come from the shared catalog. Needs Node 22.15 or later (module.registerHooks). Run (in example/): node --test --experimental-strip-types src/__tests__/cylTestPanelRunFlow.test.mjs
 * [CN] 用 react-test-renderer 渲染测试面板（CYLExampleTestPanel.tsx），测试运行流程：Run、Compare、超时与 Run all。原生视图与模块用替身；卡片来自共享目录。需要 Node 22.15 及以上（module.registerHooks）。
 *      运行（在 example/ 中）：node --test --experimental-strip-types src/__tests__/cylTestPanelRunFlow.test.mjs
 */
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createRequire, registerHooks } from 'node:module';
import { fileURLToPath, pathToFileURL } from 'node:url';

const require = createRequire(import.meta.url);
const ts = require('typescript');
const catalog = JSON.parse(readFileSync(new URL('../../../../../Example-Shared/catalog/cyl_webview_scenarios.json', import.meta.url), 'utf8'));

// [EN] What the panel did to the native side. [CN] 面板对原生侧做过的操作。
const native = { ajaxHook: false, webViewPool: false, hostMapping: false, fallback: true, fallbackLog: [], mappings: null, log: [], loads: [] };
const reset = () => Object.assign(native, { ajaxHook: false, webViewPool: false, hostMapping: false, fallback: true, fallbackLog: [], mappings: null, log: [], loads: [], evaluated: [], answer: () => '', failMapping: false, failDisable: false, server: [], tokens: [], failServer: false, holdServer: null });

globalThis.cylStubs = {
  'react-native': {
    Pressable: 'Pressable', ScrollView: 'ScrollView', Text: 'Text', View: 'View',
    StyleSheet: { create: (styles) => styles, hairlineWidth: 1 },
    useColorScheme: () => 'light',
    Platform: { OS: 'android' },
  },
  'cyl-collection-view-classify-menu-react-native': { CylTagListView: 'CylTagListView' },
  'cyl-search-view-controller-react-native': { CYLSearchBarView: 'CYLSearchBarView', cylSearchNavigationBarStandardHeight: () => 44 },
  'cyl-web-view-controller-react-native': {
    CYLLocalServer: {
      start: async (options) => { native.server.push('start'); if (native.failServer) throw new Error('no port');
        await native.holdServer; native.tokens.push(options.token); return { port: 4321 }; },
      stop: async () => { native.server.push('stop'); },
    },
    CYLWebViewHostControl: {
      getState: async () => ({ ajaxHook: native.ajaxHook, webViewPool: native.webViewPool }),
      setAjaxHook: async (on) => { native.log.push('ajaxHook ' + on); native.ajaxHook = on; },
      setUsesWebViewPool: async (on) => { native.log.push('webViewPool ' + on); native.webViewPool = on; },
      evaluateJavaScript: async (origin, js) => { native.evaluated.push(js); return native.answer(js); },
      setAjaxHookEventHandler: async (handler) => { native.log.push('eventHandler ' + (handler !== null)); },
    },
    CYLWebViewHttpDns: {
      isEnabled: async () => native.hostMapping,
      enable: async (mappings) => { if (native.failMapping) throw new Error('bad mapping');
        native.log.push('hostMapping true'); native.mappings = mappings; native.hostMapping = true; return true; },
      disable: async () => { if (native.failDisable) throw new Error('stuck');
        native.log.push('hostMapping false'); native.hostMapping = false; },
      fallbackToSystemDns: async () => native.fallback,
      setFallbackToSystemDns: async (value) => { native.fallback = value; native.fallbackLog.push(value); },
    },
  },
  './CYLExampleShared': { cylExampleTestData: catalog, cylExampleTagList: (sections) => ({ sections }) },
};

// [EN] Resolved before the hooks: `require.resolve` inside `resolve` calls the hook again (stack overflow on Node 24.22 and 26). [CN] 在注册钩子前解析：在 `resolve` 内调用 `require.resolve` 会再次进入钩子（Node 24.22 与 26 上栈溢出）。
const reactUrls = Object.fromEntries(['react', 'react/jsx-runtime'].map((name) => [name, pathToFileURL(require.resolve(name)).href]));

registerHooks({
  resolve(specifier, context, nextResolve) {
    if (specifier in globalThis.cylStubs) {
      return { url: 'cyl-stub:' + specifier, shortCircuit: true };
    }
    if (specifier in reactUrls) {
      return { url: reactUrls[specifier], shortCircuit: true };
    }
    if (specifier.startsWith('./cyl') && !/\.tsx?$/.test(specifier) && context.parentURL?.split('?')[0].endsWith('.tsx')) {
      return nextResolve(specifier + '.ts', context);
    }
    return nextResolve(specifier, context);
  },
  load(url, context, nextLoad) {
    if (url.startsWith('cyl-stub:')) {
      const name = url.slice('cyl-stub:'.length);
      const source = Object.keys(globalThis.cylStubs[name])
        .map((key) => 'export const ' + key + ' = globalThis.cylStubs[' + JSON.stringify(name) + '].' + key + ';')
        .join('\n');
      return { format: 'module', source, shortCircuit: true };
    }
    // [EN] `?fresh` gives a second copy of a module, with its own module state. [CN] `?fresh` 得到模块的另一个副本，有自己的模块状态。
    if (url.split('?')[0].endsWith('.tsx')) {
      const { outputText } = ts.transpileModule(readFileSync(fileURLToPath(url), 'utf8'), {
        compilerOptions: { jsx: ts.JsxEmit.ReactJSX, module: ts.ModuleKind.ESNext, target: ts.ScriptTarget.ES2022 },
      });
      return { format: 'module', source: outputText, shortCircuit: true };
    }
    return nextLoad(url, context);
  },
});

globalThis.IS_REACT_ACT_ENVIRONMENT = true;
const React = require('react');
const renderer = require('react-test-renderer');
const { CYLExampleTestPanel, cylExampleEventLog } = await import('../CYLExampleTestPanel.tsx');
const logic = await import('../cylPanelV2Logic.ts');
const cards = logic.cylBuildCards(catalog, 'en');
// [EN] The other tests answer every check wrongly and do not wait for the re-asks. [CN] 其他测试的检查结果都是错的，且不等待重问。
if (logic.cylProbeRetry) Object.assign(logic.cylProbeRetry, { times: 0, everyMs: 0 });

const flush = async () => { for (let i = 0; i < 50; i++) await new Promise((r) => setImmediate(r)); };
const textOf = (node) => (typeof node === 'string' ? node : node.children.map(textOf).join(''));
const texts = (tree) => tree.root.findAll((n) => n.type === 'Text').map(textOf);
// [EN] The titles of every tag (a card's status is one). [CN] 所有标签的标题（卡片状态是其中之一）。
const tagTitles = (tree) => tree.root.findAll((n) => n.type === 'CylTagListView').flatMap((n) => n.props.configuration.sections.flatMap((s) => s.items.map((i) => i.title)));

async function render(loadAndWait, Panel = CYLExampleTestPanel) {
  reset();
  let tree;
  await React.act(async () => {
    tree = renderer.create(React.createElement(Panel, {
      onClose: () => {},
      loadAndWait: (url, limit) => { native.loads.push(url); return loadAndWait(url, limit); },
    }));
    await flush();
  });
  return tree;
}

/** [EN] Taps the tag button with this title. [CN] 点击该标题的标签按钮。 */
async function tap(tree, title, wait = 0) {
  const button = tree.root.findAll((n) => n.type === 'CylTagListView' && n.props.configuration.sections[0].items[0]?.title === title)[0];
  assert.ok(button, 'no button ' + title);
  await React.act(async () => {
    button.props.onTagTap();
    await flush();
    if (wait > 0) await new Promise((r) => setTimeout(r, wait));
    await flush();
  });
}

async function open(tree, card) {
  const pressable = tree.root.findAll((n) => n.type === 'Pressable' && textOf(n).startsWith(card.title))[0];
  assert.ok(pressable, 'no card ' + card.id);
  await React.act(async () => { pressable.props.onPress(); await flush(); });
}

const loaded = async () => ({ loaded: true, error: null });
const refused = async (url) => (url === 'about:blank' ? { loaded: true, error: null } : { loaded: false, error: 'net::ERR_TEST' });
const autoWith = (predicate) => cards.find((c) => c.kind === 'auto' && !c.url.includes('<real IP>') && !c.expectLoadFail && predicate(c));

test('Run: about:blank first, exactly the card switches on, the system DNS setting put back, a verdict', async () => {
  const card = autoWith((c) => c.switches.includes('ajaxHook'));
  const tree = await render(loaded);
  await open(tree, card);
  await tap(tree, 'Run', logic.cylSettleMs(card) + 100);
  assert.deepEqual(native.loads, ['about:blank', logic.cylResolveUrl(card.url, card.mapping)]);
  for (const id of ['ajaxHook', 'webViewPool', 'hostMapping']) {
    assert.equal(native[id], card.switches.includes(id), id);
  }
  assert.equal(native.fallback, true);
  assert.ok(texts(tree).some((t) => /checks passed|Page did not load/.test(t)), texts(tree).join('|'));
  await React.act(async () => tree.unmount());
});

test('Compare: the second run has the compare switch off and it is put back as declared', async () => {
  const card = autoWith((c) => c.compareSwitch === 'ajaxHook' && c.switches.includes('ajaxHook'));
  const tree = await render(refused);
  await open(tree, card);
  await tap(tree, 'Compare ON vs OFF');
  assert.equal(native.loads.length, 4);
  assert.deepEqual(native.log.filter((line) => line.startsWith('ajaxHook')), ['ajaxHook true', 'ajaxHook false', 'ajaxHook true']);
  assert.equal(native.ajaxHook, true);
  assert.ok(texts(tree).some((t) => t.startsWith('ON  ')), 'two columns');
  assert.ok(texts(tree).some((t) => t.startsWith('OFF  ')));
  await React.act(async () => tree.unmount());
});

test('a page that never ends is cut off after 30 s and is not a pass', async (t) => {
  const card = autoWith(() => true);
  const tree = await render((url) => (url === 'about:blank' ? loaded() : new Promise(() => {})));
  await open(tree, card);
  t.mock.timers.enable({ apis: ['setTimeout'] });
  await tap(tree, 'Run');
  await React.act(async () => { t.mock.timers.tick(logic.CYL_RUN_LIMIT_MS); await flush(); });
  assert.ok(texts(tree).includes('timed out: neither loaded nor refused'), texts(tree).join('|'));
  assert.ok(tagTitles(tree).includes(logic.cylStatusTitle('Failed')), 'the status is a CVCM tag');
  assert.equal(native.fallback, true);
  await React.act(async () => tree.unmount());
});

test('Run all runs the queue one by one and says when it is done', async () => {
  const queue = logic.cylRunAll(cards);
  const tree = await render(refused);
  await tap(tree, 'Run all automated');
  assert.equal(native.loads.filter((url) => url !== 'about:blank').length, queue.length);
  assert.ok(texts(tree).includes('Run all finished: ' + queue.length + ' scenarios run'), texts(tree).join('|'));
  await React.act(async () => tree.unmount());
});

// [EN] A local card starts the server with a token and loads its address; a server that does not start gives a message and no load.
// [CN] 本地卡片用令牌启动服务并加载其地址；服务启动失败时给出信息且不加载。
test('a local server card starts the server and loads from it', async () => {
  const card = cards.find((c) => c.id === 'localCookie');
  // [EN] A module that has not started a server yet. [CN] 尚未启动过服务的模块副本。
  const { CYLExampleTestPanel: Panel } = await import('../CYLExampleTestPanel.tsx?fresh');
  let tree = await render(loaded, Panel);
  await open(tree, card);
  await tap(tree, 'Run', logic.cylSettleMs(card) + 100);
  // [EN] After Fast Refresh the module has a new token while the server of the old one runs: it is stopped first. [CN] Fast Refresh 之后模块换了新令牌，而旧令牌的服务还在运行：先停止它。
  assert.deepEqual(native.server, ['stop', 'start']);
  const token = native.tokens[0];
  assert.match(token, /^[0-9a-f]{32}$/);
  assert.equal(native.loads.at(-1), 'http://127.0.0.1:4321/cookie?token=' + token);
  await React.act(async () => tree.unmount());
  // [EN] Once per module, not once per mounted panel. [CN] 每个模块只停一次，而不是每个挂载的面板各停一次。
  tree = await render(loaded, Panel);
  native.failServer = true;
  await open(tree, card);
  await tap(tree, 'Run');
  // [EN] A reopened panel asks the same way. [CN] 重新打开的面板以同样方式请求。
  assert.deepEqual(native.server, ['start']);
  assert.deepEqual(native.loads, []);
  assert.ok(texts(tree).some((t) => t.includes('no port')), texts(tree).join('|'));
  await React.act(async () => tree.unmount());
});

// [EN] Review of PR 73 (rn-4, rn-5, rn-6). The app value is set after render(), which resets it to true. [CN] PR 73 评审。render() 会把 App 的值重置为 true，因此在其之后设置。
test('a run sends the case value or true, and puts the app value back', async () => {
  for (const [card, sent] of [[cards.find((c) => c.id === 'dnsPollutedLoopback'), false], [autoWith((c) => c.fallbackToSystemDns === null), true]]) {
    const tree = await render(loaded);
    native.fallback = !sent;
    await open(tree, card);
    await tap(tree, 'Run', logic.cylSettleMs(card) + 100);
    assert.deepEqual(native.fallbackLog, [sent, !sent], card.id);
    assert.equal(native.fallback, !sent, card.id);
    await React.act(async () => tree.unmount());
  }
});

test('Compare on a host mapping card puts the switch back with the card mapping', async () => {
  const card = cards.find((c) => c.id === 'dnsPollutedLoopback');
  const tree = await render(refused);
  await open(tree, card);
  await tap(tree, 'Compare ON vs OFF', logic.cylSettleMs(card) + 100);
  assert.equal(native.hostMapping, true);
  assert.deepEqual(native.mappings, { 'github.com': '127.0.0.1' });
  await React.act(async () => tree.unmount());
});

test('a failed check is asked again, and one that stays wrong still fails', async () => {
  const card = autoWith((c) => c.probes.some((p) => p.where !== 'native'));
  const asked = card.probes.filter((p) => p.where !== 'native' && p.js !== undefined).length;
  const tree = await render(loaded);
  await open(tree, card);
  Object.assign(logic.cylProbeRetry, { times: 16 });
  await tap(tree, 'Run', logic.cylSettleMs(card) + 1500);
  Object.assign(logic.cylProbeRetry, { times: 0 });
  assert.equal(native.evaluated.length, asked * 17);
  assert.ok(texts(tree).some((t) => t.includes('checks passed, failed: ')), texts(tree).join('|'));
  assert.ok(tagTitles(tree).includes('✗ Failed'), tagTitles(tree).join('|'));
  await React.act(async () => tree.unmount());
});

test('a run with a host mapping starts from a new proxy', async () => {
  const card = cards.find((c) => c.id === 'dnsPollutedLoopback');
  const tree = await render(refused);
  await open(tree, card);
  await tap(tree, 'Run', logic.cylSettleMs(card) + 100);
  native.log.length = 0;
  await tap(tree, 'Run', logic.cylSettleMs(card) + 100);
  assert.deepEqual(native.log.filter((line) => line.startsWith('hostMapping')), ['hostMapping false', 'hostMapping true']);
  await React.act(async () => tree.unmount());
});

test('a page that loads late with one wrong check ends with its checks, not as timed out', async () => {
  const card = autoWith((c) => c.probes.some((p) => p.where !== 'native'));
  const now = Date.now;
  let late = 0;
  Date.now = () => now() + late;
  try {
    const tree = await render(async (url) => { if (url !== 'about:blank') late = 28900;
      return { loaded: true, error: null }; });
    await open(tree, card);
    Object.assign(logic.cylProbeRetry, { times: 16, everyMs: 200 });
    await tap(tree, 'Run', logic.cylSettleMs(card) + 700);
    assert.ok(texts(tree).some((t) => t.includes('checks passed, failed: ')), texts(tree).join('|'));
    await React.act(async () => tree.unmount());
  } finally {
    Object.assign(logic.cylProbeRetry, { times: 0, everyMs: 0 });
    Date.now = now;
  }
});

// [EN] Whether the tag of the host mapping switch is selected; the switches are on the list, not on a card. [CN] 主机映射开关标签是否选中；开关在列表页而不在卡片页。
async function mappingTagOn(tree, card) {
  await tap(tree, '< Back');
  const title = 'HTTPDNS host mapping';
  for (const view of tree.root.findAll((n) => n.type === 'CylTagListView')) {
    const index = view.props.configuration.sections[0].title !== 'Switches' ? -1 : view.props.configuration.sections[0].items.findIndex((item) => item.title === title);
    if (index >= 0) {
      const on = view.props.configuration.selectedItems.some((item) => item.item === index);
      await open(tree, card);
      return on;
    }
  }
  assert.fail('no host mapping tag ' + title);
}

test('a mapping that cannot be set after a good run leaves the tag off with the proxy', async () => {
  const card = cards.find((c) => c.id === 'dnsPollutedLoopback');
  const tree = await render(refused);
  await open(tree, card);
  await tap(tree, 'Run', logic.cylSettleMs(card) + 100);
  assert.equal(await mappingTagOn(tree, card), true);
  native.failMapping = true;
  await tap(tree, 'Run', logic.cylSettleMs(card) + 100);
  assert.equal(native.hostMapping, false);
  assert.equal(await mappingTagOn(tree, card), false);
  await React.act(async () => tree.unmount());
});

test('a proxy that cannot be stopped is reported, and the panel takes the next run', async () => {
  const card = cards.find((c) => c.id === 'dnsPollutedLoopback');
  const tree = await render(refused);
  await open(tree, card);
  await tap(tree, 'Run', logic.cylSettleMs(card) + 100);
  native.failDisable = true;
  await tap(tree, 'Run', logic.cylSettleMs(card) + 100);
  assert.ok(texts(tree).some((t) => t.includes('stuck')), texts(tree).join('|'));
  native.failDisable = false;
  native.loads.length = 0;
  await tap(tree, 'Run', logic.cylSettleMs(card) + 100);
  assert.ok(native.loads.length > 0);
  await React.act(async () => tree.unmount());
});

// [EN] A card that did not run keeps no older status, and Run all counts the cards that ran and names the others. [CN] 未运行的卡片不保留旧状态；“全部运行”统计实际运行的卡片并列出其余卡片。
test('Run all lists the cards that could not start and drops their older status', async () => {
  const queue = logic.cylRunAll(cards);
  const mapped = queue.filter((card) => card.switches.includes('hostMapping'));
  assert.ok(mapped.length > 0);
  const tree = await render(refused);
  const summary = () => texts(tree).find((t) => t.startsWith('Passed '));
  const notRun = () => Number(/Not run (\d+)/.exec(summary())[1]);
  await tap(tree, 'Run all automated');
  const before = notRun();
  native.failMapping = true;
  await tap(tree, 'Run all automated');
  const end = texts(tree).find((t) => t.startsWith('Run all finished: '));
  assert.ok(end.startsWith('Run all finished: ' + (queue.length - mapped.length) + ' scenarios run\n'), end);
  for (const card of mapped) assert.ok(end.includes('\nNot run: ' + card.title + ': '), end);
  assert.ok(end.includes('bad mapping'), end);
  assert.equal(notRun(), before + mapped.length, summary());
  await React.act(async () => tree.unmount());
});

// [EN] Showcase (docs/Example-Showcase.md). [CN] 展示组。
const demoCard = (tree, id) => tree.root.findAll((n) => n.type === 'View' && n.props.testID === 'showcase-' + id)[0];
const cardButton = (card, title) => card.findAll((n) => n.type === 'CylTagListView' && n.props.configuration.sections[0].items[0]?.title === title)[0];

test('Showcase: Open demo sets exactly its switches, serves a local page and hands both to the Browser tab', async () => {
  const opened = [];
  reset();
  let tree;
  await React.act(async () => {
    tree = renderer.create(React.createElement(CYLExampleTestPanel, { onClose: () => {}, loadAndWait: loaded, onOpenDemo: (url, demo) => opened.push([url, demo.id]) }));
    await flush();
  });
  native.ajaxHook = false;
  await React.act(async () => { cardButton(demoCard(tree, 'dns'), 'Open demo').props.onTagTap(); await flush(); });
  assert.equal(native.hostMapping, true);
  assert.equal(native.ajaxHook, false);
  assert.equal(native.mappings['api.cyl.test'], '127.0.0.1');
  assert.equal(opened.length, 1);
  assert.match(opened[0][0], /^http:\/\/127\.0\.0\.1:4321\/web\/showcase\/dns\.html\?token=[0-9a-f]{32}$/);
  assert.equal(opened[0][1], 'dns');
  await React.act(async () => tree.unmount());
});

test('Showcase: a panel closed while a demo opens hands nothing to the Browser tab', async () => {
  const opened = [];
  reset();
  let tree;
  await React.act(async () => {
    tree = renderer.create(React.createElement(CYLExampleTestPanel, { onClose: () => {}, loadAndWait: loaded, onOpenDemo: (url, demo) => opened.push(demo.id) }));
    await flush();
  });
  let answer;
  native.holdServer = new Promise((resolve) => { answer = resolve; });
  await React.act(async () => { cardButton(demoCard(tree, 'dns'), 'Open demo').props.onTagTap(); await flush(); });
  assert.ok(native.server.includes('start'), 'the demo is still opening');
  await React.act(async () => tree.unmount());
  await React.act(async () => { answer(); await flush(); });
  assert.deepEqual(opened, []);
});

test('Showcase: a demo that cannot run is listed with its reason and has no Open button', async () => {
  const tree = await render(loaded);
  const card = demoCard(tree, 'cleartext');
  assert.ok(card);
  assert.equal(cardButton(card, 'Open demo'), undefined);
  assert.ok(card.findAll((n) => n.type === 'Text').map(textOf).includes('Cannot run here: for the Android example only'));
  await React.act(async () => tree.unmount());
});

test('Showcase banner: the button flips the compared switch, reloads and says the new state', async () => {
  const { CYLExampleShowcaseBanner } = await import('../CYLExampleTestPanel.tsx');
  const demo = (await import('../cylShowcaseLogic.ts')).cylShowcaseDemos(catalog, 'en', true).find((d) => d.id === 'ajax');
  reset();
  native.ajaxHook = true;
  let reloads = 0;
  let tree;
  await React.act(async () => {
    tree = renderer.create(React.createElement(CYLExampleShowcaseBanner, { demo, onReload: () => { reloads++; }, onHide: () => {} }));
    await flush();
  });
  await tap(tree, 'Turn OFF and reload');
  assert.deepEqual([native.ajaxHook, reloads], [false, 1]);
  assert.ok(texts(tree).some((t) => t.endsWith(': OFF')), texts(tree).join('|'));
  await React.act(async () => tree.unmount());
});

// [EN] `eventLog` only watches: a run sets the other switches and leaves it on. [CN] `eventLog` 只做观察：运行设置其他开关，保持它开启。
test('a run leaves the switch eventLog as the user left it', async () => {
  const tree = await render(loaded);
  await React.act(async () => { await cylExampleEventLog.start(); await flush(); });
  const card = autoWith((c) => c.switches.length > 0 && c.probes.length === 0) ?? autoWith((c) => c.probes.length === 0);
  await open(tree, card);
  await tap(tree, 'Run', 1500);
  assert.equal(cylExampleEventLog.isOn(), true);
  assert.equal(native.log.includes('eventHandler false'), false);
});
