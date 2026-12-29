// [EN] node --test --experimental-strip-types entry/test/CYLExampleShowcaseLogic.test.mjs [CN] 同左。
// [EN] The expected words are those of the Android Showcase (CYLExampleShowcaseModel.kt). [CN] 期望的文字与 Android 的展示（CYLExampleShowcaseModel.kt）相同。
import test from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import * as path from 'node:path';
import { join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';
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
  // eslint-disable-next-line sonarjs/no-clear-text-protocols -- [EN] a test input URL, never requested. [CN] 测试输入的网址，不会发起请求。
  assert.equal(S.cylShowcaseHalfUrl('http://h/a.html?token=t'), 'http://h/a.html?token=t&compact=1&auto=1');
  // eslint-disable-next-line sonarjs/no-clear-text-protocols -- [EN] a test input URL, never requested. [CN] 测试输入的网址，不会发起请求。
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
  // eslint-disable-next-line sonarjs/no-clear-text-protocols -- [EN] the local example server speaks plain HTTP. [CN] 本地示例服务器使用明文 HTTP。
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

// [EN] Runs the copy step of entry/hvigorfile.ts with a stand-in for `fs`, and gives the files it copies. [CN] 用 `fs` 的替身执行 entry/hvigorfile.ts 的拷贝步骤，返回它拷贝的文件。
function copiedIntoRawfile() {
  const module = fileURLToPath(new URL('../../', import.meta.url));
  const code = readFileSync(join(module, 'entry/hvigorfile.ts'), 'utf8')
    .replace(/^import .*$/gm, '').replace(/export default[\s\S]*$/, '').replace(/: string\)/g, ')');
  const copied = [];
  const fs = {
    existsSync: () => true, mkdirSync: () => {}, readdirSync,
    copyFileSync: (from, to) => { assert.ok(existsSync(from), from); copied.push(relative(join(module, 'entry/src/main/resources/rawfile'), to).replaceAll('\\', '/')); },
  };
  // eslint-disable-next-line sonarjs/code-eval -- [EN] the test runs the repository's own script. [CN] 测试执行本仓库自己的脚本。
  new Function('fs', 'path', '__dirname', 'process', code)(fs, path, join(module, 'entry'), process);
  return copied;
}

