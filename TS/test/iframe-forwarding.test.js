'use strict';
/*
 * [EN] Which frame gets which native message (TS/src/util/CYLJSBridgeUtil.ts and TS/src/bridge/CYLJSBridge.ts) in a fake
 *      tree of windows. Run: `node --test TS/test/iframe-forwarding.test.js`.
 * [CN] 在模拟的窗口树中测试哪个 frame 收到哪条原生消息。运行：`node --test TS/test/iframe-forwarding.test.js`。
 */
const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');
const ts = require(path.join(__dirname, '..', 'node_modules', 'typescript'));

function load(file) {
  const output = ts.transpileModule(fs.readFileSync(path.join(__dirname, '..', 'src', file), 'utf8'), {
    compilerOptions: { target: ts.ScriptTarget.ES2017, module: ts.ModuleKind.ESNext },
  }).outputText;
  return output.replace(/^import .*$/gm, '').replace(/^export /gm, '');
}
const source = load('util/CYLJSBridgeUtil.ts') + load('bridge/CYLJSBridge.ts') + '\nreturn { CYLJSBridge, CYLJSBridgeIframe };';

// [EN] Windows that deliver `postMessage` as a browser does: only to a matching target origin, with the sender in
//      `source`. Every window runs its own copy of the bridge. [CN] 按浏览器方式投递 postMessage 的窗口，每个窗口运行一份桥。
function tree(topOrigin) {
  let running = null;
  function make(origin, parent) {
    const listeners = [];
    const win = [];
    Object.assign(win, {
      location: { origin },
      parent,
      seen: [],
      ajax: [],
      answers: [],
      events: [],
      addEventListener(type, listener) { listeners.push(listener); },
      deliver(data, from) {
        win.seen.push(data);
        const before = running;
        running = win;
        listeners.forEach((listener) => listener({ data, source: from }));
        running = before;
      },
      postMessage(data, target) {
        if (target === '*' || target === origin) win.deliver(data, running);
      },
    });
    win.frames = win;
    win.top = parent ? parent.top : win;
    if (parent) parent.push(win);
    const webkit = { messageHandlers: { CYLJSBridgeMessage: { postMessage(message) { win.lastMessage = message; } } } };
    win.webkit = webkit;
    const document = { querySelectorAll: () => win.map((child) => ({ contentWindow: child })) };
    const lib = new Function('window', 'document', 'CYL', source)(win, document,
      { MessageType: { Callback: 'callback', Event: 'event' } });
    win.CYLJSBridge = new lib.CYLJSBridge();
    win._CYLJSBridgeXHR = { setProperties(text) { win.ajax.push(text); } };
    lib.CYLJSBridgeIframe.addMessageListener();
    lib.CYLJSBridgeIframe.addAjaxMessageListener();
    win.iframe = lib.CYLJSBridgeIframe;
    win.call = () => {
      win.CYLJSBridge.call('demo', 'who', {}, (data) => win.answers.push(data));
      return win.lastMessage.callbackId;
    };
    win.CYLJSBridge.on('tick', (data) => win.events.push(data));
    return win;
  }
  const top = make(topOrigin, null);
  const same = make('https://a.test', top);
  const nested = make('https://a.test', same);
  const other = make('https://other.test', top);
  // [EN] Native code runs its script in the top page. [CN] 原生在顶层页面执行脚本。
  const fromNative = (action) => { running = top; action(); running = null; };
  const answer = (callbackId, data, frameOrigin) => fromNative(() => top.CYLJSBridge._handleMessageFromNative(
    JSON.stringify({ messageType: 'callback', callbackId, data, frameOrigin })));
  const post = (from, to, data) => { running = from; to.deliver(data, from); running = null; };
  return { top, same, nested, other, answer, fromNative, post };
}

test('a frame of another origin sees nothing of the top page answers', () => {
  const t = tree('https://a.test');
  t.answer(t.top.call(), { secret: 1 }, 'https://a.test');
  t.fromNative(() => t.top.iframe.dispatchMessage(JSON.stringify({ ajaxType: 1, id: 1, responseText: 'secret', frameOrigin: 'https://a.test' })));
  assert.deepStrictEqual(t.top.answers, [{ secret: 1 }]);
  assert.deepStrictEqual(t.other.seen, []);
});

