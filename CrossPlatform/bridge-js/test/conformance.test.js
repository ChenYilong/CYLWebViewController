'use strict';
/*
 * [EN] Runs the real bridge script of the iOS core, wrapped as every other platform injects it (shim, script, tail),
 *      in a fake page, and checks the wire protocol the native sides implement.
 * [CN] 在模拟页面中运行 iOS 核心的真实桥接脚本（按其他平台的注入方式：垫片、脚本、收尾），检查各原生端实现的通信协议。
 */
const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const { execFileSync } = require('child_process');

const root = path.join(__dirname, '..', '..', '..');
const built = path.join(root, 'Example-Android/cylwebview/src/main/assets/cylwebview/CYLJSBridge.js');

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
  vm.runInNewContext(fs.readFileSync(built, 'utf8'), window, { filename: 'CYLJSBridge.js' });
  return { window, sent, events, cookies };
}

test('the copies of the bridge script are up to date', () => {
  execFileSync(process.execPath, [path.join(root, 'scripts/sync-bridge-js.js'), '--check'], { stdio: 'pipe' });
});

test('the script installs both globals and tells the page and native that it is ready', () => {
  const p = page();
  assert.ok(p.window.KKJSBridge, 'window.KKJSBridge');
  assert.strictEqual(p.window.CYLJSBridge, p.window.KKJSBridge, 'window.CYLJSBridge is the alias');
  assert.ok(p.events.includes('KKJSBridgeReady'), 'KKJSBridgeReady event');
  assert.deepStrictEqual(p.sent[0], { module: 'cookie', method: 'bridgeReady', data: {}, callbackId: null });
});

test('call: the message format, and the callback answered through _handleMessageFromNative', () => {
  const p = page();
  let answer;
  p.window.KKJSBridge.call('demo', 'echo', { text: 'hi' }, (data) => { answer = data; });
  const message = p.sent[p.sent.length - 1];
  assert.strictEqual(message.module, 'demo');
  assert.strictEqual(message.method, 'echo');
  assert.deepStrictEqual(message.data, { text: 'hi' });
  assert.match(message.callbackId, /^cb_demo_echo_\d+_\d+$/);
  p.window.KKJSBridge._handleMessageFromNative(JSON.stringify({ messageType: 'callback', callbackId: message.callbackId, data: { text: 'hi' } }));
  assert.deepStrictEqual(answer, { text: 'hi' });
  answer = undefined;
  p.window.KKJSBridge._handleMessageFromNative(JSON.stringify({ messageType: 'callback', callbackId: message.callbackId, data: {} }));
  assert.strictEqual(answer, undefined, 'a callback runs once');
});

test('call without a callback and without a module', () => {
  const p = page();
  p.window.KKJSBridge.call(undefined, 'ping', {});
  assert.deepStrictEqual(p.sent[p.sent.length - 1], { module: 'default', method: 'ping', data: {}, callbackId: null });
});

test('events from native reach every listener', () => {
  const p = page();
  const got = [];
  p.window.KKJSBridge.on('tick', (d) => got.push(['a', d.n]));
  p.window.KKJSBridge.on('tick', (d) => got.push(['b', d.n]));
  p.window.KKJSBridge._handleMessageFromNative(JSON.stringify({ messageType: 'event', eventName: 'tick', data: { n: 1 } }));
  assert.deepStrictEqual(got, [['a', 1], ['b', 1]]);
});

test('syncCall goes through window.prompt with the key "KKJSBridge"', () => {
  const p = page();
  let seen;
  p.window.__prompt = (key, text) => { seen = [key, JSON.parse(text)]; return JSON.stringify({ model: 'x' }); };
  const result = p.window.KKJSBridge.syncCall('demo', 'deviceInfo', {});
  assert.deepStrictEqual(seen, ['KKJSBridge', { module: 'demo', method: 'deviceInfo', data: {} }]);
  assert.deepStrictEqual(result, { model: 'x' });
  p.window.__prompt = () => '';
  assert.strictEqual(p.window.KKJSBridge.syncCall('demo', 'none', {}), null, 'an empty answer is null');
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
  const p = page({ webkit: { messageHandlers: { KKJSBridgeMessage: { postMessage(m) { posted.push(m); } } } } });
  p.window.KKJSBridge.call('demo', 'echo', {});
  assert.strictEqual(p.sent.length, 0);
  assert.strictEqual(posted[posted.length - 1].method, 'echo');
});
