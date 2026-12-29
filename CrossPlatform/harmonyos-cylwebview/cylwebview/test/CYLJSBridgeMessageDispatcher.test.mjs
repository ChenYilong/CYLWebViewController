// [EN] The dispatcher of cylwebview: the tests of the Android dispatcher (CYLJSBridgeMessageDispatcherTest.kt), one for
//      one, and the cases JavaScript adds (JSON that is not an object, inherited property names). Run by `node --test`.
// [CN] cylwebview 的分发器：与 Android 分发器的测试一一对应，另加 JavaScript 特有的情形（非对象的 JSON、继承的属性名）。由 `node --test` 运行。
import './cyl-ts-import.mjs';
import { test } from 'node:test';
import assert from 'node:assert/strict';

const { CYLJSBridgeModuleRegister } = await import('../src/main/ets/CYLJSBridgeModule.ts');
const { CYLJSBridgeMessageDispatcher } = await import('../src/main/ets/CYLJSBridgeMessageDispatcher.ts');

function setup() {
  const scripts = [];
  const mainRuns = [];
  const register = new CYLJSBridgeModuleRegister();
  const dispatcher = new CYLJSBridgeMessageDispatcher(register, (run) => { mainRuns.push('main'); run(); }, (script) => scripts.push(script));
  // The JSON the page would get from _handleMessageFromNative.
  const sent = (index = scripts.length - 1) => {
    const script = scripts[index];
    const prefix = 'window.CYLJSBridge&&window.CYLJSBridge._handleMessageFromNative(';
    assert.ok(script.startsWith(prefix) && script.endsWith(')'), script);
    return JSON.parse(JSON.parse(script.slice(prefix.length, -1)));
  };
  return { scripts, mainRuns, register, dispatcher, sent };
}

const demo = (executor) => ({
  moduleName: 'demo',
  methods: new Map([
    ['echo', (params, callback) => callback?.(params)],
    ['silent', () => {}],
    ['empty', (params, callback) => callback?.({})],
  ]),
  methodInvokeMapper: new Map([['oldName', 'other.newName']]),
  methodInvokeExecutor: executor,
});

const other = () => ({
  moduleName: 'other',
  methods: new Map([['newName', (params, callback) => callback?.({ from: 'other' })]]),
});

test('a call is answered with its callback id', () => {
  const t = setup();
  t.register.registerModule(demo());
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"echo","data":{"text":"it\'s \\"quoted\\"\\n"},"callbackId":"cb_demo_echo_1_2"}');
  const message = t.sent();
  assert.equal(message.messageType, 'callback');
  assert.equal(message.callbackId, 'cb_demo_echo_1_2');
  assert.equal(message.data.text, 'it\'s "quoted"\n');
  assert.deepEqual(t.mainRuns, ['main']);
});

test('a call without a callback id sends nothing back', () => {
  const t = setup();
  t.register.registerModule(demo());
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"echo","data":{},"callbackId":null}');
  assert.equal(t.scripts.length, 0);
  assert.deepEqual(t.mainRuns, ['main']);
});

test('an unknown module or method is answered with an error', () => {
  const t = setup();
  t.register.registerModule(demo());
  t.dispatcher.dispatchMessageFromJS('{"module":"none","method":"echo","callbackId":"a"}');
  assert.equal(t.sent().callbackId, 'a');
  assert.equal(t.sent().data.error, 'moduleNotFound');
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"none","callbackId":"b"}');
  assert.equal(t.sent().data.error, 'methodNotFound');
  assert.equal(t.sent().data.message, 'demo.none');
  // The mapper of demo points at a module that is not registered.
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"oldName","callbackId":"c"}');
  assert.equal(t.sent().data.error, 'moduleNotFound');
  assert.equal(t.scripts.length, 3);
  assert.equal(t.mainRuns.length, 0);
});

test('without a callback an unknown module and broken JSON send nothing', () => {
  const t = setup();
  t.dispatcher.dispatchMessageFromJS('{"module":"none","method":"echo","callbackId":null}');
  t.dispatcher.dispatchMessageFromJS('not json');
  assert.equal(t.scripts.length, 0);
});

test('a method that throws is answered as failed', () => {
  const t = setup();
  t.register.registerModule({ moduleName: 'bad', methods: new Map([['boom', () => { throw new Error('boom'); }]]) });
  t.dispatcher.dispatchMessageFromJS('{"module":"bad","method":"boom","callbackId":"x"}');
  assert.equal(t.sent().data.error, 'failed');
  assert.equal(t.dispatcher.handleSyncCall('{"module":"bad","method":"boom","data":{}}'), null);
});

test('names every JavaScript object inherits are not modules or methods', () => {
  const t = setup();
  t.register.registerModule(demo());
  for (const name of ['constructor', 'toString', 'hasOwnProperty', '__proto__']) {
    t.dispatcher.dispatchMessageFromJS(JSON.stringify({ module: 'demo', method: name, callbackId: 'a' }));
    t.dispatcher.dispatchMessageFromJS(JSON.stringify({ module: name, method: 'echo', callbackId: 'a' }));
    assert.equal(t.dispatcher.handleSyncCall(JSON.stringify({ module: 'demo', method: name })), null);
  }
  assert.equal(t.scripts.length, 8);
  assert.ok(t.scripts.every((script) => /NotFound/.test(script)));
  assert.equal(t.mainRuns.length, 0);
});

