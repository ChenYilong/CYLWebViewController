// [EN] The scheme completion of the address field (CYLWebViewContainer). [CN] 地址栏的协议补全（CYLWebViewContainer）。
import test from 'node:test';
import assert from 'node:assert/strict';
import './cyl-ts-import.mjs';

const { cylAddressForInput } = await import('../src/main/ets/CYLWebViewAddress.ts');

test('a text with a scheme is kept', () => {
  assert.equal(cylAddressForInput('https://example.com/a?b#c'), 'https://example.com/a?b#c');
  assert.equal(cylAddressForInput('http://example.com'), 'http://example.com');
  assert.equal(cylAddressForInput('resource://rawfile/web/index.html'), 'resource://rawfile/web/index.html');
});

test('this machine gets http', () => {
  assert.equal(cylAddressForInput('localhost:8765/index.html'), 'http://localhost:8765/index.html');
  assert.equal(cylAddressForInput('localhost'), 'http://localhost');
  assert.equal(cylAddressForInput('127.0.0.1/x'), 'http://127.0.0.1/x');
});

test('any other text gets https', () => {
  assert.equal(cylAddressForInput('example.org'), 'https://example.org');
  assert.equal(cylAddressForInput('localhost.example.org'), 'https://localhost.example.org');
  assert.equal(cylAddressForInput('example.org:8443/a'), 'https://example.org:8443/a');
});

test('the text is trimmed', () => {
  assert.equal(cylAddressForInput('  example.org \n'), 'https://example.org');
});
