// [EN] node --test --experimental-strip-types entry/test/CYLExampleScenarioLogic.test.mjs [CN] 同左。
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const L = await import('../src/main/ets/example/CYLExampleScenarioLogic.ts');
const root = JSON.parse(readFileSync(new URL('../../../../Example-Shared/catalog/cyl_webview_scenarios.json', import.meta.url), 'utf8'));
const unserved = new Map(root.toggles.filter((t) => !(t.api && t.api.harmonyOS)).map((t) =>
  [t.id, t.notReady && t.notReady.harmonyOS ? t.notReady.harmonyOS : t.todo]));
const cases = L.cylParseCases(root, 'en-US', unserved);
const byId = (id) => cases.find((c) => c.id === id);

test('locale pick: cn on a Chinese device, en otherwise, fallback and plain strings', () => {
  const v = { en: 'Hello', cn: '你好' };
  assert.equal(L.cylPickText(v, 'zh-Hans'), '你好');
  assert.equal(L.cylPickText(v, 'en-US'), 'Hello');
  assert.equal(L.cylPickText({ en: 'Only' }, 'zh-CN'), 'Only');
  assert.equal(L.cylPickText({ cn: '仅' }, 'en'), '仅');
  assert.equal(L.cylPickText('plain', 'zh'), 'plain');
  assert.equal(L.cylPickText(undefined, 'en'), '');
});

test('every scenario, DNS case and local server case becomes a card', () => {
  assert.equal(cases.length, root.scenarios.length + root.dnsPollutionCases.length + root.localServerScenarios.length);
  assert.equal(byId('githubLogin').title, 'GitHub login page');
  assert.equal(L.cylParseCases(root, 'zh-Hans', unserved).find((c) => c.id === 'dnsBaseline').title.startsWith('A.'), true);
});

test('status model', () => {
  assert.equal(L.cylStatusOf(byId('githubLogin'), ''), 'Not run');
  assert.equal(L.cylStatusOf(byId('githubLogin'), 'passed'), 'Passed');
  assert.equal(L.cylStatusOf(byId('githubLogin'), 'failed'), 'Failed');
  assert.equal(L.cylStatusOf(byId('dnsInvalidSystemDns'), ''), 'Manual');
  assert.equal(L.cylStatusOf(byId('dnsIspSpecific'), ''), 'Not ported');
  assert.equal(L.cylStatusOf(byId('dnsBurst'), ''), 'Not available here');
  assert.equal(byId('dnsBurst').reason, 'needs the local web server, TODO for this platform');
  assert.equal(L.cylStatusOf(byId('localSelfCheck'), ''), 'Not available here');
  assert.equal(L.cylStatusOf(byId('githubLoginPost'), ''), 'Not available here');
  // a DNS case that needs the unserved host mapping ON cannot run here
  assert.equal(L.cylStatusOf(byId('dnsPollutedLoopback'), ''), 'Not available here');
  assert.match(byId('dnsPollutedLoopback').reason, /hostMapping/);
  // no probes and no unserved switch: the person judges
  assert.equal(L.cylStatusOf(byId('dnsBaseline'), ''), 'Manual');
});

test('counts and run-all selection', () => {
  const verdicts = new Map([['githubLogin', 'passed'], ['githubRedirect', 'failed']]);
  const n = L.cylCounts(cases, verdicts);
  assert.equal(n.passed, 1);
  assert.equal(n.failed, 1);
  const runnable = cases.filter((c) => !c.notPorted && c.available);
  assert.equal(n.notRun, runnable.length - 2);
  assert.deepEqual(cases.filter(L.cylIsAutomated).map((c) => c.id), ['githubLogin', 'githubRedirect']);
});

test('detail data: mapping prefill and checklist lines', () => {
  assert.equal(byId('dnsPollutedLoopback').mapping, 'github.com=127.0.0.1');
  assert.equal(byId('dnsCorrectIp').mapping, 'github.com=<real IP>');
  assert.deepEqual(byId('dnsInvalidSystemDns').switches, ['hostMapping']);
  const lines = L.cylChecklist(byId('dnsInvalidSystemDns'));
  assert.deepEqual(lines.map((l) => l.label), ['Do', 'You should see']);
  assert.equal(L.cylManualVerdict(true), 'passed');
  assert.equal(L.cylManualVerdict(false), 'failed');
});

test('probe words and result lines', () => {
  assert.equal(L.cylProbeLabel('form'), 'Sign-in form posts to /session');
  assert.equal(L.cylProbeLabel('someNewCheck'), 'Some new check');
  assert.equal(L.cylOutcomeLine(new L.CYLProbeOutcome('https', false, '"http:"')), 'The page is on https (found: "http:")');
  assert.equal(L.cylOutcomeMark(new L.CYLProbeOutcome('https', true, '')), '\u2713');
  assert.equal(L.cylOutcomeMark(new L.CYLProbeOutcome('https', false, '')), '\u2717');
  const o = [new L.CYLProbeOutcome('a', true, ''), new L.CYLProbeOutcome('b', false, 'x')];
  assert.equal(L.cylVerdictOf(o), 'failed');
  assert.equal(L.cylRunSummary(o), 'Failed 1/2 (failed: b)');
  assert.equal(L.cylVerdictOf([]), 'failed');
});

test('ON / OFF comparison wording', () => {
  const mk = (flags) => flags.map((f, i) => new L.CYLProbeOutcome(['title', 'form', 'fields'][i], f, ''));
  const matters = L.cylCompare(mk([true, true, true]), mk([true, false, false]));
  assert.equal(matters.summary, 'ON 3/3, OFF 1/3: the switch matters (changed: form, fields)');
  assert.equal(matters.matters, true);
  const same = L.cylCompare(mk([true, false, true]), mk([true, false, true]));
  assert.equal(same.summary, 'same result: this switch does not matter here');
});

