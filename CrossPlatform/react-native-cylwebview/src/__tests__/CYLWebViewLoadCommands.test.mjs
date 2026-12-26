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
  assert.match(read('src/CYLWebView.android.tsx'),
    /onHistoryChange=\{\s*onHistoryChange\s*\? \(event\) => onHistoryChange\(\{ canGoBack: event\.nativeEvent\.canGoBack, canGoForward: event\.nativeEvent\.canGoForward \}\)\s*: undefined\s*\}/);
  assert.match(read(native + 'CylwebviewViewManager.kt'), /"topHistoryChange" to mapOf\("registrationName" to "onHistoryChange"\)/);
  const view = read(native + 'CylwebviewView.kt');
  assert.match(view, /override fun onHistoryChanged\(canGoBack: Boolean, canGoForward: Boolean\) \{\s*dispatch\(HistoryChangeEvent\(surfaceId\(\), id, canGoBack = canGoBack, canGoForward = canGoForward\)\)/);
  assert.match(view, /getEventName\(\) = "topHistoryChange"\s*override fun getEventData\(\): WritableMap = Arguments\.createMap\(\)\.apply \{\s*putBoolean\("canGoBack", canGoBack\)\s*putBoolean\("canGoForward", canGoForward\)/);
  assert.match(read('example/src/CYLExamplePages.tsx'), /onHistoryChange=\{\(history\) => onHistoryChange\(history\.canGoBack\)\}/);
  const app = read('example/src/App.tsx');
  assert.match(app, /onHistoryChange=\{setCanGoBack\}/);
  assert.match(app, /&& canGoBack\) \{\s*browser\.current\?\.goBack\(\);\s*return true;/);
});

// [EN] After a lost render process no history event comes by itself, and an HTML page must not be given again without end.
// [CN] 渲染进程丢失后不会自行上报历史，且 HTML 页面不能无休止地重新给出。
test('a lost render process reports the history, and a repeated loss of an HTML page shows the error page', () => {
  const container = read('../../Example-Android/cylwebview/src/main/kotlin/com/cyl/webview/CYLWebViewContainer.kt');
  assert.match(container, /renderProcessLostAgain = again[\s\S]{0,400}onWebViewCreated\(webView\)\s*(?:\/\/[^\n]*\s*)*updateBackForwardButtons\(\)\s*showPageAfterRenderProcessLoss/);
  const view = read(native + 'CylwebviewView.kt');
  // [EN] One method decides what a loss shows, so a failure is reported once. [CN] 由一个方法决定丢失后显示什么，失败只上报一次。
  assert.match(container, /updateBackForwardButtons\(\)\s*showPageAfterRenderProcessLoss\(address, again\)\s*\}/);
  assert.match(container, /protected open fun showPageAfterRenderProcessLoss\(address: String\?, again: Boolean\)/);
  assert.doesNotMatch(view, /override fun onWebViewRenderProcessGone/);
  assert.match(view, /override fun showPageAfterRenderProcessLoss\(address: String\?, again: Boolean\) \{\s*(?:\/\/[^\n]*\s*)*if \(!givenHtml\.isShown\) return super\.showPageAfterRenderProcessLoss\(address, again\)/);
  // [EN] A later failure of another kind resets it: Retry must not give old HTML. [CN] 之后其他类型的失败会重置它：“重试”不得给出旧的 HTML。
  assert.match(view, /override fun onPageLoadFailed\(url: String\?, description: String\?\) \{\s*retryGivesHtml = false\s*/);
  assert.match(view, /onPageLoadFailed\(loadedSource[^\n]*\n\s*retryGivesHtml = true/);
  assert.match(view, /fun loadHtml\(html: String, baseUrl: String\?\) \{[\s\S]{0,200}givenHtml\.given\(baseUrl\)/);
  // [EN] At the same moment the container notes the address a new web view would load, not at first paint. [CN] 与容器记录“新 WebView 要加载的地址”同一时刻，而不是首帧绘制时。
  assert.match(container, /lastCommittedAddress = url\s*if \(url != null\) onHistoryCommitted\(url\)/);
  assert.match(view, /override fun onHistoryCommitted\(url: String\) \{\s*val history = webView\.copyBackForwardList\(\)\s*givenHtml\.committed\(url, lastFailedUrl, history\.currentIndex, history\.size\)/);
  assert.match(view, /override fun onPageStarted\(url: String\?\) \{[\s\S]{0,300}givenHtml\.pageStarted\(url\)/);
  // [EN] A new web view has a new history. [CN] 新的 WebView 有新的历史记录。
  assert.match(view, /override fun onWebViewCreated\(webView: CYLWebView\) \{\s*givenHtml\.newHistory\(\)/);
  assert.match(view, /override fun onRetryLoad\(\) \{\s*if \(!retryGivesHtml\) return super\.onRetryLoad\(\)\s*loadedSource = null\s*loadSourceIfChanged\(\)/);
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

// [EN] The given HTML leaves only for a new navigation: the view tells the core's record about each. [CN] 给出的 HTML 只因新的导航而离开：视图把每次新导航告知核心的记录。
test('the view tells the given HTML about new navigations and ended loads', () => {
  const view = read(native + 'CylwebviewView.kt');
  assert.match(view, /override fun onNewNavigation\(\) \{\s*super\.onNewNavigation\(\)\s*givenHtml\.newNavigation\(\)/);
  assert.match(view, /override fun onPageFinished\(url: String\?\) \{\s*super\.onPageFinished\(url\)\s*givenHtml\.ended\(\)/);
  assert.match(view, /fun loadDirectly\(url: String\) \{\s*onNewNavigation\(\)\s*webView\.loadUrl\(url\)/);
  assert.match(view, /container\.loadDirectly\(CYLSearchURLCompletion\.completedURL\(text\)\)/);
});
