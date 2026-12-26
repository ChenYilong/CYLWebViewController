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

test('the web view asks its hook, and the container ends the refresh header as soon as the question is asked', () => {
  const read = (name) => fs.readFileSync(new URL('../src/main/ets/' + name, import.meta.url), 'utf8');
  const view = read('CYLWebView.ets');
  assert.match(view, /\.onDataResubmitted\(/);
  assert.match(view, /cylAnswerResubmission\(/);
  const container = read('CYLWebViewContainer.ets');
  assert.match(container, /confirmFormResubmission: this\.confirmFormResubmission,/);
  assert.match(container, /onFormResubmissionAsked: \(\): void => \{[\s\S]{0,400}this\.setLoading\(false\);\s*this\.progressHUD\.dismiss\(\);\s*this\.endRefreshing\(\);/);
  // [EN] A late no must not touch the state of another page. [CN] 迟到的“否”不得改动另一个页面的状态。
  assert.doesNotMatch(container, /onFormResubmissionCancelled:/);
});

test('an answer after the web view is gone touches neither the handler nor the callback', async () => {
  for (const yes of [true, false]) {
    let gone = false, answerNow;
    const log = [];
    m.cylAnswerResubmission(() => new Promise((r) => { answerNow = r; }), () => log.push('resend'), () => log.push('cancel'),
      () => log.push('ended'), () => gone);
    gone = true;
    answerNow(yes);
    await tick();
    await tick();
    assert.deepEqual(log, [], String(yes));
  }
});

test('a cancel that throws still reports the no, and nothing is left unhandled', async () => {
  const log = [];
  m.cylAnswerResubmission(async () => false, () => log.push('resend'), () => { throw new Error('handler'); }, () => log.push('ended'));
  await tick();
  await tick();
  assert.deepEqual(log, ['ended']);
});

test('the wiring: hook, both answers, both buttons, closing, and the flag of a view that is gone', () => {
  const view = fs.readFileSync(new URL('../src/main/ets/CYLWebView.ets', import.meta.url), 'utf8');
  assert.match(view, /primaryButton: \{\s*value: chinese \? '取消' : 'Cancel',\s*action: \(\): void => resolve\(false\)\s*\},/);
  assert.match(view, /secondaryButton: \{\s*value: chinese \? '继续' : 'Continue',\s*action: \(\): void => resolve\(true\)\s*\},/);
  assert.match(view, /cancel: \(\): void => resolve\(false\)\s*\}\);/);
  assert.match(view, /this\.onFormResubmissionAsked\(\);\s*cylAnswerResubmission\(this\.confirmFormResubmission, \(\): void => event\.handler\.resend\(\), \(\): void => event\.handler\.cancel\(\),\s*this\.onFormResubmissionCancelled, \(\): boolean => this\.gone\);/);
  assert.match(view, /aboutToDisappear\(\): void \{\s*this\.gone = true;\s*this\.engine\?\.destroy\(\);/);
});

test('calls of a page are released from the second page on, never those the first page made before its onPageBegin', () => {
  const read = (name) => fs.readFileSync(new URL('../src/main/ets/' + name, import.meta.url), 'utf8');
  const view = read('CYLWebView.ets');
  assert.match(view, /this\.engine\?\.onPageBegin\(\);\s*if \(this\.pageHasBegun\) \{\s*this\.engine\?\.releasePageResources\(\);\s*\}\s*this\.pageHasBegun = true;/);
  const container = read('CYLWebViewContainer.ets');
  assert.match(container, /onEngineCreated: \(engine: CYLJSBridgeEngine\): void => \{\s*this\.engine = engine;\s*this\.onEngineCreated\(engine\);/);
  assert.equal(container.match(/this\.registerEngineCleanup\(\)/g).length, 1);
  assert.match(container, /this\.pageLifecycle\.pageStarted\(\);\s*this\.registerEngineCleanup\(\);/);
});

