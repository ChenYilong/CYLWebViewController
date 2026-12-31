'use strict';
/*
 * [EN] The bridge hook of TS/src/hook/CYLJSBridgeAjaxHook.ts (the `.ajaxHook` mode) in a fake page: what it sends to
 *      the native `ajax` module, and which events the page gets for what native code answers. One test per row of the
 *      case table in docs/AjaxHook.md. Run: `node --test TS/test/ajax-hook-bridge.test.js`.
 * [CN] 在模拟页面中测试 TS/src/hook/CYLJSBridgeAjaxHook.ts 的桥接 hook（`.ajaxHook` 模式）：它发给原生 `ajax` 模块的内容，
 *      以及原生应答后页面收到的事件。docs/AjaxHook.md 场景表的每一行对应一个测试。
 *      运行：`node --test TS/test/ajax-hook-bridge.test.js`。
 */
const test = require('node:test');
const assert = require('node:assert');
const { ajaxHookSource } = require('./ajax-hook-source');

const source = ajaxHookSource();

// [EN] The origin xhr of the fake page. It records what reaches it: a request native code sends never opens it.
// [CN] 模拟页面的原始 xhr。它记录到达自己的调用：由原生发送的请求不会 open 它。
function createOriginXhr() {
  function OriginXhr() {
    this.responseType = ''; this.timeout = 0; this.withCredentials = false; this.upload = {};
    this.onprogress = null;
    this.calls = []; this.listeners = {};
    OriginXhr.instances.push(this);
  }
  OriginXhr.instances = [];
  // [EN] As in a browser, the response attributes have no setter. [CN] 与浏览器一致，响应属性没有 setter。
  const readOnly = { readyState: 0, status: 0, statusText: '', response: '', responseText: '', responseXML: null };
  Object.keys(readOnly).forEach(function (name) {
    Object.defineProperty(OriginXhr.prototype, name, { get() { return readOnly[name]; }, enumerable: true, configurable: true });
  });
  ['open', 'send', 'setRequestHeader', 'abort', 'overrideMimeType'].forEach(function (name) {
    OriginXhr.prototype[name] = function () { this.calls.push([name].concat([].slice.call(arguments))); };
  });
  OriginXhr.prototype.getAllResponseHeaders = function () { return ''; };
  OriginXhr.prototype.getResponseHeader = function () { return null; };
  OriginXhr.prototype.addEventListener = function (type, listener) {
    (this.listeners[type] || (this.listeners[type] = [])).push(listener);
  };
  OriginXhr.prototype.removeEventListener = function () {};
  OriginXhr.prototype.dispatchEvent = function (event) {
    const self = this;
    if (typeof this['on' + event.type] === 'function') this['on' + event.type](event);
    (this.listeners[event.type] || []).forEach(function (listener) { listener.call(self, event); });
  };
  return OriginXhr;
}

// [EN] A page with the hook enabled. `native` lists the calls to the bridge; `answer(state)` is native code calling back.
// [CN] 已开启 hook 的页面。`native` 记录对桥的调用；`answer(state)` 相当于原生回调。
function page(options) {
  const native = [];
  const OriginXhr = createOriginXhr();
  const listeners = [];
  const window = {
    addEventListener(type, listener, capture) { listeners.push({ type, listener, capture }); },
    XMLHttpRequest: OriginXhr,
    location: (options && options.location) || { protocol: 'https:', hostname: 'example.com', port: '', href: 'https://example.com/a' },
    crypto: options && options.crypto,
    trustedTypes: options && options.trustedTypes,
    CYLJSBridge: {
      call(module, method, params) { native.push({ module, method, params }); },
      syncCall(module, method, params) {
        native.push({ module, method, params, sync: true });
        return options && options.syncAnswer ? options.syncAnswer(params) : null;
      },
    },
  };
  const document = {
    referrer: (options && options.referrer) || '',
    baseURI: 'https://example.com/a',
    // [EN] `meta`: [name, content] pairs of the page's <meta> elements. [CN] `meta`：页面 <meta> 元素的 [name, content]。
    querySelectorAll() {
      return ((options && options.meta) || []).map(function (pair) {
        return { getAttribute(name) { return name === 'name' ? pair[0] : pair[1]; } };
      });
    },
    createDocumentFragment() { return new EventTarget(); },
    createElement() { return new EventTarget(); },
  };
  const util = {
    convertArrayBufferToBase64(buffer) { return Buffer.from(buffer).toString('base64'); },
    convertArrayBufferViewToArrayBuffer(view) { return view.buffer.slice(view.byteOffset, view.byteOffset + view.byteLength); },
    convertFormDataToJson: (options && options.formData) || function () {},
  };
  const forwarded = [];
  const iframe = {
    dispatchMessage(message) { forwarded.push(message); },
    isForThisFrame(message) { return !message.frameOrigin || message.frameOrigin === 'https://example.com'; },
  };
  if (options && options.base) {
    document.baseURI = options.base;
    document.querySelector = (selector) => (selector === 'base[href]' ? {} : null);
  }
  if (options && options.origin !== undefined) window.origin = options.origin;
  const XHR = new Function('window', 'document', 'navigator', 'CYLJSBridgeUtil', 'CYLJSBridgeIframe',
    source + '\nreturn _CYLJSBridgeXHR;')(window, document, { userAgent: 'test-agent' }, util, iframe);
  XHR.setupHook();
  XHR.enableAjaxHook(true);
  return {
    window, document, native, XHR, OriginXhr, forwarded, listeners,
    // [EN] The window events the bridge listens to, then the ones of the page. [CN] 桥接监听的 window 事件，随后是页面的。
    emit(type, event) { listeners.filter((entry) => entry.type === type).forEach((entry) => entry.listener(event)); },
    methods() { return native.map(function (call) { return call.method; }); },
    last(method) { return native.filter(function (call) { return call.method === method; }).pop(); },
    answer(state) { XHR.setProperties(JSON.stringify(state)); },
  };
}

function tick(ms) {
  return new Promise(function (resolve) { setTimeout(resolve, ms || 5); });
}

// [EN] Records every event of an xhr, from the `on…` callbacks and from `addEventListener`.
// [CN] 记录一个 xhr 的全部事件，来自 `on…` 回调与 `addEventListener`。
function record(xhr) {
  const log = { callbacks: [], listeners: [] };
  ['readystatechange', 'load', 'error', 'timeout', 'abort', 'loadend'].forEach(function (type) {
    xhr['on' + type] = function (event) {
      assert.strictEqual(event.target, xhr, 'the event target is the proxy xhr');
      log.callbacks.push(type === 'readystatechange' ? 'readystatechange:' + xhr.readyState : type);
    };
    xhr.addEventListener(type, function () {
      log.listeners.push(type === 'readystatechange' ? 'readystatechange:' + xhr.readyState : type);
    });
  });
  return log;
}

test('a request goes to native code and the page gets every state, load and loadend', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/echo');
  assert.strictEqual(xhr.readyState, 1, 'OPENED after open');
  xhr.setRequestHeader('Content-Type', 'text/plain');
  const log = record(xhr);
  xhr.send('a=1');
  assert.deepStrictEqual(p.native, [], 'the request leaves after send returned');
  await tick();

  assert.deepStrictEqual(p.methods(), ['open', 'setRequestHeader', 'send']);
  const open = p.last('open').params;
  assert.strictEqual(open.method, 'POST');
  assert.strictEqual(open.url, '/echo');
  assert.strictEqual(open.async, true, 'open(method, url) is asynchronous');
  assert.strictEqual(open.href, 'https://example.com/a');
  assert.strictEqual(open.useragent, 'test-agent');
  assert.deepStrictEqual(p.last('setRequestHeader').params, { id: open.id, headerName: 'content-type', headerValue: 'text/plain' });
  assert.deepStrictEqual(p.last('send').params, { id: open.id, bodyType: 'String', value: 'a=1', timeout: 0, responseType: '' });
  assert.deepStrictEqual(p.OriginXhr.instances[0].calls, [], 'the origin xhr is not used');

  const headers = { 'Content-Type': 'text/plain', 'X-Trace': 'abc' };
  p.answer({ id: open.id, readyState: 1, status: 0, statusText: '' });
  p.answer({ id: open.id, readyState: 2, status: 200, statusText: 'OK', headers });
  assert.strictEqual(xhr.status, 200, 'status at HEADERS_RECEIVED');
  assert.strictEqual(xhr.getResponseHeader('x-trace'), 'abc', 'headers at HEADERS_RECEIVED');
  p.answer({ id: open.id, readyState: 3, status: 200, statusText: 'OK' });
  p.answer({ id: open.id, readyState: 4, status: 200, statusText: 'OK', headers, responseText: 'echo' });

  const expected = ['readystatechange:1', 'readystatechange:2', 'readystatechange:3', 'readystatechange:4', 'load', 'loadend'];
  assert.deepStrictEqual(log.callbacks, expected);
  assert.deepStrictEqual(log.listeners, expected);
  assert.strictEqual(xhr.readyState, 4);
  assert.strictEqual(xhr.status, 200);
  assert.strictEqual(xhr.statusText, 'OK');
  assert.strictEqual(xhr.responseText, 'echo');
  assert.strictEqual(xhr.response, 'echo');
  assert.strictEqual(xhr.getResponseHeader('CONTENT-TYPE'), 'text/plain', 'header names are not case sensitive');
  assert.strictEqual(xhr.getAllResponseHeaders(), 'content-type: text/plain\r\nx-trace: abc\r\n');
  assert.strictEqual(p.forwarded.length, 0, 'the page keeps the answers of its own requests');
  p.answer({ id: open.id + 1, readyState: 4, status: 200, statusText: 'OK' });
  assert.strictEqual(p.forwarded.length, 1, 'an answer of another frame is passed on');
  assert.deepStrictEqual(Object.keys(p.XHR.cache), [], 'nothing is kept after the request');
});