test('Compare is disabled with the plain reason where the switch is not served', () => {
  const s = L.cylCompareState(byId('githubLogin'), unserved);
  assert.equal(s.enabled, false);
  assert.match(s.text, /this platform cannot flip this switch/);
  assert.match(s.text, /ajaxHook/);
  const live = L.cylCompareState(byId('githubLogin'), new Map());
  assert.equal(live.enabled, true);
  assert.equal(L.cylKeySwitch(byId('dnsBaseline')), 'hostMapping');
});

test('probe operators', () => {
  assert.equal(L.cylProbePasses('equals', 'true', true), true);
  assert.equal(L.cylProbePasses('contains', '"Sign in to GitHub"', 'Sign in'), true);
  assert.equal(L.cylProbePasses('greaterThan', '30', 20), true);
  assert.equal(L.cylProbePasses('containsAll', 'a,b,c', ['a', 'c']), true);
  assert.equal(L.cylProbePasses('equals', 'false', true), false);
});

// [EN] The "Local server" group (docs/Local-Server.md): `path` against the local origin, `expectLoadFail`, and the cards that
//      run once the example starts its own server (`localServerLive`). [CN] “Local server”组：`path` 相对本地来源、
//      `expectLoadFail`，以及示例启动自己的服务器（`localServerLive`）后可运行的卡片。
const live = L.cylParseCases(root, 'en-US', unserved, true);
const liveById = (id) => live.find((c) => c.id === id);

test('local server cards: without a server they are not available, as before', () => {
  for (const item of root.localServerScenarios) {
    assert.equal(byId(item.id).group, 'localServer');
    assert.equal(L.cylStatusOf(byId(item.id), ''), 'Not available here', item.id);
    assert.equal(byId(item.id).reason, L.CYL_NEEDS_LOCAL_SERVER);
  }
});

test('local server cards with a live server: a path becomes an address on the local origin', () => {
  assert.equal(liveById('localIndex').url, 'http://127.0.0.1:{port}/web/local/index.html');
  assert.equal(liveById('localStatus').url, 'http://127.0.0.1:{port}/status/503');
  assert.equal(liveById('localDnsUnmapped').url, 'http://api.cyl.test:{port}/dns');
});

test('local server cards with a live server: automated, a failed load is the pass, the mapping card says why not', () => {
  for (const id of ['localIndex', 'localEcho', 'localSsoChain', 'localStatus', 'localSlow', 'localCookie', 'localDnsUnmapped']) {
    assert.equal(liveById(id).available, true, id);
    assert.equal(L.cylIsAutomated(liveById(id)), true, id);
    assert.equal(L.cylStatusOf(liveById(id), ''), 'Not run', id);
  }
  assert.equal(liveById('localStatus').expectLoadFail, true);
  assert.equal(liveById('localDnsUnmapped').expectLoadFail, true);
  assert.equal(liveById('localIndex').expectLoadFail, false);
  assert.equal(L.cylStatusOf(liveById('localDnsMapped'), ''), 'Not available here');
  assert.match(liveById('localDnsMapped').reason, /^hostMapping: /);
  assert.equal(L.cylLoadFailVerdict(true), 'passed');
  assert.equal(L.cylLoadFailVerdict(false), 'failed');
});

test('local server cards with a live server: Compare stays honest (the key switch cannot be flipped)', () => {
  const s = L.cylCompareState(liveById('localEcho'), unserved);
  assert.equal(s.enabled, false);
  assert.match(s.text, /ajaxHook: this platform cannot flip this switch/);
});

test('live server: scenarios and DNS cases keep their statuses; a DNS case needing hostMapping names the switch', () => {
  assert.equal(L.cylStatusOf(liveById('githubLogin'), ''), 'Not run');
  assert.equal(L.cylStatusOf(liveById('dnsInvalidSystemDns'), ''), 'Manual');
  assert.equal(L.cylStatusOf(liveById('dnsBaseline'), ''), 'Manual');
  assert.equal(L.cylStatusOf(liveById('dnsBurst'), ''), 'Not available here');
  assert.match(liveById('dnsBurst').reason, /^hostMapping: /);
  assert.equal(L.cylStatusOf(liveById('dnsPollutedLoopback'), ''), 'Not available here');
});

test('probe labels: the GitHub wording only for scenarios, plain words for the local server cards', () => {
  assert.equal(L.cylProbeLabel('title', 'scenario'), 'Page title is "Sign in to GitHub"');
  assert.equal(L.cylProbeLabel('title', 'localServer'), 'Title');
  assert.equal(L.cylOutcomeLine(new L.CYLProbeOutcome('form', true, '', 'localServer')), 'Form');
  assert.equal(L.cylOutcomeLine(new L.CYLProbeOutcome('form', true, '')), 'Sign-in form posts to /session');
});

test('probe operators: a JSON-encoded string result is decoded (quotes and backslashes in the page text)', () => {
  const page = '{"body":"{\\"a\\":1}"}';
  const returned = JSON.stringify(page);
  assert.equal(L.cylProbePasses('contains', returned, '\\"a\\":1'), true);
  assert.equal(L.cylProbePasses('equals', JSON.stringify('line\nbreak'), 'line\nbreak'), true);
  assert.equal(L.cylProbePasses('equals', '"not json \q"', 'not json \q'), true);
});
