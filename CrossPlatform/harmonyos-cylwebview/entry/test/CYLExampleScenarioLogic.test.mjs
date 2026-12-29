// [EN] node --test --experimental-strip-types entry/test/CYLExampleScenarioLogic.test.mjs [CN] 同左。
// [EN] The expected sentences are those of the Android panel (CYLExamplePanelTest.kt, PR #61). [CN] 期望的句子与 Android 面板（CYLExamplePanelTest.kt，PR #61）相同。
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import '../../cylwebview/test/cyl-ts-import.mjs';

const L = await import('../src/main/ets/example/CYLExampleScenarioLogic.ts');
const root = JSON.parse(readFileSync(new URL('../../../../Example-Shared/catalog/cyl_webview_scenarios.json', import.meta.url), 'utf8'));
const unserved = new Map(root.toggles.filter((t) => !(t.api && t.api.harmonyOS)).map((t) =>
  [t.id, t.notReady && t.notReady.harmonyOS ? t.notReady.harmonyOS : t.todo]));
const cases = L.cylParseCases(root, 'en-US', unserved);
const byId = (id) => cases.find((c) => c.id === id);
const row = (id, ok, value = '') => L.cylProbeRow(id, ok, value);

test('locale pick: cn on a Chinese device, en otherwise, fallback and plain strings', () => {
  const v = { en: 'Hello', cn: '你好' };
  assert.equal(L.cylPickText(v, 'zh-Hans'), '你好');
  assert.equal(L.cylPickText(v, 'en-US'), 'Hello');
  assert.equal(L.cylPickText(v, 'fr'), 'Hello');
  assert.equal(L.cylPickText({ en: 'Only' }, 'zh-CN'), 'Only');
  assert.equal(L.cylPickText({ cn: '仅' }, 'en'), '仅');
  assert.equal(L.cylPickText('plain', 'zh'), 'plain');
  assert.equal(L.cylPickText(undefined, 'en'), '');
});

test('probe labels are plain words, as Android', () => {
  assert.equal(L.cylProbeLabel('csrfToken'), 'CSRF token');
  assert.equal(L.cylProbeLabel('form'), 'Form');
  assert.equal(L.cylProbeLabel('httpOnlyHidden'), 'HTTP only hidden');
  assert.equal(L.cylProbeLabel('appStoreHasSession'), 'App store has session');
  assert.equal(L.cylProbeLabel('https'), 'HTTPS');
  assert.equal(L.cylProbeLabel('fetchBody'), 'Fetch body');
});

test('verdict of one run', () => {
  const good = L.cylRunRows(false, true, '', [row('form', true, 'true'), row('fields', true, 'true')]);
  assert.equal(L.cylScore(good), '3/3');
  assert.equal(L.cylRowsPassed(good), true);
  assert.equal(L.cylSingleSummary(good, false), '3/3 checks passed');
  // the load is the first row; when it fails the checks cannot run and count as failed
  const notLoaded = L.cylRunRows(false, false, 'net::ERR_NAME_NOT_RESOLVED', [row('host', true)]);
  assert.equal(L.cylScore(notLoaded), '0/2');
  assert.equal(notLoaded[1].value, 'page did not load');
  assert.equal(notLoaded[0].value, 'net::ERR_NAME_NOT_RESOLVED');
  assert.equal(L.cylSingleSummary(notLoaded, false), '0/2 checks passed, failed: page loads, host');
  assert.equal(L.cylVerdictOf(notLoaded), 'failed');
  assert.equal(L.cylVerdictOf(good), 'passed');
});

test('expectLoadFail: not loading is the pass', () => {
  const failed = L.cylRunRows(true, false, '503', []);
  assert.equal(L.cylRowsPassed(failed), true);
  assert.equal(L.cylSingleSummary(failed, true), 'Page did not load: expected');
  assert.equal(failed[0].label, 'Page did not load: expected');
  const loaded = L.cylRunRows(true, true, '', []);
  assert.equal(L.cylRowsPassed(loaded), false);
  assert.equal(L.cylSingleSummary(loaded, true), 'Page loaded, but this scenario expects it not to load');
});

// [EN] A timeout is its own result: neither loaded nor refused, never a pass, not even when the case expects the load to fail (as Android). [CN] 超时是单独的结果：既没有加载也没有被拒绝，绝不算通过，即使用例期望加载失败（同 Android）。
test('a timeout is not a refusal', () => {
  const expectFail = L.cylRunRows(true, false, 'did not finish loading in 30 s', [], true);
  assert.equal(L.cylRowsPassed(expectFail), false);
  assert.equal(expectFail[0].value, 'timed out: neither loaded nor refused');
  assert.equal(L.cylSingleSummary(expectFail, true), 'Timed out after 30 s: the page neither loaded nor was refused, so this is not a pass');
  assert.equal(L.cylVerdictOf(expectFail), 'failed');
  const plain = L.cylRunRows(false, false, 'x', [L.cylProbeRow('host', true, 'x')], true);
  assert.equal(L.cylScore(plain), '0/2');
  assert.equal(plain[1].value, 'page did not load');
  assert.equal(L.cylRowsPassed(L.cylRunRows(true, false, 'net::ERR_CONNECTION_REFUSED', [])), true);
  assert.notEqual(L.cylRunRows(true, false, 'x', [])[0].value, 'timed out: neither loaded nor refused');
});