test('a network error: readystatechange (4), error, loadend, status 0', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', 'https://down.example/', true);
  const log = record(xhr);
  xhr.send();
  await tick();
  const id = p.last('open').params.id;
  p.answer({ id, readyState: 4, status: 0, statusText: 'offline', errorType: 'error' });
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'error', 'loadend']);
  assert.deepStrictEqual(log.listeners, ['readystatechange:4', 'error', 'loadend']);
  assert.strictEqual(xhr.status, 0);
});

test('a page which only sets onreadystatechange is told about a failure (#134)', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  const states = [];
  xhr.open('GET', '/x', true);
  xhr.onreadystatechange = function () { states.push(xhr.readyState + ':' + xhr.status); };
  xhr.send();
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 502, statusText: 'cut', errorType: 'error' });
  assert.deepStrictEqual(states, ['4:0']);
});

test('native code without errorType: status 0 at DONE is an error', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/x', true);
  const log = record(xhr);
  xhr.send();
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 0, statusText: 'failed' });
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'error', 'loadend']);
});

test('a timeout reported by native code: timeout, loadend', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/slow', true);
  xhr.timeout = 60000;
  const log = record(xhr);
  xhr.send();
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 0, statusText: 'timed out', errorType: 'timeout' });
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'timeout', 'loadend']);
  assert.deepStrictEqual(log.listeners, ['readystatechange:4', 'timeout', 'loadend']);
});

test('native code gives up on its own, the page set no xhr.timeout: error, as in a browser', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/slow', true);
  const log = record(xhr);
  xhr.send();
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 0, statusText: 'timed out', errorType: 'timeout' });
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'error', 'loadend']);
});

test('xhr.timeout: the value goes to native code, the page gets timeout after it and native code is told to abort', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/slow', true);
  xhr.timeout = 30;
  const log = record(xhr);
  xhr.send();
  await tick();
  const id = p.last('open').params.id;
  assert.strictEqual(p.last('send').params.timeout, 30);
  assert.deepStrictEqual(log.callbacks, []);
  await tick(60);
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'timeout', 'loadend']);
  assert.deepStrictEqual(p.last('abort').params, { id, timedOut: true }, 'native code tells the app it was a timeout');
  p.answer({ id, readyState: 4, status: 200, statusText: 'OK', responseText: 'late' });
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'timeout', 'loadend'], 'a late answer is dropped');
});

test('a request which finishes in time is not timed out later', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/fast', true);
  xhr.timeout = 30;
  const log = record(xhr);
  xhr.send();
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 200, statusText: 'OK', responseText: 'ok' });
  await tick(60);
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'load', 'loadend']);
  assert.strictEqual(p.last('abort'), undefined);
});

test('abort of a request in flight: native code is told, the page gets abort and loadend', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/long', true);
  const log = record(xhr);
  xhr.send();
  await tick();
  const id = p.last('open').params.id;
  xhr.abort();
  assert.deepStrictEqual(p.last('abort').params, { id });
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'abort', 'loadend']);
  assert.deepStrictEqual(log.listeners, ['readystatechange:4', 'abort', 'loadend']);
  assert.strictEqual(xhr.readyState, 0, 'UNSENT after abort');
  assert.strictEqual(xhr.status, 0);
  // [EN] What native code still says about the cancelled task does not reach the page.
  p.answer({ id, readyState: 4, status: 0, statusText: 'cancelled', errorType: 'abort' });
  xhr.abort();
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'abort', 'loadend']);
  assert.strictEqual(p.native.filter(function (call) { return call.method === 'abort'; }).length, 1);
});

test('abort right after send: nothing is sent to native code', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/x', true);
  const log = record(xhr);
  xhr.send();
  xhr.abort();
  await tick();
  assert.deepStrictEqual(p.native, []);
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'abort', 'loadend']);
});

test('abort of an xhr which was not sent, or is done, fires nothing', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.abort();
  xhr.open('GET', '/x', true);
  const log = record(xhr);
  xhr.abort();
  xhr.send();
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 200, statusText: 'OK', responseText: 'ok' });
  xhr.abort();
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'load', 'loadend']);
  assert.strictEqual(p.last('abort'), undefined);
});

test('an xhr used again gets a new id and a clean state (#97)', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/one', true);
  xhr.send();
  await tick();
  const first = p.last('open').params.id;
  p.answer({ id: first, readyState: 4, status: 404, statusText: 'Not Found', headers: { A: '1' }, responseText: 'one' });
  assert.strictEqual(xhr.status, 404);

  xhr.open('GET', '/two', true);
  assert.strictEqual(xhr.readyState, 1);
  assert.strictEqual(xhr.status, 0, 'the result of the first request is gone');
  assert.strictEqual(xhr.getResponseHeader('a'), null);
  const log = record(xhr);
  xhr.send();
  await tick();
  const second = p.last('open').params.id;
  assert.notStrictEqual(second, first);
  p.answer({ id: first, readyState: 4, status: 200, statusText: 'OK', responseText: 'stale' });
  assert.deepStrictEqual(log.callbacks, [], 'a message for the first request is dropped');
  p.answer({ id: second, readyState: 4, status: 200, statusText: 'OK', responseText: 'two' });
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'load', 'loadend']);
  assert.strictEqual(xhr.responseText, 'two');
});

test('removeEventListener and {once} listeners', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  const seen = [];
  function removed() { seen.push('removed'); }
  function once() { seen.push('once'); }
  xhr.addEventListener('loadend', removed);
  xhr.removeEventListener('loadend', removed);
  xhr.addEventListener('loadend', once, { once: true });
  for (let i = 0; i < 2; ++i) {
    xhr.open('GET', '/x', true);
    xhr.send();
    await tick();
    p.answer({ id: p.last('open').params.id, readyState: 4, status: 200, statusText: 'OK', responseText: '' });
  }
  assert.deepStrictEqual(seen, ['once']);
});

test('responseType json: response is the parsed object, null when the text is not JSON', async function () {
  const p = page();
  for (const [text, expected] of [['{"a":[1,2]}', { a: [1, 2] }], ['<html>', null]]) {
    const xhr = new p.window.XMLHttpRequest();
    xhr.open('GET', '/json', true);
    xhr.responseType = 'json';
    xhr.send();
    await tick();
    p.answer({ id: p.last('open').params.id, readyState: 4, status: 200, statusText: 'OK', responseText: text });
    assert.deepStrictEqual(xhr.response, expected);
  }
});

test('onprogress at LOADING', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  let progress = 0;
  xhr.open('GET', '/x', true);
  xhr.onprogress = function () { progress += 1; };
  xhr.addEventListener('progress', function () { progress += 10; });
  xhr.send();
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 3, status: 200, statusText: 'OK' });
  assert.strictEqual(progress, 11);
});

test('overrideMimeType goes to native code with the request', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/gbk', true);
  xhr.overrideMimeType('text/html;charset=gbk');
  xhr.send();
  await tick();
  assert.deepStrictEqual(p.methods(), ['open', 'overrideMimeType', 'send']);
  assert.deepStrictEqual(p.last('overrideMimeType').params, { id: p.last('open').params.id, mimetype: 'text/html;charset=gbk' });
});

test('bodies: typed array (#82), ArrayBuffer, URLSearchParams, none', async function () {
  const p = page();
  async function sent(body) {
    const xhr = new p.window.XMLHttpRequest();
    xhr.open('POST', '/echo', true);
    xhr.send(body);
    await tick();
    const params = p.last('send').params;
    return [params.bodyType, params.value, params.formEnctype];
  }
  assert.deepStrictEqual(await sent(new Uint8Array([120, 97, 61, 49, 120]).subarray(1, 4)), ['ArrayBuffer', 'YT0x', undefined]);
  assert.deepStrictEqual(await sent(new Uint8Array([97, 61, 49]).buffer), ['ArrayBuffer', 'YT0x', undefined]);
  assert.deepStrictEqual(await sent(new URLSearchParams({ a: '1', b: 'x y' })), ['String', 'a=1&b=x+y', 'application/x-www-form-urlencoded']);
  assert.deepStrictEqual(await sent(), ['String', null, undefined]);
});

test('a blob: or data: URL is left to the origin xhr (#118, onFilter)', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', 'blob:https://example.com/1234', true);
  xhr.setRequestHeader('A', '1');
  xhr.send();
  xhr.abort();
  await tick();
  assert.deepStrictEqual(p.native, []);
  assert.deepStrictEqual(p.OriginXhr.instances[0].calls.map(function (call) { return call[0]; }), ['open', 'setRequestHeader', 'send', 'abort']);

  const next = new p.window.XMLHttpRequest();
  next.open('GET', '/after', true);
  next.send();
  await tick();
  assert.deepStrictEqual(p.methods(), ['open', 'send'], 'the next request is hooked again');
});

test('a synchronous request is done when send returns', function () {
  const p = page({
    syncAnswer(params) {
      return { id: params.id, readyState: 4, status: 200, statusText: 'OK', headers: { 'Content-Type': 'text/plain' }, responseText: 'sync' };
    },
  });
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/echo', false);
  xhr.timeout = 0;
  const log = record(xhr);
  xhr.send('a=1');
  assert.strictEqual(p.last('open').params.async, false);
  assert.strictEqual(p.last('send').sync, true);
  assert.strictEqual(xhr.readyState, 4);
  assert.strictEqual(xhr.responseText, 'sync');
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'load', 'loadend']);
});

test('a synchronous request which fails', function () {
  const p = page({
    syncAnswer(params) { return { id: params.id, readyState: 4, status: 0, statusText: 'offline', errorType: 'error' }; },
  });
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/x', false);
  const log = record(xhr);
  xhr.send();
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'error', 'loadend']);
});

