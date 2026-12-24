// [EN] The size limit of hooked answers: the decisions and the module's use of them. [CN] hook 应答的大小上限：判断函数及模块对它们的使用。
import test from 'node:test';
import assert from 'node:assert/strict';
import './cyl-ts-import.mjs';

const limit = await import('../src/main/ets/CYLAjaxSizeLimit.ts');
const m = await import('../src/main/ets/CYLJSBridgeAjaxModule.ts');

const codec = {
  base64Decode: (t) => new Uint8Array(Buffer.from(t, 'base64')),
  base64Encode: (b) => Buffer.from(b).toString('base64'),
  utf8Encode: (t) => new Uint8Array(Buffer.from(t, 'utf8')),
  decode: (b) => Buffer.from(b).toString('utf8'),
};

test('the setting wins; else a sixteenth of the free memory; else the fallback', () => {
  assert.equal(limit.cylAjaxResponseLimit(10, 1600), 10);
  assert.equal(limit.cylAjaxResponseLimit(0, 1600), 100);
  assert.equal(limit.cylAjaxResponseLimit(-1, 1600), 100);
  assert.equal(limit.cylAjaxResponseLimit(0, null), limit.CYL_AJAX_FALLBACK_MAX_BYTES);
});

test('the headers alone refuse only an uncompressed body over the limit', () => {
  const headers = (pairs) => new Map(Object.entries(pairs).map(([k, v]) => [k, [v]]));
  const declared = (pairs, method = 'GET') => limit.cylAjaxDeclaredTooLarge(method, headers(pairs), 10);
  assert.equal(declared({ 'content-length': '11' }), true);
  assert.equal(declared({ 'content-length': '10' }), false);
  assert.equal(declared({}), false);
  assert.equal(declared({ 'content-length': '11', 'content-encoding': 'identity' }), true);
  assert.equal(declared({ 'content-length': '11', 'content-encoding': 'gzip' }), false);
  assert.equal(declared({ 'content-length': '11' }, 'HEAD'), false);
  assert.equal(declared({ 'content-length': '11', location: '/next' }), false);
});

// [EN] One request through the module: what the page gets last. [CN] 经模块的一次请求：页面最后收到的内容。
async function answered(answer, { max = 4, free = null, params = {} } = {}) {
  const scripts = [], sent = [];
  const transport = { send: async (r) => { sent.push(r); return { status: 200, statusText: '', headers: new Map(), url: r.url, ...answer }; }, abort: () => {} };
  const mod = new m.CYLJSBridgeAjaxModule((s) => scripts.push(s), transport, { cookieHeader: () => null, setCookie: () => {} }, codec);
  mod.maxResponseBytes = max;
  mod.freeBytes = () => free;
  const call = (name, p, cb = null) => mod.methods.get(name)(p, cb, 'https://example.com');
  const callbacks = [];
  call('open', { id: 1, method: 'GET', url: '/x', href: 'https://example.com/', async: true, ...params });
  call('send', { id: 1, ...params }, params.async === false ? (p) => callbacks.push(p) : null);
  for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r));
  const props = scripts.filter((s) => s.includes('setProperties')).map((s) => JSON.parse(JSON.parse(s.slice(s.indexOf('(') + 1, s.lastIndexOf(')')))));
  return { last: callbacks[0] ?? props.at(-1), props, sent };
}
const body = (text) => ({ body: new Uint8Array(Buffer.from(text)) });

test('under and at the limit the page gets the body; over it status 0 and an error, with no headers state', async () => {
  for (const text of ['abc', 'abcd']) {
    const { last } = await answered(body(text));
    assert.deepEqual([last.status, last.responseText, last.errorType], [200, text, undefined]);
  }
  const over = await answered(body('abcde'));
  assert.deepEqual([over.last.status, over.last.errorType, over.last.responseText], [0, 'error', undefined]);
  assert.deepEqual(over.props.map((p) => p.readyState), [1, 4]);
});

