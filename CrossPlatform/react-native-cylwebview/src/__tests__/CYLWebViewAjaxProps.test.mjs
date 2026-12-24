// [EN] The two Ajax hook settings of the component, as the Flutter plugin has them: their declaration and the native side.
//      The behaviour itself needs a device. [CN] 组件的两项 Ajax hook 设置（与 Flutter 插件一致）：声明与原生侧。行为本身需在设备上验证。
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (path) => readFileSync(new URL('../../' + path, import.meta.url), 'utf8');
const native = 'android/src/main/java/com/cylwebview/';

test('the component declares ajaxSameSiteHosts and ajaxMaxResponseBytes', () => {
  for (const file of ['src/CylwebviewViewNativeComponent.ts', 'src/CYLWebView.android.tsx']) {
    const text = read(file);
    assert.match(text, /ajaxSameSiteHosts\?: ReadonlyArray<string>;/, file);
  }
  // [EN] A Double: the value may be larger than an Int32. [CN] 使用 Double：数值可能超出 Int32。
  assert.match(read('src/CylwebviewViewNativeComponent.ts'), /ajaxMaxResponseBytes\?: CodegenTypes\.WithDefault<CodegenTypes\.Double, 0>;/);
  assert.match(read('src/CYLWebView.android.tsx'), /ajaxMaxResponseBytes\?: number;/);
});

test('the view manager passes both settings to the engine, with the defaults of the core', () => {
  const manager = read(native + 'CylwebviewViewManager.kt');
  assert.match(manager, /@ReactProp\(name = "ajaxSameSiteHosts"\)/);
  assert.match(manager, /@ReactProp\(name = "ajaxMaxResponseBytes", defaultDouble = 0\.0\)/);
  const view = read(native + 'CylwebviewView.kt');
  assert.match(view, /private var ajaxSameSiteHosts = emptySet<String>\(\)/);
  assert.match(view, /private var ajaxMaxResponseBytes = 0L/);
  assert.match(view, /engine\.ajaxSameSiteHosts = /);
  assert.match(view, /engine\.ajaxMaxResponseBytes = /);
});
