// [EN] Asking before a form POST is sent again. [CN] 表单 POST 再次发送前先询问。
import './cyl-ts-import.mjs';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const m = await import('../src/main/ets/CYLFormResubmission.ts');
const tick = () => new Promise((r) => setImmediate(r));

async function answer(ask) {
  const log = [];
  m.cylAnswerResubmission(ask, () => log.push('resend'), () => log.push('cancel'), () => log.push('ended'));
  await tick();
  await tick();
  return log;
}

test('yes sends the form again; no cancels and ends the refresh; a hook that fails counts as no', async () => {
  assert.deepEqual(await answer(async () => true), ['resend']);
  assert.deepEqual(await answer(async () => false), ['cancel', 'ended']);
  assert.deepEqual(await answer(async () => { throw new Error('x'); }), ['cancel', 'ended']);
  assert.deepEqual(await answer(() => { throw new Error('x'); }), ['cancel', 'ended']);
});

test('the web view asks its hook, and the container ends the refresh header after a no', () => {
  const read = (name) => fs.readFileSync(new URL('../src/main/ets/' + name, import.meta.url), 'utf8');
  const view = read('CYLWebView.ets');
  assert.match(view, /\.onDataResubmitted\(/);
  assert.match(view, /cylAnswerResubmission\(/);
  const container = read('CYLWebViewContainer.ets');
  assert.match(container, /confirmFormResubmission: this\.confirmFormResubmission,/);
  assert.match(container, /onFormResubmissionCancelled: \(\): void => \{[\s\S]{0,300}this\.endRefreshing\(\);/);
});
