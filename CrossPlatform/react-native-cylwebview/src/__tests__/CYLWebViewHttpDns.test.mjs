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
    setFallbackToSystemDns: async (v) => void calls.push(['setFallbackToSystemDns', v]),
  });
  assert.strictEqual(await dns.enable({ 'example.com': '192.0.2.4' }), true);
  await dns.setHostMappings({ 'example.com': '192.0.2.8' });
  assert.strictEqual(await dns.isEnabled(), true);
  await dns.disable();
  assert.deepStrictEqual(calls, [
    ['enable', { 'example.com': '192.0.2.4' }],
    ['setHostMappings', { 'example.com': '192.0.2.8' }],
    ['disable'],
  ]);
});

// [EN] The system-DNS fallback is optional: `enable` without options does not touch it, with options it is set first; its own call otherwise.
// [CN] 系统 DNS 回退是可选的：`enable` 不带选项时不触碰它，带选项时先设置；也可单独调用。
test('fallbackToSystemDns is set only when given, before enable', async () => {
  const calls = [];
  const dns = createCYLWebViewHttpDns({
    enable: async () => (calls.push(['enable']), true),
    setHostMappings: async () => {},
    disable: async () => {},
    isEnabled: async () => true,
    setFallbackToSystemDns: async (v) => void calls.push(['setFallbackToSystemDns', v]),
  });
  await dns.enable({});
  assert.deepStrictEqual(calls.splice(0), [['enable']]);
  await dns.enable({}, { fallbackToSystemDns: false });
  assert.deepStrictEqual(calls.splice(0), [['setFallbackToSystemDns', false], ['enable']]);
  await dns.setFallbackToSystemDns(true);
  assert.deepStrictEqual(calls, [['setFallbackToSystemDns', true]]);
});

test('without a native side everything is a no-op that reports false', async () => {
  const dns = createCYLWebViewHttpDns(undefined);
  assert.strictEqual(await dns.enable({ 'example.com': '192.0.2.4' }), false);
  assert.strictEqual(await dns.isEnabled(), false);
  await dns.setHostMappings({});
  await dns.disable();
  await dns.setFallbackToSystemDns(false);
  assert.strictEqual(await dns.enable({}, { fallbackToSystemDns: false }), false);
});

// [EN] Review of #65: an older native module without the flag still enables; a failed `enable` puts the flag back.
// [CN] #65 评审：没有该开关的旧原生模块仍可启用；`enable` 失败时把开关恢复。
test('an older native module without setFallbackToSystemDns still enables', async () => {
  const dns = createCYLWebViewHttpDns({
    enable: async () => true,
    setHostMappings: async () => {},
    disable: async () => {},
    isEnabled: async () => true,
  });
  assert.strictEqual(await dns.enable({}, { fallbackToSystemDns: false }), true);
  await dns.setFallbackToSystemDns(false);
});

test('a failed enable restores the previous flag, false result and thrown error alike', async () => {
  const calls = [];
  let result = false;
  const dns = createCYLWebViewHttpDns({
    enable: async () => {
      if (result === 'throw') throw new Error('boom');
      return result;
    },
    setHostMappings: async () => {},
    disable: async () => {},
    isEnabled: async () => false,
    setFallbackToSystemDns: async (v) => void calls.push(v),
  });
  assert.strictEqual(await dns.enable({}, { fallbackToSystemDns: false }), false);
  assert.deepStrictEqual(calls.splice(0), [false, true], 'back to the default true');
  await dns.setFallbackToSystemDns(false);
  calls.length = 0;
  result = 'throw';
  await assert.rejects(dns.enable({}, { fallbackToSystemDns: true }), /boom/);
  assert.deepStrictEqual(calls, [true, false], 'back to the value set before');
});

