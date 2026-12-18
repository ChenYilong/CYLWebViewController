// [EN] UNVERIFIED on a device. [CN] 未在设备上验证。
import test from 'node:test';
import assert from 'node:assert/strict';
import './cyl-ts-import.mjs';

const p = await import('../src/main/ets/CYLWebViewPoolPolicy.ts');

test('sockets are clamped to 1..6', () => {
  assert.equal(p.cylPreconnectSockets(0), 1);
  assert.equal(p.cylPreconnectSockets(3.9), 3);
  assert.equal(p.cylPreconnectSockets(99), 6);
  assert.equal(p.cylPreconnectSockets(NaN), 1);
});

test('only http(s) URLs may be preloaded', () => {
  assert.equal(p.cylPreloadableUrl('https://github.com/login'), true);
  assert.equal(p.cylPreloadableUrl('http://a.test'), true);
  assert.equal(p.cylPreloadableUrl('file:///x'), false);
  assert.equal(p.cylPreloadableUrl('javascript:alert(1)'), false);
  assert.equal(p.cylPreloadableUrl('https://'), false);
});

test('prefetch: not twice within 500 ms, not while the cache entry is fresh', () => {
  const g = new p.CYLPrefetchGate();
  assert.equal(g.tryPrefetch('https://a.test/', 1000), null);
  assert.match(g.tryPrefetch('https://b.test/', 1200), /500 ms/);
  assert.equal(g.tryPrefetch('https://b.test/', 1600), null);
  assert.match(g.tryPrefetch('https://a.test/', 2300), /fresh/);
  assert.equal(g.tryPrefetch('https://a.test/', 1000 + 5 * 60 * 1000 + 1), null);
  g.reset();
  assert.equal(g.tryPrefetch('https://b.test/', 1000), null);
  assert.match(g.tryPrefetch('ftp://x', 5000), /http/);
});