test('Compare ON vs OFF wording', () => {
  const on = L.cylRunRows(false, true, '', [row('form', true), row('fields', true), row('title', true)]);
  const off = L.cylRunRows(false, true, '', [row('form', false), row('fields', false), row('title', true)]);
  const matters = L.cylCompare(on, off);
  assert.equal(matters.summary, 'ON 4/4, OFF 2/4: the switch matters (changed: form, fields)');
  assert.equal(matters.matters, true);
  assert.equal(L.cylCompare(on, on).summary, 'Same result (ON 4/4, OFF 4/4): this switch does not matter here');
  const offFails = L.cylRunRows(false, false, 'net::ERR_NAME_NOT_RESOLVED', [row('host', true)]);
  const onOk = L.cylRunRows(false, true, '', [row('host', true)]);
  assert.equal(L.cylCompare(onOk, offFails).summary, 'ON 2/2, OFF 0/2: the switch matters (changed: page loads, host)');
});

test('status model and summary line', () => {
  assert.equal(L.cylStatusOf(byId('githubLogin'), ''), 'Not run');
  assert.equal(L.cylStatusOf(byId('githubLogin'), 'passed'), 'Passed');
  assert.equal(L.cylStatusOf(byId('githubLogin'), 'failed'), 'Failed');
  assert.equal(L.cylStatusTitle('Passed'), '\u2713 Passed');
  assert.equal(L.cylStatusTitle('Failed'), '\u2717 Failed');
  assert.equal(L.cylStatusTitle('Manual'), 'Manual');
  assert.equal(L.cylStatusOf(byId('dnsInvalidSystemDns'), ''), 'Manual');
  assert.equal(L.cylStatusOf(byId('dnsIspSpecific'), ''), 'Not ported');
  assert.equal(L.cylStatusOf(byId('dnsSpeedRanking'), ''), 'Not ported');
  // a TODO card and a card covered by another test stay "Not run", as on Android, but have no button
  assert.equal(L.cylStatusOf(byId('githubLoginPost'), ''), 'Not run');
  assert.notEqual(byId('githubLoginPost').todo, '');
  assert.equal(L.cylStatusOf(byId('dnsFailoverNextIp'), ''), 'Not run');
  assert.equal(L.cylIsAutomated(byId('dnsFailoverNextIp')), false);
  // platform reasons: the local web server and a host mapping this platform cannot switch on
  assert.equal(L.cylStatusOf(byId('dnsBurst'), ''), 'Not available here');
  assert.equal(byId('dnsBurst').reason, 'needs the local web server, TODO for this platform');
  // hostMapping is served on HarmonyOS since the CYLWebHostMapping proxy (run on an emulator), so a case that needs it runs; a switch the data file
  // still marks as unserved blocks its cases
  assert.equal(L.cylStatusOf(byId('dnsPollutedLoopback'), ''), 'Not run');
  const blocked = L.cylParseCases(root, 'en', new Map([['hostMapping', 'not served in this test']])).find((c) => c.id === 'dnsPollutedLoopback');
  assert.equal(L.cylStatusOf(blocked, ''), 'Not available here');
  assert.match(blocked.reason, /hostMapping/);
  // [EN] The card carries the file's `fallbackToSystemDns`, true when the file says nothing. [CN] 卡片带有文件中的 `fallbackToSystemDns`，未写时为 true。
  assert.equal(byId('dnsPollutedLoopback').fallbackToSystemDns, false);
  assert.equal(byId('dnsBaseline').fallbackToSystemDns, true);
  // a DNS case without checks is run: the load is the check, as on Android
  assert.equal(L.cylStatusOf(byId('dnsBaseline'), ''), 'Not run');
  assert.equal(L.cylSummaryLine(['Passed', 'Failed', 'Manual']), 'Passed 1   Failed 1   Not run 0');
  const all = cases.map((c) => L.cylStatusOf(c, ''));
  assert.equal(L.cylSummaryOf(cases, new Map()), `Passed 0   Failed 0   Not run ${all.filter((s) => s === 'Not run').length}`);
});

test('Run all: automated, no real IP, not manual, not ported, no TODO, not covered', () => {
  const queue = L.cylRunAllQueue(cases).map((c) => c.id);
  for (const id of ['dnsCorrectIp', 'dnsInvalidSystemDns', 'dnsIspSpecific', 'githubLoginPost', 'dnsFailoverNextIp']) {
    assert.equal(queue.includes(id), false, id);
  }
  assert.deepEqual(['githubLogin', 'githubRedirect', 'dnsBaseline'].filter((id) => !queue.includes(id)), []);
  assert.equal(L.cylNeedsRealIp(byId('dnsCorrectIp')), true);
  assert.equal(L.cylNeedsRealIp(byId('dnsIpInUrl')), true);
  assert.equal(L.cylRunAllProgress(1, 5, 'A. Baseline'), 'Running 2 of 5: A. Baseline');
  assert.equal(L.cylRunAllDone(5), 'Run all finished: 5 scenarios run');
  assert.equal(L.cylRunningText('X', false), 'Running X...');
  assert.equal(L.cylRunningText('X', true), 'Running X with the switch ON, then OFF...');
});

