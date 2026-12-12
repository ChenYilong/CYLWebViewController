/*
 * [EN] The cases of the Android core's CYLJSBridgeMessageDispatcherTest.kt that apply to the JavaScript side.
 *      Run: node --test --experimental-strip-types src/__tests__/CYLJSBridgeMessageDispatcher.test.mjs
 * [CN] Android 核心 CYLJSBridgeMessageDispatcherTest.kt 中适用于 JavaScript 端的用例。
 */
import test from 'node:test';
import assert from 'node:assert';
import { CYLJSBridgeModuleRegister } from '../CYLJSBridgeModule.ts';
import { CYLJSBridgeMessageDispatcher } from '../CYLJSBridgeMessageDispatcher.ts';

function setup() {
  const sent = [];
  const register = new CYLJSBridgeModuleRegister();
  register.registerModule(
    'demo',
    {
      echo: (params, callback) => callback?.(params),
      silent: () => {},
      list: (_params, callback) => callback?.([1, 2]),
    },
    { oldName: 'other.newName', deep: 'other.again', broken: 'a.b.c' }
  );
  register.registerModule('other', { newName: (_params, callback) => callback?.({ from: 'other' }) }, { again: 'demo.echo' });
  return { sent, register, dispatcher: new CYLJSBridgeMessageDispatcher(register, (message) => sent.push(message)) };
}

test('a call is answered with its callbackId', () => {
  const { sent, dispatcher } = setup();
  const data = { text: 'it\'s "quoted"\n 你好' };
  dispatcher.dispatchMessageFromJS(JSON.stringify({ module: 'demo', method: 'echo', data, callbackId: 'rn_1' }));
  assert.deepStrictEqual(sent, [{ messageType: 'callback', callbackId: 'rn_1', data }]);
});

test('a call without a callbackId runs and sends nothing back', () => {
  const { sent, register, dispatcher } = setup();
  let seen;
  register.registerModule('log', { write: (params, callback) => { seen = [params, callback]; } });
  dispatcher.dispatchMessageFromJS('{"module":"log","method":"write","data":{"a":1},"callbackId":null}');
  dispatcher.dispatchMessageFromJS('{"module":"demo","method":"echo","data":{}}');
  assert.deepStrictEqual(seen, [{ a: 1 }, null]);
  assert.deepStrictEqual(sent, []);
});

test('an unknown module or method is answered with an error', () => {
  const { sent, dispatcher } = setup();
  dispatcher.dispatchMessageFromJS('{"module":"none","method":"echo","callbackId":"a"}');
  dispatcher.dispatchMessageFromJS('{"module":"demo","method":"none","callbackId":"b"}');
  dispatcher.dispatchMessageFromJS('{"module":"demo","method":"toString","callbackId":"c"}');
  dispatcher.dispatchMessageFromJS('{"method":"echo","callbackId":"d"}');
  dispatcher.dispatchMessageFromJS('{"module":"demo","callbackId":"e"}');
  assert.deepStrictEqual(sent.map((m) => [m.callbackId, m.data.error, m.data.message]), [
    ['a', 'moduleNotFound', 'none'],
    ['b', 'methodNotFound', 'demo.none'],
    ['c', 'methodNotFound', 'demo.toString'],
    ['d', 'moduleNotFound', 'the message names no module or no method'],
    ['e', 'moduleNotFound', 'the message names no module or no method'],
  ]);
});

test('without a callbackId an unknown module sends nothing, and broken JSON is ignored', () => {
  const { sent, dispatcher } = setup();
  dispatcher.dispatchMessageFromJS('{"module":"none","method":"echo","callbackId":null}');
  dispatcher.dispatchMessageFromJS('not json');
  dispatcher.dispatchMessageFromJS('[1]');
  dispatcher.dispatchMessageFromJS('null');
  dispatcher.dispatchMessage('text');
  assert.deepStrictEqual(sent, []);
});

test('a method that throws, or whose promise rejects, is answered as failed', async () => {
  const { sent, register, dispatcher } = setup();
  register.registerModule('bad', {
    boom: () => { throw new Error('boom'); },
    later: () => Promise.reject(new Error('later')),
  });
  dispatcher.dispatchMessage({ module: 'bad', method: 'boom', callbackId: 'x' });
  dispatcher.dispatchMessage({ module: 'bad', method: 'later', callbackId: 'y' });
  await new Promise((resolve) => setTimeout(resolve, 0));
  assert.deepStrictEqual(sent.map((m) => [m.callbackId, m.data.error]), [['x', 'failed'], ['y', 'failed']]);
  assert.match(sent[0].data.message, /^bad\.boom: Error: boom$/);
});

test('a mapped method runs in the other module, one level only', () => {
  const { sent, dispatcher } = setup();
  dispatcher.dispatchMessageFromJS('{"module":"demo","method":"oldName","callbackId":"x"}');
  assert.deepStrictEqual(sent, [{ messageType: 'callback', callbackId: 'x', data: { from: 'other' } }]);
  // [EN] "deep" maps to other.again, which other maps again: the second mapping is not followed, and other has no method "again".
  // [CN] "deep" 映射到 other.again，而 other 又对它做了映射：第二层映射不会被跟随，other 也没有名为 "again" 的方法。
  dispatcher.dispatchMessageFromJS('{"module":"demo","method":"deep","callbackId":"y"}');
  dispatcher.dispatchMessageFromJS('{"module":"demo","method":"broken","callbackId":"z"}');
  assert.deepStrictEqual(sent.slice(1).map((m) => [m.callbackId, m.data.error, m.data.message]), [
    ['y', 'methodNotFound', 'other.again'],
    ['z', 'methodNotFound', 'demo.broken'],
  ]);
});

test('data that is not an object is null, in the call and in the answer', () => {
  const { sent, dispatcher } = setup();
  dispatcher.dispatchMessageFromJS('{"module":"demo","method":"echo","data":"text","callbackId":"a"}');
  dispatcher.dispatchMessageFromJS('{"module":"demo","method":"list","callbackId":"b"}');
  assert.deepStrictEqual(sent, [
    { messageType: 'callback', callbackId: 'a', data: null },
    { messageType: 'callback', callbackId: 'b', data: null },
  ]);
});

test('an event carries its name and data', () => {
  const { sent, dispatcher } = setup();
  dispatcher.dispatchEvent('tick', { n: 1 });
  dispatcher.dispatchEvent('empty');
  assert.deepStrictEqual(sent, [
    { messageType: 'event', eventName: 'tick', data: { n: 1 } },
    { messageType: 'event', eventName: 'empty', data: null },
  ]);
});

test('the register lists every callable name and replaces a module registered again', () => {
  const { register } = setup();
  assert.deepStrictEqual(register.moduleMethods(), [
    'demo.echo', 'demo.silent', 'demo.list', 'demo.oldName', 'demo.deep', 'demo.broken', 'other.newName', 'other.again',
  ]);
  const version = register.version;
  register.registerModule('demo', { only: () => {} });
  assert.strictEqual(register.version, version + 1);
  assert.deepStrictEqual(register.moduleMethods(), ['demo.only', 'other.newName', 'other.again']);
});
