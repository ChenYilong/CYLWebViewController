/*
 * [EN] The pure logic of Test panel v2, aligned with Android (PR #61): the expected sentences are the ones of Android's CYLExamplePanelTest.
 *      Run: node --test --experimental-strip-types example/src/__tests__/cylPanelV2Logic.test.mjs
 * [CN] 测试面板 v2 的纯逻辑，与 Android（PR #61）对齐：期望的句子与 Android 的 CYLExamplePanelTest 相同。
 */
import test from 'node:test';
import assert from 'node:assert';
import { readFileSync } from 'node:fs';
import {
  cylAutomated, cylBlocker, cylBuildCards, cylChecklist, cylCompare, cylCompareBlocker, cylDeviceLocale, cylFailedRun, cylFieldLabel,
  cylFirstSentence, cylMatches, cylPassed, cylPickText, cylProbeLabel, cylResolveUrl, cylRun, cylRunAll, cylScore, cylSentences, cylSettleMs,
  cylSingle, cylSkippedRow, cylStatus0, cylStatusOf, cylStatusTitle, cylSummaryLine, cylUnavailableSwitches,
} from '../cylPanelV2Logic.ts';
import { cylEndBelongsToLoad } from '../cylTestPanelLogic.ts';

const data = JSON.parse(readFileSync(new URL('../../../../../Example-Shared/catalog/cyl_webview_scenarios.json', import.meta.url), 'utf8'));
const cardList = cylBuildCards(data, 'en');
const cards = Object.fromEntries(cardList.map((card) => [card.id, card]));
const row = (id, ok, value = '') => ({ id, label: cylProbeLabel(id), ok, value });

test('locale pick', () => {
  const text = { en: 'Hello', cn: '你好' };
  assert.strictEqual(cylPickText(text, 'cn'), '你好');
  assert.strictEqual(cylPickText(text, 'en'), 'Hello');
  assert.strictEqual(cylPickText({ en: 'Hello', cn: '' }, 'cn'), 'Hello');
  assert.strictEqual(cylPickText({ en: '', cn: '你好' }, 'en'), '你好');
  assert.strictEqual(cylPickText('plain', 'cn'), 'plain');
  assert.strictEqual(cylPickText(undefined, 'en'), '');
  assert.strictEqual(cylDeviceLocale('zh-Hans-CN'), 'cn');
  assert.strictEqual(cylDeviceLocale('fr-FR'), 'en');
});

test('probe labels are plain words', () => {
  assert.strictEqual(cylProbeLabel('csrfToken'), 'CSRF token');
  assert.strictEqual(cylProbeLabel('form'), 'Form');
  assert.strictEqual(cylProbeLabel('httpOnlyHidden'), 'HTTP only hidden');
  assert.strictEqual(cylProbeLabel('appStoreHasSession'), 'App store has session');
  assert.strictEqual(cylProbeLabel('https'), 'HTTPS');
  assert.strictEqual(cylProbeLabel('fetchBody'), 'Fetch body');
});

test('verdict of one run', () => {
  const good = cylRun(false, true, null, [row('form', true, 'true'), row('fields', true, 'true')]);
  assert.strictEqual(cylScore(good), '3/3');
  assert.ok(cylPassed(good));
  assert.strictEqual(cylSingle(good, false).summary, '3/3 checks passed');
  // The load is the first row; when it fails the checks cannot run and count as failed.
  const notLoaded = cylRun(false, false, 'net::ERR_NAME_NOT_RESOLVED', [row('host', true)]);
  assert.strictEqual(cylScore(notLoaded), '0/2');
  assert.strictEqual(notLoaded.rows[1].value, 'page did not load');
  assert.strictEqual(notLoaded.rows[0].value, 'net::ERR_NAME_NOT_RESOLVED');
  assert.strictEqual(notLoaded.rows[0].label, 'Page loads');
  assert.strictEqual(cylSingle(notLoaded, false).summary, '0/2 checks passed, failed: page loads, host');
  assert.strictEqual(cylRun(false, false, null, []).rows[0].value, 'did not load');
  assert.strictEqual(cylRun(false, true, null, []).rows[0].value, 'loaded');
});

