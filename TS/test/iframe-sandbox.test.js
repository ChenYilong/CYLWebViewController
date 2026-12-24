'use strict';
/*
 * [EN] The bridge script leaves the `sandbox` of a page's iframes as the page wrote it. Run:
 *      `node --test TS/test/iframe-sandbox.test.js`.
 * [CN] 桥接脚本保持页面写的 iframe `sandbox` 不变。运行：`node --test TS/test/iframe-sandbox.test.js`。
 */
const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const root = path.join(__dirname, '..', '..');
const bundles = require(path.join(root, 'scripts', 'sync-bridge-js.js'));

// [EN] A frame element whose `sandbox` is an accessor of its prototype, as in a browser. [CN] 与浏览器一致：`sandbox` 是原型上的访问器。
function run(script) {
  function Frame(sandbox) { this.attributes = sandbox === undefined ? {} : { sandbox }; }
  Frame.prototype.getAttribute = function (name) { return name in this.attributes ? this.attributes[name] : null; };
  Frame.prototype.setAttribute = function (name, value) { this.attributes[name] = String(value); };
  Object.defineProperty(Frame.prototype, 'sandbox', {
    configurable: true,
    get() { return this.getAttribute('sandbox') || ''; },
    set(value) { this.setAttribute('sandbox', value); },
  });
  const parsed = [new Frame(''), new Frame('allow-forms'), new Frame()];
  const ready = [];
  function Doc() {}
  Object.defineProperty(Doc.prototype, 'cookie', { configurable: true, get() { return ''; }, set() {} });
  const document = new Doc();
  Object.assign(document, {
    createEvent() { return { initEvent(name) { this.type = name; } }; },
    dispatchEvent() {}, getElementsByTagName() { return []; },
    addEventListener(type, listener) { if (type === 'DOMContentLoaded') ready.push(listener); },
    querySelectorAll(selector) { return selector === 'iframe' ? parsed : []; },
    createElement(tag) { return tag === 'iframe' ? new Frame() : { setAttribute() {}, style: {} }; },
  });
  const window = {
    document, Document: Doc, HTMLDocument: Doc, console,
    location: { href: 'https://example.com/a', origin: 'https://example.com' },
    navigator: { userAgent: 'test' },
    addEventListener() {}, postMessage() {},
    setTimeout, clearTimeout, JSON, Promise, Date, Math,
    XMLHttpRequest: function () {}, FormData: function () {}, Blob: function () {}, File: function () {},
    FileReader: function () {}, Event: function () {}, HTMLFormElement: function () {}, HTMLIFrameElement: Frame,
    prompt: () => '', atob, btoa, TextEncoder, URL,
  };
  window.window = window;
  window.self = window;
  window.top = window;
  window.parent = window;
  vm.createContext(window);
  vm.runInContext(script, window);
  ready.forEach((listener) => listener());
  return { document, parsed };
}

for (const build of ['buildScript', 'buildAjaxHookScript']) {
  test(`${build}: the sandbox of the page's iframes is not changed`, () => {
    const { document, parsed } = run(bundles[build]());
    assert.deepStrictEqual(parsed.map((frame) => frame.getAttribute('sandbox')), ['', 'allow-forms', null]);
    for (const value of ['', 'allow-forms']) {
      const frame = document.createElement('iframe');
      frame.sandbox = value;
      assert.strictEqual(frame.getAttribute('sandbox'), value);
    }
  });
}