test('the real IP: refusal, field text and the url of the run', () => {
  const e = byId('dnsIpInUrl');
  assert.equal(L.cylHasField(e), true);
  assert.equal(L.cylDefaultFieldText(e), '<real IP>');
  assert.equal(L.cylFieldLabel(e), 'IP for the URL');
  assert.equal(L.cylRefusal(e, '<real IP>'), 'Type the real IP in the field first (replace <real IP>)');
  assert.equal(L.cylRefusal(e, '203.0.113.7'), '');
  assert.equal(L.cylRunUrl(e, ' 203.0.113.7 '), 'https://203.0.113.7/login');
  const c = byId('dnsCorrectIp');
  assert.equal(L.cylDefaultFieldText(c), 'github.com=<real IP>');
  assert.equal(L.cylFieldLabel(c), 'Host mapping (host=ip)');
  assert.equal(L.cylHasField(byId('githubLogin')), false);
  assert.equal(L.cylRefusal(byId('githubLogin'), '<real IP>'), '');
});

test('cards of the shared file: order, titles, first sentence, compare switch, expectLoadFail', () => {
  assert.equal(cases.length, root.scenarios.length + root.localServerScenarios.length + root.dnsPollutionCases.length);
  assert.deepEqual(cases.map((c) => c.group).filter((g, i, a) => a.indexOf(g) === i), ['scenario', 'localServer', 'dns']);
  assert.equal(L.cylSectionTitle(cases, 0), `Real pages (${root.scenarios.length})`);
  assert.equal(L.cylSectionTitle(cases, 1), '');
  const first = (g) => cases.findIndex((c) => c.group === g);
  assert.equal(L.cylSectionTitle(cases, first('localServer')), `Local server (the app's own web server, offline) (${root.localServerScenarios.length})`);
  assert.equal(L.cylSectionTitle(cases, first('dns')), `DNS pollution cases (${root.dnsPollutionCases.length})`);
  assert.equal(L.cylParseCases(root, 'zh-Hans', unserved).find((c) => c.id === 'localDnsMapped').title.startsWith('G.'), true);
  assert.equal(byId('dnsBaseline').summary, 'Nothing is changed.');
  assert.equal(L.cylParseCases(root, 'zh-Hans', unserved).find((c) => c.id === 'dnsBaseline').summary, '什么都不改。');
  assert.equal(L.cylFirstSentence('Hello world. And more.'), 'Hello world.');
  assert.equal(L.cylFirstSentence('No full stop'), 'No full stop');
  assert.equal(L.cylFirstSentence('lower case. Next'), 'Lower case.');
  assert.equal(byId('githubLogin').expect, '');
  // the switch Compare turns off
  assert.equal(L.cylCompareSwitch(byId('githubLogin')), 'ajaxHook');
  assert.equal(L.cylCompareSwitch(byId('localEcho')), 'ajaxHook');
  assert.equal(L.cylCompareSwitch(byId('localDnsMapped')), 'hostMapping');
  assert.equal(L.cylCompareSwitch(byId('dnsPollutedLoopback')), 'hostMapping');
  assert.equal(L.cylCompareSwitch(byId('localDnsUnmapped')), '');
  assert.equal(byId('dnsPollutedLoopback').expectLoadFail, true);
  assert.equal(byId('localDnsUnmapped').expectLoadFail, true);
});

test('detail data: sentences, checklist lines, switches it uses', () => {
  assert.deepEqual(L.cylSentences('One. Two! 三。四？ Five'), ['One.', 'Two!', '三。', '四？', 'Five']);
  const lines = L.cylChecklist(byId('dnsInvalidSystemDns'));
  assert.deepEqual(lines.map((l) => l.label), ['Do', 'You should see']);
  assert.equal(lines[0].items.length >= 1, true);
  assert.equal(L.cylManualVerdict(true), 'passed');
  assert.equal(L.cylManualVerdict(false), 'failed');
  assert.equal(L.cylCoveredText('T (JVM)'), 'Checked by the JVM test T (JVM), not on the phone: nothing to run here.');
  assert.equal(L.CYL_NOT_PORTED_TEXT, 'Not ported: there is nothing to run on this platform.');
  const use = L.cylSwitchUse(byId('githubLogin'), unserved);
  assert.deepEqual(use.all, root.scenarios.find((s) => s.id === 'githubLogin').runWith);
  assert.deepEqual(use.served, ['ajaxHook', 'hostMapping']);
  assert.deepEqual(use.unserved, ['cookieSetHook', 'cookieGetHook']);
  assert.deepEqual(L.cylSwitchUse(byId('localDnsUnmapped'), unserved).all, []);
});

test('Compare is disabled with the plain reason where the switch is not served', () => {
  assert.equal(L.cylCompareState(byId('githubLogin'), unserved).enabled, true);
  const s = L.cylCompareState(byId('githubLogin'), new Map([['ajaxHook', 'hook not ported']]));
  assert.equal(s.enabled, false);
  assert.match(s.text, /this platform cannot flip this switch/);
  assert.match(s.text, /ajaxHook/);
  assert.equal(L.cylCompareState(byId('githubLogin'), new Map()).enabled, true);
  assert.equal(L.cylCompareState(byId('localDnsUnmapped'), new Map()).enabled, false);
});