test('expectLoadFail means not loading is the pass', () => {
  const failed = cylRun(true, false, '503', []);
  assert.ok(cylPassed(failed));
  assert.strictEqual(cylSingle(failed, true).summary, 'Page did not load: expected');
  assert.strictEqual(failed.rows[0].label, 'Page did not load: expected');
  const loaded = cylRun(true, true, null, []);
  assert.ok(!cylPassed(loaded));
  assert.strictEqual(loaded.rows[0].value, 'it loaded');
  assert.strictEqual(cylSingle(loaded, true).summary, 'Page loaded, but this scenario expects it not to load');
  // the checks of such a case are not run
  assert.strictEqual(cylRun(true, false, 'x', [row('a', true)]).rows.length, 1);
});

// [EN] A timeout is its own result: neither loaded nor refused, never a pass, not even when the case expects the load to fail (as Android). [CN] 超时是单独的结果：既没有加载也没有被拒绝，绝不算通过，即使用例期望加载失败（同 Android）。
test('a timeout is not a refusal', () => {
  const expectFail = cylRun(true, false, 'did not finish loading in 30 s', [], true);
  assert.strictEqual(expectFail.timedOut, true);
  assert.ok(!cylPassed(expectFail));
  assert.strictEqual(expectFail.rows[0].value, 'timed out: neither loaded nor refused');
  assert.strictEqual(cylSingle(expectFail, true).summary, 'Timed out after 30 s: the page neither loaded nor was refused, so this is not a pass');
  const plain = cylRun(false, false, 'x', [row('host', true)], true);
  assert.strictEqual(cylScore(plain), '0/2');
  assert.strictEqual(plain.rows[1].value, 'page did not load');
  assert.ok(cylPassed(cylRun(true, false, 'net::ERR_TUNNEL_CONNECTION_FAILED', [])));
  assert.ok(!cylRun(true, false, 'x', []).timedOut);
});

test('compare ON versus OFF', () => {
  const on = cylRun(false, true, null, [row('form', true), row('fields', true), row('title', true)]);
  const off = cylRun(false, true, null, [row('form', false), row('fields', false), row('title', true)]);
  const matters = cylCompare(on, off);
  assert.strictEqual(matters.summary, 'ON 4/4, OFF 2/4: the switch matters (changed: form, fields)');
  assert.deepStrictEqual(matters.columns.map((column) => column[0]), ['ON', 'OFF']);
  assert.strictEqual(matters.good, true);
  assert.strictEqual(cylCompare(on, on).summary, 'Same result (ON 4/4, OFF 4/4): this switch does not matter here');
  // ON loads, OFF does not (the offline api.cyl.test case)
  const offFails = cylRun(false, false, 'net::ERR_NAME_NOT_RESOLVED', [row('host', true)]);
  const onOk = cylRun(false, true, null, [row('host', true)]);
  assert.strictEqual(cylCompare(onOk, offFails).summary, 'ON 2/2, OFF 0/2: the switch matters (changed: page loads, host)');
  // more than four changes end with ...
  const many = ['a', 'b', 'c', 'd', 'e'].map((id) => row(id, true));
  assert.strictEqual(cylCompare(cylRun(false, true, null, many), cylRun(false, true, null, many.map((r) => ({ ...r, ok: false })))).summary,
    'ON 6/6, OFF 1/6: the switch matters (changed: a, b, c, d, ...)');
  // a skipped native check does not count
  const skipped = cylSkippedRow({ id: 'appStoreHasSession', where: 'native', expect: { op: 'containsAll', value: [] } });
  assert.strictEqual(skipped.skipped, true);
  const withSkip = cylRun(false, true, null, [row('a', true), skipped]);
  assert.strictEqual(cylScore(withSkip), '2/2');
  assert.ok(cylPassed(withSkip));
  assert.strictEqual(cylCompare(withSkip, cylRun(false, true, null, [row('a', true)])).summary.startsWith('Same result'), true);
});

