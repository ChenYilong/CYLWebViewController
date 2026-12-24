// [EN] The page rules of the Ajax hook: their declaration and the native side. The behaviour needs a device.
// [CN] Ajax hook 的页面规则：声明与原生侧。行为需在设备上验证。 Run: node --test src/__tests__/CYLWebViewPageRules.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (path) => readFileSync(new URL('../../' + path, import.meta.url), 'utf8');

test('CYLWebViewHostControl sets the page rules of the core', () => {
  const api = read('src/CYLWebViewHostControlCore.ts');
  const module = read('android/src/main/java/com/cylwebview/CYLWebViewHostControlModule.kt');
  for (const name of ['setAjaxHookIncludedPageRules', 'setAjaxHookExcludedPageRules']) {
    assert.match(api, new RegExp(`${name}: async \\(rules: string\\[\\]\\): Promise<void> =>`), name);
    assert.match(api, new RegExp(`native\\?\\.${name}\\?\\.\\(rules\\)`), name);
    assert.match(module, new RegExp(`@ReactMethod\\s+fun ${name}\\(`), name);
  }
  assert.match(module, /CYLJSBridgeConfig\.ajaxHookIncludedPageRules = /);
  assert.match(module, /CYLJSBridgeConfig\.ajaxHookExcludedPageRules = /);
});