test('enableAjaxHook: twice hooks once, false gives the page its XMLHttpRequest back', async function () {
  const p = page();
  const Hooked = p.window.XMLHttpRequest;
  assert.notStrictEqual(Hooked, p.OriginXhr);
  p.XHR.enableAjaxHook(true);
  assert.strictEqual(p.window.XMLHttpRequest, Hooked);
  p.XHR.enableAjaxHook(false);
  assert.strictEqual(p.window.XMLHttpRequest, p.OriginXhr);
  p.XHR.enableAjaxHook(false);
  p.XHR.enableAjaxHook(true);
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/again', true);
  xhr.send();
  await tick();
  assert.deepStrictEqual(p.methods(), ['open', 'send']);
});

test('the engine is on the page as window._CYLJSBridgeAjaxProxy', function () {
  const p = page();
  const engine = p.window._CYLJSBridgeAjaxProxy;
  assert.strictEqual(typeof engine.hook, 'function');
  assert.strictEqual(typeof engine.proxy, 'function');
  assert.strictEqual(engine.version, require('../../cyl-ajax-hook/package.json').version);
});

test('a synchronous request without an answer ends with an error', function () {
  const p = page({ syncAnswer: function () { return null; } });
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/x', false);
  const log = record(xhr);
  xhr.send();
  assert.strictEqual(xhr.readyState, 4);
  assert.strictEqual(xhr.status, 0);
  assert.ok(log.callbacks.indexOf('error') !== -1, log.callbacks.join());
});

// [EN] A host that is not ASCII goes to native code as a browser would connect to it. [CN] 非 ASCII 主机按浏览器实际连接的形式交给原生。
test('an address that is not ASCII is sent as the web view parses it', async function () {
  const cases = [
    ['https://\u4f8b\u5b50.\u6d4b\u8bd5/x', 'https://xn--fsqu00a.xn--0zwm56d/x'],
    ['https://fa\u00df.de/', 'https://xn--fa-hia.de/'],
    ['\u8def\u5f84?q=1', 'https://example.com/%E8%B7%AF%E5%BE%84?q=1'],
    ['https://\u4f8b:abc/', 'https://\u4f8b:abc/'],
    ['HTTPS://Other.example:443/a b', 'HTTPS://Other.example:443/a b'],
    ['../up', '../up'],
  ];
  for (const [given, sent] of cases) {
    const p = page();
    const xhr = new p.window.XMLHttpRequest();
    xhr.open('GET', given);
    xhr.send();
    await tick();
    assert.strictEqual(p.last('open').params.url, sent, given);
  }
});

// [EN] A HarmonyOS frame cannot be answered directly: when no answer can reach it, the browser keeps its requests.
// [CN] 鸿蒙无法直接应答 frame：应答到不了的 frame，请求仍由浏览器发送。
test('a frame no answer can reach keeps the browser own XMLHttpRequest', async function () {
  const cases = [
    { name: 'sandboxed', own: 'null', top: 'https://example.com', direct: false, native: false },
    { name: 'sandboxed, answered directly', own: 'null', top: 'https://example.com', direct: true, native: true },
    { name: 'other origin', own: 'https://example.com', top: null, direct: false, native: true },
    { name: 'other origin, top page only', own: 'https://example.com', top: null, direct: false, topOnly: true, native: false },
    { name: 'same origin, top page only', own: 'https://example.com', top: 'https://example.com', direct: false, topOnly: true, native: true },
    { name: 'about:blank, top page only', own: 'null', top: 'https://example.com', direct: false, topOnly: true, native: false },
  ];
  for (const c of cases) {
    const p = page({ origin: c.own });
    p.window.location.origin = c.own;
    p.window.top = c.top === null ? { get location() { throw new Error('SecurityError'); } } : { location: { origin: c.top } };
    p.window.CYLJSBridgeNative = c.direct ? { postMessage() {}, addEventListener() {} } : { postMessage() {} };
    p.window.__CYLAjaxTopOnly = c.topOnly;
    const xhr = new p.window.XMLHttpRequest();
    xhr.open('GET', '/x');
    xhr.send();
    await tick();
    assert.strictEqual(p.native.length > 0, c.native, c.name);
  }
});

test('a page global named origin does not change the sandbox check', async function () {
  const p = page({ origin: 'https://example.com' });
  p.window.location.origin = 'https://example.com';
  p.window.origin = 'null';
  p.window.top = { location: { origin: 'https://example.com' } };
  p.window.CYLJSBridgeNative = { postMessage() {} };
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/x');
  xhr.send();
  await tick();
  assert.ok(p.native.length > 0);
});

// [EN] A `srcdoc` frame has the address `about:srcdoc` and its parent's base address. [CN] `srcdoc` frame 的地址为 `about:srcdoc`，基址沿用父页面。
test('an about: frame sends the address resolved against its base address, any other page as written', async function () {
  const cases = [
    { protocol: 'about:', url: '/body?a=1', sent: 'https://example.com/body?a=1' },
    { protocol: 'about:', url: 'https://other.example/x', sent: 'https://other.example/x' },
    { protocol: 'https:', url: '/body?a=1', sent: '/body?a=1' },
  ];
  for (const c of cases) {
    const p = page();
    p.window.location.protocol = c.protocol;
    const xhr = new p.window.XMLHttpRequest();
    xhr.open('GET', c.url);
    xhr.send();
    await tick();
    assert.strictEqual(p.last('open').params.url, c.sent, c.protocol + ' ' + c.url);
  }
});

// [EN] Where native code cannot answer a frame directly (HarmonyOS), its address `about:` says nothing about its origin.
// [CN] 原生无法直接应答 frame 时（鸿蒙），`about:` 地址不能说明其源。
test('on HarmonyOS an about: frame keeps the origin xhr, with and without the top page rule', async function () {
  for (const topOnly of [false, true]) {
    for (const async of [true, false]) {
      const p = page({ origin: 'https://example.com' });
      p.window.location.protocol = 'about:';
      p.window.location.origin = 'null';
      p.window.top = { location: { origin: 'https://example.com' } };
      p.window.CYLJSBridgeNative = { postMessage() {} };
      p.window.__CYLAjaxTopOnly = topOnly;
      const xhr = new p.window.XMLHttpRequest();
      xhr.open('GET', '/x', async);
      xhr.send();
      await tick();
      const name = 'topOnly=' + topOnly + ' async=' + async;
      assert.deepStrictEqual(p.native, [], name);
      assert.deepStrictEqual(p.OriginXhr.instances[0].calls.map(function (call) { return call[0]; }), ['open', 'send'], name);
    }
  }
});

// [EN] The `referer` the page's request hands to native code. [CN] 页面请求交给原生的 `referer`。
async function refererSent(options, url) {
  const p = page(options);
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', url || '/x');
  xhr.send();
  await tick();
  return p.last('open').params.referer;
}

const deep = { protocol: 'https:', hostname: 'example.com', port: '', href: 'https://example.com/a/b?q=1#part' };

test('the referer is the address of the page without its fragment, not the page before it', async function () {
  assert.strictEqual(await refererSent({ location: deep, referrer: 'https://example.com/previous' }), 'https://example.com/a/b?q=1');
  assert.strictEqual(await refererSent({ location: deep }), 'https://example.com/a/b?q=1');
});

test('the referrer policy of the page\'s meta elements is followed', async function () {
  const sent = (content, url) => refererSent({ location: deep, meta: [['viewport', 'x'], ['Referrer', content]] }, url);
  assert.strictEqual(await sent('no-referrer'), '');
  assert.strictEqual(await sent(' NEVER '), '');
  assert.strictEqual(await sent('origin'), 'https://example.com/');
  assert.strictEqual(await sent('strict-origin'), 'https://example.com/');
  assert.strictEqual(await sent('same-origin'), 'https://example.com/a/b?q=1');
  assert.strictEqual(await sent('same-origin', 'https://other.example/y'), '');
  assert.strictEqual(await sent('unsafe-url'), 'https://example.com/a/b?q=1');
  assert.strictEqual(await sent('no-such-value'), 'https://example.com/a/b?q=1');
  // [EN] The last value the browser knows wins. [CN] 以浏览器认识的最后一个值为准。
  assert.strictEqual(await refererSent({ location: deep, meta: [['referrer', 'no-referrer'], ['referrer', 'unsafe-url'], ['referrer', 'bogus']] }),
    'https://example.com/a/b?q=1');
});

test('an about: document sends the referrer it was given', async function () {
  const location = { protocol: 'about:', hostname: '', port: '', href: 'about:srcdoc' };
  assert.strictEqual(await refererSent({ location, referrer: 'https://example.com/parent' }), 'https://example.com/parent');
});

test('responseURL is set from HEADERS_RECEIVED on, and cleared by an error and by abort', async function () {
  for (const end of ['done', 'error', 'abort']) {
    const p = page();
    const xhr = new p.window.XMLHttpRequest();
    xhr.open('GET', '/x');
    const seen = [];
    xhr.onreadystatechange = function () { seen.push([xhr.readyState, xhr.responseURL || '']); };
    xhr.send();
    await tick();
    const id = p.last('open').params.id;
    const responseURL = 'https://example.com/landed';
    p.answer({ id, readyState: 2, status: 200, statusText: 'OK', headers: {}, responseURL });
    p.answer({ id, readyState: 3, status: 200, statusText: 'OK', responseURL });
    assert.deepStrictEqual(seen.filter((s) => s[0] > 1), [[2, responseURL], [3, responseURL]], end);
    if (end === 'done') p.answer({ id, readyState: 4, status: 200, statusText: 'OK', headers: {}, responseText: 'ok', responseURL });
    if (end === 'error') p.answer({ id, readyState: 4, status: 0, statusText: 'lost', errorType: 'error' });
    if (end === 'abort') xhr.abort();
    assert.strictEqual(xhr.responseURL || '', end === 'done' ? responseURL : '', end);
  }
});

