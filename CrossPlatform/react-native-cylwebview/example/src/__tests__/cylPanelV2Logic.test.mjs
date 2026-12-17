/*
 * [EN] The pure logic of Test panel v2. Run: node --test --experimental-strip-types example/src/__tests__/cylPanelV2Logic.test.mjs
 * [CN] 测试面板 v2 的纯逻辑。
 */
import test from 'node:test';
import assert from 'node:assert';
import { readFileSync } from 'node:fs';
import {
  cylBlocker, cylBuildCards, cylCardStatus, cylChecklist, cylCompare, cylDeviceLocale, cylHalves, cylJudge, cylManualStatus,
  cylPickText, cylResolveUrl, cylRunAllIds, cylSummary,
} from '../cylPanelV2Logic.ts';

const data = JSON.parse(readFileSync(new URL('../../../../../Example-Shared/catalog/cyl_webview_scenarios.json', import.meta.url), 'utf8'));
const cards = cylBuildCards(data, 'en');
const byId = (id) => cards.find((card) => card.id === id);

test('locale pick', () => {
  assert.strictEqual(cylDeviceLocale('zh-Hans-CN'), 'cn');
  assert.strictEqual(cylDeviceLocale('en-NZ'), 'en');
  assert.strictEqual(cylPickText({ en: 'a', cn: 'b' }, 'cn'), 'b');
  assert.strictEqual(cylPickText({ en: 'a' }, 'cn'), 'a');
  assert.strictEqual(cylPickText('plain', 'cn'), 'plain');
  assert.strictEqual(cylPickText(undefined, 'en'), '');
  assert.ok(cylBuildCards(data, 'cn').some((card) => /[\u4e00-\u9fff]/.test(card.title)));
});

test('every case of the data file is a card, with the right kind', () => {
  assert.strictEqual(cards.length, data.scenarios.length + data.dnsPollutionCases.length + (data.localServerScenarios ?? []).length);
  assert.strictEqual(byId('githubLogin').kind, 'auto');
  assert.strictEqual(byId('githubLoginPost').kind, 'notPorted');
  assert.strictEqual(byId('localSelfCheck').kind, 'unavailable');
  assert.strictEqual(byId('dnsBaseline').kind, 'auto');
  assert.strictEqual(byId('dnsInvalidSystemDns').kind, 'manual');
  assert.strictEqual(byId('dnsIspSpecific').kind, 'notPorted');
  assert.strictEqual(byId('dnsFailoverNextIp').kind, 'unavailable');
  assert.strictEqual(byId('dnsBurst').kind, 'unavailable');
  assert.match(byId('dnsBurst').reason, /local web server/);
  assert.strictEqual(byId('dnsCorrectIp').mapping, 'github.com=<real IP>');
  assert.strictEqual(byId('dnsIpInUrl').mapping, 'github.com=<real IP>');
  assert.strictEqual(byId('githubLogin').keySwitch, 'ajaxHook');
  assert.strictEqual(byId('dnsPollutedLoopback').keySwitch, 'hostMapping');
  // an automatic card always has something to check
  for (const card of cards.filter((c) => c.kind === 'auto')) {
    assert.ok(card.probes.length > 0, card.id);
  }
  const local = cylBuildCards({ localServerScenarios: [{ id: 'x', title: { en: 'T' }, why: 'w' }] }, 'en');
  assert.deepStrictEqual([local[0].kind, local[0].title, local[0].reason], ['unavailable', 'T', 'needs the local web server, TODO for this platform']);
});

test('statuses and the strip', () => {
  const login = byId('githubLogin');
  const ok = { id: 'a', ok: true, label: '' };
  const bad = { id: 'b', ok: false, label: '' };
  assert.strictEqual(cylCardStatus(login, undefined), 'Not run');
  assert.strictEqual(cylCardStatus(login, { type: 'run', on: [ok, ok] }), 'Passed');
  assert.strictEqual(cylCardStatus(login, { type: 'run', on: [ok, bad] }), 'Failed');
  assert.strictEqual(cylCardStatus(login, { type: 'run', on: [ok, { id: 'n', ok: false, skipped: true, label: '' }] }), 'Passed');
  assert.strictEqual(cylCardStatus(login, { type: 'run', on: [ok], off: [bad] }), 'Passed');
  assert.strictEqual(cylCardStatus(byId('dnsIspSpecific'), undefined), 'Not ported');
  assert.strictEqual(cylCardStatus(byId('dnsBurst'), undefined), 'Not available here');
  const manual = byId('dnsInvalidSystemDns');
  assert.strictEqual(cylCardStatus(manual, undefined), 'Manual');
  assert.strictEqual(cylCardStatus(manual, { type: 'manual', answers: [true, true] }), 'Passed');
  assert.strictEqual(cylCardStatus(manual, { type: 'manual', answers: [true, false] }), 'Failed');
  assert.strictEqual(cylManualStatus([true], 2), 'Manual');
  assert.deepStrictEqual(cylChecklist(manual).map((line) => line.kind), ['Do', 'You should see']);
  assert.deepStrictEqual(cylSummary(['Passed', 'Failed', 'Not run', 'Manual', 'Not ported', 'Not available here']), { passed: 1, failed: 1, notRun: 2 });
  const all = cylRunAllIds(cards);
  assert.ok(all.includes('githubLogin') && all.includes('dnsBaseline'));
  assert.ok(!all.includes('dnsInvalidSystemDns') && !all.includes('dnsIspSpecific') && !all.includes('dnsBurst') && !all.includes('githubLoginPost'));
});