// [EN] Run (2026-12-22): `npm test` in CrossPlatform/react-native-cylwebview passes, and CI runs it.
// [CN] 已运行（2026-12-22）：在 CrossPlatform/react-native-cylwebview 执行 `npm test` 通过，CI 也运行它。
test('fallbackToSystemDns() reads the value last set, true at first', async () => {
  const dns = createCYLWebViewHttpDns({
    enable: async () => true,
    setHostMappings: async () => {},
    disable: async () => {},
    isEnabled: async () => false,
    setFallbackToSystemDns: async () => {},
  });
  assert.strictEqual(await dns.fallbackToSystemDns(), true);
  await dns.setFallbackToSystemDns(false);
  assert.strictEqual(await dns.fallbackToSystemDns(), false);
  await dns.setFallbackToSystemDns(true);
  assert.strictEqual(await dns.fallbackToSystemDns(), true);
});

// [EN] Review of PR 73 (rn-3): the app may have set the flag natively. [CN] PR 73 评审（rn-3）：App 可能已在原生侧设置该开关。
test('the value set natively is read, and a failed enable puts it back', async () => {
  const calls = [];
  let value = false;
  const dns = createCYLWebViewHttpDns({
    enable: async () => false,
    setHostMappings: async () => {},
    disable: async () => {},
    isEnabled: async () => false,
    getFallbackToSystemDns: async () => value,
    setFallbackToSystemDns: async (v) => { value = v; calls.push(v); },
  });
  assert.strictEqual(await dns.fallbackToSystemDns(), false);
  await dns.enable({}, { fallbackToSystemDns: true });
  assert.deepStrictEqual(calls, [true, false]);
});

// [EN] The connect timeout and several addresses per host, with the names of the Android core. [CN] 连接超时与每个域名的多个地址，名称与 Android 核心一致。
test('setConnectTimeoutMillis and setHostAddresses reach the native side', async () => {
  const calls = [];
  const dns = createCYLWebViewHttpDns({
    enable: async () => true,
    setHostMappings: async () => {},
    disable: async () => {},
    isEnabled: async () => true,
    setHostAddresses: async (value) => void calls.push(['setHostAddresses', value]),
    setConnectTimeoutMillis: async (options) => void calls.push(['setConnectTimeoutMillis', options]),
  });
  await dns.setConnectTimeoutMillis(3000);
  await dns.setConnectTimeoutMillis(null);
  await dns.setHostAddresses({ 'example.com': ['192.0.2.4', '192.0.2.8'] });
  assert.deepStrictEqual(calls, [
    ['setConnectTimeoutMillis', { connectTimeoutMillis: 3000 }],
    ['setConnectTimeoutMillis', { connectTimeoutMillis: null }],
    ['setHostAddresses', { 'example.com': ['192.0.2.4', '192.0.2.8'] }],
  ]);
});

test('setConnectTimeoutMillis and setHostAddresses do nothing without the native methods', async () => {
  const older = { enable: async () => true, setHostMappings: async () => {}, disable: async () => {}, isEnabled: async () => true };
  for (const native of [undefined, older]) {
    const dns = createCYLWebViewHttpDns(native);
    await assert.doesNotReject(async () => {
      await dns.setConnectTimeoutMillis(3000);
      await dns.setHostAddresses({ 'example.com': ['192.0.2.4'] });
    });
  }
});

test('the native module has both methods', async () => {
  const { readFileSync } = await import('node:fs');
  const module = readFileSync(new URL('../../android/src/main/java/com/cylwebview/CYLWebViewHttpDnsModule.kt', import.meta.url), 'utf8');
  assert.match(module, /@ReactMethod\s+fun setHostAddresses\(/);
  assert.match(module, /@ReactMethod\s+fun setConnectTimeoutMillis\(/);
});

// [EN] The native side refuses what Flutter refuses: not whole, not finite, below 1 or above the range of an Int.
// [CN] 原生侧拒绝的值与 Flutter 相同：非整数、非有限值、小于 1 或超出 Int 范围。
test('the native module refuses a connect timeout out of range', async () => {
  const { readFileSync } = await import('node:fs');
  const module = readFileSync(new URL('../../android/src/main/java/com/cylwebview/CYLWebViewHttpDnsModule.kt', import.meta.url), 'utf8');
  assert.match(module, /value >= 1 && value <= Int\.MAX_VALUE && value % 1 == 0\.0/);
  assert.match(module, /from 1 to 2147483647/);
});