test('each frame still gets its own answers, nested ones too', () => {
  const t = tree('https://a.test');
  t.answer(t.other.call(), { mine: 'other' }, 'https://other.test');
  t.answer(t.nested.call(), { mine: 'nested' }, 'https://a.test');
  t.fromNative(() => t.top.iframe.dispatchMessage(JSON.stringify({ ajaxType: 1, id: 2, frameOrigin: 'https://other.test' })));
  assert.deepStrictEqual(t.other.answers, [{ mine: 'other' }]);
  assert.deepStrictEqual(t.nested.answers, [{ mine: 'nested' }]);
  assert.strictEqual(t.other.ajax.length, 1);
  assert.strictEqual(t.nested.seen.length, 1, 'the top page posts to it directly, once');
});

test('an answer the top page does not forward: opaque origin; without frameOrigin only its own origin gets it', () => {
  const t = tree('https://a.test');
  t.answer('cb_opaque', {}, 'null');
  assert.strictEqual(t.same.seen.length + t.other.seen.length, 0);
  t.answer('cb_old_native', {}, undefined);
  assert.strictEqual(t.same.seen.length, 1);
  assert.strictEqual(t.nested.seen.length, 1);
  assert.strictEqual(t.other.seen.length, 0);
  const file = tree('file://');
  file.answer('cb_file', {}, undefined);
  assert.strictEqual(file.same.seen.length + file.other.seen.length, 0);
});

test('a message of a frame is no native message, neither for the top page nor for a sibling', () => {
  const t = tree('https://a.test');
  const topCall = t.top.call();
  const sameCall = t.same.call();
  const forged = (callbackId) => JSON.stringify({ messageType: 'callback', callbackId, data: 'forged' });
  t.post(t.other, t.top, forged(topCall));
  t.post(t.other, t.same, forged(sameCall));
  t.post(t.other, t.top, JSON.stringify({ messageType: 'event', eventName: 'tick', data: 'forged' }));
  t.post(t.other, t.same, JSON.stringify({ ajaxType: 1, id: 1 }));
  assert.deepStrictEqual([t.top.answers, t.same.answers, t.top.events, t.same.ajax], [[], [], [], []]);
});

test('events go to every frame', () => {
  const t = tree('https://a.test');
  t.fromNative(() => t.top.CYLJSBridge._handleMessageFromNative(JSON.stringify({ messageType: 'event', eventName: 'tick', data: 7 })));
  assert.deepStrictEqual([t.top.events, t.same.events, t.nested.events, t.other.events], [[7], [7], [7], [7]]);
});

test('the top page applies an answer only when it is for the main frame', () => {
  const t = tree('https://a.test');
  const id = t.top.call();
  t.answer(id, 'for a frame', 'https://other.test');
  assert.deepStrictEqual(t.top.answers, [], 'the same id in a frame does not resolve the top page call');
  assert.strictEqual(t.other.seen.length, 1);
  t.answer(id, 'mine', 'https://a.test');
  assert.deepStrictEqual(t.top.answers, ['mine']);
});

test('an answer that native code runs in a frame stays there', () => {
  const t = tree('https://a.test');
  const id = t.other.call();
  t.fromNative(() => t.other.CYLJSBridge._handleMessageFromNative(
    JSON.stringify({ messageType: 'callback', callbackId: id, data: 'direct', frameOrigin: 'https://other.test' })));
  assert.deepStrictEqual(t.other.answers, ['direct']);
  assert.strictEqual(t.top.seen.length + t.same.seen.length, 0);
});

// [EN] Android answers the calling frame itself, on the object the message was posted to (CrossPlatform/bridge-js shim).
// [CN] Android 直接在发消息所用的对象上应答调用 frame（CrossPlatform/bridge-js 垫片）。
test('an answer that arrives on the native object is handled in that frame', () => {
  const listeners = [];
  const handled = [];
  const window = {
    CYLJSBridgeNative: { postMessage() {}, addEventListener(type, listener) { if (type === 'message') listeners.push(listener); } },
    CYLJSBridge: { _handleMessageFromNative(text) { handled.push(['bridge', text]); } },
    _CYLJSBridgeXHR: { setProperties(text) { handled.push(['ajax', text]); } },
  };
  new Function('window', fs.readFileSync(path.join(__dirname, '..', '..', 'CrossPlatform', 'bridge-js', 'CYLJSBridgeShim.js'), 'utf8'))(window);
  const callback = JSON.stringify({ messageType: 'callback', callbackId: 'a', data: { ajaxType: 1 } });
  const state = JSON.stringify({ ajaxType: 1, id: 2, readyState: 4 });
  listeners.forEach((listener) => { listener({ data: callback }); listener({ data: state }); listener({ data: 'not json' }); });
  assert.deepStrictEqual(handled, [['bridge', callback], ['ajax', state]]);
});

