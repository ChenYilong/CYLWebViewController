// [EN] `keepsServerErrorPage`: which answers of 400 or more keep the server's page. [CN] `keepsServerErrorPage`：哪些不小于 400 的应答保留服务器页面。
import './cyl-ts-import.mjs';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const m = await import('../src/main/ets/CYLWebViewPageLifecycle.ts');

test('off: every status shows the error page; on: only 401, 403 and 404 keep the server page', () => {
  for (const status of [400, 401, 403, 404, 410, 500]) assert.equal(m.cylKeepsServerPage(false, status, '120'), false, String(status));
  for (const status of [401, 403, 404]) assert.equal(m.cylKeepsServerPage(true, status, '120'), true, String(status));
  for (const status of [400, 402, 405, 407, 410, 429, 500, 503]) assert.equal(m.cylKeepsServerPage(true, status, '120'), false, String(status));
});

test('an answer with Content-Length 0 has no page to keep; without the header the body is not known to be empty', () => {
  assert.equal(m.cylKeepsServerPage(true, 404, '0'), false);
  assert.equal(m.cylKeepsServerPage(true, 404, ' 0 '), false);
  assert.equal(m.cylKeepsServerPage(true, 404, undefined), true);
});

test('the container decides; the web view alone is as before', () => {
  const read = (name) => fs.readFileSync(new URL('../src/main/ets/' + name, import.meta.url), 'utf8');
  const view = read('CYLWebView.ets');
  assert.match(view, /keepsServerPage: \(status: number, contentLength: string \| undefined\) => boolean =\s*\(status: number, contentLength: string \| undefined\): boolean => false;/);
  assert.match(view, /header\.headerKey\.toLowerCase\(\) === 'content-length'/);
  assert.match(view, /!this\.keepsServerPage\(event\.response\.getResponseCode\(\), length\)/);
  const container = read('CYLWebViewContainer.ets');
  assert.match(container, /@Prop keepsServerErrorPage: boolean = false;/);
  assert.match(container, /keepsServerPage: \(status: number, contentLength: string \| undefined\): boolean =>\s*cylKeepsServerPage\(this\.keepsServerErrorPage, status, contentLength\),/);
});