test('request ids start at a random 52 bit value of the page\'s crypto, or of Math.random', async function () {
  const start = (high, low) => page({ crypto: { getRandomValues(a) { a[0] = high; a[1] = low; return a; } } }).XHR.globalId;
  assert.strictEqual(start(0xffffffff, 0xffffffff), Math.pow(2, 52) - 1);
  assert.strictEqual(start(1, 2), Math.pow(2, 32) + 2);
  const without = page().XHR.globalId;
  assert.ok(Number.isSafeInteger(without) && without >= 0 && without < Math.pow(2, 52), String(without));
});

// [EN] `fetch('')` hands the hooked XMLHttpRequest an address it can send. [CN] `fetch('')` 交给 XMLHttpRequest 的是可发送的地址。
const fetchSource = require('fs').readFileSync(require('path').join(__dirname, '..', 'src', 'lib', 'fetch.js'), 'utf8').replace(/^export /gm, '');

function fetchedEmpty(location) {
  const calls = [];
  function XHR() {}
  XHR.prototype.open = function (method, url) { calls.push(url); };
  XHR.prototype.setRequestHeader = function () {};
  XHR.prototype.send = function () {};
  const self = { location, fetch: null };
  // eslint-disable-next-line sonarjs/code-eval -- [EN] the test runs the repository's own script. [CN] 测试执行本仓库自己的脚本。
  const fetch = new Function('self', 'XMLHttpRequest', 'setTimeout', fetchSource + '\nreturn fetch;')(self, XHR, (f) => f());
  fetch('');
  return calls[0];
}

test('the empty address of a page is the page itself', () => {
  assert.strictEqual(fetchedEmpty({ protocol: 'https:', href: 'https://example.com/a' }), 'https://example.com/a');
});

test('the empty address of an about: document stays empty, so it resolves against the base address', () => {
  assert.strictEqual(fetchedEmpty({ protocol: 'about:', href: 'about:srcdoc' }), '');
});

// [EN] The fetch of the bundle on the hooked XMLHttpRequest of a fake page. [CN] 模拟页面上基于 hook 的 XMLHttpRequest 的 fetch。
function fetchOn(p) {
  const self = { location: p.window.location, origin: p.window.origin, document: p.document, fetch: null };
  return Object.assign({ self },
    // eslint-disable-next-line sonarjs/code-eval -- [EN] the test runs the repository's own script. [CN] 测试执行本仓库自己的脚本。
    new Function('self', 'XMLHttpRequest', 'setTimeout', fetchSource + '\nreturn { fetch: fetch, Request: Request };')(self, p.window.XMLHttpRequest, setTimeout));
}

// [EN] The `referer` a fetch of the page hands to native code. [CN] 页面的 fetch 交给原生的 `referer`。
async function fetchedReferer(options, make) {
  const p = page(Object.assign({ origin: 'https://example.com' }, options));
  const f = fetchOn(p);
  make(f);
  await tick();
  return p.last('open').params.referer;
}

const own = 'https://example.com/a/b?q=1';

test('a Request used as options keeps the page as its referrer, not the text "null"', async () => {
  const forms = {
    plain: (f) => f.fetch('/y'),
    asOptions: (f) => f.fetch(new f.Request('/y', new f.Request('/x'))),
    spread: (f) => f.fetch('/y', Object.assign({}, new f.Request('/x'))),
    referrerOfARequest: (f) => f.fetch('/y', { referrer: new f.Request('/x').referrer }),
    clone: (f) => f.fetch(new f.Request('/x').clone()),
  };
  for (const name of Object.keys(forms)) {
    assert.strictEqual(await fetchedReferer({ location: deep }, forms[name]), own, name);
  }
  const f = fetchOn(page({ origin: 'https://example.com' }));
  assert.strictEqual(new f.Request('/x').referrer, 'about:client');
  assert.strictEqual(new f.Request('/x', { referrer: 'https://other.example/' }).referrer, 'about:client');
  assert.strictEqual(new f.Request('/x', { referrer: 'about:client' }).referrer, 'about:client');
});

test('on about:blank a Request used as options is sent', async () => {
  const location = { protocol: 'about:', hostname: '', port: '', href: 'about:blank' };
  const referer = await fetchedReferer({ location, referrer: 'https://example.com/parent', base: 'about:blank' },
    (f) => f.fetch(new f.Request('https://example.com/y', new f.Request('https://example.com/x'))));
  // [EN] Sent, with no referrer: an about:blank page has none of its own. [CN] 请求已发送且不带 referrer：about:blank 页面自身没有地址。
  assert.strictEqual(referer, '');
});

test('an explicit null referrer is the relative address "null", as in a browser', async () => {
  assert.strictEqual(await fetchedReferer({ location: deep }, (f) => f.fetch('/y', { referrer: null })), 'https://example.com/null');
});

test('a copy with options starts again from the page, a copy without and a clone keep referrer and policy', () => {
  const f = fetchOn(page({ origin: 'https://example.com' }));
  const given = new f.Request('/x', { referrer: '/from', referrerPolicy: 'origin' });
  const both = (r) => [r.referrer, r.referrerPolicy];
  assert.deepStrictEqual(both(new f.Request(given)), ['https://example.com/from', 'origin']);
  assert.deepStrictEqual(both(new f.Request(given, {})), ['https://example.com/from', 'origin']);
  assert.deepStrictEqual(both(given.clone()), ['https://example.com/from', 'origin']);
  assert.deepStrictEqual(both(new f.Request(given, { method: 'GET' })), ['about:client', '']);
  assert.deepStrictEqual(both(new f.Request(given, { referrerPolicy: 'no-referrer' })), ['about:client', 'no-referrer']);
});

test('only a known option that has a value starts a copy again from the page', () => {
  const f = fetchOn(page({ origin: 'https://example.com' }));
  const given = new f.Request('/x', { referrer: '/from', referrerPolicy: 'no-referrer' });
  const both = (r) => [r.referrer, r.referrerPolicy];
  const kept = ['https://example.com/from', 'no-referrer'];
  assert.deepStrictEqual(both(new f.Request(given, { signal: undefined })), kept);
  assert.deepStrictEqual(both(new f.Request(given, { headers: undefined, body: undefined })), kept);
  assert.deepStrictEqual(both(new f.Request(given, { retries: 3 })), kept);
  assert.deepStrictEqual(both(new f.Request(given, { method: 'GET' })), ['about:client', '']);
  assert.deepStrictEqual(both(new f.Request(given, { signal: null })), ['about:client', '']);
});

test('a page variable named origin does not change which referrer is its own', () => {
  const f = fetchOn(page({ origin: 'https://example.com' }));
  f.self.origin = 'https://other.example';
  assert.strictEqual(new f.Request('/x', { referrer: '/from' }).referrer, 'https://example.com/from');
});

test('a relative referrer resolves against the base address, in a srcdoc frame and with base href', () => {
  const location = { protocol: 'about:', hostname: '', port: '', href: 'about:srcdoc' };
  const srcdoc = fetchOn(page({ location, origin: 'https://example.com', base: 'https://example.com/dir/page' }));
  assert.strictEqual(new srcdoc.Request('https://example.com/x', { referrer: 'from' }).referrer, 'https://example.com/dir/from');
  const based = fetchOn(page({ location: deep, origin: 'https://example.com', base: 'https://example.com/other/' }));
  assert.strictEqual(new based.Request('/x', { referrer: 'from' }).referrer, 'https://example.com/other/from');
});

test('fetch keepalive reaches the open message, and the request is handed over before fetch returns', () => {
  const p = page();
  const { fetch } = fetchOn(p);
  fetch('/beacon', { method: 'POST', body: 'x', keepalive: true });
  // [EN] No tick: a page that is being left runs no more timers. [CN] 不等待：正在离开的页面不再执行定时器。
  assert.deepStrictEqual(p.methods(), ['open', 'setRequestHeader', 'send']);
  assert.strictEqual(p.last('open').params.keepalive, true);
});

test('keepalive of a Request is kept through clone; the options win; absent when not true', async () => {
  const p = page();
  const { fetch, Request } = fetchOn(p);
  const kept = new Request('/a', { keepalive: true });
  const sent = async (input, options) => {
    fetch(input, options);
    await tick();
    return p.last('open').params;
  };
  assert.strictEqual((await sent(kept)).keepalive, true);
  assert.strictEqual((await sent(kept.clone())).keepalive, true);
  assert.strictEqual((await sent(new Request(kept))).keepalive, true);
  assert.strictEqual('keepalive' in (await sent(kept, { keepalive: false })), false);
  assert.strictEqual('keepalive' in (await sent('/b')), false);
  assert.strictEqual((await sent(new Request('/c'), { keepalive: true })).keepalive, true);
});

// [EN] A page shown again from the back/forward cache: native code cancelled its requests when it was left.
// [CN] 从后退/前进缓存中重新显示的页面：离开时原生已取消它的请求。
test('pageshow persisted ends the open requests with error; requests made from then on stay', async () => {
  const p = page();
  const first = new p.window.XMLHttpRequest();
  const second = new p.window.XMLHttpRequest();
  const log = record(first);
  const secondLog = record(second);
  let again = null;
  first.addEventListener('error', () => {
    again = new p.window.XMLHttpRequest();
    again.open('GET', '/again');
    again.send();
  });
  for (const xhr of [first, second]) { xhr.open('GET', '/slow'); xhr.send(); }
  await tick();
  const listener = p.listeners.find((entry) => entry.type === 'pageshow');
  assert.ok(listener && listener.capture === true, 'registered before the page, in the capture phase');
  p.emit('pageshow', { persisted: false });
  assert.strictEqual(first.readyState, 1);
  p.window.addEventListener('pageshow', () => {
    const own = new p.window.XMLHttpRequest();
    own.open('GET', '/own');
    own.send();
  });
  const ids = p.native.filter((call) => call.method === 'open').map((call) => call.params.id);
  p.emit('pageshow', { persisted: true });
  for (const events of [log, secondLog]) {
    assert.deepStrictEqual(events.callbacks, ['readystatechange:4', 'error', 'loadend']);
  }
  await tick();
  const open = Object.keys(p.XHR.cache).map(Number);
  assert.strictEqual(open.length, 2, 'the request of the error handler and the one of the page\'s pageshow handler');
  assert.strictEqual(open.some((id) => ids.indexOf(id) >= 0), false);
  // [EN] A late answer of native code changes nothing. [CN] 原生迟到的应答不改变任何状态。
  p.answer({ id: ids[0], readyState: 4, status: 200, statusText: 'OK', headers: {}, responseText: 'late' });
  assert.strictEqual(log.callbacks.length, 3);
});