test('shortened values and probe operators', () => {
  assert.equal(L.cylShorten('"abc"'), 'abc');
  assert.equal(L.cylShorten('x'.repeat(70)), 'x'.repeat(57) + '...');
  assert.equal(L.cylProbePasses('equals', 'true', true), true);
  assert.equal(L.cylProbePasses('contains', '"Sign in to GitHub"', 'Sign in'), true);
  assert.equal(L.cylProbePasses('greaterThan', '88', 20), true);
  assert.equal(L.cylProbePasses('greaterThan', '20', 20), false);
  assert.equal(L.cylProbePasses('greaterThan', '"abc"', 20), false);
  assert.equal(L.cylProbePasses('containsAll', '["_gh_sess","logged_in","_octo"]', ['_gh_sess', 'logged_in']), true);
  assert.equal(L.cylProbePasses('containsAll', '["_gh_sess"]', ['_gh_sess', 'logged_in']), false);
  assert.equal(L.cylProbePasses('containsAll', '"a, b"', ['a', 'b']), true);
  assert.equal(L.cylProbePasses('unknown', '1', 1), false);
});

// [EN] The "Local server" group (docs/Local-Server.md): `path` against the local origin, `expectLoadFail`, and the cards that
//      run once the example starts its own server (`localServerLive`). [CN] “Local server”组：`path` 相对本地来源、
//      `expectLoadFail`，以及示例启动自己的服务器（`localServerLive`）后可运行的卡片。
const live = L.cylParseCases(root, 'en-US', unserved, true);
const liveById = (id) => live.find((c) => c.id === id);
// [EN] The data file now names an API for ajaxHook and hostMapping (static code), so they are served; `blockedMap` is the
//      map of a device where the two cannot be switched, to keep checking the blocking rules. [CN] 数据文件现在为 ajaxHook 与 hostMapping
//      指明了 API（静态代码），因此它们可用；`blockedMap` 是这两个开关无法切换的设备，用于继续检查阻止规则。
const blockedMap = new Map(unserved);
blockedMap.set('ajaxHook', 'this device cannot flip it');
blockedMap.set('hostMapping', 'this device has no proxy override');
const liveBlocked = L.cylParseCases(root, 'en-US', blockedMap, true);
const blockedById = (id) => liveBlocked.find((c) => c.id === id);

test('local server cards: without a server they are not available, as before', () => {
  for (const item of root.localServerScenarios) {
    assert.equal(byId(item.id).group, 'localServer');
    assert.equal(L.cylStatusOf(byId(item.id), ''), 'Not available here', item.id);
    assert.equal(byId(item.id).reason, L.CYL_NEEDS_LOCAL_SERVER);
  }
});

test('local server cards with a live server: a path becomes an address on the local origin', () => {
  assert.equal(liveById('localIndex').url, 'http://127.0.0.1:{port}/web/local/index.html?token={token}');
  assert.equal(liveById('localStatus').url, 'http://127.0.0.1:{port}/status/503?token={token}');
  assert.equal(liveById('localDnsUnmapped').url, 'http://api.cyl.test:{port}/dns?token={token}');
});

// [EN] C11: every card of the shared file keeps its `token={token}` and resolves to a real token on an allowed host. [CN] C11：共享文件的每张卡片保留 `token={token}`，并解析为允许主机上的真实令牌。
test('every local server address carries the run token after resolving', async () => {
  const R = await import('../src/main/ets/example/CYLExampleLocalRoutes.ts');
  const local = live.filter((c) => c.url.includes('{port}'));
  assert.ok(local.length > 7);
  for (const c of local) {
    const url = new URL(R.cylResolveLocalAddress(c.url, 8123, 'abc123'));
    assert.equal(url.searchParams.get('token'), 'abc123', c.id);
    assert.ok(R.CYL_LOCAL_HOSTS.includes(url.hostname), c.id + ' ' + url.hostname);
    assert.ok(!url.href.includes('%7B') && !url.href.includes('{'), c.id);
  }
});

test('local server cards with a live server: automated, a failed load is the pass, the mapping card says why not', () => {
  for (const id of ['localIndex', 'localEcho', 'localSsoChain', 'localStatus', 'localSlow', 'localCookie', 'localDnsUnmapped']) {
    assert.equal(liveById(id).available, true, id);
    assert.equal(L.cylIsAutomated(liveById(id)), true, id);
    assert.equal(L.cylStatusOf(liveById(id), ''), 'Not run', id);
    assert.equal(L.cylRunAllQueue(live).includes(liveById(id)), true, id);
  }
  assert.equal(liveById('localStatus').expectLoadFail, true);
  assert.equal(liveById('localDnsUnmapped').expectLoadFail, true);
  assert.equal(liveById('localIndex').expectLoadFail, false);
  assert.equal(L.cylStatusOf(liveById('localDnsMapped'), ''), 'Not run');
  assert.equal(L.cylStatusOf(blockedById('localDnsMapped'), ''), 'Not available here');
  assert.match(blockedById('localDnsMapped').reason, /^hostMapping: /);
});

test('local server cards with a live server: Compare stays honest (the key switch cannot be flipped)', () => {
  assert.equal(L.cylCompareState(liveById('localEcho'), unserved).enabled, true);
  const s = L.cylCompareState(liveById('localEcho'), blockedMap);
  assert.equal(s.enabled, false);
  assert.match(s.text, /ajaxHook: this platform cannot flip this switch/);
});