test('every /web/ page a card or a demo loads is copied into rawfile, and git ignores the copies', () => {
  const copied = copiedIntoRawfile();
  const addresses = [...['scenarios', 'localServerScenarios', 'dnsPollutionCases'].flatMap((list) => root[list] ?? []), ...demos]
    .map((item) => String(item.url ?? item.path ?? ''));
  const pages = new Set(addresses.map((address) => /\/(web\/[^?#]+)/.exec(address)?.[1]).filter(Boolean));
  assert.ok(pages.has('web/dns/burst.html'), [...pages].join());
  for (const page of pages) assert.ok(copied.includes(page), `${page} is not copied`);
  const ignored = readFileSync(new URL('../../.gitignore', import.meta.url), 'utf8').split(/\r?\n/).map((line) => line.replace('/entry/src/main/resources/rawfile/', ''));
  for (const file of copied) assert.ok(ignored.some((folder) => folder !== '' && file.startsWith(folder + '/')), `${file} is not ignored`);
});

const source = (name) => readFileSync(new URL('../src/main/ets/' + name, import.meta.url), 'utf8').replace(/\r\n/g, '\n');
const body = (text, head) => {
  const from = text.indexOf(head);
  assert.ok(from >= 0, head);
  return text.slice(from, text.indexOf('\n  }\n', from));
};

// [EN] The ArkUI files do not run under node: these read their source. [CN] ArkUI 文件无法在 node 下运行：以下用例读取源码。
test('a demo opens with the page rules that hook every page', () => {
  const prepare = body(source('example/CYLExamplePages.ets'), 'private async prepareShowcase(');
  assert.match(prepare, /ajaxHookIncludedPageRules = \['\*'\]/);
  assert.match(prepare, /ajaxHookExcludedPageRules = \[\]/);
  assert.match(prepare, /this\.pageRuleMessage = ''/);
  assert.ok(prepare.indexOf('this.showPageRuleTags()') < prepare.indexOf('cylRunHostMapping'));
});

test('the browser comes back only after the old one is gone, with a lifecycle of its own', () => {
  const pages = source('example/CYLExamplePages.ets');
  const remake = body(pages, 'private remakeBrowser(');
  assert.match(remake, /this\.pageLifecycle = cylWebViewPageLifecycle\(\);[\s\S]*this\.browserVisible = true;[\s\S]*\}, 100\);/);
  assert.match(remake, /clearTimeout\(/);
  assert.match(pages, /@State private showcaseStartUrl: string/);
});

test('Back closes the side by side demo', () => {
  const back = new S.CYLExampleBack();
  assert.equal(back.close(), false);
  let open = true;
  back.handler = () => { const was = open; open = false; return was; };
  assert.equal(back.close(), true);
  assert.equal(back.close(), false);
  const index = source('pages/Index.ets');
  const onBack = body(index, 'onBackPress(): boolean {');
  assert.match(onBack, /pageIdentifier === 'browser' && this\.browserBack\.close\(\)/);
  assert.ok(onBack.indexOf('closeSearch') < onBack.indexOf('browserBack.close') && onBack.indexOf('browserBack.close') < onBack.indexOf('accessBackward'));
  assert.match(index, /CYLExampleBrowserPage\(\{[^}]*back: this\.browserBack/);
  assert.match(source('example/CYLExamplePages.ets'), /this\.back\.handler = /);
});

// [EN] A demo's switches do not stay for later card runs. [CN] 示例的开关不会留给之后运行的卡片。
test('the switches from before the first demo are given back once', () => {
  const demo = new S.CYLDemoSwitches();
  assert.equal(demo.take(), null);
  demo.remember({ hook: false, pool: false, mapping: true });
  demo.remember({ hook: true, pool: true, mapping: false });
  assert.deepEqual(demo.take(), { hook: false, pool: false, mapping: true });
  assert.equal(demo.take(), null);
  demo.remember({ hook: true, pool: false, mapping: false });
  demo.forget();
  assert.equal(demo.take(), null);
});

test('the page puts them back when the banner closes, and a changed tag closes the banner', () => {
  const page = source('example/CYLExamplePages.ets');
  assert.match(body(page, 'onHide: (): void => {'), /this\.endShowcase\(\)/);
  assert.match(body(page, 'private runOne(c: CYLCase): Promise<void> {'), /this\.endShowcase\(\)/);
  const apply = body(page, 'private applySwitches(selected: string[]): void {');
  assert.ok(apply.indexOf('this.closeShowcase()') >= 0 && apply.indexOf('this.closeShowcase()') < apply.indexOf('this.applyPoolAndMapping('));
  assert.match(apply, /this\.demoSwitches\.forget\(\)/);
  assert.match(body(page, 'private async startAndLoad('), /await this\.browserReady/);
  assert.match(body(page, 'private async prepareShowcase('), /this\.demoSwitches\.remember\(/);
});

// [EN] The demo's end can make the browser again: a page is opened once it is there. [CN] 示例结束可能重新创建浏览器：待其就绪后再打开页面。
test('Open the page waits for the browser and the mapping', () => {
  const page = source('example/CYLExamplePages.ets');
  assert.match(body(page, "Button('Open the page')"), /this\.endShowcase\(\);\s*this\.showsPanel = false;\s*this\.openCase\(c\);/);
  const open = body(page, 'private async openCase(c: CYLCase): Promise<void> {');
  assert.ok(open.indexOf('await this.browserReady') >= 0 && open.indexOf('await this.mappingReady') > open.indexOf('await this.browserReady'));
  assert.ok(open.indexOf('this.controller.loadUrl(') > open.indexOf('await this.mappingReady'));
});
