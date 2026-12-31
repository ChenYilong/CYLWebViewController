'use strict';
/*
 * [EN] The Ajax hook variant of the bridge script (shim, CYLJSBridgeAJAXHook.js of the iOS core, CYLJSBridgeAjaxHookTail.js),
 *      as Android injects it with CYLJSBridgeConfig(enableAjaxHook = true), in a fake page: the hook is on after the
 *      script ran, a request of the page goes to the native module "ajax" through window.CYLJSBridgeNative, a
 *      synchronous one through window.prompt, and the answer of native code ends the request.
 * [CN] 在模拟页面中运行桥接脚本的 Ajax hook 版本（垫片、iOS 核心的 CYLJSBridgeAJAXHook.js、CYLJSBridgeAjaxHookTail.js），
 *      即 Android 在 CYLJSBridgeConfig(enableAjaxHook = true) 时注入的内容：脚本执行后 hook 已开启，页面的请求经
 *      window.CYLJSBridgeNative 交给原生 "ajax" 模块，同步请求经 window.prompt，原生的应答结束该请求。
 */
const test = require('node:test');
const assert = require('node:assert');
const path = require('path');
const vm = require('vm');

const root = path.join(__dirname, '..', '..', '..');
const script = require(path.join(root, 'scripts/sync-bridge-js.js')).buildAjaxHookScript();

function page(options = {}) {
  const sent = [];
  const cookies = [];
  function Doc() {}
  Object.defineProperty(Doc.prototype, 'cookie', { configurable: true, get() { return cookies.join('; '); }, set(v) { cookies.push(v); } });
  const document = new Doc();
  Object.assign(document, {
    referrer: '',
    createEvent() { return { initEvent(name) { this.type = name; } }; },
    dispatchEvent() {}, addEventListener() {}, querySelectorAll() { return []; }, getElementsByTagName() { return []; },
    createElement() { return { setAttribute() {}, style: {} }; },
    createDocumentFragment() { return new EventTarget(); },
  });
  // [EN] The page's own XMLHttpRequest: it must stay unused. [CN] 页面自己的 XMLHttpRequest：不应被使用。
  function OriginXhr() { this.timeout = 0; this.responseType = ''; this.withCredentials = false; OriginXhr.count += 1; }
  OriginXhr.count = 0;
  OriginXhr.used = [];
  ['open', 'send', 'setRequestHeader', 'abort', 'overrideMimeType', 'addEventListener', 'removeEventListener', 'dispatchEvent'].forEach((name) => {
    OriginXhr.prototype[name] = function () { OriginXhr.used.push(name); };
  });
  OriginXhr.prototype.getAllResponseHeaders = () => '';
  OriginXhr.prototype.getResponseHeader = () => null;
  ['readyState', 'status'].forEach((name) => Object.defineProperty(OriginXhr.prototype, name, { get() { return 0; }, enumerable: true, configurable: true }));
  ['statusText', 'response', 'responseText'].forEach((name) => Object.defineProperty(OriginXhr.prototype, name, { get() { return ''; }, enumerable: true, configurable: true }));

  const window = {
    document, Document: Doc, HTMLDocument: Doc, console,
    location: { href: 'https://example.com/dir/a.html', origin: 'https://example.com', protocol: 'https:', hostname: 'example.com', port: '' },
    navigator: { userAgent: 'test' },
    addEventListener() {}, postMessage() {},
    setTimeout, clearTimeout, JSON, Promise, Date, Math, Event, EventTarget, ArrayBuffer, Uint8Array, Object, Symbol, String, Number, Array, Error, TypeError,
    XMLHttpRequest: OriginXhr, FormData: function () {}, Blob: function () {}, File: function () {},
    FileReader: function () {}, HTMLFormElement: function () {}, HTMLIFrameElement: function () {},
    Element: function () {}, Node: function () {},
    atob: (text) => Buffer.from(text, 'base64').toString('binary'),
    prompt(key, text) { return window.__prompt ? window.__prompt(key, text) : null; },
    CYLJSBridgeNative: { postMessage(text) { sent.push(JSON.parse(text)); } },
  };
  window.window = window; window.self = window; window.top = window; window.parent = window;
  if (options.frame) window.top = window.parent = {};
  if (options.location) window.location = options.location;
  window.origin = options.origin !== undefined ? options.origin : window.location.origin;
  const fetch = () => 'the page\'s fetch';
  window.fetch = fetch;
  document.location = window.location;
  // eslint-disable-next-line sonarjs/code-eval -- [EN] the test runs the repository's own script. [CN] 测试执行本仓库自己的脚本。
  vm.runInNewContext((options.prefix || '') + script, window, { filename: 'CYLJSBridgeAjaxHook.js' });
  const ajax = () => sent.filter((message) => message.module === 'ajax');
  return { window, sent, ajax, OriginXhr, fetch };
}

