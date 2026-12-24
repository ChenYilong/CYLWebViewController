// [EN] node --test --experimental-strip-types cylwebview/test/CYLAjaxSlots.test.mjs (review of #59). [CN] 同左（#59 评审）。
import test from 'node:test';
import assert from 'node:assert/strict';
import { CYLAjaxSlots } from '../src/main/ets/CYLAjaxSlots.ts';

const tick = () => new Promise((r) => setTimeout(r, 0));
/** A job that runs until `finish` is called. */
const job = (log, name) => {
  let finish;
  const done = new Promise((r) => { finish = r; });
  return { finish: () => finish(name), run: (onAbort) => { log.push('start ' + name); onAbort(() => log.push('cancel ' + name)); return done; } };
};

test('at most max jobs run; the waiting ones start in order', async () => {
  const slots = new CYLAjaxSlots(2), log = [];
  const jobs = ['a', 'b', 'c', 'd'].map((n) => job(log, n));
  const results = jobs.map((j, i) => slots.run(String(i), j.run));
  await tick();
  assert.deepEqual(log, ['start a', 'start b']);
  jobs[1].finish();
  await tick();
  assert.deepEqual(log, ['start a', 'start b', 'start c']);
  jobs[0].finish();
  jobs[2].finish();
  await tick();
  jobs[3].finish();
  assert.deepEqual(await Promise.all(results), ['a', 'b', 'c', 'd']);
});

test('abort while waiting rejects at once, never starts, and frees no extra slot', async () => {
  const slots = new CYLAjaxSlots(1), log = [];
  const a = job(log, 'a'), b = job(log, 'b'), c = job(log, 'c'), d = job(log, 'd');
  const first = slots.run('1', a.run);
  const second = slots.run('2', b.run);
  const third = slots.run('3', c.run);
  slots.run('4', d.run);
  slots.abort('2');
  await assert.rejects(second, /aborted/);
  a.finish();
  await first;
  await tick();
  assert.deepEqual(log, ['start a', 'start c']);
  c.finish();
  await third;
  await tick();
  assert.deepEqual(log, ['start a', 'start c', 'start d']);
});

test('abort cancels the running job only, and leaves nothing behind for the same id', async () => {
  const slots = new CYLAjaxSlots(2), log = [];
  const a = job(log, 'a'), b = job(log, 'b');
  const first = slots.run('1', a.run);
  slots.run('2', b.run);
  await tick();
  slots.abort('1');
  assert.deepEqual(log, ['start a', 'start b', 'cancel a']);
  a.finish();
  await first;
  slots.abort('9');
  const again = job(log, 'again');
  const later = slots.run('9', again.run);
  await tick();
  again.finish();
  assert.equal(await later, 'again');
});

test('an abort between the hand over of a slot and the start of the job does not leak the slot', async () => {
  const slots = new CYLAjaxSlots(1), log = [];
  const a = job(log, 'a'), b = job(log, 'b'), c = job(log, 'c');
  const first = slots.run('a', a.run);
  const second = slots.run('b', b.run);
  const release = slots.release.bind(slots);
  slots.release = () => { slots.release = release; release(); slots.abort('b'); };
  a.finish();
  await first;
  await assert.rejects(second, /aborted/);
  slots.run('c', c.run);
  await tick();
  assert.deepEqual(log, ['start a', 'start c']);
});
