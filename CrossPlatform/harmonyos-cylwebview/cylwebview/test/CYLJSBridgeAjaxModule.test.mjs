// [EN] The ajax module with a fake network, cookie store and codec. UNVERIFIED on a device. [CN] 用替身网络、Cookie 存储与编解码测试 ajax 模块；未在设备上验证。
import test from 'node:test';
import assert from 'node:assert/strict';
import './cyl-ts-import.mjs';

const m = await import('../src/main/ets/CYLJSBridgeAjaxModule.ts');

const codec = {
  base64Decode: (t) => new Uint8Array(Buffer.from(t, 'base64')),
  base64Encode: (b) => Buffer.from(b).toString('base64'),
  utf8Encode: (t) => new Uint8Array(Buffer.from(t, 'utf8')),
  decode: (b) => Buffer.from(b).toString('utf8'),
};
const reply = (status, headers = {}, text = '') => ({
  status, statusText: String(status),
  headers: new Map(Object.entries(headers).map(([k, v]) => [k.toLowerCase(), Array.isArray(v) ? v : [v]])),
  body: new Uint8Array(Buffer.from(text)),
});

function make(handler) {
  const sent = [], scripts = [], jar = [], aborted = [];
  const transport = { send: async (r) => { sent.push(r); return handler(r, sent.length); }, abort: (t) => aborted.push(t) };
  const cookies = { cookieHeader: () => 'sid=1', setCookie: (u, v) => jar.push([u, v]) };
  const mod = new m.CYLJSBridgeAjaxModule((s) => scripts.push(s), transport, cookies, codec);
  const call = (name, params, cb = null) => mod.methods.get(name)(params, cb);
  const done = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
  const props = () => scripts.filter((s) => s.includes('setProperties')).map((s) => JSON.parse(JSON.parse(s.slice(s.indexOf('(') + 1, s.lastIndexOf(')')))));
  return { mod, sent, scripts, jar, aborted, call, done, props };
}
const page = 'https://example.com/index.html';

test('a POST keeps its body, content type, cookie and reports DONE', async () => {
  const t = make(() => reply(200, { 'Content-Type': 'text/plain; charset=utf-8', 'Set-Cookie': ['a=b; Path=/'] }, 'ok'));
  t.call('create', { id: 1 });
  t.call('open', { id: 1, method: 'post', url: '/login', href: page, async: true });
  t.call('setRequestHeader', { id: 1, headerName: 'X-A', headerValue: 'v' });
  t.call('send', { id: 1, bodyType: 'String', value: 'a=1', formEnctype: 'application/x-www-form-urlencoded' });
  await t.done();
  assert.equal(t.sent.length, 1);
  assert.equal(t.sent[0].token, '1');
  assert.equal(t.sent[0].method, 'POST');
  assert.equal(t.sent[0].url, 'https://example.com/login');
  assert.equal(Buffer.from(t.sent[0].body).toString(), 'a=1');
  assert.equal(t.sent[0].headers.get('Content-Type'), 'application/x-www-form-urlencoded');
  assert.equal(t.sent[0].headers.get('Cookie'), 'sid=1');
  assert.deepEqual(t.jar, [['https://example.com/login', 'a=b; Path=/']]);
  const states = t.props().map((p) => p.readyState);
  assert.deepEqual(states, [1, 2, 3, 4]);
  assert.equal(t.props().at(-1).responseText, 'ok');
  assert.ok(t.scripts.at(-1).includes('deleteObject'));
});

test('a 302 after POST becomes a GET without body and cookies are saved at every hop', async () => {
  const t = make((r, n) => n === 1 ? reply(302, { Location: '/home', 'Set-Cookie': 's=1' }) : reply(200, {}, 'home'));
  t.call('open', { id: 'a', method: 'POST', url: '/session', href: page, async: true });
  t.call('send', { id: 'a', bodyType: 'String', value: 'x' });
  await t.done();
  assert.equal(t.sent[1].method, 'GET');
  assert.equal(t.sent[1].url, 'https://example.com/home');
  assert.equal(t.sent[1].body, null);
  assert.equal(t.jar.length, 1);
});

test('307 keeps the method and the body', async () => {
  const t = make((r, n) => n === 1 ? reply(307, { Location: '/b' }) : reply(200));
  t.call('open', { id: 1, method: 'POST', url: '/a', href: page, async: true });
  t.call('send', { id: 1, bodyType: 'String', value: 'keep' });
  await t.done();
  assert.equal(t.sent[1].method, 'POST');
  assert.equal(Buffer.from(t.sent[1].body).toString(), 'keep');
});