const tick = () => new Promise((resolve) => setTimeout(resolve, 5));

test('the Ajax hook is on after the script ran, the cookie hooks are off', () => {
  const p = page();
  assert.ok(p.window.CYLJSBridge, 'window.CYLJSBridge');
  assert.ok(p.window._CYLJSBridgeXHR, 'window._CYLJSBridgeXHR');
  assert.notStrictEqual(p.window.XMLHttpRequest, p.OriginXhr, 'XMLHttpRequest is the hooked class');
  assert.strictEqual(p.window.CYLJSBridgeConfig.cookieSetHook, false);
  assert.strictEqual(p.window.CYLJSBridgeConfig.cookieGetHook, false);
  assert.strictEqual(p.window._CYLJSBridgeAjaxProxy.version, require(path.join(root, 'cyl-ajax-hook/package.json')).version);
});

test('a request goes to the native module "ajax" and its answer ends it', async () => {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  const events = [];
  xhr.open('POST', '/echo');
  xhr.setRequestHeader('Content-Type', 'text/plain');
  xhr.onreadystatechange = () => { if (xhr.readyState === 4) events.push('readystatechange'); };
  ['load', 'error', 'loadend'].forEach((type) => xhr.addEventListener(type, () => events.push(type)));
  xhr.send('a=1');
  await tick();

  const messages = p.ajax();
  assert.deepStrictEqual(messages.map((message) => message.method), ['open', 'setRequestHeader', 'send']);
  const open = messages[0].data;
  assert.strictEqual(open.method, 'POST');
  assert.strictEqual(open.url, '/echo');
  assert.strictEqual(open.href, 'https://example.com/dir/a.html');
  assert.strictEqual(open.async, true);
  assert.strictEqual(open.withCredentials, false);
  assert.deepStrictEqual(messages[1].data, { id: open.id, headerName: 'content-type', headerValue: 'text/plain' });
  assert.deepStrictEqual(messages[2].data, { id: open.id, bodyType: 'String', value: 'a=1', timeout: 0, responseType: '' });
  assert.deepStrictEqual(p.OriginXhr.used, [], 'the page\'s own XMLHttpRequest is not used');

  // [EN] As the Kotlin module answers: a JSON string. [CN] 与 Kotlin 模块的应答方式相同：JSON 字符串。
  p.window._CYLJSBridgeXHR.setProperties(JSON.stringify({ id: open.id, readyState: 4, status: 200, statusText: 'OK', ajaxType: 1, headers: { 'Content-Type': 'text/plain' }, responseText: 'echo' }));
  assert.deepStrictEqual(events, ['readystatechange', 'load', 'loadend']);
  assert.strictEqual(xhr.status, 200);
  assert.strictEqual(xhr.responseText, 'echo');
  assert.strictEqual(xhr.getResponseHeader('content-TYPE'), 'text/plain');
  p.window._CYLJSBridgeXHR.deleteObject(String(open.id));
});

test('a failure of native code reaches the page as its error event', async () => {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  const events = [];
  xhr.open('GET', 'https://down.example/', true);
  ['load', 'error', 'timeout', 'abort', 'loadend'].forEach((type) => xhr.addEventListener(type, () => events.push(type)));
  xhr.send();
  await tick();
  const id = p.ajax()[0].data.id;
  p.window._CYLJSBridgeXHR.setProperties(JSON.stringify({ id, readyState: 4, status: 0, statusText: 'java.net.ConnectException', ajaxType: 1, errorType: 'error' }));
  assert.deepStrictEqual(events, ['error', 'loadend']);
});