test('the first message of each page makes the bridge ready', () => {
  const t = setup();
  let ready = 0;
  t.dispatcher.onFirstMessage = () => { ready++; };
  t.dispatcher.dispatchMessageFromJS('{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}');
  t.dispatcher.dispatchMessageFromJS('{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}');
  assert.equal(ready, 1);
  t.dispatcher.pageStarted();
  assert.equal(ready, 1);
  t.dispatcher.dispatchMessageFromJS('{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}');
  t.dispatcher.dispatchMessageFromJS('{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}');
  assert.equal(ready, 2);
});

test('JSON that is not an object, sync calls and native calls do not make the bridge ready', () => {
  const t = setup();
  t.register.registerModule(demo());
  let ready = 0;
  t.dispatcher.onFirstMessage = () => { ready++; };
  for (const text of ['[1]', '5', 'null', '"text"', 'true', '']) {
    t.dispatcher.dispatchMessageFromJS(text);
    assert.equal(t.dispatcher.handleSyncCall(text), null);
  }
  t.dispatcher.handleSyncCall('{"module":"demo","method":"echo","data":{"a":1}}');
  t.dispatcher.dispatchCall('demo', 'echo', {}, null);
  assert.equal(ready, 0);
});

test('a mapped method runs in the other module', () => {
  const t = setup();
  t.register.registerModule(demo());
  t.register.registerModule(other());
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"oldName","callbackId":"x"}');
  assert.equal(t.sent().data.from, 'other');
});

test('a mapped method whose module is missing is answered with an error', () => {
  const t = setup();
  t.register.registerModule(demo());
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"oldName","callbackId":"x"}');
  assert.equal(t.scripts.length, 1);
  assert.equal(t.sent().data.error, 'moduleNotFound');
  assert.equal(t.sent().data.message, 'other');
});

test('a module executor is used instead of the main one', () => {
  const t = setup();
  const own = [];
  t.register.registerModule(demo((run) => { own.push('own'); run(); }));
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"echo","data":{},"callbackId":"x"}');
  assert.deepEqual(own, ['own']);
  assert.equal(t.mainRuns.length, 0);
});

test('an event carries its name and data', () => {
  const t = setup();
  t.dispatcher.dispatchEvent('tick', { n: 1 });
  const message = t.sent();
  assert.equal(message.messageType, 'event');
  assert.equal(message.eventName, 'tick');
  assert.equal(message.data.n, 1);
  t.dispatcher.dispatchEvent('empty', null);
  assert.equal(t.sent().data, null);
});

test('a sync call returns the answer in the caller', () => {
  const t = setup();
  t.register.registerModule(demo());
  assert.equal(t.dispatcher.handleSyncCall('{"module":"demo","method":"echo","data":{"a":1}}'), '{"a":1}');
  assert.equal(t.mainRuns.length, 0);
  assert.equal(t.scripts.length, 0);
});

test('a sync call without an answer returns null', () => {
  const t = setup();
  t.register.registerModule(demo());
  assert.equal(t.dispatcher.handleSyncCall('{"module":"demo","method":"silent","data":{}}'), null);
  assert.equal(t.dispatcher.handleSyncCall('{"module":"demo","method":"empty","data":{}}'), null);
  assert.equal(t.dispatcher.handleSyncCall('{"module":"none","method":"echo","data":{}}'), null);
  assert.equal(t.dispatcher.handleSyncCall('not json'), null);
  assert.equal(t.dispatcher.handleSyncCall(null), null);
});

test('a native call gets its answer without touching the page', () => {
  const t = setup();
  t.register.registerModule(demo());
  let answer;
  t.dispatcher.dispatchCall('demo', 'echo', { a: 2 }, (data) => { answer = data; });
  assert.equal(answer.a, 2);
  assert.equal(t.scripts.length, 0);
});

test('line separators in the data do not break the script', () => {
  const t = setup();
  t.dispatcher.dispatchEvent('tick', { text: 'a\u2028b\u2029c' });
  assert.ok(!/[\u2028\u2029]/.test(t.scripts[0]));
  assert.equal(t.sent().data.text, 'a\u2028b\u2029c');
});

// [EN] As Android: an answer that comes after its page was left must not reach the next page. [CN] 与 Android 相同：页面离开后才到达的应答不得进入下一个页面。
test('releasePageCallbacks drops the late answers of the page that was left, not those of the next one', () => {
  const t = setup();
  const held = [];
  t.register.registerModule({ moduleName: 'late', methods: new Map([['keep', (params, callback) => held.push(callback)]]) });
  t.dispatcher.dispatchMessageFromJS('{"module":"late","method":"keep","callbackId":"old"}');
  t.dispatcher.releasePageCallbacks();
  t.dispatcher.dispatchMessageFromJS('{"module":"late","method":"keep","callbackId":"new"}');
  held[0]({ n: 1 });
  assert.equal(t.scripts.length, 0);
  held[1]({ n: 2 });
  assert.equal(t.sent().callbackId, 'new');
});

test('the engine and the container release the callbacks through the page lifecycle', async () => {
  const fs = await import('node:fs');
  const read = (name) => fs.readFileSync(new URL('../src/main/ets/' + name, import.meta.url), 'utf8');
  assert.match(read('CYLJSBridgeEngine.ets'), /releasePageResources\(\): void \{\s*this\.dispatcher\.releasePageCallbacks\(\);/);
  const container = read('CYLWebViewContainer.ets');
  assert.match(container, /addPageCleanup\([^\n]*releasePageResources\(\)/);
  assert.match(container, /pageLifecycle\.pageStarted\(\);\s+this\.registerEngineCleanup\(\);/);
});