test('a cross-origin answer without CORS headers is blocked; with a credentials request no cookie unless withCredentials', async () => {
  const t = make(() => reply(200, {}, 'secret'));
  t.call('open', { id: 1, method: 'GET', url: 'https://other.test/x', href: page, async: true });
  t.call('send', { id: 1 });
  await t.done();
  assert.equal(t.sent[0].headers.get('Cookie'), undefined);
  assert.equal(t.sent[0].headers.get('Origin'), 'https://example.com');
  assert.equal(t.props().at(-1).errorType, 'error');
  assert.match(t.props().at(-1).statusText, /blocked by CORS/);
});

test('a non-simple cross-origin request is preflighted first', async () => {
  const t = make((r) => r.method === 'OPTIONS'
    ? reply(204, { 'Access-Control-Allow-Origin': 'https://example.com', 'Access-Control-Allow-Headers': 'x-a', 'Access-Control-Allow-Methods': 'PUT' })
    : reply(200, { 'Access-Control-Allow-Origin': 'https://example.com' }, 'ok'));
  t.call('open', { id: 1, method: 'PUT', url: 'https://other.test/x', href: page, async: true });
  t.call('setRequestHeader', { id: 1, headerName: 'X-A', headerValue: '1' });
  t.call('send', { id: 1, bodyType: 'String', value: '{}' });
  await t.done();
  assert.deepEqual(t.sent.map((r) => r.method), ['OPTIONS', 'PUT']);
  assert.deepEqual(t.sent.map((r) => r.token), ['1', '1']);
  assert.equal(t.sent[0].headers.get('Access-Control-Request-Headers'), 'x-a');
  assert.equal(t.props().at(-1).responseText, 'ok');
});

test('an unknown method ends with 405; a synchronous request is refused with a reason', async () => {
  const t = make(() => reply(200));
  t.call('open', { id: 1, method: 'BREW', url: '/x', href: page, async: true });
  assert.equal(t.props().at(-1).status, 405);
  let answer = null;
  t.call('open', { id: 2, method: 'GET', url: '/x', href: page, async: false });
  t.call('send', { id: 2 }, (a) => { answer = a; });
  assert.equal(answer.errorType, 'error');
  assert.equal(t.sent.length, 0);
});

test('abort reaches the transport; cancelAll sends nothing to the page', async () => {
  const t = make(() => new Promise(() => {}));
  t.call('open', { id: 1, method: 'GET', url: '/x', href: page, async: true });
  t.call('send', { id: 1 });
  t.call('abort', { id: 1 });
  assert.deepEqual(t.aborted, ['1']);
  const before = t.scripts.length;
  t.call('open', { id: 3, method: 'GET', url: '/y', href: page, async: true });
  t.mod.cancelAll();
  assert.equal(t.aborted.length, 2);
  assert.equal(t.scripts.length, before + 1); // only the OPENED message of id 3
});

test('binary answers come as base64; form bodies match Android', () => {
  const body = m.cylAjaxBody({ bodyType: 'FormData', formEnctype: 'multipart/form-data', value: { fileKeys: ['f'], formData: [['a', 'b'], ['f', { name: 'n.txt', type: 'text/plain', data: Buffer.from('hi').toString('base64') }]] } }, codec, 'seed');
  const text = Buffer.from(body.bytes).toString();
  assert.equal(body.overridesContentType, true);
  assert.equal(body.contentType, 'multipart/form-data; boundary=----CYLJSBridgeFormBoundaryseed');
  assert.ok(text.includes('name="a"\r\n\r\nb\r\n'));
  assert.ok(text.includes('filename="n.txt"\r\nContent-Type: text/plain\r\n\r\nhi\r\n'));
  const url = m.cylAjaxBody({ bodyType: 'FormData', value: { formData: [['a b', 'c&d']] } }, codec);
  assert.equal(Buffer.from(url.bytes).toString(), 'a%20b=c%26d');
  assert.equal(m.cylAjaxBody({ bodyType: 'ArrayBuffer', value: 'data:x;base64,aGk' }, codec).bytes.length, 2);
});

test('origin helpers', () => {
  assert.equal(m.cylAjaxOriginOf('https://A.com/x'), 'https://a.com:443');
  assert.equal(m.cylAjaxOriginHeaderOf('http://a.com:8080/x'), 'http://a.com:8080');
  assert.equal(m.cylAjaxOriginHeaderOf('https://a.com:443/x'), 'https://a.com');
  assert.equal(m.cylAjaxCharsetOf('text/html; charset="gbk"'), 'gbk');
  assert.equal(m.cylAjaxResolve('../a', 'https://x.test/p/q/r'), 'https://x.test/p/a');
});