test('status model', () => {
  assert.strictEqual(cylStatusOf(cylRun(false, true, null, [])), 'Passed');
  assert.strictEqual(cylStatusOf(cylRun(false, false, 'x', [])), 'Failed');
  const all = cardList.map(cylStatus0);
  assert.strictEqual(cylSummaryLine(all), 'Passed 0   Failed 0   Not run ' + all.filter((s) => s === 'Not run').length);
  assert.strictEqual(cylSummaryLine(['Passed', 'Failed', 'Manual']), 'Passed 1   Failed 1   Not run 0');
  assert.strictEqual(cylStatusTitle('Passed'), '✓ Passed');
  assert.strictEqual(cylStatusTitle('Failed'), '✗ Failed');
  assert.strictEqual(cylStatusTitle('Not ported'), 'Not ported');
  assert.strictEqual(cylStatusTitle('Not run'), 'Not run');
});

test('cards of the shared file', () => {
  // the count comes from the file: a new scenario does not break this test
  assert.strictEqual(cardList.length, data.scenarios.length + data.localServerScenarios.length + data.dnsPollutionCases.length);
  // the order of Android: scenarios, local server, DNS pollution
  assert.deepStrictEqual([...new Set(cardList.map((card) => card.group))], ['Real page', 'Local server', 'DNS pollution']);
  assert.strictEqual(cylStatus0(cards.dnsIspSpecific), 'Not ported');
  assert.strictEqual(cylStatus0(cards.dnsSpeedRanking), 'Not ported');
  assert.strictEqual(cylStatus0(cards.dnsInvalidSystemDns), 'Manual');
  assert.strictEqual(cylStatus0(cards.githubLogin), 'Not run');
  // a TODO case is Not run with a reason, not Not ported (as on Android)
  assert.strictEqual(cylStatus0(cards.githubLoginPost), 'Not run');
  assert.strictEqual(cards.githubLoginPost.kind, 'cannotRun');
  assert.strictEqual(cards.dnsFailoverNextIp.kind, 'covered');
  assert.match(cards.dnsFailoverNextIp.reason, /^Checked by the JVM test .*, not on the phone: nothing to run here\.$/);
  // which switch Compare turns off
  assert.strictEqual(cards.githubLogin.compareSwitch, 'ajaxHook');
  assert.strictEqual(cards.localEcho.compareSwitch, 'ajaxHook');
  assert.strictEqual(cards.localDnsMapped.compareSwitch, 'hostMapping');
  assert.strictEqual(cards.dnsPollutedLoopback.compareSwitch, 'hostMapping');
  assert.strictEqual(cards.localDnsUnmapped.compareSwitch, null);
  assert.strictEqual(cards.dnsBaseline.compareSwitch, null);
  assert.ok(cards.dnsPollutedLoopback.expectLoadFail);
  // [EN] Case B runs with the system-DNS fallback off, every other case leaves the default (same as Android). [CN] 用例 B 关闭系统 DNS 回退运行，其余用例保持默认（同 Android）。
  assert.strictEqual(cards.dnsPollutedLoopback.fallbackToSystemDns, false);
  assert.strictEqual(cards.dnsBadIpFallsBack.fallbackToSystemDns, null);
  assert.deepStrictEqual(Object.values(cards).filter((c) => c.fallbackToSystemDns === false).map((c) => c.id), ['dnsPollutedLoopback']);
  assert.ok(cards.localStatus.expectLoadFail);
  // the DNS cases B, E, F expect the load to fail
  assert.ok(cards.dnsIpInUrl.expectLoadFail && cards.dnsNxdomainHijack.expectLoadFail);
  // Run all: automated, no real IP, not manual, not ported, no TODO
  const queue = cylRunAll(cardList).map((card) => card.id);
  for (const id of ['dnsCorrectIp', 'dnsIpInUrl', 'dnsInvalidSystemDns', 'dnsIspSpecific', 'githubLoginPost', 'dnsFailoverNextIp']) {
    assert.ok(!queue.includes(id), id);
  }
  assert.ok(['githubLogin', 'dnsBaseline', 'dnsPollutedLoopback'].every((id) => queue.includes(id)));
  assert.ok(cards.dnsCorrectIp.needsRealIp && cards.dnsIpInUrl.needsRealIp);
  assert.ok(!cards.dnsBaseline.needsRealIp);
  // what cannot run here keeps its reason
  // [EN] The local web server is Android's: without it the card says so. [CN] 本地服务是 Android 的：没有时卡片说明原因。
  const without = Object.fromEntries(cylBuildCards(data, 'en', false).map((card) => [card.id, card]));
  assert.strictEqual(without.localEcho.kind, 'cannotRun');
  assert.strictEqual(without.localEcho.reason, 'needs the local web server, which the package has on Android only');
  assert.ok(!cylAutomated(without.localEcho) && cylAutomated(without.githubLogin));
  assert.strictEqual(cards.localEcho.kind, 'auto');
  assert.strictEqual(cards.localEcho.url, 'http://127.0.0.1:{port}/web/local/echo.html?auto=1&token={token}');
  assert.strictEqual(cards.localCookie.url, 'http://127.0.0.1:{port}/cookie?token={token}');
  assert.ok(queue.includes('localEcho') && queue.includes('dnsBurst'));
  // [EN] The page needs routes the built-in server has not: it would report a pass without running a case. [CN] 该页面需要内置服务没有的路由：否则一个用例都不运行也会报告通过。
  assert.strictEqual(cards.localSelfCheck.kind, 'cannotRun');
  for (const route of ['/beacon', '/form', '/r302', '/setc']) assert.ok(cards.localSelfCheck.reason.includes(route), route);
  assert.ok(!queue.includes('localSelfCheck'));
  // Chinese title and the first sentence of the situation
  assert.ok(cylBuildCards(data, 'cn').find((card) => card.id === 'localDnsMapped').title.startsWith('G.'));
  assert.strictEqual(cards.dnsBaseline.summary, 'Nothing is changed.');
  assert.strictEqual(cylBuildCards(data, 'cn').find((card) => card.id === 'dnsBaseline').summary, '什么都不改。');
  assert.strictEqual(cylFirstSentence('Hello world. And more.'), 'Hello world.');
  assert.strictEqual(cylFirstSentence('No full stop'), 'No full stop');
  assert.strictEqual(cylFirstSentence('lower case. x'), 'Lower case.');
});