test('live server: scenarios and DNS cases keep their statuses; a DNS case needing hostMapping names the switch', () => {
  assert.equal(L.cylStatusOf(liveById('githubLogin'), ''), 'Not run');
  assert.equal(L.cylStatusOf(liveById('dnsInvalidSystemDns'), ''), 'Manual');
  assert.equal(L.cylStatusOf(liveById('dnsBaseline'), ''), 'Not run');
  assert.equal(L.cylStatusOf(liveById('dnsBurst'), ''), 'Not run');
  assert.equal(L.cylStatusOf(blockedById('dnsBurst'), ''), 'Not available here');
  assert.match(blockedById('dnsBurst').reason, /^hostMapping: /);
  assert.equal(L.cylStatusOf(liveById('dnsPollutedLoopback'), ''), 'Not run');
  assert.equal(L.cylStatusOf(blockedById('dnsPollutedLoopback'), ''), 'Not available here');
});

test('probe operators: a JSON-encoded string result is decoded (quotes and backslashes in the page text)', () => {
  const page = '{"body":"{\\"a\\":1}"}';
  const returned = JSON.stringify(page);
  assert.equal(L.cylProbePasses('contains', returned, '\\"a\\":1'), true);
  assert.equal(L.cylProbePasses('equals', JSON.stringify('line\nbreak'), 'line\nbreak'), true);
  assert.equal(L.cylProbePasses('equals', '"not json \q"', 'not json \q'), true);
});

// [EN] #55: the hostMapping switch. [CN] #55：hostMapping 开关。
test('a failed enable takes the tag back and does not reload', () => {
  const o = L.cylMappingOutcome(true, 'listen failed', 0, false, false);
  assert.deepEqual([o.untag, o.reload, o.message], [true, false, 'Host mapping: listen failed']);
  assert.equal(L.cylMappingOutcome(true, 'x', 0, true, false).untag, false, 'a newer call turned it on again');
  assert.deepEqual(L.cylSwitchFlags(['ajaxHook', 'hostMapping', 'webViewPool'], ['ajaxHook', 'hostMapping'], 'hostMapping'), [true, false, false]);
});

test('switching the mapping reloads the page, unless a card is running or the switch changed again', () => {
  assert.equal(L.cylMappingOutcome(true, null, 8080, true, false).reload, true);
  assert.equal(L.cylMappingOutcome(false, null, 0, false, false).reload, true);
  assert.equal(L.cylMappingOutcome(true, null, 8080, true, true).reload, false);
  assert.equal(L.cylMappingOutcome(true, null, 8080, false, false).reload, false);
});


test('a run takes the card\'s own hostMapping switch', () => {
  assert.equal(L.cylRunMapping(byId('dnsPollutedLoopback'), 'github.com=127.0.0.1', 'x=192.0.2.1'), 'github.com=127.0.0.1');
  assert.equal(L.cylRunMapping(byId('dnsBaseline'), '', 'x=192.0.2.1'), null);
  assert.equal(L.cylRunMapping(byId('localDnsUnmapped'), '', ''), null);
});

// [EN] Review of PR 73 round 2 (harmony-new-1, harmony-tags-not-synced). [CN] PR 73 第二轮评审。
test('tags show the live switches, and a tag change leaves the other switches alone', () => {
  assert.deepEqual(L.cylSelectedPositions(['hostMapping', 'ajaxHook'], ['ajaxHook', 'webViewPool']), [1]);
  assert.deepEqual(L.cylMergedSwitches(['hostMapping'], ['hostMapping'], ['ajaxHook']), ['ajaxHook', 'hostMapping']);
  assert.deepEqual(L.cylMergedSwitches(['hostMapping'], [], ['ajaxHook', 'hostMapping']), ['ajaxHook']);
});


test('case D runs with the system DNS fallback on, case B with it off', () => {
  const d = live.find((c) => c.id === 'dnsBadIpFallsBack');
  assert.equal(d.available, true);
  assert.equal(d.fallbackToSystemDns, true);
  assert.equal(live.find((c) => c.id === 'dnsPollutedLoopback').fallbackToSystemDns, false);
  for (const id of ['dnsPollutedLoopback', 'dnsCorrectIp']) assert.equal(live.find((c) => c.id === id).available, true, id);
  const fs = process.getBuiltinModule('node:fs');
  const page = fs.readFileSync(new URL('../src/main/ets/example/CYLExamplePages.ets', import.meta.url), 'utf8');
  assert.match(page, /CYLWebHostMapping\.fallbackToSystemDns = c\.fallbackToSystemDns/);
  assert.match(page, /CYLWebHostMapping\.fallbackToSystemDns = this\.fallbackBeforeRun/);
});

test('a failed probe is asked again, and a result that stays wrong still fails', async () => {
  const L = await import('../src/main/ets/example/CYLExampleScenarioLogic.ts');
  const asked = [0, 0, 0];
  const waits = [];
  const rows = await L.cylAskAgain(3, async (i) => {
    asked[i] += 1;
    return new L.CYLRunRow('p' + i, 'p' + i, i === 0 || (i === 1 && asked[i] === 3), String(asked[i]));
  }, async (ms) => { waits.push(ms); });
  assert.deepEqual(rows.map((r) => r.ok), [true, true, false]);
  assert.deepEqual(asked, [1, 3, 17]);
  assert.ok(waits.reduce((a, b) => a + b, 0) <= 10000);
});

