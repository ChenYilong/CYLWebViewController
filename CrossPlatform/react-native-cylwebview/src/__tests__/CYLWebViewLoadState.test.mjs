/*
 * [EN] The reading of the native `onLoadStateChange` event.
 *      Run: node --test --experimental-strip-types src/__tests__/CYLWebViewLoadState.test.mjs
 * [CN] 对原生 `onLoadStateChange` 事件的解析。
 */
import test from 'node:test';
import assert from 'node:assert';
import { cylWebViewLoadState } from '../CYLWebViewLoadState.ts';

test('each state keeps only the fields that apply', () => {
  assert.deepStrictEqual(cylWebViewLoadState({ state: 'started', url: 'http://localhost/a', progress: 0, description: '' }), {
    state: 'started',
    url: 'http://localhost/a',
    progress: null,
    description: null,
  });
  assert.deepStrictEqual(cylWebViewLoadState({ state: 'progress', url: '', progress: 40, description: '' }), {
    state: 'progress',
    url: null,
    progress: 40,
    description: null,
  });
  assert.deepStrictEqual(cylWebViewLoadState({ state: 'failed', url: 'http://localhost/a', progress: 0, description: 'HTTP 404' }), {
    state: 'failed',
    url: 'http://localhost/a',
    progress: null,
    description: 'HTTP 404',
  });
  assert.deepStrictEqual(cylWebViewLoadState({ state: 'finished', url: 'http://localhost/a', progress: 0, description: 'ignored' }), {
    state: 'finished',
    url: 'http://localhost/a',
    progress: null,
    description: null,
  });
});

test('an unknown state is null', () => {
  assert.strictEqual(cylWebViewLoadState({ state: 'paused', url: '', progress: 0, description: '' }), null);
});
