// [EN] The origin rules in force, readable from JavaScript: their declaration, the native side and the About page. The call
//      itself needs a device. [CN] JavaScript 可读取当前生效的来源规则：声明、原生侧与 About 页。调用本身需在设备上验证。
//      Run: node --test src/__tests__/CYLWebViewOriginRules.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (path) => readFileSync(new URL('../../' + path, import.meta.url), 'utf8');

test('CYLWebViewHostControl reads the rules of the host config and says so where there is no native side', () => {
  const api = read('src/CYLWebViewHostControlCore.ts');
  assert.match(api, /getAllowedOriginRules: async \(\): Promise<string\[\]> =>/);
  assert.match(api, /throw new Error\('getAllowedOriginRules needs the Android native module'\)/);
  const module = read('android/src/main/java/com/cylwebview/CYLWebViewHostControlModule.kt');
  assert.match(module, /@ReactMethod\s+fun getAllowedOriginRules\(/);
  assert.match(module, /CYLWebViewHost\.config\.allowedOriginRules/);
});

test('the About page of the example shows them', () => {
  const pages = read('example/src/CYLExamplePages.tsx');
  assert.match(pages, /CYLWebViewHostControl\s*\.getAllowedOriginRules\(\)/);
  assert.match(pages, /cylOriginTags\(origins\)/);
  assert.doesNotMatch(pages, /TODO: the origin rules/);
});