test('a run with a mapping starts from a new proxy', async () => {
  const L = await import('../src/main/ets/example/CYLExampleScenarioLogic.ts');
  const calls = async (enabled, mapping) => {
    const log = [];
    await L.cylRunHostMapping(enabled, mapping, async () => { log.push('disable'); }, async (m) => { log.push('enable ' + m); });
    return log;
  };
  assert.deepEqual(await calls(true, 'a=1'), ['disable', 'enable a=1']);
  assert.deepEqual(await calls(false, 'a=1'), ['enable a=1']);
  assert.deepEqual(await calls(true, null), ['disable']);
  assert.deepEqual(await calls(false, null), []);
});

test('asking again stops at the end of the time and keeps the rows found so far', async () => {
  const L = await import('../src/main/ets/example/CYLExampleScenarioLogic.ts');
  let asks = 0;
  const rows = await L.cylAskAgain(2, async (i) => { asks += 1; return new L.CYLRunRow('p' + i, 'p' + i, i === 0, ''); },
    async () => {}, () => asks < 4);
  assert.deepEqual(rows.map((r) => r.ok), [true, false]);
  assert.equal(asks, 4);
});

// [EN] A card whose proxy or local server did not start keeps no verdict: a failed first row would pass an expectLoadFail card.
// [CN] 代理或本地服务器未能启动的卡片不保留结论：失败的首行会让 expectLoadFail 卡片通过。
test('a card that could not start loses its older verdict, the others keep theirs', () => {
  const before = new Map([['dnsPollutedLoopback', 'passed'], ['localStatus', 'failed']]);
  const after = L.cylWithoutVerdict(before, 'dnsPollutedLoopback');
  assert.deepEqual([...after], [['localStatus', 'failed']]);
  assert.equal(before.size, 2);
});

// [EN] The end line counts the cards that ran and lists the reasons of the others. [CN] 结束语只统计实际运行的卡片，并列出其余卡片的原因。
test('the end of Run all names the cards that did not run', () => {
  assert.equal(L.cylRunAllDone(5, []), 'Run all finished: 5 scenarios run');
  assert.equal(L.cylRunAllDone(5, ['A: no proxy', 'B: no server']), 'Run all finished: 3 scenarios run\nNot run: A: no proxy\nNot run: B: no server');
});

// [EN] The page-rule switches, as on iOS: on writes the typed list, off the library's default.
// [CN] 页面规则开关与 iOS 一致：开启时写入输入的列表，关闭时写入库的默认值。
test('a page rule switch writes the typed list, off the default', async () => {
  const { cylPageRuleApply, cylPageRuleOn } = await import('../src/main/ets/example/CYLExampleScenarioLogic.ts');
  const start = { included: ['*'], excluded: [] };
  assert.equal(cylPageRuleOn(start, 'hookIncludedPages'), false);
  assert.equal(cylPageRuleOn(start, 'hookExcludedPages'), false);
  const on = cylPageRuleApply(start, 'hookIncludedPages', true, ' https://a.example, ,https://*.b.example ');
  assert.equal(on.refused, false);
  assert.deepEqual(on.rules.included, ['https://a.example', 'https://*.b.example']);
  assert.equal(cylPageRuleOn(on.rules, 'hookIncludedPages'), true);
  const both = cylPageRuleApply(on.rules, 'hookExcludedPages', true, 'https://ads.example');
  assert.deepEqual(both.rules.excluded, ['https://ads.example']);
  assert.deepEqual(both.rules.included, on.rules.included);
  assert.equal(cylPageRuleOn(both.rules, 'hookExcludedPages'), true);
  assert.deepEqual(cylPageRuleApply(both.rules, 'hookIncludedPages', false, '').rules.included, ['*']);
  assert.deepEqual(cylPageRuleApply(both.rules, 'hookExcludedPages', false, '').rules.excluded, []);
});

test('a page rule switch needs a rule', async () => {
  const { cylPageRuleApply } = await import('../src/main/ets/example/CYLExampleScenarioLogic.ts');
  const start = { included: ['*'], excluded: [] };
  for (const id of ['hookIncludedPages', 'hookExcludedPages']) {
    const result = cylPageRuleApply(start, id, true, ' , ');
    assert.equal(result.refused, true);
    assert.deepEqual({ ...result.rules }, start);
  }
});

test('the shared file serves the page rule switches on HarmonyOS', () => {
  const root = JSON.parse(readFileSync(new URL('../../../../Example-Shared/catalog/cyl_webview_scenarios.json', import.meta.url), 'utf8'));
  for (const id of ['hookIncludedPages', 'hookExcludedPages']) {
    const toggle = root.toggles.find((item) => item.id === id);
    assert.ok(toggle.api.harmonyOS);
    assert.equal(toggle.notReady.harmonyOS, undefined);
  }
});