test('an answer for an about: frame stays with frames of the top origin, and the top page does not take it', () => {
  const t = tree('https://a.test');
  const id = t.top.call();
  t.answer(id, 'for a srcdoc frame', 'about:');
  assert.deepStrictEqual(t.top.answers, []);
  assert.strictEqual(t.same.seen.length, 1);
  assert.strictEqual(t.other.seen.length, 0);
});

test('a page global named frames or length does not stop forwarding', () => {
  const replaced = tree('https://a.test');
  replaced.top.frames = 0;
  replaced.answer('cb_x', {}, 'https://other.test');
  assert.strictEqual(replaced.other.seen.length, 1);
  const longer = tree('https://a.test');
  longer.same.length = 5;
  longer.answer('cb_y', {}, 'https://other.test');
  assert.strictEqual(longer.other.seen.length, 1);
});

test('an answer that arrived on the native object is not passed on', () => {
  const t = tree('https://a.test');
  t.fromNative(() => t.top.CYLJSBridge._handleMessageFromNative(JSON.stringify({ messageType: 'callback', callbackId: 'cb_late', data: 1 }), true));
  assert.strictEqual(t.same.seen.length + t.nested.seen.length, 0);
});

test('the shim marks what arrives on the native object as direct', () => {
  const listeners = [];
  const handled = [];
  const window = {
    CYLJSBridgeNative: { postMessage() {}, addEventListener(type, listener) { listeners.push(listener); } },
    CYLJSBridge: { _handleMessageFromNative(text, direct) { handled.push(direct); } },
    _CYLJSBridgeXHR: { setProperties(text, direct) { handled.push(direct); } },
  };
  new Function('window', fs.readFileSync(path.join(__dirname, '..', '..', 'CrossPlatform', 'bridge-js', 'CYLJSBridgeShim.js'), 'utf8'))(window);
  listeners.forEach((listener) => { listener({ data: '{"messageType":"callback"}' }); listener({ data: '{"ajaxType":1}' }); });
  assert.deepStrictEqual(handled, [true, true]);
});

// [EN] `window[2]` can also be a frame or element of that name or id: only real frames count. [CN] `window[2]` 也可能是同名（或同 id）的 frame 或元素：只计真实的子 frame。
test('a frame named with a number is not reached twice', () => {
  const t = tree('https://a.test');
  const named = Object.create(Array.prototype);
  named[t.top.length] = t.same;
  Object.setPrototypeOf(t.top, named);
  t.fromNative(() => t.top.CYLJSBridge._handleMessageFromNative(JSON.stringify({ messageType: 'event', eventName: 'tick', data: 7 })));
  assert.deepStrictEqual(t.same.events, [7]);
});

// [EN] `window.location.origin` of a custom scheme page is `myapp://`, without the host native code names. [CN] 自定义 scheme 页面的 `window.location.origin` 为 `myapp://`，不含原生给出的主机。
test('a top page whose origin is a custom scheme without a host takes answers of that scheme only', () => {
  const takes = (own, frameOrigin) => tree(own).top.iframe.isForThisFrame({ frameOrigin });
  assert.strictEqual(takes('myapp://', 'myapp://home'), true);
  assert.strictEqual(takes('myapp://', 'otherapp://home'), false);
  assert.strictEqual(takes('myapp://', 'https://a.test'), false);
  assert.strictEqual(takes('myapp://', 'about:'), false);
  assert.strictEqual(takes('https://a.test', 'https://b.test'), false);
  assert.strictEqual(takes('https://', 'https://b.test'), false);
  assert.strictEqual(takes('http://', 'http://b.test'), false);
  assert.strictEqual(takes('myapp://one', 'myapp://two'), false);
});
