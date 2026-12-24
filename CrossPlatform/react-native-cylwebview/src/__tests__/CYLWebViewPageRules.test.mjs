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
  }
  // [EN] Each name with its own body: swapping the two setters, or one that drops every rule, fails. [CN] 名称与其函数体一起匹配：两个 setter 互换或丢掉全部规则即失败。
  for (const [name, property] of [['setAjaxHookIncludedPageRules', 'ajaxHookIncludedPageRules'], ['setAjaxHookExcludedPageRules', 'ajaxHookExcludedPageRules']]) {
    assert.match(module, new RegExp(`@ReactMethod\\s+fun ${name}\\(rules: ReadableArray, promise: Promise\\) = onMain\\(promise\\) \\{\\s*CYLJSBridgeConfig\\.${property} = strings\\(rules\\)`), name);
  }
  assert.match(module, /private fun strings\(array: ReadableArray\): Set<String> =\s*\(0 until array\.size\(\)\)\.mapNotNull \{ if \(array\.getType\(it\) == ReadableType\.String\) array\.getString\(it\) else null \}\.toSet\(\)/);
});