// [EN] The proxy override is API 15: below it no card that switches the host mapping on can run. [CN] 代理覆盖需要 API 15：更低版本上开启主机映射的卡片都无法运行。
test('on API 12 to 14 the cards that need the host mapping say so', () => {
  const none = new Map();
  for (const api of [12, 14]) {
    const cards = L.cylParseCases(root, 'en', none, true, api);
    for (const id of ['githubLogin', 'githubRedirect', 'dnsPollutedLoopback']) {
      const c = cards.find((card) => card.id === id);
      assert.equal(c.available, false, id);
      assert.match(c.reason, new RegExp('API 15.*API ' + api), id);
    }
    // [EN] Manual DNS cards and cards covered by another test too. [CN] 手动 DNS 卡片与由其他测试覆盖的卡片也一样。
    for (const id of ['dnsInvalidSystemDns', 'dnsServerDownUseSystem', 'dnsAnswerExpires', 'dnsNetworkSwitch', 'dnsFailoverNextIp']) {
      const c = cards.find((card) => card.id === id);
      assert.equal(c.available, false, id);
      assert.match(c.reason, new RegExp('API 15.*API ' + api), id);
    }
    assert.equal(cards.find((card) => card.id === 'dnsBaseline').available, true);
    assert.equal(L.cylRunAllQueue(cards).some((card) => card.id === 'githubLogin'), false);
  }
  assert.equal(L.cylParseCases(root, 'en', none, true, 15).find((card) => card.id === 'githubLogin').available, true);
  const fs = process.getBuiltinModule('node:fs');
  assert.match(fs.readFileSync(new URL('../src/main/ets/example/CYLExampleTestPanel.ets', import.meta.url), 'utf8'), /deviceInfo\.sdkApiVersion\)/);
});

test('cards whose http address goes through a mapping run: the proxy takes plain http too', () => {
  for (const id of ['dnsBurst', 'localDnsMapped']) {
    const c = live.find((card) => card.id === id);
    assert.equal(c.available, true, id);
    assert.equal(c.reason, '', id);
  }
});