test('manual checklist, mapping field, real IP refusal', () => {
  assert.deepStrictEqual(cylChecklist(cards.dnsInvalidSystemDns).map((part) => part.title), ['Do', 'You should see']);
  assert.ok(cylChecklist(cards.dnsInvalidSystemDns).every((part) => part.lines.length > 0));
  assert.deepStrictEqual(cylSentences('One. Two! 三。四'), ['One.', 'Two!', '三。', '四']);
  assert.strictEqual(cards.dnsCorrectIp.mapping, 'github.com=<real IP>');
  assert.strictEqual(cards.dnsIpInUrl.mapping, '<real IP>');
  assert.strictEqual(cards.dnsPollutedLoopback.mapping, 'github.com=127.0.0.1');
  assert.strictEqual(cards.dnsBaseline.mapping, '');
  assert.strictEqual(cylFieldLabel(cards.dnsCorrectIp), 'Host mapping (host=ip)');
  assert.strictEqual(cylFieldLabel(cards.dnsIpInUrl), 'IP for the URL');
  assert.strictEqual(cylBlocker(cards.dnsCorrectIp, 'github.com=<real IP>'), 'Type the real IP in the field first (replace <real IP>)');
  assert.strictEqual(cylBlocker(cards.dnsCorrectIp, 'github.com=140.82.112.3'), null);
  assert.strictEqual(cylBlocker(cards.dnsBaseline, ''), null);
  assert.strictEqual(cylResolveUrl(cards.dnsIpInUrl.url, ' 140.82.112.3 '), 'https://140.82.112.3/login');
  assert.strictEqual(cylResolveUrl('https://github.com/login', ''), 'https://github.com/login');
});