test('pageshow persisted: a throwing handler of the page leaves no other request waiting', async () => {
  const p = page();
  const first = new p.window.XMLHttpRequest();
  const second = new p.window.XMLHttpRequest();
  for (const xhr of [first, second]) { xhr.open('GET', '/slow'); xhr.send(); }
  await tick();
  first.onerror = () => { throw new Error('page handler'); };
  const events = record(second);
  // [EN] The error comes back from a timer: take it here, not as a failure of the run. [CN] 该异常从定时器抛出：在此接住。
  const thrown = [];
  const others = process.listeners('uncaughtException');
  process.removeAllListeners('uncaughtException');
  process.on('uncaughtException', (error) => thrown.push(error.message));
  try {
    p.emit('pageshow', { persisted: true });
    await tick();
  } finally {
    process.removeAllListeners('uncaughtException');
    others.forEach((listener) => process.on('uncaughtException', listener));
  }
  assert.deepStrictEqual(events.callbacks, ['readystatechange:4', 'error', 'loadend']);
  assert.deepStrictEqual(thrown, ['page handler']);
});

// [EN] What `fetch` with these options hands to native code as the referer. [CN] 带这些选项的 `fetch` 交给原生的 referer。
async function fetchReferer(input, options, meta) {
  const p = page({ location: deep, meta });
  const { fetch, Request } = fetchOn(p);
  fetch(typeof input === 'function' ? input(Request) : input, options);
  await tick();
  return p.last('open').params.referer;
}

test('fetch referrerPolicy wins over the meta policy, from the options and from a Request', async () => {
  assert.strictEqual(await fetchReferer('/x', { referrerPolicy: 'no-referrer' }), '');
  assert.strictEqual(await fetchReferer('/x', { referrerPolicy: 'origin' }), 'https://example.com/');
  assert.strictEqual(await fetchReferer((R) => new R('/x', { referrerPolicy: 'no-referrer' })), '');
  assert.strictEqual(await fetchReferer((R) => new R(new R('/x', { referrerPolicy: 'no-referrer' })).clone()), '');
  assert.strictEqual(await fetchReferer('/x', { referrerPolicy: 'unsafe-url' }, [['referrer', 'no-referrer']]), 'https://example.com/a/b?q=1');
  assert.strictEqual(await fetchReferer('/x', { referrerPolicy: '' }, [['referrer', 'no-referrer']]), '');
});

test('fetch with an empty referrer sends none, from the options and from a Request', async () => {
  assert.strictEqual(await fetchReferer('/x', { referrer: '' }), '');
  assert.strictEqual(await fetchReferer((R) => new R('/x', { referrer: '' })), '');
  assert.strictEqual(await fetchReferer((R) => new R(new R('/x', { referrer: '' }))), '');
  assert.strictEqual(await fetchReferer('/x'), 'https://example.com/a/b?q=1');
});

test('fetch with an address of the own origin as referrer claims it, from the options and from a Request', async () => {
  const claim = 'https://example.com/other?x=1';
  assert.strictEqual(await fetchReferer('/x', { referrer: claim + '#part' }), claim);
  assert.strictEqual(await fetchReferer('/x', { referrer: '/other?x=1' }), claim);
  assert.strictEqual(await fetchReferer('/x', { referrer: 'https://user:secret@example.com/other?x=1' }), claim);
  assert.strictEqual(await fetchReferer((R) => new R('/x', { referrer: claim })), claim);
  assert.strictEqual(await fetchReferer((R) => new R(new R('/x', { referrer: claim })).clone()), claim);
});

test('the referrer policy applies to the claimed address', async () => {
  const claim = 'https://example.com/other';
  assert.strictEqual(await fetchReferer('/x', { referrer: claim, referrerPolicy: 'no-referrer' }), '');
  assert.strictEqual(await fetchReferer('/x', { referrer: claim, referrerPolicy: 'origin' }), 'https://example.com/');
  assert.strictEqual(await fetchReferer('/x', { referrer: claim }, [['referrer', 'no-referrer']]), '');
  assert.strictEqual(await fetchReferer('https://other.example/y', { referrer: claim, referrerPolicy: 'same-origin' }), '');
  const long = 'https://example.com/' + 'a'.repeat(4096);
  assert.strictEqual(await fetchReferer('/x', { referrer: long }), 'https://example.com/');
});

test('fetch with a referrer of another origin or about:client claims the page itself', async () => {
  const own = 'https://example.com/a/b?q=1';
  assert.strictEqual(await fetchReferer('/x', { referrer: 'https://other.example/secret' }), own);
  assert.strictEqual(await fetchReferer('/x', { referrer: 'http://example.com/a' }), own);
  assert.strictEqual(await fetchReferer('/x', { referrer: 'about:client' }), own);
  assert.strictEqual(await fetchReferer('/x', { referrer: 'data:text/plain,x' }), own);
});

test('fetch with a referrer that cannot be parsed is a TypeError, and nothing is sent', async () => {
  const p = page({ location: deep });
  const { fetch, Request } = fetchOn(p);
  assert.throws(() => new Request('/x', { referrer: 'https://[' }), TypeError);
  await assert.rejects(fetch('/x', { referrer: 'https://[' }), TypeError);
  await tick();
  assert.deepStrictEqual(p.methods(), []);
});

test('a page address over 4096 characters is cut to the origin, as a browser does', async () => {
  const at = (length) => {
    const href = 'https://example.com/' + 'a'.repeat(length - 'https://example.com/'.length);
    return { href, location: { protocol: 'https:', hostname: 'example.com', port: '', href: href + '#part' } };
  };
  assert.strictEqual(await refererSent({ location: at(4096).location }), at(4096).href);
  assert.strictEqual(await refererSent({ location: at(4097).location }), 'https://example.com/');
});

test('a <base href> of the page resolves the address, without the credentials of the base', async () => {
  const location = { protocol: 'https:', hostname: 'example.com', port: '', href: 'https://example.com/users/5' };
  const sentUrl = async (base, url) => {
    const p = page({ location, base });
    const xhr = new p.window.XMLHttpRequest();
    xhr.open('GET', url);
    xhr.send();
    await tick();
    return p.last('open').params.url;
  };
  assert.strictEqual(await sentUrl('https://example.com/', 'api/x'), 'https://example.com/api/x');
  assert.strictEqual(await sentUrl('https://user:pw@example.com/v2/', 'api/x'), 'https://example.com/v2/api/x');
  assert.strictEqual(await sentUrl(undefined, 'api/x'), 'api/x');
});

// [EN] The address a srcdoc document claims goes through its policies and the length cut like the address of any page.
// [CN] srcdoc 文档使用的地址与任何页面的地址一样，经过其策略与长度截断。
test('the referrer policy and the length limit apply to a srcdoc document', async () => {
  const location = { protocol: 'about:', hostname: '', port: '', href: 'about:srcdoc' };
  const referrer = 'https://example.com/a/b?q=1';
  const sent = (content, url, from) => refererSent({ location, referrer: from || referrer, meta: content ? [['referrer', content]] : [] }, url);
  assert.strictEqual(await sent(''), referrer);
  assert.strictEqual(await sent('origin'), 'https://example.com/');
  assert.strictEqual(await sent('strict-origin'), 'https://example.com/');
  assert.strictEqual(await sent('same-origin', 'https://example.com/y'), referrer);
  assert.strictEqual(await sent('same-origin', 'https://other.example/y'), '');
  assert.strictEqual(await sent('', '/x', 'https://example.com/' + 'a'.repeat(4096)), 'https://example.com/');
});

test('only a srcdoc document claims the referrer it was given', async () => {
  const about = (href) => ({ protocol: 'about:', hostname: '', port: '', href });
  assert.strictEqual(await refererSent({ location: about('about:blank'), referrer: 'https://example.com/parent' }), '');
  assert.strictEqual(await refererSent({ location: about('about:srcdoc') }), '');
  assert.strictEqual(await refererSent({ location: about('about:srcdoc#part'), referrer: 'https://example.com/parent' }), 'https://example.com/parent');
});

// [EN] An app with a web view of its own cancels nothing natively when a page is left. [CN] 使用自有 WebView 的 App 离开页面时原生不会取消请求。
test('pageshow persisted tells native code to abort the open requests, keepalive ones excepted', async () => {
  const p = page();
  const { fetch } = fetchOn(p);
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/slow');
  xhr.send();
  fetch('/kept', { keepalive: true }).catch(() => {}); // rejected by the restored page's error
  await tick();
  const id = p.native.find((call) => call.method === 'open' && call.params.url === '/slow').params.id;
  p.emit('pageshow', { persisted: true });
  assert.deepStrictEqual(p.native.filter((call) => call.method === 'abort').map((call) => call.params), [{ id }]);
});

test('an xhr opened again while its request runs gets the second answer, not the first', async () => {
  for (const sent of [true, false]) {
    const p = page();
    const xhr = new p.window.XMLHttpRequest();
    xhr.open('GET', '/first');
    xhr.send();
    await tick();
    const first = p.last('open').params.id;
    xhr.open('GET', '/second');
    const log = record(xhr);
    const answer = (id, text) => p.answer({ id, readyState: 4, status: 200, statusText: 'OK', headers: {}, responseText: text });
    if (!sent) {
      answer(first, 'first');
      assert.deepStrictEqual(log.callbacks, []);
      assert.strictEqual(Object.keys(p.XHR.cache).length, 0);
      continue;
    }
    xhr.send();
    await tick();
    assert.deepStrictEqual(p.last('abort').params, { id: first });
    answer(first, 'first');
    assert.deepStrictEqual(log.callbacks, []);
    answer(p.last('open').params.id, 'second');
    assert.strictEqual(xhr.responseText, 'second');
  }
});

