// [EN] The commands goBack, reload and stopLoading of the component: their declaration and the native side. The behaviour
//      itself needs a device. [CN] 组件的 goBack、reload、stopLoading 命令：声明与原生侧。行为本身需在设备上验证。
//      Run: node --test src/__tests__/CYLWebViewLoadCommands.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';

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
    // [EN] The name and its own body: swapping two commands fails. [CN] 名称与其函数体一起匹配：两个命令互换即失败。
    assert.match(view, new RegExp(`${name}: \\(\\) => \\{\\s*if \\(nativeRef\\.current\\) \\{\\s*Commands\\.${name}\\(nativeRef\\.current\\);`), name);
  }
});

test('the view manager sends each command to the container of the core', () => {
  const manager = read(native + 'CylwebviewViewManager.kt');
  const view = read(native + 'CylwebviewView.kt');
  for (const name of commands) {
    assert.match(manager, new RegExp(`override fun ${name}\\(view: CylwebviewView\\?\\) \\{\\s*view\\?\\.${name}\\(\\)`), name);
    assert.match(view, new RegExp(`fun ${name}\\(\\) \\{\\s*container\\.${name}\\(\\)`), name);
  }
});

// [EN] JavaScript is told whether there is a page to go back to, so hardware Back can use goBack(). [CN] JavaScript 得知能否后退，硬件返回键才能使用 goBack()。
test('the history is reported in every layer and the example uses it for Back', () => {
  assert.match(read('src/CylwebviewViewNativeComponent.ts'), /onHistoryChange\?: CodegenTypes\.DirectEventHandler<HistoryChangeEvent>;/);
  assert.match(read('src/CYLWebView.android.tsx'), /onHistoryChange=\{/);
  assert.match(read(native + 'CylwebviewViewManager.kt'), /"topHistoryChange" to mapOf\("registrationName" to "onHistoryChange"\)/);
  assert.match(read(native + 'CylwebviewView.kt'), /override fun onHistoryChanged\(canGoBack: Boolean, canGoForward: Boolean\) \{[^}]*HistoryChangeEvent\(/);
  assert.match(read('example/src/App.tsx'), /canGoBack[\s\S]{0,120}browser\.current\?\.goBack\(\)/);
  assert.match(read('example/src/CYLExamplePages.tsx'), /onHistoryChange=\{/);
});

// [EN] A test file that no script names never runs. [CN] 没有任何脚本列出的测试文件永远不会运行。
test('every test file is in a test script', () => {
  for (const [folder, manifest] of [['src/__tests__', 'package.json'], ['example/src/__tests__', 'example/package.json']]) {
    const script = JSON.parse(read(manifest)).scripts.test;
    for (const file of readdirSync(new URL('../../' + folder, import.meta.url))) {
      assert.ok(script.includes(file), `${file} is not in the test script of ${manifest}`);
    }
  }
});