test('checks: operators, the load row, timing, switches that are not served', () => {
  assert.ok(cylMatches({ op: 'equals', value: true }, true));
  assert.ok(cylMatches({ op: 'equals', value: 88 }, 88));
  assert.ok(cylMatches({ op: 'contains', value: 'git' }, 'github'));
  assert.ok(cylMatches({ op: 'greaterThan', value: 20 }, 88));
  assert.ok(!cylMatches({ op: 'greaterThan', value: 20 }, null));
  assert.ok(cylMatches({ op: 'containsAll', value: ['a', 'b'] }, ['b', 'a', 'c']));
  assert.ok(cylMatches({ op: 'containsAll', value: ['a', 'b'] }, 'a, b'));
  assert.ok(!cylMatches({ op: 'nothing', value: 1 }, 1));
  // a run that could not finish keeps the load error on the first row
  const failed = cylFailedRun(cards.githubLogin, 'did not finish loading in 30 s');
  assert.strictEqual(failed.rows[0].value, 'did not finish loading in 30 s');
  assert.strictEqual(failed.rows.length, 1 + cards.githubLogin.probes.length);
  assert.ok(failed.rows.slice(1).every((r) => !r.ok && r.value === 'page did not load'));
  assert.ok(cylPassed(cylFailedRun(cards.dnsPollutedLoopback, 'x')));
  assert.strictEqual(cylSettleMs(cards.githubLogin), 1000);
  assert.strictEqual(cylSettleMs(cards.dnsBaseline), 300);
  const titles = { ajaxHook: 'Ajax hook', hostMapping: 'Host mapping' };
  const states = { ajaxHook: { enabled: true, reason: '' }, hostMapping: { enabled: false, reason: 'TODO: no call' } };
  assert.strictEqual(cylCompareBlocker(cards.githubLogin, titles, states), null);
  assert.strictEqual(cylCompareBlocker(cards.dnsPollutedLoopback, titles, states), 'Host mapping: TODO: no call');
  assert.strictEqual(cylCompareBlocker(cards.dnsBaseline, titles, states), null);
  assert.deepStrictEqual(cylUnavailableSwitches(cards.githubLogin, states), ['cookieSetHook', 'cookieGetHook', 'hostMapping']);
});

// [EN] Review of #54 (load-end filter): which page end ends the wait. [CN] #54 评审（加载结束过滤）：哪个页面的结束会结束等待。
test('the end of a page ends the wait only for a load of the same origin', () => {
  // waiting for about:blank: only its own end counts, a late end of a real page does not
  assert.ok(cylEndBelongsToLoad('about:blank', 'about:blank'));
  assert.ok(!cylEndBelongsToLoad('https://github.com/login', 'about:blank'));
  assert.ok(!cylEndBelongsToLoad(null, 'about:blank'));
  // waiting for a page: the late end of about:blank and of another origin do not count
  assert.ok(cylEndBelongsToLoad('https://github.com/login?x=1', 'https://github.com/login'));
  assert.ok(cylEndBelongsToLoad('https://github.com/session', 'https://github.com/login'), 'a redirect inside the origin is the same load');
  assert.ok(!cylEndBelongsToLoad('about:blank', 'https://github.com/login'));
  assert.ok(!cylEndBelongsToLoad('https://example.com/', 'https://github.com/login'));
  assert.ok(!cylEndBelongsToLoad(undefined, 'https://github.com/login'));
  // the known limit: a late end of an earlier page of the SAME origin looks the same, so the panel loads about:blank first
  assert.ok(cylEndBelongsToLoad('https://github.com/earlier', 'https://github.com/login'));
});

