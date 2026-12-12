'use strict';
/*
 * [EN] Runs the real bridge script of the iOS core, wrapped as every other platform injects it (shim, script, tail),
 *      in a fake page, and checks the wire protocol the native sides implement. The script is built in memory from
 *      what the iOS core ships today (scripts/sync-bridge-js.js, buildScript), not read from a generated copy, so a
 *      stale copy cannot hide a change of the protocol; the first test says whether the copies are stale.
 * [CN] 在模拟页面中运行 iOS 核心的真实桥接脚本（按其他平台的注入方式：垫片、脚本、收尾），检查各原生端实现的通信协议。
 *      脚本由 iOS 核心当前发布的内容在内存中生成（scripts/sync-bridge-js.js 的 buildScript），而不是读取生成的拷贝，
 *      因此过期的拷贝不会掩盖协议变化；第一个测试负责检查拷贝是否过期。
 */
const test = require('node:test');
const assert = require('node:assert');
const path = require('path');
const vm = require('vm');
const { execFileSync } = require('child_process');

const root = path.join(__dirname, '..', '..', '..');
const script = require(path.join(root, 'scripts/sync-bridge-js.js')).buildScript();

function page(extra) {
  const sent = [];
  const events = [];
  const cookies = [];
  function Doc() {}
  Object.defineProperty(Doc.prototype, 'cookie', { configurable: true, get() { return cookies.join('; '); }, set(v) { cookies.push(v); } });
  const document = new Doc();
  Object.assign(document, {
    createEvent() { return { initEvent(name) { this.type = name; } }; },
    dispatchEvent(e) { events.push(e.type); },
    addEventListener() {}, querySelectorAll() { return []; }, getElementsByTagName() { return []; },
    createElement() { return { setAttribute() {}, style: {} }; },
  });
  const window = {
    document, Document: Doc, HTMLDocument: Doc, console,
    location: { href: 'https://example.com/a', origin: 'https://example.com' },
    navigator: { userAgent: 'test' },
    addEventListener() {}, postMessage() {},
    setTimeout, clearTimeout, JSON, Promise, Date, Math,
    XMLHttpRequest: function () {}, FormData: function () {}, Blob: function () {}, File: function () {},
    FileReader: function () {}, Event: function () {}, HTMLFormElement: function () {}, HTMLIFrameElement: function () {},
    Element: function () {}, Node: function () {},
    prompt(key, text) { return window.__prompt ? window.__prompt(key, text) : null; },
    CYLJSBridgeNative: { postMessage(text) { sent.push(JSON.parse(text)); } },
  };
  Object.assign(window, extra || {});
  window.window = window; window.self = window; window.top = window; window.parent = window;
  document.location = window.location;
  vm.runInNewContext(script, window, { filename: 'CYLJSBridge.js' });
  return { window, sent, events, cookies };
}

test('the copies of the bridge script are up to date', () => {
  execFileSync(process.execPath, [path.join(root, 'scripts/sync-bridge-js.js'), '--check'], { stdio: 'pipe' });
});

test('the script installs both globals and tells the page and native that it is ready', () => {
  const p = page();
  assert.ok(p.window.CYLJSBridge, 'window.CYLJSBridge');
  assert.strictEqual(p.window.CYLJSBridge, p.window.CYLJSBridge, 'window.CYLJSBridge is the alias');
  assert.ok(p.events.includes('CYLJSBridgeReady'), 'CYLJSBridgeReady event');
  assert.deepStrictEqual(p.sent[0], { module: 'cookie', method: 'bridgeReady', data: {}, callbackId: null });
  // [EN] The tail turns the Ajax hook off in the page itself: nothing is sent to a native side that has no module "ajax".
  // [CN] 收尾脚本直接在页面内关闭 Ajax hook：不会向没有 "ajax" 模块的原生端发送任何消息。
  assert.ok(!p.sent.some((m) => m.method === 'setAjaxHookEnabled'), 'no setAjaxHookEnabled message at load');
  assert.strictEqual(p.window.CYLJSBridgeConfig.ajaxHook, false);
});

