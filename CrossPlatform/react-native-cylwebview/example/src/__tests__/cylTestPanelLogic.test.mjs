/*
 * [EN] The pure logic of the Test panel. Run: node --test --experimental-strip-types example/src/__tests__/cylTestPanelLogic.test.mjs
 * [CN] 测试面板的纯逻辑。
 */
import test from 'node:test';
import assert from 'node:assert';
import { readFileSync } from 'node:fs';
import { cylOrigin, cylParseHostMappings, cylProbeMatches, cylToggleState } from '../cylTestPanelLogic.ts';

const data = JSON.parse(readFileSync(new URL('../../../../../Example-Shared/catalog/cyl_webview_scenarios.json', import.meta.url), 'utf8'));
const callable = new Set(['ajaxHook', 'webViewPool', 'hostMapping', 'eventLog']);

test('operators', () => {
  assert.ok(cylProbeMatches({ op: 'equals', value: true }, true));
  assert.ok(!cylProbeMatches({ op: 'equals', value: 'a' }, 'b'));
  assert.ok(cylProbeMatches({ op: 'contains', value: 'Sign in' }, 'Sign in to GitHub'));
  assert.ok(!cylProbeMatches({ op: 'contains', value: 'x' }, 3));
  assert.ok(cylProbeMatches({ op: 'greaterThan', value: 20 }, 88));
  assert.ok(!cylProbeMatches({ op: 'greaterThan', value: 20 }, '88'));
  assert.ok(cylProbeMatches({ op: 'containsAll', value: ['a', 'b'] }, ['b', 'a', 'c']));
  assert.ok(!cylProbeMatches({ op: 'containsAll', value: ['a', 'z'] }, ['a']));
  assert.ok(!cylProbeMatches({ op: 'nope', value: 1 }, 1));
});

test('origin and host mappings', () => {
  assert.strictEqual(cylOrigin('https://github.com/login?x=1'), 'https://github.com');
  assert.deepStrictEqual(cylParseHostMappings('github.com = 140.82.112.3, a.com=1.2.3.4,'), {
    'github.com': '140.82.112.3',
    'a.com': '1.2.3.4',
  });
  assert.deepStrictEqual(cylParseHostMappings('  '), {});
  for (const bad of ['github.com:127.0.0.1', 'a.com=1.2.3.4 b.com=5.6.7.8', 'a.com=', '=1.2.3.4', 'a.com=1.2.3.4, bad']) {
    assert.strictEqual(cylParseHostMappings(bad), null, bad);
  }
});

test('every switch of the shared file gets a state; todo and missing api are disabled with a reason', () => {
  const states = Object.fromEntries(data.toggles.map((t) => [t.id, cylToggleState(t, callable)]));
  assert.strictEqual(Object.keys(states).length, data.toggles.length);
  for (const state of Object.values(states)) {
    assert.ok(state.reason.length > 0);
  }
  assert.deepStrictEqual(
    Object.keys(states).filter((id) => states[id].enabled),
    ['ajaxHook', 'hostMapping', 'webViewPool', 'eventLog']
  );
  assert.match(states.remoteBridgeScript.reason, /no library API/);
  assert.match(states.cronetTransport.reason, /TODO/);
});