test('verdict wording', () => {
  const probe = (id, where, expect) => ({ id, where, expect });
  assert.deepStrictEqual(cylJudge(probe('form', 'page', { op: 'equals', value: true }), true), { id: 'form', ok: true, label: 'Login form found' });
  assert.strictEqual(cylJudge(probe('form', 'page', { op: 'equals', value: true }), false).label, 'Login form missing');
  assert.strictEqual(cylJudge(probe('csrfToken', 'page', { op: 'greaterThan', value: 20 }), 88).label, 'Security token present (88 characters)');
  assert.strictEqual(cylJudge(probe('hostKept', 'page', { op: 'equals', value: 'github.com' }), '127.0.0.1').label, 'Address changed to 127.0.0.1');
  assert.strictEqual(cylJudge(probe('blocked', 'load', { op: 'notEquals', value: 'finished' }), 'failed').ok, true);
  assert.strictEqual(cylJudge(probe('blocked', 'load', { op: 'notEquals', value: 'finished' }), 'finished').label, 'Page opened, but it should not have');
  assert.strictEqual(cylJudge(probe('opened', 'load', { op: 'equals', value: 'finished' }), 'timeout').label, 'Page did not open (timeout)');
  assert.strictEqual(cylJudge(probe('someNewProbe', 'page', { op: 'equals', value: 1 }), 2).label, 'some new probe: 2');
  assert.strictEqual(cylJudge(probe('x', 'page', { op: 'equals', value: 1 }), undefined, 'timed out').label, 'x: timed out');
  assert.strictEqual(cylJudge(probe('appStoreHasSession', 'native', { op: 'containsAll', value: [] }), null).skipped, true);
});

test('ON vs OFF', () => {
  const r = (id, ok) => ({ id, ok, label: '' });
  const matters = cylCompare([r('title', true), r('form', true), r('fields', true)], [r('title', true), r('form', false), r('fields', false)]);
  assert.strictEqual(matters.text, 'ON 3/3, OFF 1/3: the switch matters (changed: form, fields)');
  assert.deepStrictEqual(matters.changed, ['form', 'fields']);
  const same = cylCompare([r('a', true)], [r('a', true)]);
  assert.strictEqual(same.text, 'same result: this switch does not matter here');
  assert.strictEqual(same.matters, false);
  // a skipped native probe does not count
  assert.strictEqual(cylCompare([r('a', true), { id: 'n', ok: false, skipped: true, label: '' }], [r('a', true)]).matters, false);
});

test('halves that cannot run, mapping blockers', () => {
  const ok = { enabled: true, reason: '' };
  const no = { enabled: false, reason: 'TODO: no call' };
  const login = byId('githubLogin');
  const all = Object.fromEntries(['ajaxHook', 'cookieSetHook', 'cookieGetHook', 'hostMapping'].map((id) => [id, ok]));
  assert.strictEqual(cylHalves(login, all).compareLabel, 'Compare ON vs OFF');
  const partly = cylHalves(login, { ...all, cookieSetHook: no });
  assert.strictEqual(partly.compareOk, true);
  assert.deepStrictEqual(partly.missing, ['cookieSetHook: TODO: no call']);
  const keyDown = cylHalves(login, { ...all, ajaxHook: no });
  assert.strictEqual(keyDown.compareOk, false);
  assert.match(keyDown.compareLabel, /ON half cannot run: ajaxHook: TODO: no call; OFF half cannot run/);
  const offOnly = cylHalves(byId('dnsPollutedLoopback'), { hostMapping: no });
  assert.match(offOnly.compareLabel, /OFF half cannot run/);
  assert.strictEqual(offOnly.on.ok, false);
  const baseline = cylHalves(byId('dnsBaseline'), { hostMapping: no });
  assert.strictEqual(baseline.on.ok, true);
  assert.strictEqual(baseline.off.ok, false);
  assert.ok(baseline.compareLabel.startsWith("Compare ON vs OFF (OFF half cannot run: hostMapping"));
  assert.strictEqual(cylBlocker(byId('dnsCorrectIp'), 'github.com=<real IP>'), 'Type the real IP in the host-mapping field first (replace <real IP>).');
  assert.strictEqual(cylBlocker(byId('dnsCorrectIp'), 'github.com=140.82.112.3'), null);
  assert.strictEqual(cylBlocker(byId('dnsBaseline'), ''), null);
  assert.strictEqual(cylResolveUrl('https://<real IP>/login', 'github.com=140.82.112.3'), 'https://140.82.112.3/login');
  assert.strictEqual(cylResolveUrl('https://github.com/login', ''), 'https://github.com/login');
});
