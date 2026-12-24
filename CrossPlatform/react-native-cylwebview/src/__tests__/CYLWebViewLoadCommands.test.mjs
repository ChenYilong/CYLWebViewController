// [EN] The commands goBack, reload and stopLoading of the component: their declaration and the native side. The behaviour
//      itself needs a device. [CN] 组件的 goBack、reload、stopLoading 命令：声明与原生侧。行为本身需在设备上验证。
//      Run: node --test src/__tests__/CYLWebViewLoadCommands.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (path) => readFileSync(new URL('../../' + path, import.meta.url), 'utf8');
const native = 'android/src/main/java/com/cylwebview/';
const commands = ['goBack', 'reload', 'stopLoading'];

test('the component declares the three commands and offers them on its ref', () => {
  const component = read('src/CylwebviewViewNativeComponent.ts');
  const view = read('src/CYLWebView.android.tsx');
  for (const name of commands) {
    assert.match(component, new RegExp(`${name}: \\(viewRef: React\\.ElementRef<ComponentType>\\) => void;`), name);
    assert.match(component, new RegExp(`supportedCommands: \\[[^\\]]*'${name}'`), name);
    assert.match(view, new RegExp(`${name}: \\(\\) => void;`), name);
    assert.match(view, new RegExp(`Commands\\.${name}\\(nativeRef\\.current\\)`), name);
  }
});

test('the view manager sends each command to the container of the core', () => {
  const manager = read(native + 'CylwebviewViewManager.kt');
  const view = read(native + 'CylwebviewView.kt');
  for (const name of commands) {
    assert.match(manager, new RegExp(`override fun ${name}\\(view: CylwebviewView\\?\\)`), name);
    assert.match(view, new RegExp(`container\\.${name}\\(\\)`), name);
  }
});