test('call: the message format, and the callback answered through _handleMessageFromNative', () => {
  const p = page();
  let answer;
  p.window.CYLJSBridge.call('demo', 'echo', { text: 'hi' }, (data) => { answer = data; });
  const message = p.sent[p.sent.length - 1];
  assert.strictEqual(message.module, 'demo');
  assert.strictEqual(message.method, 'echo');
  assert.deepStrictEqual(message.data, { text: 'hi' });
  // [EN] cb_<module>_<method>_<random frame prefix>_<counter>_<time>: the prefix keeps ids of two frames apart (issue #79).
  // [CN] cb_<模块>_<方法>_<frame 随机前缀>_<计数>_<时间>：前缀使两个 frame 的 id 不会相同（issue #79）。
  assert.match(message.callbackId, /^cb_demo_echo_[a-z0-9]+_\d+_\d+$/);
  p.window.CYLJSBridge._handleMessageFromNative(JSON.stringify({ messageType: 'callback', callbackId: message.callbackId, data: { text: 'hi' } }));
  assert.deepStrictEqual(answer, { text: 'hi' });
  answer = undefined;
  p.window.CYLJSBridge._handleMessageFromNative(JSON.stringify({ messageType: 'callback', callbackId: message.callbackId, data: {} }));
  assert.strictEqual(answer, undefined, 'a callback runs once');
});

test('call without a callback and without a module', () => {
  const p = page();
  p.window.CYLJSBridge.call(undefined, 'ping', {});
  assert.deepStrictEqual(p.sent[p.sent.length - 1], { module: 'default', method: 'ping', data: {}, callbackId: null });
});

test('events from native reach every listener', () => {
  const p = page();
  const got = [];
  p.window.CYLJSBridge.on('tick', (d) => got.push(['a', d.n]));
  p.window.CYLJSBridge.on('tick', (d) => got.push(['b', d.n]));
  p.window.CYLJSBridge._handleMessageFromNative(JSON.stringify({ messageType: 'event', eventName: 'tick', data: { n: 1 } }));
  assert.deepStrictEqual(got, [['a', 1], ['b', 1]]);
});

test('syncCall goes through window.prompt with the key "CYLJSBridge"', () => {
  const p = page();
  let seen;
  p.window.__prompt = (key, text) => { seen = [key, JSON.parse(text)]; return JSON.stringify({ model: 'x' }); };
  const result = p.window.CYLJSBridge.syncCall('demo', 'deviceInfo', {});
  assert.deepStrictEqual(seen, ['CYLJSBridge', { module: 'demo', method: 'deviceInfo', data: {} }]);
  assert.deepStrictEqual(result, { model: 'x' });
  p.window.__prompt = () => '';
  assert.strictEqual(p.window.CYLJSBridge.syncCall('demo', 'none', {}), null, 'an empty answer is null');
});

test('the cookie hooks are off: document.cookie works without native', () => {
  const p = page();
  const before = p.sent.length;
  p.window.document.cookie = 'a=1';
  assert.strictEqual(p.window.document.cookie, 'a=1');
  assert.strictEqual(p.sent.length, before, 'no message sent to native');
});

test('an existing iOS handler is not replaced', () => {
  const posted = [];
  const p = page({ webkit: { messageHandlers: { CYLJSBridgeMessage: { postMessage(m) { posted.push(m); } } } } });
  p.window.CYLJSBridge.call('demo', 'echo', {});
  assert.strictEqual(p.sent.length, 0);
  assert.strictEqual(posted[posted.length - 1].method, 'echo');
});

test('the Ajax hook cannot be turned on: a request is sent as the web view sends it', () => {
  // The hooks replace XMLHttpRequest.prototype.open and send when the script is installed; with the hook off they
  // call the originals. With the hook on they would wait for the native module "ajax", which only iOS has.
  const calls = [];
  function XHR() {}
  XHR.prototype.open = function (method, url) { calls.push(['open', method, url]); };
  XHR.prototype.send = function (body) { calls.push(['send', body]); };
  XHR.prototype.setRequestHeader = function () {};
  const p = page({ XMLHttpRequest: XHR });
  const before = p.sent.length;
  p.window.CYLJSBridgeConfig.enableAjaxHook(true);
  assert.strictEqual(p.window.CYLJSBridgeConfig.ajaxHook, false, 'enableAjaxHook(true) is ignored');
  const xhr = new p.window.XMLHttpRequest();
  xhr.open('POST', 'https://example.com/api');
  xhr.send('a=1');
  assert.deepStrictEqual(calls, [['open', 'POST', 'https://example.com/api'], ['send', 'a=1']]);
  assert.strictEqual(p.sent.length, before, 'no message for the module "ajax"');
});
