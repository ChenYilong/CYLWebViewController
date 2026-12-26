// [EN] The pure logic of the Showcase group (docs/Example-Showcase.md). Run (in example/): node --test --experimental-strip-types src/__tests__/cylShowcaseLogic.test.mjs
// [CN] 展示（Showcase）组的纯逻辑。运行（在 example/ 中）：node --test --experimental-strip-types src/__tests__/cylShowcaseLogic.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import * as logic from '../cylShowcaseLogic.ts';

const catalog = JSON.parse(readFileSync(new URL('../../../../../Example-Shared/catalog/cyl_webview_scenarios.json', import.meta.url), 'utf8'));
const demos = logic.cylShowcaseDemos(catalog, 'en', true);
const demo = (id, list = demos) => list.find((d) => d.id === id);

test('every demo of the file is listed, in file order; one that is not for this platform says so', () => {
  assert.deepEqual(demos.map((d) => d.id), catalog.showcase.demos.map((d) => d.id));
  assert.equal(demo('cleartext').reason, 'for the Android example only');
  assert.deepEqual(demos.filter((d) => d.reason !== '').map((d) => d.id), ['cleartext']);
});

test('without the Android core, local demos and demos with a switch do not run and say why', () => {
  const ios = logic.cylShowcaseDemos(catalog, 'en', false);
  assert.match(demo('bridge', ios).reason, /local web server/);
  assert.match(demo('githubLogin', ios).reason, /Android/);
  assert.equal(demo('redirectCookie', ios).reason, '');
});

test('side by side is shown one after the other: one web view at a time', () => {
  const ajax = demo('ajax');
  assert.deepEqual([ajax.compare, ajax.compareSwitch], ['sequential', 'ajaxHook']);
  assert.equal(logic.cylShowcaseCompareLine(ajax, 'en'), 'Compare: one after the other, with a button that flips the switch and reloads.');
  assert.equal(demo('bridge').compare, 'none');
});

test('a side by side demo shown one after the other has its own words and runs by itself', () => {
  const ajax = demo('ajax');
  assert.ok(ajax.url.endsWith('/web/showcase/ajax.html?token={token}&auto=1'), ajax.url);
  assert.doesNotMatch(ajax.promise + ' ' + ajax.caption, /half/);
  assert.match(ajax.promise, /once/);
  assert.doesNotMatch(demo('bridge').url, /auto=1/);
});

test('the switches, the mapping text, the address kind and the words', () => {
  const dns = demo('dns');
  assert.deepEqual(dns.switchesOn, ['hostMapping']);
  assert.match(dns.mapping, /^api\.cyl\.test=127\.0\.0\.1/);
  assert.equal(dns.isLocal, true);
  assert.equal(demo('githubLogin').isLocal, false);
  assert.equal(logic.cylShowcaseFlipLabel(true, 'en'), 'Turn OFF and reload');
  assert.equal(logic.cylShowcaseStateLine('Ajax hook', false, 'en'), 'Ajax hook: OFF');
  assert.equal(logic.cylShowcaseWhere(dns, 'en'), 'on the phone, no internet needed');
  assert.equal(logic.cylShowcaseStateLine('Ajax hook', true, 'cn'), 'Ajax hook：开启');
});