// [EN] The case with the IP in the url does not run without an IP: its failed load would count as a pass.
// [CN] URL 中写 IP 的用例没有 IP 时不运行：否则加载失败会被算作通过。
test('only an IP literal goes into the url, IPv6 in one pair of brackets', async () => {
  const L = await import('../cylPanelV2Logic.ts');
  for (const bad of ['', ' ', 'abc', '1.2.3', '1.2.3.256', '<real IP>', ':::', '192.0.2.4:80', '1::2::3', '12345::', '1:2:3:4:5:6:7', '2001:db8:3:4:5:6:7:8:9', '[::1]']) {
    assert.equal(L.cylIsIpLiteral(bad), false, bad);
  }
  // eslint-disable-next-line sonarjs/no-hardcoded-ip -- [EN] the address form is the case under test. [CN] 该地址写法就是被测用例。
  for (const good of ['192.0.2.4', '255.255.255.255', '::', '::1', '2001:db8::1', '2001:db8:3:4:5:6:7:8', '::ffff:192.0.2.4']) {
    assert.equal(L.cylIsIpLiteral(good), true, good);
  }
  const url = 'https://<real IP>/login';
  for (const bad of ['', ' ', 'abc', '[]', '[192.0.2.4]', '<real IP>']) assert.equal(L.cylRefusesUrlIp(url, bad), true, bad);
  for (const good of [' 192.0.2.4 ', '2001:db8::1', '[2001:db8::1]']) assert.equal(L.cylRefusesUrlIp(url, good), false, good);
  assert.equal(L.cylRefusesUrlIp('https://a.example/', ''), false);
  assert.equal(L.cylUrlWithIp(url, ' 192.0.2.4 '), 'https://192.0.2.4/login');
  assert.equal(L.cylUrlWithIp(url, '2001:db8::1'), 'https://[2001:db8::1]/login');
  assert.equal(L.cylUrlWithIp(url, '[2001:db8::1]'), 'https://[2001:db8::1]/login');
  const card = { url, mapping: '<real IP>', hasMapping: true };
  for (const bad of ['', ' ', 'abc']) assert.notEqual(L.cylBlocker(card, bad), null, bad);
  assert.equal(L.cylBlocker(card, '192.0.2.4'), null);
  assert.equal(L.cylResolveUrl(url, '2001:db8::1'), 'https://[2001:db8::1]/login');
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

test('a card with a mapping of its own is refused without one for each of its hosts', async () => {
  const L = await import('../cylPanelV2Logic.ts');
  for (const [hosts, typed, message] of cylMappingTable) {
    const card = { url: 'https://github.com/', switches: ['hostMapping'], hasMapping: true, mapping: hosts.split(',').map((host) => host + '=192.0.2.1').join(',') };
    assert.equal(L.cylBlocker(card, typed), message, typed);
    // [EN] The half of Compare with the mapping off needs none. [CN] Compare 中关闭映射的一半不需要映射。
    assert.equal(L.cylBlocker(card, typed, 'hostMapping'), null, typed);
  }
  assert.equal(L.cylBlocker({ url: 'https://github.com/', switches: [], hasMapping: true, mapping: 'github.com=192.0.2.1' }, ''), null);
});

test('an expected failure with another text does not pass', () => {
  const passed = (error, wanted) => cylRun(true, false, error, [], false, wanted).rows[0].ok;
  assert.equal(passed('HTTP 503', 'HTTP 503'), true);
  assert.equal(passed('net::ERR_CONNECTION_REFUSED', 'HTTP 503'), false);
  assert.equal(passed(null, 'HTTP 503'), false);
  assert.equal(passed('anything', null), true);
});

test('an IP part with a leading zero is refused', async () => {
  for (const text of ['08.8.8.8', '01.2.3.4', '010.0.0.1', '::1.2.3.04']) assert.equal((await import('../cylPanelV2Logic.ts')).cylIsIpLiteral(text), false, text);
  // eslint-disable-next-line sonarjs/no-hardcoded-ip -- [EN] the address form is the case under test. [CN] 该地址写法就是被测用例。
  for (const text of ['0.0.0.0', '10.0.0.1', '::192.0.2.4', '2001:0db8::1']) assert.equal((await import('../cylPanelV2Logic.ts')).cylIsIpLiteral(text), true, text);
});

test('a failure with another text is not called a load', async () => {
  const { cylSingle } = await import('../cylPanelV2Logic.ts');
  const run = cylRun(true, false, 'net::ERR_CONNECTION_REFUSED', [], false, 'HTTP 503');
  assert.equal(cylSingle(run, true).summary, 'Page did not load, but not with the error this scenario expects');
});
