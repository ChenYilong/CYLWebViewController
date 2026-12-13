// [EN] The scheme completion of the address field (CYLWebViewContainer). [CN] 地址栏的协议补全（CYLWebViewContainer）。
import test from 'node:test';
import assert from 'node:assert/strict';
import './cyl-ts-import.mjs';

const { cylAddressForInput, cylHistoryStepAllowed, cylIsTopPageAddress, cylSourceKey } = await import('../src/main/ets/CYLWebViewAddress.ts');

test('a text with a scheme is kept', () => {
  assert.equal(cylAddressForInput('https://example.com/a?b#c'), 'https://example.com/a?b#c');
  assert.equal(cylAddressForInput('http://example.com'), 'http://example.com');
  assert.equal(cylAddressForInput('resource://rawfile/web/index.html'), 'resource://rawfile/web/index.html');
});

test('this machine gets http', () => {
  assert.equal(cylAddressForInput('localhost:8765/index.html'), 'http://localhost:8765/index.html');
  assert.equal(cylAddressForInput('localhost'), 'http://localhost');
  assert.equal(cylAddressForInput('127.0.0.1/x'), 'http://127.0.0.1/x');
});

test('any other text gets https', () => {
  assert.equal(cylAddressForInput('example.org'), 'https://example.org');
  assert.equal(cylAddressForInput('localhost.example.org'), 'https://localhost.example.org');
  assert.equal(cylAddressForInput('example.org:8443/a'), 'https://example.org:8443/a');
});

test('the text is trimmed', () => {
  assert.equal(cylAddressForInput('  example.org \n'), 'https://example.org');
});

// [EN] Web.onRefreshAccessedHistory fires for frames too: only the top page's commit changes the address.
// [CN] Web.onRefreshAccessedHistory 对 frame 也会触发：只有顶层页面的提交才改变地址。
test('a commit of the top page is the address', () => {
  assert.equal(cylIsTopPageAddress('http://localhost:8765/frame.html', 'http://localhost:8765/frame.html'), true);
});

test('a commit of a frame is not the address', () => {
  assert.equal(cylIsTopPageAddress('http://127.0.0.1:8765/probe.html?name=iframe', 'http://localhost:8765/frame.html'), false);
});

test('without the address of the top page the commit is trusted', () => {
  assert.equal(cylIsTopPageAddress('http://localhost:8765/frame.html', undefined), true);
  assert.equal(cylIsTopPageAddress('http://localhost:8765/frame.html', ''), true);
});

// [EN] CYLWebView loads `src` again only when its key changes. [CN] 只有 key 变化时 CYLWebView 才重新加载 `src`。
test('two resource objects for the same file have one key', () => {
  const resource = () => ({ id: -1, type: 30000, params: ['web/index.html'], bundleName: 'b', moduleName: 'entry' });
  assert.equal(cylSourceKey(resource()), cylSourceKey(resource()));
  assert.notEqual(cylSourceKey(resource()), cylSourceKey({ ...resource(), params: ['web/other.html'] }));
});

test('the key of a string is the string', () => {
  assert.equal(cylSourceKey('http://localhost:8765/index.html'), 'http://localhost:8765/index.html');
  assert.notEqual(cylSourceKey('http://localhost:8765/a.html'), cylSourceKey('http://localhost:8765/b.html'));
});

// [EN] The back and forward buttons of the address field (CYLWebViewContainer). [CN] 地址栏的后退与前进按钮（CYLWebViewContainer）。
test('a history button is enabled by the answer of the controller', () => {
  assert.equal(cylHistoryStepAllowed(() => true), true);
  assert.equal(cylHistoryStepAllowed(() => false), false);
});

test('a controller that cannot be asked enables no history button', () => {
  assert.equal(cylHistoryStepAllowed(() => { throw new Error('the controller is not attached'); }), false);
});
