/*
 * [EN] The lines of the Test panel's switch `eventLog`. Run (in example/): node --test --experimental-strip-types src/__tests__/cylEventLog.test.mjs
 * [CN] 测试面板开关 `eventLog` 的各行。
 */
import test from 'node:test';
import assert from 'node:assert/strict';
import { createCYLEventLog } from '../cylEventLog.ts';

test('the newest twenty requests are listed; off removes the handler and the lines, and stays off', async () => {
  let handler = null;
  const set = [];
  const log = createCYLEventLog({ setAjaxHookEventHandler: async (next) => { handler = next; set.push(next !== null); } });
  let changes = 0;
  const unsubscribe = log.subscribe(() => changes++);
  await log.start();
  assert.equal(log.isOn(), true);
  handler('requestFinished', { method: 'GET', url: 'https://a.example/x', status: 200, size: 4, time: 12 });
  handler('requestFailed', { url: 'https://a.example/y', error: 'network error' });
  assert.deepEqual(log.lines(), ['requestFailed https://a.example/y network error', 'requestFinished GET 200 4 B 12 ms https://a.example/x']);
  handler('pageSwitchedHook', { enabled: false, url: 'https://a.example/z' });
  assert.equal(log.lines()[0], 'pageSwitchedHook false https://a.example/z');
  for (let i = 0; i < 25; i++) handler('requestFailed', { url: 'u' + i, error: 'e' });
  assert.equal(log.lines().length, 20);
  assert.equal(log.lines()[0], 'requestFailed u24 e');
  assert.ok(changes > 2);
  unsubscribe();
  await log.set(false);
  await log.start();
  assert.equal(log.isOn(), false);
  assert.deepEqual(log.lines(), []);
  assert.deepEqual(set, [true, false]);
});
