// [EN] node --test --experimental-strip-types entry/test/CYLExampleShowcaseLogic.test.mjs [CN] 同左。
// [EN] The expected words are those of the Android Showcase (CYLExampleShowcaseModel.kt). [CN] 期望的文字与 Android 的展示（CYLExampleShowcaseModel.kt）相同。
import test from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import '../../cylwebview/test/cyl-ts-import.mjs';

const S = await import('../src/main/ets/example/CYLExampleShowcaseLogic.ts');
const H = await import('../src/main/ets/example/CYLLocalHttp.ts');
const R = await import('../src/main/ets/example/CYLExampleLocalRoutes.ts');
const shared = new URL('../../../../Example-Shared/', import.meta.url);
const root = JSON.parse(readFileSync(new URL('catalog/cyl_webview_scenarios.json', shared), 'utf8'));
const demos = S.cylShowcaseParse(root);
const byId = (id) => demos.find((d) => d.id === id);

test('the demos of HarmonyOS, in file order; cleartext is Android only', () => {
  assert.deepEqual(demos.map((d) => d.id), ['dns', 'ajax', 'bridge', 'cookies', 'sso', 'network', 'githubLogin', 'redirectCookie']);
});

test('switches, mapping and how ON and OFF are compared', () => {
  assert.deepEqual(byId('dns').switchIds, ['hostMapping']);
  assert.deepEqual(byId('dns').switchesOn, ['hostMapping']);
  assert.equal(byId('dns').mapping, 'api.cyl.test=127.0.0.1');
  assert.equal(S.cylShowcaseIsSequential(byId('dns')), true);
  assert.equal(S.cylShowcaseIsSideBySide(byId('ajax')), true);
  assert.equal(S.cylShowcaseIsSequential(byId('ajax')), false);
  assert.equal(byId('githubLogin').compareSwitch, 'ajaxHook');
  assert.equal(S.cylShowcaseIsSequential(byId('bridge')), false);
  assert.deepEqual(byId('bridge').switchIds, []);
});

test('the address of a local demo gets this run’s port and token; a real site is unchanged', () => {
  for (const demo of demos) {
    const url = S.cylShowcaseAddress(demo, (text) => R.cylResolveLocalAddress(text, 8123, 'abc'));
    assert.ok(!url.includes('{'), demo.id);
    if (demo.isLocal) {
      assert.ok(url.startsWith('http://127.0.0.1:8123/web/showcase/') && url.includes('token=abc'), url);
      const file = url.substring(url.indexOf('/web/') + 5, url.indexOf('?'));
      assert.ok(existsSync(new URL('web/' + file, shared)), file);
    } else {
      assert.ok(url.startsWith('https://'), url);
    }
  }
  assert.equal(S.cylShowcaseHalfUrl('http://h/a.html?token=t'), 'http://h/a.html?token=t&compact=1&auto=1');
  assert.equal(S.cylShowcaseHalfUrl('http://h/a.html'), 'http://h/a.html?compact=1&auto=1');
});

test('opening a demo turns its switches on and every other one off; the flip button changes the compared one only', () => {
  assert.deepEqual(S.cylShowcaseSwitchesFor(byId('dns'), true), ['hostMapping']);
  assert.deepEqual(S.cylShowcaseSwitchesFor(byId('dns'), false), []);
  assert.deepEqual(S.cylShowcaseSwitchesFor(byId('githubLogin'), true), ['ajaxHook']);
  assert.deepEqual(S.cylShowcaseSwitchesFor(byId('bridge'), true), []);
});

test('the words of the cards and the banner, as Android', () => {
  assert.equal(S.cylShowcaseCompareLine(byId('ajax'), 'en-US'), 'Compare: side by side, ON above and OFF below, at the same time.');
  assert.equal(S.cylShowcaseCompareLine(byId('dns'), 'en-US'), 'Compare: one after the other, with a button that flips the switch and reloads.');
  assert.equal(S.cylShowcaseCompareLine(byId('bridge'), 'zh-Hans'), '对比：这里没有，页面自己显示结果。');
  assert.equal(S.cylShowcaseFlipLabel(true, 'en-US'), 'Turn OFF and reload');
  assert.equal(S.cylShowcaseFlipLabel(false, 'zh-CN'), '开启并刷新');
  assert.equal(S.cylShowcaseStateLine('Ajax hook', true, 'en-US'), 'Ajax hook: ON');
  assert.equal(S.cylShowcaseStateLine('Ajax hook', false, 'zh'), 'Ajax hook：关闭');
  assert.deepEqual(S.cylShowcaseHalfTitles('Ajax hook'), ['Ajax hook ON', 'Ajax hook OFF']);
});

test('the server answers every route the pages use', () => {
  const router = new H.CYLLocalRouter();
  R.cylRegisterExampleRoutes(router, (host) => 'http://' + host + ':1');
  for (const path of ['/echo', '/cookie', '/dns', '/slow', '/status/503', '/sso/start', '/sso/hop', '/sso/final']) {
    const parser = new H.CYLRequestParser();
    assert.equal(parser.feed(new TextEncoder().encode('GET ' + path + ' HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n')), H.CYL_PARSE_DONE);
    const status = router.handle(parser.request).status;
    assert.notEqual(status, 404, path);
  }
});

test('/echo says who sent the request: a web view adds its own headers, the app’s connection does not', () => {
  const sentBy = (header) => {
    const parser = new H.CYLRequestParser();
    parser.feed(new TextEncoder().encode('GET /echo HTTP/1.1\r\nHost: h\r\n' + header + '\r\n'));
    return JSON.parse(R.cylEchoBody(parser.request)).sentBy;
  };
  assert.equal(sentBy(''), 'app');
  assert.equal(sentBy('X-Requested-With: com.example\r\n'), 'web view');
  assert.equal(sentBy('Sec-Fetch-Mode: cors\r\n'), 'web view');
});

test('the build copies the showcase pages into rawfile, and git ignores the copies', () => {
  const module = new URL('../../', import.meta.url);
  assert.match(readFileSync(new URL('entry/hvigorfile.ts', module), 'utf8'), /'web\/showcase\/'/);
  assert.match(readFileSync(new URL('.gitignore', module), 'utf8'), /^\/entry\/src\/main\/resources\/rawfile\/web\/showcase\r?$/m);
});