test('a synchronous request goes through window.prompt and is done when send returns', () => {
  const p = page();
  let asked;
  p.window.__prompt = (key, text) => {
    const message = JSON.parse(text);
    asked = [key, message.module, message.method];
    return JSON.stringify({ id: message.data.id, readyState: 4, status: 200, statusText: 'OK', ajaxType: 1, headers: {}, responseText: 'sync' });
  };
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/echo', false);
  xhr.send('s=1');
  assert.deepStrictEqual(asked, ['CYLJSBridge', 'ajax', 'send']);
  assert.strictEqual(p.ajax()[0].data.async, false);
  assert.strictEqual(xhr.readyState, 4);
  assert.strictEqual(xhr.responseText, 'sync');
});

test('a binary answer (responseBase64) reaches the page as an ArrayBuffer', async () => {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/bin');
  xhr.responseType = 'arraybuffer';
  let loaded = false;
  xhr.addEventListener('load', () => { loaded = true; });
  xhr.send();
  await tick();
  const send = p.ajax().find((message) => message.method === 'send').data;
  assert.strictEqual(send.responseType, 'arraybuffer');
  p.window._CYLJSBridgeXHR.setProperties(JSON.stringify({ id: send.id, readyState: 4, status: 200, statusText: 'OK', ajaxType: 1, headers: {}, responseText: '', responseBase64: Buffer.from([0, 1, 255]).toString('base64') }));
  assert.ok(loaded);
  assert.ok(xhr.response instanceof ArrayBuffer, typeof xhr.response);
  assert.deepStrictEqual(Array.from(new Uint8Array(xhr.response)), [0, 1, 255]);
});

// [EN] `ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules`: native code puts them in front of the script; a page
//      outside them keeps its own XMLHttpRequest and fetch, and the bridge. [CN] 原生把规则放在脚本前面；规则之外的页面保留自己的
//      XMLHttpRequest 与 fetch，桥照常可用。
const rulesPrefix = (included, excluded) => 'window.__CYLAjaxPageRules=' + JSON.stringify({ included, excluded }) + ';\n';

function pageAt(address, included, excluded) {
  // [EN] A blob: page has the origin of the address inside it. [CN] blob: 页面的源是其内部地址的源。
  if (address.startsWith('blob:')) {
    const origin = new URL(address.slice('blob:'.length)).origin;
    return page({ prefix: rulesPrefix(included, excluded), location: { href: address, protocol: 'blob:', origin }, origin });
  }
  const match = /^([a-z]+):\/\/([^/]*)/.exec(address);
  const file = address.startsWith('file:');
  const location = match
    ? { href: file ? address : address + '/p', protocol: match[1] + ':', origin: file ? 'null' : address }
    : { href: 'data:text/html,x', protocol: 'data:', origin: 'null' };
  return page({ prefix: rulesPrefix(included, excluded), location, origin: location.origin });
}

for (const c of require('./cyl_ajax_page_rules_cases.json')) {
  test('page rules: ' + c.name, () => {
    const p = pageAt(c.address, c.included, c.excluded);
    assert.strictEqual(p.window.XMLHttpRequest !== p.OriginXhr, c.hooked);
    assert.strictEqual(p.window.fetch !== p.fetch, c.hooked, 'fetch');
    assert.ok(p.window.CYLJSBridge, 'the bridge stays');
    assert.strictEqual(p.window.__CYLAjaxPageRules, undefined, 'the rules do not stay on the page');
  });
}

test('page rules: an about:srcdoc frame is matched by the origin it has', () => {
  const location = { href: 'about:srcdoc', protocol: 'about:', origin: 'null' };
  const p = page({ prefix: rulesPrefix(['https://a.example'], []), location, origin: 'https://a.example' });
  assert.notStrictEqual(p.window.XMLHttpRequest, p.OriginXhr);
});