test('an xhr opened again before the first request was handed over sends only the second', async () => {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/first');
  xhr.send();
  xhr.open('GET', '/second');
  xhr.send();
  await tick();
  assert.deepStrictEqual(p.native.filter((call) => call.method === 'open').map((call) => call.params.url), ['/second']);
});

test('pageshow persisted: a handler that aborts one request and opens another again ends each at most once', async () => {
  const p = page();
  const [first, second, third] = [0, 1, 2].map(() => new p.window.XMLHttpRequest());
  for (const xhr of [first, second, third]) { xhr.open('GET', '/slow'); xhr.send(); }
  await tick();
  const secondLog = record(second);
  const thirdLog = record(third);
  first.onerror = () => { second.abort(); third.open('GET', '/again'); };
  p.emit('pageshow', { persisted: true });
  const ends = (log) => log.callbacks.filter((event) => event === 'loadend').length;
  assert.strictEqual(ends(secondLog), 1);
  assert.strictEqual(ends(thirdLog), 0);
});

test('a request id of Math.random can use all 52 bits', () => {
  const random = Math.random;
  Math.random = () => 0.999999;
  try {
    assert.ok(page().XHR.globalId > Math.pow(2, 51));
  } finally {
    Math.random = random;
  }
});

// [EN] Without an `open` in between there is one request, whatever the page calls. [CN] 中间没有 `open` 时只有一个请求。
test('send twice without open hands over one request and ends once', async () => {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/once');
  const log = record(xhr);
  xhr.send('a');
  xhr.send('a');
  await tick();
  assert.deepStrictEqual(p.methods(), ['open', 'send']);
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 200, statusText: 'OK', headers: {}, responseText: 'ok' });
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'load', 'loadend']);
  assert.strictEqual(Object.keys(p.XHR.cache).length, 0);
});

// [EN] A FileReader the test ends by hand. [CN] 由测试手动结束的 FileReader。
async function withFileReaders(run) {
  const readers = [];
  const before = globalThis.FileReader;
  globalThis.FileReader = class { readAsDataURL() { readers.push(this); } };
  try {
    await run(readers);
  } finally {
    globalThis.FileReader = before;
  }
}

test('an xhr opened again while its Blob body is read: the first request is aborted, never sent', async () => {
  await withFileReaders(async (readers) => {
    const p = page();
    const xhr = new p.window.XMLHttpRequest();
    xhr.open('POST', '/first');
    xhr.send(new Blob(['a']));
    await tick();
    const id = p.last('open').params.id;
    xhr.open('GET', '/second');
    readers[0].onload({ target: { result: 'data:;base64,YQ==' } });
    assert.deepStrictEqual(p.methods(), ['open', 'abort']);
    assert.deepStrictEqual(p.last('abort').params, { id });
    assert.strictEqual(Object.keys(p.XHR.cache).length, 0);
  });
});

test('pageshow persisted: a bridge that throws on abort still leaves the page its error events', async () => {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/slow');
  xhr.send();
  await tick();
  const log = record(xhr);
  const call = p.window.CYLJSBridge.call;
  p.window.CYLJSBridge.call = (module, method, params) => {
    if (method === 'abort') throw new Error('bridge gone');
    call(module, method, params);
  };
  assert.throws(() => p.emit('pageshow', { persisted: true }), /bridge gone/);
  assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'error', 'loadend']);
});

test('fetch of the empty address follows a <base href>', async () => {
  const p = page({ base: 'https://example.com/v2/' });
  const self = { location: p.window.location, fetch: null, document: { querySelector: (s) => (s === 'base[href]' ? {} : null) } };
  // eslint-disable-next-line sonarjs/code-eval -- [EN] the test runs the repository's own script. [CN] 测试执行本仓库自己的脚本。
  const { fetch } = new Function('self', 'XMLHttpRequest', 'setTimeout', fetchSource + '\nreturn { fetch: fetch };')(self, p.window.XMLHttpRequest, setTimeout);
  fetch('').catch(() => {});
  await tick();
  assert.strictEqual(p.last('open').params.url, 'https://example.com/v2/');
});

test('after the switch-off a reused xhr does not show the earlier answer', async () => {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/x');
  xhr.send();
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 200, statusText: 'OK', headers: { a: 'b' }, responseText: 'old' });
  p.XHR.enableAjaxHook(false);
  assert.strictEqual(xhr.responseText, 'old', 'kept until the xhr is opened again');
  xhr.open('GET', '/y');
  assert.deepStrictEqual([xhr.readyState, xhr.status, xhr.responseText, xhr.getAllResponseHeaders()], [0, 0, '', '']);
});

// [EN] As in a browser, the finished request has no `load` or `loadend` once its handler opened the xhr again.
// [CN] 与浏览器一致：处理函数重新 open 该 xhr 后，已完成的请求不再有 `load` 与 `loadend`。
test('an xhr opened again in its readystatechange 4 handler gets no later events of the first request', async () => {
  for (const status of [200, 0]) {
    const p = page();
    const xhr = new p.window.XMLHttpRequest();
    const events = [];
    ['load', 'error', 'loadend'].forEach((type) => xhr.addEventListener(type, () => events.push(type)));
    let again = true;
    xhr.onreadystatechange = () => {
      if (xhr.readyState === 4 && again) {
        again = false;
        xhr.open('GET', '/second');
        xhr.send();
      }
    };
    xhr.open('GET', '/first');
    xhr.send();
    await tick();
    p.answer({ id: p.last('open').params.id, readyState: 4, status, statusText: '', headers: {}, responseText: 'first' });
    assert.deepStrictEqual(events, [], 'status ' + status);
    await tick();
    p.answer({ id: p.last('open').params.id, readyState: 4, status: 200, statusText: 'OK', headers: {}, responseText: 'second' });
    assert.deepStrictEqual(events, ['load', 'loadend']);
  }
});

// [EN] A browser resolves the address at `open`: a route change before the hand-over moves nothing.
// [CN] 浏览器在 `open` 时解析地址：交出请求前的路由变化不影响它。
test('a relative address keeps the page address and base of open', async () => {
  const p = page({ base: 'https://example.com/one/' });
  const based = new p.window.XMLHttpRequest();
  based.open('GET', 'rel');
  based.send();
  p.document.baseURI = 'https://example.com/two/';
  p.window.location.href = 'https://example.com/two/page';
  await tick();
  assert.strictEqual(p.last('open').params.url, 'https://example.com/one/rel');
  assert.strictEqual(p.last('open').params.href, 'https://example.com/a');
  // [EN] Without a base the address goes as written, and native code resolves it against `href`. [CN] 没有 base 时地址按原文发送，原生按 `href` 解析。
  const plain = page();
  const xhr = new plain.window.XMLHttpRequest();
  xhr.open('GET', 'rel');
  xhr.send();
  plain.window.location.href = 'https://example.com/two/page';
  await tick();
  assert.deepStrictEqual([plain.last('open').params.url, plain.last('open').params.href], ['rel', 'https://example.com/a']);
});

test('a Blob or a file of a form that cannot be read ends the request with error', async () => {
  await withFileReaders(async (readers) => {
    const formData = (body, callback, onError) => setTimeout(() => onError(new Error('unreadable')));
    for (const body of [new Blob(['a']), new FormData()]) {
      const p = page({ formData });
      const xhr = new p.window.XMLHttpRequest();
      xhr.open('POST', '/x');
      const log = record(xhr);
      xhr.send(body);
      await tick(30);
      if (body instanceof Blob) readers.pop().onerror();
      assert.deepStrictEqual(log.callbacks, ['readystatechange:4', 'error', 'loadend']);
      assert.deepStrictEqual(p.methods(), ['open', 'abort']);
      assert.strictEqual(Object.keys(p.XHR.cache).length, 0);
    }
  });
});

test('the timeout of a request whose xhr is opened again aborts it without an event', async () => {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.timeout = 20;
  xhr.open('GET', '/a');
  xhr.send();
  await tick();
  const id = p.last('open').params.id;
  xhr.open('GET', '/b');
  const log = record(xhr);
  await tick(60);
  assert.deepStrictEqual(p.last('abort').params, { id, timedOut: true });
  assert.deepStrictEqual(log.callbacks, []);
});

test('a switch-off that waits keeps the hook on while the xhr sends its next request', async () => {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/a');
  xhr.send();
  await tick();
  p.XHR.enableAjaxHook(false);
  xhr.open('GET', '/b');
  xhr.send();
  await tick();
  assert.notStrictEqual(p.window.XMLHttpRequest, p.OriginXhr, 'still hooked after the hand-over');
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 200, statusText: 'OK', headers: {}, responseText: 'b' });
  assert.strictEqual(p.window.XMLHttpRequest, p.OriginXhr);
});

// [EN] A stand-in for XMLHttpRequestUpload that records its events. [CN] 记录事件的 XMLHttpRequestUpload 替身。
function watchUpload(p, xhr) {
  const log = [];
  const upload = {
    dispatchEvent(event) { log.push([event.type, event.loaded, event.total, event.lengthComputable, xhr.readyState]); },
  };
  p.OriginXhr.instances[p.OriginXhr.instances.length - 1].upload = upload;
  return log;
}

test('a body of a known size reports its upload: loadstart when it leaves, then progress, load and loadend', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/echo');
  const log = watchUpload(p, xhr);
  xhr.send('a=é');
  // [EN] In `send` itself. [CN] 在 `send` 内部触发。
  assert.deepStrictEqual(log, [['loadstart', 0, 4, true, 1]]);
  await tick();
  const id = p.last('open').params.id;
  p.answer({ id, readyState: 2, status: 200, statusText: 'OK', headers: {} });
  p.answer({ id, readyState: 4, status: 200, statusText: 'OK', headers: {}, responseText: '' });
  // [EN] The upload ends while the state is still 1. [CN] 上传在状态仍为 1 时结束。
  assert.deepStrictEqual(log, [
    ['loadstart', 0, 4, true, 1], ['progress', 4, 4, true, 1], ['load', 4, 4, true, 1], ['loadend', 4, 4, true, 1],
  ]);
});

