// [EN] Restarting the example's server. [CN] 重启示例的本地服务器。
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const m = await import('../src/main/ets/example/CYLSingleFlight.ts');

test('a restart stops, then starts, and two quick taps get the old and the new port', async () => {
  const flight = new m.CYLSingleFlight(), log = [];
  let port = 4001, release;
  const stop = async () => { log.push('stop'); await new Promise((r) => { release = r; }); port = 0; };
  const start = async () => { log.push('start'); port = 4002; return port; };
  const first = m.cylRestartServer(flight, () => port, stop, start);
  const second = m.cylRestartServer(flight, () => port, stop, start);
  release();
  for (const ports of [await first, await second]) assert.deepEqual([ports.before, ports.after], [4001, 4002]);
  assert.deepEqual(log, ['stop', 'start']);
});

test('the server and the page use it', () => {
  const read = (name) => fs.readFileSync(new URL('../src/main/ets/example/' + name, import.meta.url), 'utf8');
  assert.match(read('CYLExampleLocalServer.ets'), /cylRestartServer\(CYLExampleLocalServer\.restarting, \(\): number => CYLExampleLocalServer\.port,\s*\(\): Promise<void> => CYLExampleLocalServer\.stop\(\), \(\): Promise<number> => CYLExampleLocalServer\.start\(context\)\)/);
  assert.match(read('CYLExamplePages.ets'), /this\.message = 'Server restarted: port ' \+ ports\.before \+ ' -> ' \+ ports\.after/);
});
