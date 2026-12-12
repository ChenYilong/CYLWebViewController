// [EN] The cases of the Android library's CYLJSBridgeOriginRulesTest.kt. [CN] 与 Android 库 CYLJSBridgeOriginRulesTest.kt 的用例相同。
import test from 'node:test';
import assert from 'node:assert/strict';
import './cyl-ts-import.mjs';

const { cylOriginMatches } = await import('../src/main/ets/CYLJSBridgeOriginRules.ts');
const matches = (rule, url) => cylOriginMatches([rule], url);

test('the star rule matches everything', () => {
  assert.equal(matches('*', 'https://evil.example/x'), true);
  assert.equal(matches('*', 'about:blank'), true);
  assert.equal(matches('*', null), true);
});

test('an exact origin matches scheme, host and port', () => {
  assert.equal(matches('https://example.com', 'https://example.com/a?b#c'), true);
  assert.equal(matches('https://example.com', 'https://EXAMPLE.com:443/'), true);
  assert.equal(matches('https://example.com', 'https://user:pw@example.com/'), true);
  assert.equal(matches('https://example.com', 'http://example.com/'), false);
  assert.equal(matches('https://example.com', 'https://example.com:8443/'), false);
  assert.equal(matches('https://example.com', 'https://example.com.evil.test/'), false);
  assert.equal(matches('https://example.com', 'https://sub.example.com/'), false);
  assert.equal(matches('https://example.com:8443', 'https://example.com:8443/a'), true);
});

test('a wildcard matches subdomains only', () => {
  assert.equal(matches('https://*.example.com', 'https://a.example.com/'), true);
  assert.equal(matches('https://*.example.com', 'https://a.b.example.com/'), true);
  assert.equal(matches('https://*.example.com', 'https://example.com/'), false);
  assert.equal(matches('https://*.example.com', 'https://badexample.com/'), false);
});

test('a scheme alone matches every URL of that scheme', () => {
  assert.equal(matches('resource://', 'resource://rawfile/web/index.html'), true);
  assert.equal(matches('resource://', 'https://example.com/'), false);
});

test('URLs without an origin match no named rule', () => {
  assert.equal(matches('https://example.com', 'about:blank'), false);
  assert.equal(matches('https://example.com', 'data:text/html,x'), false);
  assert.equal(matches('https://example.com', undefined), false);
  assert.equal(matches('https://example.com', 'https://example.com:notaport/'), false);
});

test('IPv6 hosts', () => {
  assert.equal(matches('http://[::1]:8080', 'http://[::1]:8080/a'), true);
  assert.equal(matches('http://[::1]:8080', 'http://[::1]/a'), false);
  assert.equal(matches('http://[::1]', 'http://[::1]/a'), true);
});