test('the size of a binary body is its byte length, and an answer without headers first still ends the upload', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('PUT', '/bytes');
  const log = watchUpload(p, xhr);
  xhr.send(new Uint8Array([1, 2, 3]));
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 201, statusText: 'Created', headers: {}, responseText: '' });
  assert.deepStrictEqual(log.map((entry) => [entry[0], entry[2]]), [['loadstart', 3], ['progress', 3], ['load', 3], ['loadend', 3]]);
});

test('a failed request ends an unfinished upload with its error and loadend, after readystatechange', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/x');
  const log = watchUpload(p, xhr);
  xhr.send('abc');
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 0, statusText: 'offline', errorType: 'error' });
  assert.deepStrictEqual(log.slice(1), [['error', 0, 0, false, 4], ['loadend', 0, 0, false, 4]]);
});

test('no upload events without a body, for GET, for FormData or for a synchronous request', async function () {
  const cases = [['POST', undefined, true], ['GET', 'ignored', true], ['POST', 'sync', false]];
  if (typeof FormData === 'function') cases.push(['POST', new FormData(), true]);
  for (const [method, body, async] of cases) {
    const p = page({ formData: (value, done) => done({}), syncAnswer: (params) => ({ id: params.id, readyState: 4, status: 200, statusText: 'OK', responseText: '' }) });
    const xhr = new p.window.XMLHttpRequest();
    xhr.open(method, '/x', async);
    const log = watchUpload(p, xhr);
    xhr.send(body);
    await tick();
    assert.deepStrictEqual(log, [], method + ' ' + String(body));
  }
});

// [EN] The events of the upload and of the xhr in one list. [CN] 上传与 xhr 的事件记录在同一列表。
function watchBoth(p, xhr) {
  const log = [];
  p.OriginXhr.instances[p.OriginXhr.instances.length - 1].upload = {
    dispatchEvent(event) { log.push('upload ' + event.type); },
  };
  xhr.onreadystatechange = () => log.push('state ' + xhr.readyState);
  ['load', 'error', 'timeout', 'abort', 'loadend'].forEach((type) => { xhr['on' + type] = () => log.push(type); });
  return log;
}

test('abort and timeout end the upload between readystatechange and the event of the xhr', async function () {
  for (const type of ['abort', 'timeout']) {
    const p = page();
    const xhr = new p.window.XMLHttpRequest();
    xhr.open('POST', '/x');
    if (type === 'timeout') xhr.timeout = 1;
    const log = watchBoth(p, xhr);
    xhr.send('abc');
    await tick(20);
    if (type === 'abort') xhr.abort();
    assert.deepStrictEqual(log, ['upload loadstart', 'state 4', 'upload ' + type, 'upload loadend', type, 'loadend'], type);
  }
});

test('an abort right after send, or in the loadstart of the upload, ends it once and sends nothing', async function () {
  for (const inside of [false, true]) {
    const p = page();
    const xhr = new p.window.XMLHttpRequest();
    xhr.open('POST', '/x');
    const log = watchBoth(p, xhr);
    if (inside) {
      p.OriginXhr.instances[0].upload = {
        dispatchEvent(event) { log.push('upload ' + event.type); if (event.type === 'loadstart') xhr.abort(); },
      };
    }
    xhr.send('abc');
    if (!inside) xhr.abort();
    await tick();
    assert.deepStrictEqual(log, ['upload loadstart', 'state 4', 'upload abort', 'upload loadend', 'abort', 'loadend']);
    assert.deepStrictEqual(p.methods(), []);
  }
});

test('after the headers an abort says nothing about the upload, and a reopened xhr ignores the old answer', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/x');
  const log = watchBoth(p, xhr);
  xhr.send('abc');
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 2, status: 200, statusText: 'OK', headers: {} });
  log.length = 0;
  xhr.abort();
  assert.deepStrictEqual(log, ['state 4', 'abort', 'loadend']);

  xhr.open('POST', '/y');
  xhr.send('abc');
  await tick();
  const id = p.last('open').params.id;
  xhr.open('GET', '/z');
  log.length = 0;
  p.answer({ id, readyState: 4, status: 200, statusText: 'OK', headers: {}, responseText: '' });
  assert.deepStrictEqual(log, []);
});

test('an abort in the load of the upload aborts the request, also when the answer is already complete', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/x');
  const log = watchBoth(p, xhr);
  p.OriginXhr.instances[0].upload = {
    dispatchEvent(event) { log.push('upload ' + event.type); if (event.type === 'load') xhr.abort(); },
  };
  xhr.send('abc');
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 200, statusText: 'OK', headers: {}, responseText: 'no' });
  assert.deepStrictEqual(log, ['upload loadstart', 'upload progress', 'upload load', 'state 4', 'abort', 'loadend', 'upload loadend']);
});

// [EN] A stand-in for DOMParser: it records what it was asked and marks a broken XML text. [CN] DOMParser 替身：记录请求内容，并标记损坏的 XML。
function withParser(run) {
  const before = global.DOMParser;
  global.DOMParser = class {
    parseFromString(text, type) {
      // [EN] The error element of a browser's parser is in the XHTML namespace; a page's own `parsererror` is not. [CN] 浏览器解析器的错误元素在 XHTML 命名空间中；页面自己的 `parsererror` 不在。
      const xhtml = 'http://www.w3.org/1999/xhtml';
      return {
        text, type,
        getElementsByTagName: (name) => (name === 'parsererror' && /parsererror|<broken/.test(String(text)) ? [{}] : []),
        getElementsByTagNameNS: (space, name) => (space === xhtml && name === 'parsererror' && text === '<broken' ? [{}] : []),
      };
    }
  };
  return Promise.resolve(run()).finally(function () { global.DOMParser = before; });
}

async function documentFor(contentType, text, override) {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/d');
  xhr.responseType = 'document';
  if (override) xhr.overrideMimeType(override);
  xhr.send();
  await tick();
  assert.strictEqual(p.last('send').params.responseType, 'document');
  const headers = contentType ? { 'Content-Type': contentType } : {};
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 200, statusText: 'OK', headers, responseText: text });
  assert.strictEqual(xhr.response, xhr.responseXML);
  return xhr.response;
}

test('responseXML is null for a request that did not ask for a document', function () {
  return withParser(async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('GET', '/t');
  xhr.send();
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 200, statusText: 'OK', headers: { 'Content-Type': 'application/xml' }, responseText: '<a/>' });
  assert.strictEqual(xhr.responseXML, null);
  });
});

test('open() again drops the document of the earlier answer', function () {
  return withParser(async function () {
    const p = page();
    const xhr = new p.window.XMLHttpRequest();
    xhr.open('GET', '/d');
    xhr.responseType = 'document';
    xhr.send();
    await tick();
    p.answer({ id: p.last('open').params.id, readyState: 4, status: 200, statusText: 'OK', headers: {}, responseText: '<a/>' });
    assert.strictEqual(xhr.responseXML.text, '<a/>');
    xhr.open('GET', '/e');
    assert.strictEqual(xhr.responseXML, null);
  });
});

test('a listener the page adds to xhr.upload gets the progress event', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/x');
  p.OriginXhr.instances[0].upload = new EventTarget();
  const seen = [];
  xhr.upload.addEventListener('progress', (event) => seen.push([event.type, event.loaded, event.total, event.target === xhr.upload]));
  xhr.send('abc');
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 200, statusText: 'OK', headers: {}, responseText: '' });
  assert.deepStrictEqual(seen, [['progress', 3, 3, true]]);
});

test('responseType "document" gives the parsed document of an HTML or XML answer', function () {
  return withParser(async function () {
    assert.strictEqual((await documentFor('text/html; charset=utf-8', '<p>a</p>')).type, 'text/html');
    assert.strictEqual((await documentFor('application/xml', '<a/>')).type, 'application/xml');
    assert.strictEqual((await documentFor('image/svg+xml', '<svg/>')).type, 'image/svg+xml');
    assert.strictEqual((await documentFor('text/xml', '<a/>')).type, 'text/xml');
    assert.strictEqual((await documentFor('application/xhtml+xml', '<a/>')).type, 'application/xhtml+xml');
    assert.strictEqual((await documentFor('application/atom+xml', '<a/>')).type, 'application/xml');
    assert.strictEqual((await documentFor(null, '<a/>')).type, 'application/xml');
    assert.strictEqual((await documentFor('text/plain', '<a/>', 'text/xml')).text, '<a/>');
    assert.strictEqual(await documentFor('application/json', '{}'), null);
    assert.strictEqual(await documentFor('text/xml', '<broken'), null);
  });
});

const ok = (id, more) => Object.assign({ id, readyState: 4, status: 200, statusText: 'OK', headers: {}, responseText: '' }, more);

test('an answer that starts with a BOM reaches the page without it: text, json and document', function () {
  return withParser(async function () {
    for (const [type, text, read] of [['', '\uFEFF<p>a</p>', (x) => x.responseText], ['json', '\uFEFF{"a":1}', (x) => x.response.a], ['document', '\uFEFF<p>a</p>', (x) => x.response.text]]) {
      const p = page();
      const xhr = new p.window.XMLHttpRequest();
      xhr.open('GET', '/bom');
      xhr.responseType = type;
      xhr.send();
      await tick();
      p.answer(ok(p.last('open').params.id, { headers: { 'Content-Type': 'text/html' }, responseText: text }));
      assert.strictEqual(read(xhr), type === 'json' ? 1 : '<p>a</p>', type);
      // [EN] Only one is taken off. [CN] 只去掉一个。
    }
    assert.strictEqual((await documentFor('text/html', '\uFEFF\uFEFFx')).text, '\uFEFFx');
  });
});