test('a transport gets the limit, and one that stopped early ends as too large', async () => {
  const stopped = await answered({ status: 0, tooLarge: true, ...body('') });
  assert.equal(stopped.sent[0].maxResponseBytes, 4);
  assert.deepEqual([stopped.last.status, stopped.last.errorType], [0, 'error']);
  assert.match(stopped.last.statusText, /larger than 4 bytes/);
});

test('without a setting the limit follows the free memory', async () => {
  assert.equal((await answered(body('a'), { max: 0, free: 160 })).sent[0].maxResponseBytes, 10);
  assert.equal((await answered(body('a'), { max: 0 })).sent[0].maxResponseBytes, limit.CYL_AJAX_FALLBACK_MAX_BYTES);
});

test('a synchronous request stays refused before the network, whatever the limit', async () => {
  const sync = await answered(body('abcde'), { params: { async: false } });
  assert.equal(sync.sent.length, 0);
  assert.match(sync.last.statusText, /synchronous/);
});

test('the collected body: under and at the limit whole, over it nothing and a cancel', () => {
  const collect = (parts, headers = new Map(), max = 4) => {
    const c = new limit.CYLAjaxBodyCollector('GET', max ?? undefined);
    const cancels = [c.headers(headers), ...parts.map((p) => c.add(new Uint8Array(Buffer.from(p))))];
    return [Buffer.from(c.body()).toString(), c.over, cancels.includes(true)];
  };
  assert.deepEqual(collect(['ab', 'c']), ['abc', false, false]);
  assert.deepEqual(collect(['ab', 'cd']), ['abcd', false, false]);
  assert.deepEqual(collect(['ab', 'cde', 'f']), ['', true, true]);
  assert.deepEqual(collect([], new Map([['content-length', ['5']]])), ['', true, true]);
  // [EN] A redirect with a large body is still followed. [CN] body 很大的重定向仍然跟随。
  assert.deepEqual(collect(['abcde'], new Map([['location', ['/n']], ['content-length', ['5']]])), ['', true, false]);
  assert.deepEqual(collect(['abcdefgh'], new Map(), null), ['abcdefgh', false, false]);
});

test('a part is copied: the buffer of the callback may be reused', () => {
  const c = new limit.CYLAjaxBodyCollector('GET', 10);
  const buffer = new Uint8Array([97, 98]);
  c.add(buffer);
  buffer.fill(0);
  assert.equal(Buffer.from(c.body()).toString(), 'ab');
});

test('the memory is read only without a setting', async () => {
  let reads = 0;
  const mod = async (max) => {
    const transport = { send: async (r) => ({ status: 200, statusText: '', headers: new Map(), url: r.url, ...body('a') }), abort: () => {} };
    const module = new m.CYLJSBridgeAjaxModule(() => {}, transport, { cookieHeader: () => null, setCookie: () => {} }, codec);
    module.maxResponseBytes = max;
    module.freeBytes = () => { reads++; return 160; };
    module.methods.get('open')({ id: 1, method: 'GET', url: '/x', href: 'https://example.com/', async: true }, null, 'https://example.com');
    module.methods.get('send')({ id: 1 }, null, 'https://example.com');
    for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r));
  };
  await mod(4);
  assert.equal(reads, 0);
  await mod(0);
  assert.equal(reads, 1);
});

test('after cancel only the body of a followed redirect may be missing', () => {
  const cut = (status, headers, text = 'abcde') => {
    const c = new limit.CYLAjaxBodyCollector('GET', 4);
    c.headers(new Map(Object.entries(headers).map(([k, v]) => [k, [v]])));
    c.add(new Uint8Array(Buffer.from(text)));
    return c.cut(status);
  };
  assert.equal(cut(302, {}), true);
  assert.equal(cut(302, { location: '/n' }), false);
  assert.equal(cut(201, { location: '/n' }), true);
  assert.equal(cut(300, { location: '/n' }), true);
  assert.equal(cut(200, {}), true);
  assert.equal(cut(200, {}, 'abcd'), false);
});