test('two quick calls of a single flight run the work once; a later call runs it again', async () => {
  const { CYLSingleFlight } = await import('../src/main/ets/example/CYLSingleFlight.ts');
  const flight = new CYLSingleFlight();
  let runs = 0;
  let release;
  const work = () => { runs++; return new Promise((r) => { release = r; }); };
  const first = flight.run(work);
  const second = flight.run(work);
  await Promise.resolve();
  assert.equal(runs, 1);
  release(8);
  assert.deepEqual(await Promise.all([first, second]), [8, 8]);
  const third = flight.run(async () => { runs++; throw new Error('no port'); });
  await assert.rejects(third, /no port/);
  assert.equal(await flight.run(async () => 9), 9);
  assert.equal(runs, 2);
  const fs = process.getBuiltinModule('node:fs');
  const page = fs.readFileSync(new URL('../src/main/ets/example/CYLExamplePages.ets', import.meta.url), 'utf8');
  assert.match(page, /CYLExampleLocalServer\.restart\(/);
});

test('a card on a {port} address starts the local server, whatever its group', () => {
  const fs = process.getBuiltinModule('node:fs');
  const page = fs.readFileSync(new URL('../src/main/ets/example/CYLExamplePages.ets', import.meta.url), 'utf8');
  assert.match(page, /c\.url\.includes\('\{port\}'\)\) \{\s*await CYLExampleLocalServer\.start\(/);
});

test('every way of starting the local server goes through one flight', () => {
  const fs = process.getBuiltinModule('node:fs');
  const read = (name) => fs.readFileSync(new URL('../src/main/ets/example/' + name, import.meta.url), 'utf8');
  assert.match(read('CYLLocalServer.ets'), /return this\.starting\.run\(\(\): Promise<number> => this\.listen\(\)\);/);
  assert.match(read('CYLExamplePages.ets'), /private async restartLocalServerIfRunning\(\)[^}]*CYLExampleLocalServer\.restart\(/);
});

// [EN] The case with the IP in the url does not run without an IP: its failed load would count as a pass.
// [CN] URL 中写 IP 的用例没有 IP 时不运行：否则加载失败会被算作通过。
test('only an IP literal goes into the url, IPv6 in one pair of brackets', async () => {
  const M = await import('../src/main/ets/example/CYLExampleScenarioLogic.ts');
  for (const bad of ['', ' ', 'abc', '1.2.3', '1.2.3.256', '<real IP>', ':::', '192.0.2.4:80', '1::2::3', '12345::', '1:2:3:4:5:6:7', '2001:db8:3:4:5:6:7:8:9', '[::1]']) {
    assert.equal(M.cylIsIpLiteral(bad), false, bad);
  }
  // eslint-disable-next-line sonarjs/no-hardcoded-ip -- [EN] the address form is the case under test. [CN] 该地址写法就是被测用例。
  for (const good of ['192.0.2.4', '255.255.255.255', '::', '::1', '2001:db8::1', '2001:db8:3:4:5:6:7:8', '::ffff:192.0.2.4']) {
    assert.equal(M.cylIsIpLiteral(good), true, good);
  }
  const url = 'https://<real IP>/login';
  for (const bad of ['', ' ', 'abc', '[]', '[192.0.2.4]', '<real IP>']) assert.equal(M.cylRefusesUrlIp(url, bad), true, bad);
  for (const good of [' 192.0.2.4 ', '2001:db8::1', '[2001:db8::1]']) assert.equal(M.cylRefusesUrlIp(url, good), false, good);
  assert.equal(M.cylRefusesUrlIp('https://a.example/', ''), false);
  assert.equal(M.cylUrlWithIp(url, ' 192.0.2.4 '), 'https://192.0.2.4/login');
  assert.equal(M.cylUrlWithIp(url, '2001:db8::1'), 'https://[2001:db8::1]/login');
  assert.equal(M.cylUrlWithIp(url, '[2001:db8::1]'), 'https://[2001:db8::1]/login');
  const card = { url, mapping: '' };
  for (const bad of ['', ' ', 'abc']) assert.notEqual(M.cylRefusal(card, bad), '', bad);
  assert.equal(M.cylRefusal(card, '192.0.2.4'), '');
  assert.equal(M.cylRunUrl(card, '2001:db8::1'), 'https://[2001:db8::1]/login');
});

// [EN] One tap does not apply the other field: it may hold a rule that is still being typed. [CN] 一次点按不应用另一个输入框：其中可能是尚未输完的规则。
test('a tap applies only the page rule switch that changed, and the one whose Go was pressed', async () => {
  const { cylPageRulesTap } = await import('../src/main/ets/example/CYLExampleScenarioLogic.ts');
  const current = { included: ['https://a.example'], excluded: [] };
  const texts = { hookIncludedPages: 'https://half.ty', hookExcludedPages: 'https://ads.example' };
  const textOf = (id) => texts[id];
  const tapped = cylPageRulesTap(current, ['hookIncludedPages', 'hookExcludedPages'], '', textOf);
  assert.deepEqual(tapped.rules.included, ['https://a.example']);
  assert.deepEqual(tapped.rules.excluded, ['https://ads.example']);
  assert.deepEqual(tapped.refused, []);
  const off = cylPageRulesTap(tapped.rules, ['hookIncludedPages'], '', textOf);
  assert.deepEqual(off.rules.included, ['https://a.example']);
  assert.deepEqual(off.rules.excluded, []);
  const go = cylPageRulesTap(current, ['hookIncludedPages'], 'hookIncludedPages', textOf);
  assert.deepEqual(go.rules.included, ['https://half.ty']);
  const empty = cylPageRulesTap(current, ['hookIncludedPages'], 'hookIncludedPages', () => ' ');
  assert.deepEqual(empty.refused, ['hookIncludedPages']);
  assert.deepEqual(empty.rules.included, ['https://a.example']);
});

// [EN] The rule of the Android panel (cylMappingRefusal): a card with a mapping of its own does not run without one for each of its hosts. [CN] 与 Android 面板（cylMappingRefusal）同一规则：自带映射的卡片，缺少任一主机的映射时不运行。
const cylMappingTable = [
  ['github.com', 'GitHub.com=192.0.2.4', null],
  ['github.com', 'github.com=[2001:db8::1]', null],
  ['github.com', 'github.com=[[::1]]', 'type host=ip pairs, separated by commas'],
  ['github.com', 'github.com=[192.0.2.4]', 'type host=ip pairs, separated by commas'],
  ['github.com', 'github.com=example.com', 'type host=ip pairs, separated by commas'],
  ['github.com', 'github.com', 'type host=ip pairs, separated by commas'],
  ['github.com', '', 'type host=ip pairs, separated by commas'],
  ['github.com', 'a.b=192.0.2.4', 'the mapping has no entry for github.com'],
  ['github.com,c.d,e.f', 'github.com=192.0.2.4', 'the mapping has no entry for c.d, e.f'],
];

test('a card with a mapping of its own is refused without one for each of its hosts', () => {
  for (const [hosts, typed, message] of cylMappingTable) {
    const card = { url: 'https://github.com/', switches: ['hostMapping'], mapping: hosts.split(',').map((host) => host + '=192.0.2.1').join(',') };
    assert.equal(L.cylRefusal(card, typed), message ?? '', typed);
  }
  assert.equal(L.cylRefusal({ url: 'https://github.com/', switches: [], mapping: 'github.com=192.0.2.1' }, ''), '');
  assert.equal(L.cylRefusal({ url: 'https://github.com/', switches: ['hostMapping'], mapping: '' }, ''), '');
});

test('an IP part with a leading zero is refused', () => {
  for (const text of ['08.8.8.8', '01.2.3.4', '010.0.0.1', '::1.2.3.04']) assert.equal(L.cylIsIpLiteral(text), false, text);
  // eslint-disable-next-line sonarjs/no-hardcoded-ip -- [EN] the address form is the case under test. [CN] 该地址写法就是被测用例。
  for (const text of ['0.0.0.0', '10.0.0.1', '::192.0.2.4', '2001:0db8::1']) assert.equal(L.cylIsIpLiteral(text), true, text);
});

// [EN] A load that throws ends the card as "did not run" rather than leaving it waiting. [CN] 抛出异常的加载使卡片以“未运行”结束，而不是一直等待。
test('the pending address of a card is loaded inside a try', () => {
  const page = readFileSync(new URL('../src/main/ets/example/CYLExamplePages.ets', import.meta.url), 'utf8');
  assert.equal(page.split('this.controller.loadUrl(this.pendingUrl)').length - 1, 1);
  assert.match(page, /private loadPending\(c: CYLCase\): void \{\s*try \{\s*this\.controller\.loadUrl\(this\.pendingUrl\);\s*\} catch \(error\) \{\s*this\.abandon\(c, /);
});