// [EN] The page switches its own document at once; native is only told, for the app's `pageSwitchedHook`. [CN] 页面立即切换自己的文档；原生端只被告知，用于 App 的 `pageSwitchedHook`。
test('page switch: off and on act at once and each tells native once', () => {
  const p = pageAt('https://a.example', ['*'], []);
  const told = () => p.sent.map((m) => (typeof m === 'string' ? JSON.parse(m) : m)).filter((m) => m.method === 'setAjaxHookEnabled').map((m) => [m.module, m.data.enable]);
  assert.deepStrictEqual(told(), []);
  p.window.CYLJSBridgeConfig.enableAjaxHook(false);
  assert.strictEqual(p.window.fetch, p.fetch);
  p.window.CYLJSBridgeConfig.enableAjaxHook(1);
  assert.notStrictEqual(p.window.fetch, p.fetch);
  assert.deepStrictEqual(told(), [['ajax', 0], ['ajax', 1]]);
});

test('page switch: a call marked as the app’s tells native nothing, and neither does an excluded page', () => {
  const p = pageAt('https://a.example', ['*'], []);
  p.window.CYLJSBridgeConfig.enableAjaxHook(false, true);
  const outside = pageAt('https://ads.example', ['*'], ['https://ads.example']);
  outside.window.CYLJSBridgeConfig.enableAjaxHook(0);
  for (const each of [p, outside]) assert.ok(!each.sent.some((m) => JSON.stringify(m).includes('setAjaxHookEnabled')));
});

test('page rules: a page outside them cannot turn the hook on itself', () => {
  const p = pageAt('https://ads.example', ['*'], ['https://ads.example']);
  p.window.CYLJSBridgeConfig.enableAjaxHook(1);
  assert.strictEqual(p.window.XMLHttpRequest, p.OriginXhr);
  assert.strictEqual(p.window.fetch, p.fetch);
});

// [EN] HarmonyOS native matches the frame's address, so the script does for a scheme of the app's own, where the origin is "null".
// [CN] 鸿蒙原生按 frame 地址匹配，因此对 App 自定义 scheme（源为 "null"）脚本也按地址匹配。
test('page rules: a page of an app scheme is matched by its address where native does so', () => {
  const at = (included, excluded, extra) => {
    const location = { href: 'myapp://app/p', protocol: 'myapp:', origin: 'null' };
    const prefix = 'window.__CYLAjaxPageRules=' + JSON.stringify(Object.assign({ included, excluded }, extra)) + ';\n';
    const p = page({ prefix, location, origin: 'null' });
    return p.window.XMLHttpRequest !== p.OriginXhr;
  };
  const own = { matchOwnScheme: true };
  assert.strictEqual(at(['*'], ['myapp://app'], own), false);
  assert.strictEqual(at(['myapp://app'], [], own), true);
  // [EN] Android: by the origin. [CN] Android：按源匹配。
  assert.strictEqual(at(['*'], ['myapp://app']), true);
  assert.strictEqual(at(['myapp://app'], []), false);
});

// [EN] Native matches the frame's address. A top page's is known to the script too; a sandboxed frame's may not be its own.
// [CN] 原生按 frame 地址匹配。顶层页面的地址脚本同样可知；沙盒 frame 的地址未必是它自己的。
test('page rules: a sandboxed top web page is matched by its address where native does so, a frame is not', () => {
  const hooked = (protocol, extra, frame) => {
    const location = { href: protocol + '//ads.example/p', protocol, origin: 'null' };
    const prefix = 'window.__CYLAjaxPageRules=' + JSON.stringify(Object.assign({ included: ['*'], excluded: [protocol + '//ads.example'] }, extra)) + ';\n';
    const p = page({ prefix, location, origin: 'null', frame });
    return p.window.XMLHttpRequest !== p.OriginXhr;
  };
  for (const protocol of ['https:', 'http:']) {
    assert.strictEqual(hooked(protocol, { matchOwnScheme: true }), false, protocol);
    assert.strictEqual(hooked(protocol, { matchOwnScheme: true }, true), true, protocol + ' frame');
    // [EN] Android: by the origin. [CN] Android：按源匹配。
    assert.strictEqual(hooked(protocol, {}), true, protocol + ' Android');
  }
});
