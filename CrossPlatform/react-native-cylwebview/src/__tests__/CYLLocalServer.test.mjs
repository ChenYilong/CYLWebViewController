/*
 * [EN] The local server API over a fake native side and without one, and the wiring of the Android module.
 *      Run: node --test --experimental-strip-types src/__tests__/CYLLocalServer.test.mjs
 * [CN] 基于假原生侧（以及没有原生侧）的本地服务器 API，以及 Android 模块的接线。
 */
import test from 'node:test';
import assert from 'node:assert';
import { readFileSync } from 'node:fs';
import { createCYLLocalServer } from '../CYLLocalServerCore.ts';

const read = (path) => readFileSync(new URL(path, import.meta.url), 'utf8').replace(/\r\n/g, '\n');

test('start, origin, isRunning and stop reach the native side', async () => {
  const calls = [];
  const api = createCYLLocalServer({
    start: async (options) => (calls.push(['start', options]), { port: 4321, token: 'made' }),
    stop: async () => void calls.push(['stop']),
    isRunning: async () => true,
  });
  const server = await api.start({ token: 't' });
  assert.strictEqual(server.port, 4321);
  assert.strictEqual(server.token, 'made');
  assert.strictEqual(server.origin(), 'http://127.0.0.1:4321');
  assert.strictEqual(server.origin('localhost'), 'http://localhost:4321');
  await api.start();
  await api.start({ exampleRoutes: true, allowedHosts: ['api.cyl.test'] });
  assert.strictEqual(await api.isRunning(), true);
  await api.stop();
  assert.deepStrictEqual(calls, [
    ['start', { token: 't', exampleRoutes: false, allowedHosts: [] }],
    ['start', { token: null, exampleRoutes: false, allowedHosts: [] }],
    ['start', { token: null, exampleRoutes: true, allowedHosts: ['api.cyl.test'] }],
    ['stop'],
  ]);
});

test('without a native side there is no server', async () => {
  const api = createCYLLocalServer(null);
  assert.strictEqual(await api.start(), null);
  assert.strictEqual(await api.isRunning(), false);
  await api.stop();
});

// [EN] The module forwards to the core's host, ends the server with the React instance and is registered. [CN] 模块转发给核心的 host，随 React 实例结束服务，并已注册。
test('the Android module forwards to the core and is registered', () => {
  const module = read('../../android/src/main/java/com/cylwebview/CYLLocalServerModule.kt');
  assert.match(module, /const val NAME = "CYLLocalServer"/);
  assert.match(module, /fun start\(options: ReadableMap\?, promise: Promise\)[\s\S]*?host\.start\(token, exampleRoutes, /);
  assert.match(module, /fun stop\(promise: Promise\) = answer\(promise\) \{\s*host\.stop\(\)/);
  assert.match(module, /fun isRunning\(promise: Promise\) = answer\(promise\) \{ host\.isRunning \}/);
  assert.match(module, /override fun invalidate\(\) \{\s*host\.close\(\)/);
  const pack = read('../../android/src/main/java/com/cylwebview/CylwebviewViewPackage.kt');
  assert.match(pack, /CYLLocalServerModule\.NAME -> CYLLocalServerModule\(reactContext\)/);
  assert.match(pack, /CYLLocalServerModule\.NAME to ReactModuleInfo\(/);
  assert.match(read('../index.tsx'), /export \{ CYLLocalServer \} from '\.\/CYLLocalServer';/);
  assert.match(read('../CYLLocalServer.ts'), /Platform\.OS === 'android' \|\| Platform\.OS === 'ios' \? \(NativeModules\.CYLLocalServer /);
});