test('an answer without responseText gives no document', function () {
  return withParser(async function () {
    assert.strictEqual(await documentFor('text/html', undefined), null);
    assert.strictEqual(await documentFor('text/xml', null), null);
  });
});

test('where Trusted Types exist one policy named cylwebview is made, at the first document', function () {
  return withParser(async function () {
    const made = [];
    const policy = (name, rules) => { made.push(name); return { createHTML: (text) => ({ trusted: rules.createHTML(text) }) }; };
    // [EN] There before the script runs, as in a browser. [CN] 与浏览器一样，在脚本运行前就存在。
    const p = page({ trustedTypes: { createPolicy: policy } });
    const text = new p.window.XMLHttpRequest();
    text.open('GET', '/t');
    text.send();
    await tick();
    p.answer(ok(p.last('open').params.id, { responseText: 'plain' }));
    assert.strictEqual(text.responseText, 'plain');
    assert.deepStrictEqual(made, [], 'no policy at the start or for a text answer');
    for (let i = 0; i < 2; i++) {
      const xhr = new p.window.XMLHttpRequest();
      xhr.open('GET', '/d');
      xhr.responseType = 'document';
      xhr.send();
      await tick();
      p.answer(ok(p.last('open').params.id, { headers: { 'Content-Type': 'text/html' }, responseText: '<p>' }));
      assert.deepStrictEqual(xhr.response.text, { trusted: '<p>' });
    }
    assert.deepStrictEqual(made, ['cylwebview']);
  });
});

test('a page that refuses the policy has the plain text parsed, with one warning', function () {
  // [EN] The browser decides: it takes a string where Trusted Types are not enforced or a default policy exists. [CN] 由浏览器决定：未强制 Trusted Types 或存在默认策略时接受字符串。
  return withParser(async function () {
    const p = page();
    p.window.trustedTypes = { createPolicy() { throw new TypeError('not in trusted-types'); } };
    const warnings = [];
    const before = console.warn;
    console.warn = (text) => warnings.push(text);
    const read = async () => {
      const xhr = new p.window.XMLHttpRequest();
      xhr.open('GET', '/d');
      xhr.responseType = 'document';
      xhr.send();
      await tick();
      p.answer(ok(p.last('open').params.id, { headers: { 'Content-Type': 'text/html' }, responseText: '<p>' }));
      return xhr.response;
    };
    try {
      for (let i = 0; i < 2; i++) assert.strictEqual((await read()).text, '<p>');
      // [EN] A page that enforces them without a default policy. [CN] 强制执行且没有默认策略的页面。
      global.DOMParser = class { parseFromString() { throw new TypeError('requires TrustedHTML'); } };
      assert.strictEqual(await read(), null);
    } finally {
      console.warn = before;
    }
    assert.strictEqual(warnings.length, 1);
    assert.match(warnings[0], /cylwebview.*not in trusted-types/);
  });
});

test('a switch-off asked for in the loadstart of the upload waits for the request', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  const hooked = p.window.XMLHttpRequest;
  xhr.open('POST', '/x');
  p.OriginXhr.instances[0].upload = { dispatchEvent(event) { if (event.type === 'loadstart') p.XHR.enableAjaxHook(false); } };
  xhr.send('abc');
  assert.strictEqual(p.window.XMLHttpRequest, hooked);
  await tick();
  assert.deepStrictEqual(p.methods(), ['open', 'send']);
  p.answer(ok(p.last('open').params.id));
  assert.strictEqual(p.window.XMLHttpRequest, p.OriginXhr);
});

test('a send which throws while the size is read leaves nothing counted', function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/x');
  const buffer = new ArrayBuffer(4);
  const view = new DataView(buffer);
  structuredClone(buffer, { transfer: [buffer] });
  assert.throws(() => xhr.send(view), TypeError);
  assert.strictEqual(p.window.cylPendingSends, 0);
});

test('open() in the load of the upload keeps the hook for the send() that follows a waiting switch-off', async function () {
  for (const readyState of [2, 4]) {
    const p = page();
    const xhr = new p.window.XMLHttpRequest();
    const hooked = p.window.XMLHttpRequest;
    xhr.open('POST', '/x');
    p.OriginXhr.instances[0].upload = {
      dispatchEvent(event) { if (event.type === 'load') xhr.open('GET', '/next'); },
    };
    xhr.send('abc');
    await tick();
    const id = p.last('open').params.id;
    p.XHR.enableAjaxHook(false);
    p.answer(ok(id, { readyState }));
    if (readyState === 2) p.answer(ok(id));
    assert.strictEqual(p.window.XMLHttpRequest, hooked, String(readyState));
    xhr.send();
    await tick();
    assert.strictEqual(p.last('open').params.url, '/next');
    assert.deepStrictEqual(p.OriginXhr.instances[0].calls, []);
  }
});

test('open() and send() inside the load of the upload, with a complete answer: only the new request goes on', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/x');
  const log = [];
  p.OriginXhr.instances[0].upload = {
    dispatchEvent(event) { if (event.type === 'load') { xhr.open('GET', '/next'); xhr.send(); } },
  };
  xhr.onload = () => log.push(xhr.responseText);
  xhr.send('abc');
  await tick();
  p.answer(ok(p.last('open').params.id, { responseText: 'old' }));
  await tick();
  p.answer(ok(p.last('open').params.id, { responseText: 'new' }));
  assert.deepStrictEqual(log, ['new']);
});

test('open() inside the error event of the upload: the old request fires nothing more', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/x');
  const log = [];
  p.OriginXhr.instances[0].upload = {
    dispatchEvent(event) { log.push('upload ' + event.type); if (event.type === 'error') xhr.open('GET', '/next'); },
  };
  ['error', 'loadend'].forEach((type) => { xhr['on' + type] = () => log.push(type); });
  xhr.send('abc');
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 0, statusText: '', errorType: 'error' });
  assert.deepStrictEqual(log, ['upload loadstart', 'upload error', 'upload loadend']);
  assert.strictEqual(xhr.readyState, 1);
});

test('a second send() without open() raises no second loadstart, whatever the first body was', async function () {
  for (const first of ['abc', null]) {
    const p = page();
    const xhr = new p.window.XMLHttpRequest();
    xhr.open('POST', '/x');
    const log = watchUpload(p, xhr);
    xhr.send(first);
    await tick();
    xhr.send('abcdef');
    await tick();
    p.answer(ok(p.last('open').params.id));
    xhr.send('abcdef');
    assert.strictEqual(log.filter((entry) => entry[0] === 'loadstart').length, first === null ? 0 : 1, String(first));
  }
});

test('two send() calls in one turn raise one loadstart', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/x');
  const log = watchUpload(p, xhr);
  xhr.send('abc');
  xhr.send('abcdef');
  await tick();
  assert.strictEqual(log.filter((entry) => entry[0] === 'loadstart').length, 1);
});

test('no upload events for HEAD; a status 0 without errorType ends the upload with error', async function () {
  const head = page();
  let xhr = new head.window.XMLHttpRequest();
  xhr.open('HEAD', '/x');
  let log = watchUpload(head, xhr);
  xhr.send('abc');
  assert.deepStrictEqual(log, []);

  const p = page();
  xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', '/x');
  log = watchUpload(p, xhr);
  xhr.send('abc');
  await tick();
  p.answer({ id: p.last('open').params.id, readyState: 4, status: 0, statusText: '' });
  assert.deepStrictEqual(log.map((entry) => entry[0]), ['loadstart', 'error', 'loadend']);
});

test('the upload size of a view, a Blob, URLSearchParams and a Document', async function () {
  const before = [global.Document, global.XMLSerializer, global.FileReader];
  // [EN] The Blob is read after `send`; this test looks at the size only. [CN] Blob 在 `send` 之后读取；本测试只看大小。
  global.FileReader = class { readAsDataURL() {} };
  global.Document = class {};
  global.XMLSerializer = class { serializeToString() { return '<a>é</a>'; } };
  try {
    for (const [body, size] of [[new Uint8Array(10).subarray(3, 6), 3], [new Blob(['é1']), 3], [new URLSearchParams({ a: 'é' }), 8], [new global.Document(), 9]]) {
      const p = page();
      const xhr = new p.window.XMLHttpRequest();
      xhr.open('POST', '/x');
      const log = watchUpload(p, xhr);
      xhr.send(body);
      assert.deepStrictEqual(log, [['loadstart', 0, size, true, 1]], String(body));
      await tick();
    }
  } finally {
    [global.Document, global.XMLSerializer, global.FileReader] = before;
  }
});

test('an XML answer with its own parsererror element is still a document', function () {
  return withParser(async function () {
    assert.strictEqual((await documentFor('text/xml', '<parsererror/>')).text, '<parsererror/>');
  });
});

test('overrideMimeType() before open() holds for the request', async function () {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.overrideMimeType('text/plain;charset=gbk');
  for (let i = 0; i < 2; i++) {
    xhr.open('GET', '/x');
    xhr.send();
    await tick();
    assert.deepStrictEqual(p.last('overrideMimeType').params, { id: p.last('open').params.id, mimetype: 'text/plain;charset=gbk' });
    p.answer(ok(p.last('open').params.id));
  }
});

test('the old timeout does not take the hook off between open() and send()', async () => {
  const p = page();
  const xhr = new p.window.XMLHttpRequest();
  xhr.timeout = 20;
  xhr.open('GET', '/a');
  xhr.send();
  await tick();
  const id = p.last('open').params.id;
  p.XHR.enableAjaxHook(false);
  xhr.open('GET', '/b');
  await tick(60);
  assert.deepStrictEqual(p.last('abort').params, { id, timedOut: true });
  xhr.send();
  await tick();
  assert.strictEqual(p.last('open').params.url.endsWith('/b'), true);
});
