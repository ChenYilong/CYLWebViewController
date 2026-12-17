/*
 * [EN] The HTTPDNS API over a fake native side, and without one.
 *      Run: node --test --experimental-strip-types src/__tests__/CYLWebViewHttpDns.test.mjs
 * [CN] 基于假原生侧（以及没有原生侧）的 HTTPDNS API。
 */
import test from 'node:test';
import assert from 'node:assert';
import { createCYLWebViewHttpDns } from '../CYLWebViewHttpDnsCore.ts';

test('calls reach the native side with the mappings', async () => {
  const calls = [];
  const dns = createCYLWebViewHttpDns({
    enable: async (m) => (calls.push(['enable', m]), true),
    setHostMappings: async (m) => void calls.push(['setHostMappings', m]),
    disable: async () => void calls.push(['disable']),
    isEnabled: async () => true,
  });
  assert.strictEqual(await dns.enable({ 'example.com': '1.2.3.4' }), true);
  await dns.setHostMappings({ 'example.com': '5.6.7.8' });
  assert.strictEqual(await dns.isEnabled(), true);
  await dns.disable();
  assert.deepStrictEqual(calls, [
    ['enable', { 'example.com': '1.2.3.4' }],
    ['setHostMappings', { 'example.com': '5.6.7.8' }],
    ['disable'],
  ]);
});

test('without a native side everything is a no-op that reports false', async () => {
  const dns = createCYLWebViewHttpDns(undefined);
  assert.strictEqual(await dns.enable({ 'example.com': '1.2.3.4' }), false);
  assert.strictEqual(await dns.isEnabled(), false);
  await dns.setHostMappings({});
  await dns.disable();
});
