// [EN] The pages the Ajax hook works for, over the case table the script and Android tests read too; and the module's
//      refusal. UNVERIFIED on a device. [CN] Ajax hook 生效的页面（与脚本测试、Android 测试共用用例表），以及模块的拒绝；未在设备上验证。
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import './cyl-ts-import.mjs';

const rules = await import('../src/main/ets/CYLAjaxPageRules.ts');
const m = await import('../src/main/ets/CYLJSBridgeAjaxModule.ts');
const cases = JSON.parse(readFileSync(new URL('../../../bridge-js/test/cyl_ajax_page_rules_cases.json', import.meta.url), 'utf8'));

for (const c of cases) {
  test('page rules: ' + c.name, () => {
    assert.equal(rules.cylAjaxHookApplies(c.included, c.excluded, c.address), c.hooked);
  });
}

test('the script gets the rules only when they are not the default', () => {
  assert.equal(rules.cylAjaxPageRulesScript(['*'], []), '');
  assert.equal(rules.cylAjaxPageRulesScript(['https://a.example'], []), 'window.__CYLAjaxPageRules={"included":["https://a.example"],"excluded":[],"matchOwnScheme":true};\n');
});

function make(setUp = () => {}) {
  const sent = [], scripts = [];
  const transport = { send: async (r) => { sent.push(r); return { status: 200, statusText: 'OK', headers: new Map(), body: new Uint8Array(), url: r.url }; }, abort: () => {} };
  const codec = { base64Decode: (t) => new Uint8Array(Buffer.from(t, 'base64')), base64Encode: (b) => Buffer.from(b).toString('base64'),
    utf8Encode: (t) => new Uint8Array(Buffer.from(t, 'utf8')), decode: (b) => Buffer.from(b).toString('utf8') };
  const mod = new m.CYLJSBridgeAjaxModule((s) => scripts.push(s), transport, { cookieHeader: () => '', setCookie: () => {} }, codec);
  mod.pageHooked = (caller) => rules.cylAjaxHookApplies(['*'], ['https://ads.example'], caller);
  setUp(mod);
  const call = (name, params, caller, cb = null, sync = false) => mod.methods.get(name)(params, cb, caller, sync);
  const done = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
  const props = () => scripts.filter((s) => s.includes('setProperties')).map((s) => JSON.parse(JSON.parse(s.slice(s.indexOf('(') + 1, s.lastIndexOf(')')))));
  return { sent, call, done, props };
}

test('a frame outside the page rules is refused with an error, and nothing is sent', async () => {
  const t = make();
  t.call('open', { id: 1, method: 'GET', url: '/x', href: 'https://ads.example/p', async: true }, 'https://ads.example/p');
  t.call('send', { id: 1, bodyType: 'String', value: null }, 'https://ads.example/p');
  await t.done();
  assert.equal(t.sent.length, 0);
  const last = t.props().at(-1);
  assert.equal(last.errorType, 'error');
  assert.ok(last.statusText.startsWith('blocked'), last.statusText);
});

test('a frame inside the page rules and a call of the app are sent', async () => {
  const t = make();
  t.call('open', { id: 1, method: 'GET', url: '/x', href: 'https://a.example/p', async: true }, 'https://a.example/p');
  t.call('send', { id: 1, bodyType: 'String', value: null }, 'https://a.example/p');
  t.call('open', { id: 2, method: 'GET', url: 'https://ads.example/x', async: true }, null);
  t.call('send', { id: 2, bodyType: 'String', value: null }, null);
  await t.done();
  assert.equal(t.sent.length, 2);
});

test('a blob: frame is matched by the address inside it', () => {
  assert.equal(rules.cylAjaxHookApplies(['*'], ['https://ads.example'], 'blob:https://ads.example/id'), false);
  assert.equal(rules.cylAjaxHookApplies(['https://a.example'], [], 'blob:https://a.example/id'), true);
});

// [EN] ArkWeb reports only `about:blank` for an `about:` frame: the rules are read against the address of the page shown.
// [CN] 对 `about:` frame，ArkWeb 只上报 `about:blank`：按正在显示页面的地址判断规则。
test('an about: caller follows the rules of the page shown', () => {
  for (const address of ['about:blank', 'about:srcdoc']) {
    assert.equal(rules.cylAjaxHookApplies(['https://a.example'], [], address, 'https://a.example/p'), true, address);
    assert.equal(rules.cylAjaxHookApplies(['https://a.example'], [], address, 'https://b.example/p'), false, 'the page is not included');
    assert.equal(rules.cylAjaxHookApplies(['*'], ['https://ads.example'], address, 'https://ads.example/p'), false, 'the page is excluded');
  }
});

// [EN] A page given with loadData reports `about:blank` itself, so nothing more is known: inside when pages are included.
// [CN] 以 loadData 给出的页面自身也上报 `about:blank`，无法得知更多：存在包含规则即视为在其中。
test('the address of the page shown does not change the answer for other callers', () => {
  assert.equal(rules.cylAjaxHookApplies(['https://a.example'], [], 'https://a.example/f', 'https://b.example/p'), true);
  assert.equal(rules.cylAjaxHookApplies(['https://a.example'], [], 'https://b.example/f', 'https://a.example/p'), false);
});

test('the module reads the rules of an about: frame against the page shown', async () => {
  const t = make((mod) => {
    mod.pageAddress = () => 'https://b.example/p';
    mod.pageHooked = (caller, shown) => rules.cylAjaxHookApplies(['https://a.example'], [], caller, shown);
  });
  t.call('open', { id: 1, method: 'GET', url: 'https://c.example/x', async: true }, 'about:blank');
  t.call('send', { id: 1, bodyType: 'String', value: null }, 'about:blank');
  await t.done();
  assert.equal(t.sent.length, 0);
});

test('an about: caller with no page to judge by passes the default rules only', () => {
  for (const shown of [null, '', 'about:blank']) {
    assert.equal(rules.cylAjaxHookApplies(['*'], [], 'about:blank', shown), true);
    assert.equal(rules.cylAjaxHookApplies(['https://a.example'], [], 'about:blank', shown), false);
    assert.equal(rules.cylAjaxHookApplies(['*'], ['https://b.example'], 'about:blank', shown), false);
  }
  assert.equal(rules.cylAjaxHookApplies(['https://a.example'], [], 'about:blank', 'https://a.example/'), true);
  assert.equal(rules.cylAjaxHookApplies(['https://a.example'], [], 'about:blank', 'null'), false);
});

// [EN] The engine needs ArkWeb, so its wiring is checked in its source. [CN] engine 需要 ArkWeb，因此在源码中检查其接线。
test('the engine asks the top page for its address when the rules are not the default', () => {
  const source = readFileSync(new URL('../src/main/ets/CYLJSBridgeEngine.ets', import.meta.url), 'utf8');
  assert.match(source, /if \(topPageOnly \|\| !cylAjaxDefaultPageRules\(includedPages, excludedPages\)\) \{\s*this\.ajaxModule\.askTopOrigin =/);
  assert.match(source, /if \(!topPageOnly\) \{\s*cylAjaxServeOtherOrigins\(this\.ajaxModule\);/);
});
