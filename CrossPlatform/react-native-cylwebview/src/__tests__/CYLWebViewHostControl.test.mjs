/*
 * [EN] The host control API over a stub native module, and without one.
 *      Run: node --test --experimental-strip-types src/__tests__/CYLWebViewHostControl.test.mjs
 * [CN] 基于桩原生模块（以及没有原生模块）的宿主控制 API。
 */
import test from 'node:test';
import assert from 'node:assert/strict';
import { createCYLWebViewHostControl } from '../CYLWebViewHostControlCore.ts';

test('every call reaches its own native method with its arguments', async () => {
  const calls = [];
  const record = (name, answer) => async (...args) => (calls.push([name, ...args]), answer);
  const control = createCYLWebViewHostControl({
    getState: record('getState', { ajaxHook: true, webViewPool: false }),
    getAllowedOriginRules: record('getAllowedOriginRules', ['*']),
    setAjaxHook: record('setAjaxHook'),
    setAjaxHookIncludedPageRules: record('setAjaxHookIncludedPageRules'),
    setAjaxHookExcludedPageRules: record('setAjaxHookExcludedPageRules'),
    setUsesWebViewPool: record('setUsesWebViewPool'),
    evaluateJavaScript: record('evaluateJavaScript', '{"a":1}'),
  });
  assert.deepEqual(await control.getState(), { ajaxHook: true, webViewPool: false });
  assert.deepEqual(await control.getAllowedOriginRules(), ['*']);
  await control.setAjaxHook(true);
  await control.setAjaxHookIncludedPageRules(['https://a.example']);
  await control.setAjaxHookExcludedPageRules(['https://b.example']);
  await control.setUsesWebViewPool(false);
  assert.deepEqual(await control.evaluateJavaScript('https://a.example', '1'), { a: 1 });
  assert.deepEqual(calls, [
    ['getState'],
    ['getAllowedOriginRules'],
    ['setAjaxHook', true],
    ['setAjaxHookIncludedPageRules', ['https://a.example']],
    ['setAjaxHookExcludedPageRules', ['https://b.example']],
    ['setUsesWebViewPool', false],
    ['evaluateJavaScript', 'https://a.example', '1'],
  ]);
});

test('without a native module the reads say so and the setters do nothing', async () => {
  const control = createCYLWebViewHostControl(undefined);
  assert.deepEqual(await control.getState(), { ajaxHook: false, webViewPool: false });
  await control.setAjaxHook(true);
  await control.setAjaxHookIncludedPageRules([]);
  await control.setAjaxHookExcludedPageRules([]);
  await control.setUsesWebViewPool(true);
  await assert.rejects(control.getAllowedOriginRules(), /needs the Android native module/);
  await assert.rejects(control.evaluateJavaScript('x', '1'), /needs the Android native module/);
});

test('the ajax hook event handler is switched on and off with its subscription', async () => {
  const calls = [];
  const listeners = new Set();
  const events = {
    addListener: (name, listener) => {
      assert.equal(name, 'CYLAjaxHookEvent');
      listeners.add(listener);
      return { remove: () => listeners.delete(listener) };
    },
  };
  const control = createCYLWebViewHostControl({ setAjaxHookEventHandlerEnabled: async (on) => calls.push(on) }, events);
  const seen = [];
  await control.setAjaxHookEventHandler((name, info) => seen.push([name, info]));
  await control.setAjaxHookEventHandler((name, info) => seen.push([name, info]));
  assert.equal(listeners.size, 1);
  const info = { method: 'GET', url: 'https://a.example/x', status: 200, size: 3, time: 5 };
  for (const listener of listeners) listener({ event: 'requestFinished', ...info });
  assert.deepEqual(seen, [['requestFinished', info]]);
  await control.setAjaxHookEventHandler(null);
  assert.equal(listeners.size, 0);
  assert.deepEqual(calls, [true, true, false]);
  await createCYLWebViewHostControl(undefined, events).setAjaxHookEventHandler(() => {});
  assert.equal(listeners.size, 0);
});
