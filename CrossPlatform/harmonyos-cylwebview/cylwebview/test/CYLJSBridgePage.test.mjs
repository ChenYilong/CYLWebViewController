// [EN] End to end without a device: the bridge script this package injects (rawfile cylwebview/CYLJSBridge.js) runs in a
//      fake page, wired to the dispatcher as CYLJSBridgeEngine wires it (CYLJSBridgeNative.postMessage, window.prompt,
//      scripts evaluated in the page). The ArkWeb part (CYLJSBridgeEngine.ets, CYLWebView.ets) is not covered.
//      Also: the example's page is the shared demo page.
// [CN] 无设备的端到端测试：本包注入的桥接脚本（rawfile cylwebview/CYLJSBridge.js）在模拟页面中运行，并按 CYLJSBridgeEngine 的方式
//      接到分发器。ArkWeb 部分（CYLJSBridgeEngine.ets、CYLWebView.ets）不在覆盖范围内。另检查示例页面即共用演示页面。
import './cyl-ts-import.mjs';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';

const { CYLJSBridgeModuleRegister } = await import('../src/main/ets/CYLJSBridgeModule.ts');
const { CYLJSBridgeMessageDispatcher } = await import('../src/main/ets/CYLJSBridgeMessageDispatcher.ts');

const here = (relative) => new URL(relative, import.meta.url);
const bridgeScript = fs.readFileSync(here('../src/main/resources/rawfile/cylwebview/CYLJSBridge.js'), 'utf8');

// The fake page of CrossPlatform/bridge-js/test/conformance.test.js, with the dispatcher as its native side.
function page() {
  const register = new CYLJSBridgeModuleRegister();
  let context;
  const dispatcher = new CYLJSBridgeMessageDispatcher(register, (run) => run(), (script) => vm.runInContext(script, context));
  let ready = 0;
  dispatcher.onFirstMessage = () => { ready++; };
  const cookies = [];
  function Doc() {}
  Object.defineProperty(Doc.prototype, 'cookie', { configurable: true, get() { return cookies.join('; '); }, set(v) { cookies.push(v); } });
  const document = new Doc();
  Object.assign(document, {
    createEvent() { return { initEvent(name) { this.type = name; } }; },
    dispatchEvent() {}, addEventListener() {}, querySelectorAll() { return []; }, getElementsByTagName() { return []; },
    createElement() { return { setAttribute() {}, style: {} }; },
  });
  const window = {
    document, Document: Doc, HTMLDocument: Doc, console,
    location: { href: 'resource://rawfile/web/index.html', origin: 'resource://rawfile' },
    navigator: { userAgent: 'test' },
    addEventListener() {}, postMessage() {},
    setTimeout, clearTimeout, JSON, Promise, Date, Math,
    XMLHttpRequest: function () {}, FormData: function () {}, Blob: function () {}, File: function () {},
    FileReader: function () {}, Event: function () {}, HTMLFormElement: function () {}, HTMLIFrameElement: function () {},
    Element: function () {}, Node: function () {},
    // CYLJSBridgeEngine.handlePrompt: the answer, or '' for none.
    prompt(key, text) { return key === 'CYLJSBridge' ? dispatcher.handleSyncCall(text) ?? '' : null; },
    CYLJSBridgeNative: { postMessage(text) { dispatcher.dispatchMessageFromJS(text); } },
  };
  window.window = window; window.self = window; window.top = window; window.parent = window;
  context = vm.createContext(window);
  vm.runInContext(bridgeScript, context, { filename: 'CYLJSBridge.js' });
  return { window, register, dispatcher, isReady: () => ready };
}

function demoModule(dispatcher) {
  return {
    moduleName: 'demo',
    methods: new Map([
      ['echo', (params, callback) => callback?.(params)],
      ['deviceInfo', (params, callback) => callback?.({ platform: 'harmonyos' })],
      ['sendEvent', (params) => dispatcher.dispatchEvent(params?.name ?? 'demoEvent', { from: 'native' })],
      ['silent', () => {}],
    ]),
  };
}

test('the script makes the bridge ready with its first message', () => {
  const p = page();
  assert.ok(p.window.CYLJSBridge);
  assert.equal(p.window.CYLJSBridge, p.window.CYLJSBridge);
  assert.equal(p.isReady(), 1);
});

test('call: the page gets the answer of the module', () => {
  const p = page();
  p.register.registerModule(demoModule(p.dispatcher));
  let answer;
  const text = 'hello "bridge" \n 你好 \u2028 </script>';
  p.window.CYLJSBridge.call('demo', 'echo', { text }, (data) => { answer = data; });
  assert.equal(answer.text, text);
});

test('syncCall: the page gets the answer, or null when there is none', () => {
  const p = page();
  p.register.registerModule(demoModule(p.dispatcher));
  assert.equal(p.window.CYLJSBridge.syncCall('demo', 'deviceInfo', {}).platform, 'harmonyos');
  assert.equal(p.window.CYLJSBridge.syncCall('demo', 'silent', {}), null);
  assert.equal(p.window.CYLJSBridge.syncCall('none', 'deviceInfo', {}), null);
});

test('event: a listener of the page gets the event a module sends', () => {
  const p = page();
  p.register.registerModule(demoModule(p.dispatcher));
  let got;
  p.window.CYLJSBridge.on('demoEvent', (data) => { got = data; });
  p.window.CYLJSBridge.call('demo', 'sendEvent', { name: 'demoEvent' });
  assert.equal(got.from, 'native');
});

test('the example page is the shared demo page', () => {
  const shared = fs.readFileSync(here('../../../../Example-Shared/web/index.html'));
  const copy = fs.readFileSync(here('../../entry/src/main/resources/rawfile/web/index.html'));
  assert.ok(shared.equals(copy), 'copy Example-Shared/web/index.html to entry/src/main/resources/rawfile/web/index.html');
});
