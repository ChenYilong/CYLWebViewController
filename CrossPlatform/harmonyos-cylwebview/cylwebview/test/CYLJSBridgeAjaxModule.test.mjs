// [EN] The ajax module with a fake network, cookie store and codec. The module has run on an emulator, not on a physical device. [CN] 用替身网络、Cookie 存储与编解码测试 ajax 模块；该模块在模拟器上运行过，未在真机上运行。
import test from 'node:test';
import assert from 'node:assert/strict';
import './cyl-ts-import.mjs';

const m = await import('../src/main/ets/CYLJSBridgeAjaxModule.ts');
const { CYLJSBridgeModuleRegister } = await import('../src/main/ets/CYLJSBridgeModule.ts');
const { CYLJSBridgeMessageDispatcher } = await import('../src/main/ets/CYLJSBridgeMessageDispatcher.ts');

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

// [EN] `view`: what the web view reports for the calling frame. [CN] `view`：WebView 报告的调用 frame。
function make(handler, view = 'https://example.com') {
  const sent = [], scripts = [], jar = [], aborted = [];
  const transport = { send: async (r) => { sent.push(r); const answer = await handler(r, sent.length); return answer && !('url' in answer) ? { ...answer, url: r.url } : answer; }, abort: (t) => aborted.push(t) };
  const cookies = { cookieHeader: () => 'sid=1', setCookie: (u, v) => jar.push([u, v]) };
  const mod = new m.CYLJSBridgeAjaxModule((s) => scripts.push(s), transport, cookies, codec);
  const call = (name, params, cb = null, caller = view) => mod.methods.get(name)(params, cb, caller);
  const done = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
  const props = () => scripts.filter((s) => s.includes('setProperties')).map((s) => JSON.parse(JSON.parse(s.slice(s.indexOf('(') + 1, s.lastIndexOf(')')))));
  return { mod, sent, scripts, jar, aborted, call, done, props };
}
const page = 'https://example.com/index.html';
// [EN] The transport's token: calling origin and id. [CN] 传输层 token：调用源与 id。
const token = (id) => 'https://example.com:443 ' + id;

test('a POST keeps its body, content type, cookie and reports DONE', async () => {
  const t = make(() => reply(200, { 'Content-Type': 'text/plain; charset=utf-8', 'Set-Cookie': ['a=b; Path=/'] }, 'ok'));
  t.call('create', { id: 1 });
  t.call('open', { id: 1, method: 'post', url: '/login', href: page, async: true });
  t.call('setRequestHeader', { id: 1, headerName: 'X-A', headerValue: 'v' });
  t.call('send', { id: 1, bodyType: 'String', value: 'a=1', formEnctype: 'application/x-www-form-urlencoded' });
  await t.done();
  assert.equal(t.sent.length, 1);
  assert.equal(t.sent[0].token, token(1));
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
  assert.deepEqual(t.sent.map((r) => r.token), [token(1), token(1)]);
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
  assert.deepEqual(t.aborted, [token(1)]);
  const before = t.scripts.length;
  t.call('open', { id: 3, method: 'GET', url: '/y', href: page, async: true });
  t.mod.cancelAll();
  assert.equal(t.aborted.length, 1); // id 3 was never sent: nothing runs in the transport to stop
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

test('the transport gets the id of the page request, so one abort stops one request only', async () => {
  const t = make(() => new Promise(() => {}));
  for (const id of [1, 2]) {
    t.call('open', { id, method: 'GET', url: '/x' + id, href: page, async: true });
    t.call('send', { id });
  }
  t.call('abort', { id: 2 });
  assert.deepEqual(t.sent.map((r) => r.token), [token(1), token(2)]);
  assert.deepEqual(t.aborted, [token(2)]);
});

test('a request that is opened, then aborted before send, does not stay in memory', async () => {
  const t = make(() => reply(200));
  t.call('open', { id: 5, method: 'GET', url: '/x', href: page, async: true });
  t.call('abort', { id: 5 });
  assert.equal(t.mod.requests.size, 0);
  assert.deepEqual(t.aborted, []);
  t.call('open', { id: 5, method: 'GET', url: '/x', href: page, async: true });
  t.call('send', { id: 5 });
  await t.done();
  assert.equal(t.props().at(-1).status, 200);
  assert.equal(t.mod.requests.size, 0);
});

test('PATCH reaches the transport as PATCH; the status text is the standard phrase', async () => {
  const t = make(() => reply(404));
  t.call('open', { id: 1, method: 'patch', url: '/x', href: page, async: true });
  t.call('send', { id: 1, bodyType: 'String', value: '{}' });
  await t.done();
  assert.equal(t.sent[0].method, 'PATCH');
  const last = t.props().at(-1);
  assert.equal(last.status, 404);
  assert.equal(m.cylAjaxStatusText(404), 'Not Found');
  assert.equal(m.cylAjaxStatusText(299), '');
});

test('relative URLs resolve as in a browser (ArkTS has no global URL)', () => {
  const base = 'https://example.com/a/b/index.html?q=1#frag';
  const cases = [
    ['x.json', 'https://example.com/a/b/x.json'],
    ['../x.json', 'https://example.com/a/x.json'],
    ['../../../x', 'https://example.com/x'],
    ['/root?a=b', 'https://example.com/root?a=b'],
    ['//cdn.example.org/lib.js', 'https://cdn.example.org/lib.js'],
    ['?z=2', 'https://example.com/a/b/index.html?z=2'],
    ['#h', 'https://example.com/a/b/index.html?q=1#h'],
    ['', 'https://example.com/a/b/index.html?q=1'],
    ['https://other.org', 'https://other.org/'],
    ['./c/./d/..', 'https://example.com/a/b/c/'],
  ];
  for (const [input, expected] of cases) {
    assert.equal(m.cylAjaxResolve(input, base), expected, input);
  }
  assert.equal(m.cylAjaxResolve('x', null), 'x');
  assert.equal(m.cylAjaxResolve('x', 'https://example.com'), 'https://example.com/x');
});

test('null and undefined parameters do not throw', async () => {
  const t = make(() => reply(200));
  t.call('open', { id: 1, method: 'POST', url: '/x', href: page, async: true });
  t.call('setRequestHeader', { id: 1, headerName: 'X-A', headerValue: null });
  t.call('setRequestHeader', { id: 1, headerName: null, headerValue: 'v' });
  t.call('setRequestHeader', null);
  t.call('send', { id: 1, bodyType: 'String', value: null });
  await t.done();
  assert.equal(t.sent[0].body, null);
  assert.equal(t.sent[0].headers.get('X-A'), '');
  assert.equal(t.props().at(-1).status, 200);
  t.call('send', null);
  t.call('abort', null);
  t.call('open', null);
});

test('a body without a content type gets the browser default, never the application/json of net.http', async () => {
  const t = make(() => reply(200));
  t.call('open', { id: 1, method: 'POST', url: '/x', href: page, async: true });
  t.call('send', { id: 1, bodyType: 'String', value: 'a=1' });
  t.call('open', { id: 2, method: 'POST', url: '/x', href: page, async: true });
  t.call('send', { id: 2, bodyType: 'Blob', value: 'aGk=' });
  t.call('open', { id: 3, method: 'POST', url: '/x', href: page, async: true });
  t.call('setRequestHeader', { id: 3, headerName: 'content-type', headerValue: 'application/json' });
  t.call('send', { id: 3, bodyType: 'String', value: '{}' });
  await t.done();
  const type = (r) => [...r.headers].find(([k]) => k.toLowerCase() === 'content-type')?.[1];
  assert.equal(type(t.sent[0]), 'text/plain;charset=UTF-8');
  assert.equal(type(t.sent[1]), 'application/octet-stream');
  assert.equal(type(t.sent[2]), 'application/json');
});

// [EN] gap-2: a transport that follows redirects itself must not let the page read another origin. [CN] gap-2：自行跟随重定向的传输层不得让页面读到其他源的内容。
const follow = async (answer, href = 'https://app.example/index.html') => {
  const t = make(() => answer, 'https://app.example');
  t.call('open', { id: 1, method: 'GET', url: 'https://app.example/go', href, async: true });
  t.call('send', { id: 1 });
  await t.done();
  return t;
};

test('a redirect the transport followed to another origin without CORS headers is blocked', async () => {
  const t = await follow({ ...reply(200, { 'set-cookie': 'a=1' }, 'secret'), url: 'https://other.example/secret' });
  const last = t.props().at(-1);
  assert.equal(last.status, 0);
  assert.match(last.statusText, /blocked by CORS/);
  assert.equal(last.responseText, undefined);
  assert.deepEqual(t.jar, [], 'no cookie of another origin without withCredentials');
});

test('the final URL decides: allowed by CORS, or back on the page origin', async () => {
  const cors = await follow({ ...reply(200, { 'access-control-allow-origin': '*' }, 'ok'), url: 'https://other.example/open' });
  assert.equal(cors.props().at(-1).responseText, 'ok');
  const same = await follow({ ...reply(200, {}, 'mine'), url: 'https://app.example/there' });
  assert.equal(same.props().at(-1).responseText, 'mine');
});

test('an answer whose final URL the transport cannot tell is refused', async () => {
  const t = await follow({ ...reply(200, {}, 'unknown'), url: undefined });
  assert.equal(t.props().at(-1).status, 0);
  assert.equal(t.props().at(-1).errorType, 'error');
  assert.equal(t.props().at(-1).responseText, undefined);
});

// [EN] Review of PR 73 round 2: every redirect hop is checked as a browser does. [CN] PR 73 第二轮评审：每个重定向跳转都按浏览器规则检查。
const hops = async (handler, withCredentials = false, headers = {}, method = 'GET') => {
  const t = make(handler, 'https://app.example');
  t.call('open', { id: 1, method, url: 'https://app.example/go', href: 'https://app.example/page', async: true, withCredentials });
  for (const [headerName, headerValue] of Object.entries(headers)) {
    t.call('setRequestHeader', { id: 1, headerName, headerValue });
  }
  t.call('send', method === 'GET' ? { id: 1 } : { id: 1, bodyType: 'String', value: '{}' });
  await t.done();
  return t;
};

test('a redirect to another origin is preflighted and refused before the request goes there', async () => {
  const t = await hops((r) => r.method === 'OPTIONS' ? reply(204) : reply(307, { Location: 'https://bank.example/transfer' }),
    true, { 'Content-Type': 'application/json', 'X-A': '1' }, 'POST');
  assert.deepEqual(t.sent.map((r) => r.method + ' ' + r.url), ['POST https://app.example/go', 'OPTIONS https://bank.example/transfer']);
  assert.match(t.props().at(-1).statusText, /blocked by CORS preflight/);
});

test('a redirect answer of another origin needs CORS', async () => {
  const t = await hops((r, n) => n === 1 ? reply(302, { Location: 'https://b.example/x' })
    : n === 2 ? reply(302, { Location: 'https://c.example/y' }) : reply(200, { 'Access-Control-Allow-Origin': '*' }, 'secret'));
  assert.equal(t.sent.length, 2);
  assert.equal(t.props().at(-1).status, 0);
  assert.match(t.props().at(-1).statusText, /blocked by CORS/);
});

// [EN] The error text the page gets carries no address. [CN] 页面收到的错误文本不含地址。
const away = 'https://b.example/x?m=zz-marker';
const textOnly = (t, expected) => {
  assert.equal(t.props().at(-1).status, 0);
  assert.equal(t.props().at(-1).statusText, expected);
  assert.ok(!t.scripts.some((s) => s.includes('zz-marker') || s.includes('b.example')), t.scripts.join('\n'));
};

test('the CORS text of a redirect answer has no address', async () => {
  textOnly(await hops((r, n) => n === 1 ? reply(302, { Location: away }) : reply(302, { Location: '/y' })), 'blocked by CORS');
});

test('the CORS text of a final answer has no address', async () => {
  textOnly(await hops((r, n) => n === 1 ? reply(302, { Location: away }) : reply(200, {}, 'body')), 'blocked by CORS');
});

test('the CORS text of a preflight has no address', async () => {
  const t = await hops((r) => r.method === 'OPTIONS' ? reply(204) : reply(307, { Location: away }), true, { 'X-A': '1' });
  textOnly(t, 'blocked by CORS preflight');
});

test('the CORS text of an answer with no reported address has no address', async () => {
  textOnly(await hops((r, n) => n === 1 ? reply(302, { Location: away }) : { ...reply(200), url: undefined }), 'blocked by CORS');
});

test('the text of a network error has no address', async () => {
  const t = await hops((r, n) => {
    if (n === 1) {
      return reply(302, { Location: away });
    }
    throw Object.assign(new Error('could not connect to ' + r.url), { code: 1007900007 });
  });
  textOnly(t, 'network error 1007900007');
});

test('too many redirects is an error, not the last redirect answer', async () => {
  const t = await hops(() => reply(302, { Location: '/go' }));
  assert.equal(t.props().at(-1).status, 0);
  assert.equal(t.props().at(-1).statusText, 'too many redirects');
});

test('a Location that is not http or https is refused before the transport', async () => {
  const t = await hops((r, n) => n === 1 ? reply(302, { Location: 'file:///etc/hosts' }) : reply(200, { 'Access-Control-Allow-Origin': '*' }, 'x'));
  assert.equal(t.sent.length, 1);
  assert.equal(t.props().at(-1).status, 0);
});

// [EN] The origin of a request is the one of the calling frame; the message only helps to resolve relative addresses.
// [CN] 请求的源取自调用 frame；消息内容只用于解析相对地址。
const posted = () => {
  const t = make((r) => reply(200, { 'Set-Cookie': 'n=1' }, 'private'));
  const register = new CYLJSBridgeModuleRegister();
  register.registerModule(t.mod);
  const bridge = new CYLJSBridgeMessageDispatcher(register, (run) => run(), () => {});
  const post = (method, data, caller) => bridge.dispatchMessageFromJS(JSON.stringify({ module: 'ajax', method, data }), caller);
  return { ...t, bridge, post };
};
const bank = 'https://bank.example/account';

test('the origin comes from the web view, not from the message', async () => {
  const cases = [['https://other.example/index.html', bank], ['https://other.example/x', undefined], ['about:blank', bank],
    ['data:text/html,a', bank], ['null', bank], ['', bank]];
  for (const [caller, href] of cases) {
    const t = posted();
    t.post('open', { id: 1, method: 'GET', url: bank, href, async: true }, caller);
    t.post('send', { id: 1 }, caller);
    await t.done();
    const last = t.props().at(-1);
    assert.equal(last.status, 0, String(caller));
    assert.match(last.statusText, /blocked by CORS/, String(caller));
    assert.equal(last.responseText, undefined, String(caller));
    assert.equal(t.sent[0].headers.get('Cookie'), undefined, String(caller));
    assert.deepEqual(t.jar, [], String(caller));
  }
});

test('the origin of the calling frame keeps its own requests, and a file page stays same-origin', async () => {
  for (const caller of ['https://bank.example/index.html', 'blob:https://bank.example/u-u', 'file:///data/web/index.html']) {
    const t = posted();
    t.post('open', { id: 1, method: 'GET', url: bank, async: true }, caller);
    t.post('send', { id: 1 }, caller);
    await t.done();
    assert.equal(t.props().at(-1).responseText, 'private', caller);
    assert.equal(t.sent[0].headers.get('Cookie'), 'sid=1', caller);
  }
});

test('a request is only continued by the origin that opened it', async () => {
  const t = posted();
  t.post('open', { id: 1, method: 'POST', url: bank, async: true }, 'https://bank.example/a');
  t.post('send', { id: 1, bodyType: 'String', value: 'from another frame' }, 'https://other.example/x');
  t.post('setRequestHeader', { id: 1, headerName: 'X-A', headerValue: 'v' }, 'https://other.example/x');
  await t.done();
  assert.equal(t.sent.length, 0);
  t.post('send', { id: 1 }, 'https://bank.example/b');
  await t.done();
  assert.equal(t.sent.length, 1);
  assert.equal(t.sent[0].headers.get('X-A'), undefined);
});

const request = async (caller, data, headers = {}) => {
  const t = posted();
  t.post('open', { id: 1, method: 'GET', async: true, ...data }, caller);
  for (const [headerName, headerValue] of Object.entries(headers)) {
    t.post('setRequestHeader', { id: 1, headerName, headerValue }, caller);
  }
  t.post('send', { id: 1 }, caller);
  await t.done();
  return t;
};
const view = 'https://bank.example';

test('headers a script may not set are not taken from the page', async () => {
  const t = await request(view + '/index.html', { url: bank, referer: 'https://other.example/a' }, { 'Cookie': 'forged=1',
    'origin': 'https://other.example', 'Host': 'other.example', 'Referer': 'https://other.example/a', 'Content-Length': '999',
    'Sec-Fetch-Site': 'same-origin', 'Proxy-Authorization': 'x', 'Via': 'x', 'X-HTTP-Method-Override': 'TRACE', 'X-Test': 'kept' });
  assert.deepEqual(Object.fromEntries(t.sent[0].headers), { 'Cookie': 'sid=1', 'Referer': view + '/', 'X-Test': 'kept' });
});

test('the Referer of the page counts only for its own origin', async () => {
  const referer = async (caller, url, value) => {
    const t = posted();
    t.post('open', { id: 1, method: 'GET', url, referer: value, async: true }, caller);
    t.post('send', { id: 1 }, caller);
    await t.done();
    return t.sent[0].headers.get('Referer');
  };
  assert.equal(await referer(view, bank, view + '/before?q=1#f'), view + '/before?q=1');
  assert.equal(await referer(view, bank, null), view + '/');
  assert.equal(await referer(view, 'https://other.example/x', view + '/before'), view + '/');
  assert.equal(await referer(view, 'http://127.0.0.1/x', view + '/before'), undefined);
  assert.equal(await referer('null', bank, view + '/before'), undefined);
});

test('every answer names the origin of the calling frame', async () => {
  for (const [caller, frameOrigin] of [['https://Bank.example:443/a', view], ['http://a.example:8/x', 'http://a.example:8'],
    ['about:blank', 'about:'], ['file:///data/i.html', 'null']]) {
    const t = await request(caller, { url: bank });
    assert.deepEqual([...new Set(t.props().map((p) => p.frameOrigin))], [frameOrigin], caller);
  }
  const register = new CYLJSBridgeModuleRegister();
  register.registerModule({ moduleName: 'demo', methods: new Map([['echo', (params, callback) => callback?.({})]]) });
  const scripts = [];
  const bridge = new CYLJSBridgeMessageDispatcher(register, (run) => run(), (s) => scripts.push(s));
  bridge.dispatchMessageFromJS('{"module":"demo","method":"echo","callbackId":"a","data":{}}', view + '/index.html');
  bridge.dispatchMessageFromJS('{"module":"demo","method":"none","callbackId":"b","data":{}}');
  const names = scripts.map((s) => JSON.parse(JSON.parse(s.slice(s.indexOf('(') + 1, -1))).frameOrigin);
  assert.deepEqual(names, [view, undefined]);
});

test('a synchronous send finds the request its frame opened', async () => {
  const t = posted();
  t.post('open', { id: 1, method: 'GET', url: bank, async: false }, view);
  const answer = JSON.parse(t.bridge.handleSyncCall('{"module":"ajax","method":"send","data":{"id":1}}', 'about:srcdoc'));
  assert.match(answer.statusText, /synchronous XMLHttpRequest is not supported/);
  assert.equal(answer.frameOrigin, view);
});

test('calls of the app keep same-origin access', async () => {
  const t = make(() => reply(200, {}, 'mine'), null);
  t.call('open', { id: 1, method: 'GET', url: bank, async: true });
  t.call('setRequestHeader', { id: 1, headerName: 'Referer', headerValue: 'https://app.example/own' });
  t.call('send', { id: 1 });
  await t.done();
  assert.equal(t.props().at(-1).responseText, 'mine');
  assert.equal(t.sent[0].headers.get('Cookie'), 'sid=1');
  assert.equal(t.sent[0].headers.get('Referer'), 'https://app.example/own');
  assert.equal(t.props().at(-1).frameOrigin, undefined);
});

// [EN] One parsed address: the transport and the cookie store get the rebuilt one, never the text of the page. [CN] 只解析一次：传输层与 Cookie 存储只收到重建后的地址。
const visit = async (target, handler = () => reply(200, {}, 'x'), withCredentials = true) => {
  const sent = [], asked = [];
  const transport = { send: async (r) => { sent.push(r); const a = handler(r, sent.length); return { ...a, url: a.url ?? r.url }; }, abort: () => {} };
  const scripts = [];
  const mod = new m.CYLJSBridgeAjaxModule((s) => scripts.push(s), transport, { cookieHeader: (u) => { asked.push(u); return 'sid=1'; }, setCookie: () => {} }, codec);
  mod.sameSiteHosts = ['app.example', 'bank.example'];
  mod.methods.get('open')({ id: 1, method: 'GET', url: target, href: 'https://app.example/page', async: true, withCredentials }, null, 'https://app.example');
  mod.methods.get('send')({ id: 1 }, null, 'https://app.example');
  for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r));
  const last = JSON.parse(JSON.parse(scripts.filter((s) => s.includes('setProperties')).at(-1).match(/setProperties\((.*)\)$/)[1]));
  return { sent: sent.map((r) => r.url), asked, last };
};
const crafted = [
  ['https://x@evil.example:443@bank.example/transfer', 'https://bank.example/transfer'],
  ['https://bank.example\\@evil.example/x', 'https://bank.example/@evil.example/x'],
  ['https://bank.example\\api\\transfer\\@evil.example/%2e%2e', 'https://bank.example/api/transfer/@evil.example/%2e%2e'],
  ['HTTPS://Ba\tnk.Example?q=\\', 'https://bank.example/?q=\\'],
];

test('crafted addresses reach the transport and the cookie store only rebuilt', async () => {
  for (const [target, address] of crafted) {
    const t = await visit(target);
    assert.deepEqual(t.sent, [address], target);
    assert.deepEqual(t.asked, [address], target);
    const quiet = await visit(target, undefined, false);
    assert.deepEqual(quiet.asked, [], target);
  }
});

test('a crafted Location is rebuilt the same way', async () => {
  for (const [target, address] of crafted.slice(0, 2)) {
    const t = await visit('https://app.example/go', (r, n) => n === 1 ? reply(307, { Location: target }) : reply(200, {}, 'x'));
    assert.deepEqual(t.sent, ['https://app.example/go', address], target);
    assert.deepEqual(t.asked, ['https://app.example/go', address], target);
  }
});

test('an unusual host is refused before the transport and the cookie store', async () => {
  for (const target of ['https://bank.example~.evil.example/', 'https://bank%2eexample/', 'https://bank\u212A.example/', 'https://fa\u00DF.de/',
    'https://bank.example:80x/', 'https://bank.example:70000/', 'ftp://bank.example/', 'https:///x']) {
    const t = await visit(target);
    assert.deepEqual([t.sent, t.asked, t.last.status], [[], [], 0], target);
  }
  const t = await visit('https://app.example/go', () => reply(302, { Location: 'https://bank.example~.evil.example/' }));
  assert.deepEqual(t.sent, ['https://app.example/go']);
  assert.equal(t.last.status, 0);
});

test('a header name must be a token and its value one line', () => {
  for (const [name, value] of [['Cookie: sid=forged; x', '1'], ['X-A\r\nHost', '1'], ['X A', '1'], ['', '1'], ['X-A', 'a\r\nHost: b'],
    ['X-A', 'a\nb'], ['X-A', 'a\u0000']]) {
    assert.equal(m.cylAjaxIsForbiddenHeader(name, value), true, JSON.stringify([name, value]));
  }
  for (const name of ['X-Test', "x!#$%&'*+-.^_`|~9"]) {
    assert.equal(m.cylAjaxIsForbiddenHeader(name, 'a b; c'), false, name);
  }
});

// [EN] ArkWeb's cookie API tells nothing about SameSite: another site gets no cookie unless both hosts are listed. [CN] ArkWeb 不提供 SameSite 信息：其他站点不带 Cookie，除非两个主机都在列表中。
test('a cross-site request with credentials carries no cookie unless both hosts are the app\'s own', async () => {
  const cookie = async (page, target, hosts) => {
    const sent = [];
    const mod = new m.CYLJSBridgeAjaxModule(() => {}, { send: async (r) => { sent.push(r); return { ...reply(200, {}, ''), url: r.url }; }, abort: () => {} },
      { cookieHeader: () => 'strict=1', setCookie: () => {} }, codec);
    if (hosts) mod.sameSiteHosts = hosts;
    mod.methods.get('open')({ id: 1, method: 'POST', url: target, href: page + '/p', async: true, withCredentials: true }, null, page);
    mod.methods.get('send')({ id: 1, bodyType: 'String', value: 'a=1' }, null, page);
    for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r));
    return sent[0].headers.get('Cookie');
  };
  assert.equal(await cookie('https://evil.example', 'https://bank.example/t'), undefined);
  assert.equal(await cookie('https://notbank.example', 'https://bank.example/t'), undefined);
  assert.equal(await cookie('http://192.168.0.1', 'http://2.168.0.1/'), undefined);
  assert.equal(await cookie('https://bank.example', 'https://bank.example:8443/'), 'strict=1');
  assert.equal(await cookie('https://www.bank.example', 'https://bank.example/'), 'strict=1');
  assert.equal(await cookie('https://bank.example', 'https://api.bank.example/'), 'strict=1');
  assert.equal(await cookie('https://app.example', 'https://api.other.example/', ['api.other.example']), undefined);
  assert.equal(await cookie('https://app.example', 'https://api.other.example/', ['App.example', 'api.other.example']), 'strict=1');
});

const { cylFrameOriginOf } = await import('../src/main/ets/CYLJSBridgeFrameOrigin.ts');

test('an about: frame is marked, so its answer can go to frames of the top origin', () => {
  assert.equal(cylFrameOriginOf('about:srcdoc'), 'about:');
  assert.equal(cylFrameOriginOf('about:blank'), 'about:');
  assert.equal(cylFrameOriginOf('data:text/html,a'), 'null');
});

test('a custom scheme page without a host is marked with its scheme, never as the origin of a target', async () => {
  assert.equal(cylFrameOriginOf('myapp:///index.html'), 'myapp://');
  assert.equal(cylFrameOriginOf('MyApp://'), 'myapp://');
  assert.equal(cylFrameOriginOf('blob:myapp:///a'), 'myapp://');
  for (const address of ['http:///x', 'https://', 'file:///x', 'data:///x', 'blob:///x', 'about:///x', 'myapp:x']) {
    assert.notEqual(cylFrameOriginOf(address), address.split(':')[0] + '://', address);
  }
  const t = posted();
  t.post('open', { id: 1, method: 'GET', url: bank, async: true }, 'myapp:///index.html');
  t.post('send', { id: 1 }, 'myapp:///index.html');
  await t.done();
  assert.equal(t.props().at(-1).frameOrigin, 'myapp://');
  assert.equal(t.props().at(-1).status, 0);
  assert.equal(t.sent[0].headers.get('Cookie'), undefined);
});

test('an answer for a frame that cannot be told names no origin', async () => {
  const register = new CYLJSBridgeModuleRegister();
  register.registerModule({ moduleName: 'demo', methods: new Map([['echo', (params, callback) => callback?.({})]]) });
  const scripts = [];
  const bridge = new CYLJSBridgeMessageDispatcher(register, (run) => run(), (s) => scripts.push(s));
  bridge.dispatchMessageFromJS('{"module":"demo","method":"echo","callbackId":"a","data":{}}');
  bridge.dispatchMessageFromJS('{"module":"demo","method":"echo","callbackId":"b","data":{}}', 'null');
  assert.deepEqual(scripts.map((s) => 'frameOrigin' in JSON.parse(JSON.parse(s.slice(s.indexOf('(') + 1, -1)))), [false, false]);
});

test('the user agent of a page with a line break is dropped', async () => {
  const t = make(() => reply(200), 'https://example.com');
  t.call('open', { id: 1, method: 'GET', url: '/x', href: page, useragent: 'a\r\nCookie: x=1', async: true });
  t.call('send', { id: 1 });
  await t.done();
  assert.equal(t.sent[0].headers.get('User-Agent'), undefined);
});

test('where only the top page is served, a frame of another origin is refused', async () => {
  const t = make(() => reply(200, { 'Access-Control-Allow-Origin': '*' }, 'x'), 'https://example.com');
  t.mod.askTopOrigin = async () => '"https://example.com"';
  t.call('open', { id: 1, method: 'GET', url: 'https://example.com/x', async: true }, null, 'https://other.example');
  t.call('send', { id: 1 }, null, 'https://other.example');
  t.call('open', { id: 2, method: 'GET', url: '/x', href: page, async: true }, null, 'https://example.com/frame');
  t.call('send', { id: 2 }, null, 'https://example.com/frame');
  await t.done();
  assert.deepEqual(t.sent.map((r) => r.url), ['https://example.com/x']);
  assert.equal(t.sent[0].token, 'https://example.com:443 2');
});

test('a header value loses its outer space, tab, CR and LF', async () => {
  assert.equal(m.cylAjaxIsForbiddenHeader('X-A', 'a\n'), false);
  const t = make(() => reply(200));
  t.call('open', { id: 1, method: 'GET', url: '/x', href: page, async: true });
  t.call('setRequestHeader', { id: 1, headerName: 'Authorization', headerValue: '\t Basic YTpi\r\n' });
  t.call('send', { id: 1 });
  await t.done();
  assert.equal(t.sent[0].headers.get('Authorization'), 'Basic YTpi');
});

test('a referer with a line break is dropped, and only the three form types become a content type', async () => {
  const t = make(() => reply(200));
  t.call('open', { id: 1, method: 'POST', url: '/x', href: page, async: true, referer: 'https://example.com/p;\r\nX-Requested-With: x' });
  t.call('send', { id: 1, bodyType: 'String', value: 'a', formEnctype: 'text/plain;\r\nX-Requested-With: x' });
  await t.done();
  assert.equal(t.sent[0].headers.get('Referer'), 'https://example.com/');
  assert.ok(!String(t.sent[0].headers.get('Content-Type')).includes('X-Requested-With'));
  const type = (enctype) => m.cylAjaxBody({ bodyType: 'String', value: 'a', formEnctype: enctype }, codec).contentType;
  for (const good of ['application/x-www-form-urlencoded', 'multipart/form-data', 'text/plain']) assert.equal(type(good), good);
  assert.equal(type('application/json'), null);
});

test('a host that ends in a number is an IPv4 address, read as a browser does', () => {
  const canonical = m.cylAjaxCanonicalUrl;
  assert.equal(canonical('http://192.168.0.010/'), 'http://192.168.0.8/');
  assert.equal(canonical('http://0x7f.1/'), 'http://127.0.0.1/');
  assert.equal(canonical('http://2130706433:81/a'), 'http://127.0.0.1:81/a');
  assert.equal(canonical('http://127.0.0.1./'), 'http://127.0.0.1/');
  assert.equal(canonical('http://10.0x/'), 'http://10.0.0.0/');
  assert.equal(canonical('http://1.2.example/'), 'http://1.2.example/');
  for (const bad of ['09', '1.2.3.4.5', '256.0.0.1', 'a.b.1', '1..2', '4294967296', '99999999999999999999']) {
    assert.equal(canonical('http://' + bad + '/'), null, bad);
  }
});

// [EN] The top page's origin comes from the page itself (`location.origin`), and page calls wait for it, in order. [CN] 顶层页面的源取自页面本身（`location.origin`），页面调用按顺序等待它。
test('calls wait for the top origin, and a refused request ends with an error state', async () => {
  const t = make(() => reply(200, {}, 'x'));
  let answer;
  let asked = 0;
  t.mod.askTopOrigin = () => { asked++; return new Promise((resolve) => { answer = resolve; }); };
  const top = 'https://example.com/';
  t.call('open', { id: 1, method: 'GET', url: '/x', href: page, async: true }, null, top);
  t.call('setRequestHeader', { id: 1, headerName: 'X-A', headerValue: 'v' }, null, top);
  t.call('send', { id: 1 }, null, top);
  t.call('open', { id: 2, method: 'GET', url: '/y', href: page, async: true }, null, 'https://other.example');
  await t.done();
  assert.deepEqual([asked, t.sent.length, t.props().length], [1, 0, 0]);
  answer('"https://example.com"');
  await t.done();
  assert.equal(t.sent[0].headers.get('X-A'), 'v');
  const refused = t.props().find((p) => p.id === '2');
  assert.deepEqual([refused.readyState, refused.status, refused.errorType, refused.frameOrigin], [4, 0, 'error', 'https://other.example']);
});

test('a synchronous send never waits for the top origin, and a failed question refuses', async () => {
  const t = make(() => reply(200));
  t.mod.askTopOrigin = () => new Promise(() => {});
  t.call('open', { id: 1, method: 'GET', url: '/x', href: page, async: false });
  const answers = [];
  t.mod.methods.get('send')({ id: 1 }, (p) => answers.push(p), 'https://example.com', true);
  assert.deepEqual([answers.length, answers[0].readyState, answers[0].status], [1, 4, 0]);
  t.mod.cancelAll();
  t.mod.askTopOrigin = async () => { throw new Error('no page'); };
  t.call('open', { id: 3, method: 'GET', url: '/x', href: page, async: true });
  t.call('send', { id: 3 });
  await t.done();
  assert.deepEqual([t.sent.length, t.props().at(-1).readyState, t.props().at(-1).status], [0, 4, 0]);
});

test('a late answer of the old page is ignored', async () => {
  const t = make(() => reply(200));
  const answers = [];
  t.mod.askTopOrigin = () => new Promise((resolve) => answers.push(resolve));
  t.call('open', { id: 1, method: 'GET', url: '/x', href: page, async: true });
  t.mod.cancelAll();
  t.call('open', { id: 2, method: 'GET', url: '/x', href: page, async: true });
  t.call('send', { id: 2 });
  answers[0]('"https://old.example"');
  await t.done();
  assert.equal(t.sent.length, 0);
  answers[1]('"https://example.com"');
  await t.done();
  assert.equal(t.sent.length, 1);
});

// [EN] A page of an app's own scheme has `location.origin` "null" but its address as caller: the address is asked for. [CN] App 自定义 scheme 页面的 `location.origin` 为 "null"，而调用方是其地址：因此询问地址。
test('the top page is asked for its address, so a page of an app scheme keeps its requests', async () => {
  const rule = await import('../src/main/ets/CYLAjaxTopPageRule.ts');
  const ask = (href, protocol) => new Function('location', 'return ' + rule.CYL_AJAX_TOP_ADDRESS_SCRIPT)({ href, protocol, origin: 'null' });
  assert.equal(ask('data:text/html,x', 'data:'), 'null');
  const top = 'myapp://host/index.html';
  const t = make(() => reply(200, { 'Access-Control-Allow-Origin': '*' }), top);
  t.mod.askTopOrigin = async () => JSON.stringify(ask(top, 'myapp:'));
  t.call('open', { id: 1, method: 'GET', url: 'https://example.com/x', async: true });
  t.call('send', { id: 1 });
  t.call('open', { id: 2, method: 'GET', url: 'https://example.com/y', async: true }, null, 'https://other.example/f');
  t.call('send', { id: 2 }, null, 'https://other.example/f');
  t.call('open', { id: 3, method: 'GET', url: 'https://example.com/z', async: true }, null, 'myapp://other/f');
  t.call('send', { id: 3 }, null, 'myapp://other/f');
  await t.done();
  assert.deepEqual(t.sent.map((r) => r.url), ['https://example.com/x']);
});

test('a held call that throws does not drop the calls behind it', async () => {
  const t = make(() => reply(200));
  let answer;
  t.mod.askTopOrigin = () => new Promise((resolve) => { answer = resolve; });
  const failed = [];
  t.call('open', { id: { toString: 1 }, method: 'GET', url: '/x', href: page, async: true }, (d) => failed.push(d), 'https://other.example');
  t.call('open', { id: 2, method: 'GET', url: '/x', href: page, async: true });
  t.call('send', { id: 2 });
  answer('"https://example.com/index.html"');
  await t.done();
  assert.equal(t.sent.length, 1);
  assert.equal(failed[0].error, 'failed');
});

// [EN] One request of a page to `url`; `handler` answers every hop. [CN] 页面向 `url` 发出的一个请求；每一跳由 `handler` 应答。
const run = async (handler, { method = 'GET', url, view = 'https://app.example', href = 'https://app.example/index.html', withCredentials = false, value = null }) => {
  const t = make(handler, view);
  t.call('open', { id: 1, method, url, href, async: true, withCredentials });
  t.call('send', value === null ? { id: 1 } : { id: 1, bodyType: 'String', value });
  await t.done();
  return t;
};
const allow = (origin, extra = {}) => ({ 'access-control-allow-origin': origin, ...extra });
const credentials = { 'access-control-allow-credentials': 'true' };

test('a page without an origin is allowed by Access-Control-Allow-Origin: null, with and without credentials', async () => {
  const opaque = { url: 'https://api.example/x', view: 'null', href: 'null' };
  for (const withCredentials of [false, true]) {
    const t = await run(() => reply(200, allow('null', credentials), 'ok'), { ...opaque, withCredentials });
    assert.equal(t.sent[0].headers.get('Origin'), 'null');
    assert.equal(t.props().at(-1).responseText, 'ok', 'withCredentials ' + withCredentials);
  }
  const put = await run((r) => reply(200, allow('null', { ...credentials, 'access-control-allow-methods': 'PUT' }), 'ok'),
    { ...opaque, method: 'PUT', withCredentials: true });
  assert.deepEqual(put.sent.map((r) => r.method), ['OPTIONS', 'PUT']);
  assert.equal(put.props().at(-1).responseText, 'ok');
  const normal = await run(() => reply(200, allow('null', credentials), 'no'), { url: 'https://api.example/x', withCredentials: true });
  assert.equal(normal.props().at(-1).status, 0);
});

test('a redirect on another origin is preflighted again, also without a change of origin', async () => {
  const t = await run((r) => {
    const cors = allow('https://app.example', { 'access-control-allow-methods': 'PUT' });
    if (r.method === 'OPTIONS') return reply(204, cors);
    return r.url.endsWith('/x') ? reply(307, { ...cors, location: '/y' }) : reply(200, cors, 'ok');
  }, { method: 'PUT', url: 'https://b.example/x' });
  assert.deepEqual(t.sent.map((r) => r.method + ' ' + r.url), ['OPTIONS https://b.example/x', 'PUT https://b.example/x',
    'OPTIONS https://b.example/y', 'PUT https://b.example/y']);
  assert.equal(t.props().at(-1).responseText, 'ok');
});

const back = (first, last) => (r) => r.url.startsWith('https://other.example')
  ? reply(307, { ...first, location: 'https://app.example/y' }) : reply(200, { ...last, 'set-cookie': 'a=1' }, 'mine');

test('a redirect from another origin back to the page: no cookie, Origin null and the CORS check', async () => {
  const request = { method: 'POST', url: 'https://other.example/x', value: 'a=1' };
  const t = await run(back(allow('*'), allow('null')), request);
  assert.equal(t.sent[1].headers.get('Origin'), 'null');
  assert.equal(t.sent[1].headers.get('Cookie'), undefined);
  assert.deepEqual(t.jar, []);
  assert.equal(t.props().at(-1).responseText, 'mine');
  for (const last of [{}, allow('https://app.example'), allow('app.example')]) {
    const refused = await run(back(allow('*'), last), request);
    assert.equal(refused.props().at(-1).status, 0);
    assert.equal(refused.props().at(-1).responseText, undefined);
  }
});

test('the same with credentials: cookies are sent and stored, and the answer must allow "null"', async () => {
  const request = { method: 'POST', url: 'https://other.example/x', value: 'a=1', withCredentials: true };
  const first = allow('https://app.example', credentials);
  const t = await run(back(first, allow('null', credentials)), request);
  assert.equal(t.sent[1].headers.get('Origin'), 'null');
  assert.equal(t.sent[1].headers.get('Cookie'), 'sid=1');
  assert.deepEqual(t.jar, [['https://app.example/y', 'a=1']]);
  assert.equal(t.props().at(-1).responseText, 'mine');
  const star = await run(back(first, allow('*', credentials)), request);
  assert.equal(star.props().at(-1).status, 0);
});

test('a non-simple request that comes back to the page is preflighted with Origin null', async () => {
  const t = await run((r) => {
    const cors = allow(r.url.startsWith('https://other.example') ? 'https://app.example' : 'null', { 'access-control-allow-methods': 'PUT' });
    if (r.method === 'OPTIONS') return reply(204, cors);
    return r.url.startsWith('https://other.example') ? reply(307, { ...cors, location: 'https://app.example/y' }) : reply(200, cors, 'mine');
  }, { method: 'PUT', url: 'https://other.example/x' });
  assert.deepEqual(t.sent.map((r) => r.method + ' ' + r.url), ['OPTIONS https://other.example/x', 'PUT https://other.example/x',
    'OPTIONS https://app.example/y', 'PUT https://app.example/y']);
  assert.deepEqual(t.sent.slice(2).map((r) => r.headers.get('Origin')), ['null', 'null']);
  assert.equal(t.props().at(-1).responseText, 'mine');
});

test('a chain that stays on the page origin sends no Origin, sends the cookie and needs no CORS', async () => {
  const t = await run((r, n) => n === 1 ? reply(307, { location: '/there' }) : reply(200, {}, 'mine'),
    { method: 'PUT', url: 'https://app.example/go', value: 'a=1' });
  assert.deepEqual(t.sent.map((r) => r.method + ' ' + r.url), ['PUT https://app.example/go', 'PUT https://app.example/there']);
  assert.deepEqual(t.sent.map((r) => r.headers.get('Origin')), [undefined, undefined]);
  assert.equal(t.sent[1].headers.get('Cookie'), 'sid=1');
  assert.equal(t.props().at(-1).responseText, 'mine');
});

test('a redirect that turns a POST into a GET drops the headers that describe the body', async () => {
  const cors = allow('https://app.example', { 'access-control-allow-headers': 'content-encoding, content-language, content-location' });
  const t = make((r) => {
    if (r.method === 'OPTIONS') return r.url.endsWith('/x') ? reply(204, cors) : reply(403);
    return r.url.endsWith('/x') ? reply(303, { ...cors, location: '/result' }) : reply(200, cors, 'ok');
  }, 'https://app.example');
  t.call('open', { id: 1, method: 'POST', url: 'https://b.example/x', href: 'https://app.example/index.html', async: true });
  for (const headerName of ['Content-Encoding', 'content-language', 'CONTENT-LOCATION']) {
    t.call('setRequestHeader', { id: 1, headerName, headerValue: 'gzip' });
  }
  t.call('send', { id: 1, bodyType: 'String', value: 'a=1' });
  await t.done();
  assert.deepEqual(t.sent.map((r) => r.method), ['OPTIONS', 'POST', 'GET']);
  assert.deepEqual([...t.sent[2].headers.keys()].filter((name) => name.toLowerCase().startsWith('content-')), []);
  assert.equal(t.props().at(-1).responseText, 'ok');
});

test('Origin stays "null" for the rest of a chain once a foreign origin redirected to another one', async () => {
  const hops = ['https://b.example/2', 'https://c.example/3', 'https://app.example/4', 'https://c.example/5'];
  const t = await run((r, n) => n <= hops.length ? reply(302, allow('*', { location: hops[n - 1] })) : reply(200, allow('*'), 'ok'),
    { url: 'https://app.example/1' });
  assert.deepEqual(t.sent.map((r) => r.headers.get('Origin')), [undefined, 'https://app.example', 'null', 'null', 'null']);
  assert.equal(t.props().at(-1).responseText, 'ok');
});

test('a redirect answer on the page origin needs CORS once the chain has left it', async () => {
  const t = await run((r, n) => n === 1 ? reply(302, allow('*', { location: 'https://app.example/x' }))
    : n === 2 ? reply(302, { location: '/y' }) : reply(200, allow('*'), 'no'), { url: 'https://b.example/1' });
  assert.equal(t.sent.length, 2);
  assert.equal(t.props().at(-1).status, 0);
});

test('a page without a page origin (file: or the app) is never foreign', async () => {
  for (const view of ['file:///data/a.html', null]) {
    const t = await run((r, n) => n === 1 ? reply(307, { location: 'https://c.example/y' }) : reply(200, {}, 'ok'),
      { method: 'PUT', url: 'https://b.example/x', view, href: view, value: 'a=1' });
    assert.deepEqual(t.sent.map((r) => r.method), ['PUT', 'PUT'], String(view));
    assert.deepEqual(t.sent.map((r) => r.headers.get('Origin')), [undefined, undefined], String(view));
    assert.equal(t.props().at(-1).responseText, 'ok', String(view));
  }
});

test('an https page sends nothing to an http address, first or redirected', async () => {
  for (const url of ['http://b.example/x', 'http://app.example/x', 'HTTP://10.0.0.1/x', 'http://127.0.0.1.example/x']) {
    const t = await run(() => reply(200, allow('*'), 'no'), { url });
    assert.equal(t.sent.length, 0, url);
    assert.equal(t.props().at(-1).status, 0, url);
    assert.equal(t.props().at(-1).errorType, 'error', url);
  }
  const redirected = await run(() => reply(307, allow('*', { location: 'http://b.example/y' })),
    { method: 'POST', url: 'https://b.example/x', value: 'a=1' });
  assert.deepEqual(redirected.sent.map((r) => r.url), ['https://b.example/x']);
  assert.equal(redirected.props().at(-1).status, 0);
  // [EN] A transport that followed the redirect itself: the answer is refused. [CN] 传输层自行跟随了重定向时：拒绝应答。
  const followed = await run(() => ({ ...reply(200, allow('*'), 'no'), url: 'http://b.example/y' }), { url: 'https://b.example/x' });
  assert.equal(followed.props().at(-1).status, 0);
  assert.equal(followed.props().at(-1).responseText, undefined);
});

test('loopback http is still reachable from an https page, and an http page is not restricted', async () => {
  for (const url of ['http://localhost:8/x', 'http://127.0.0.1/x', 'http://127.9.8.7:80/x', 'http://[::1]:8/x']) {
    const t = await run(() => reply(200, allow('*'), 'ok'), { url });
    assert.equal(t.props().at(-1).responseText, 'ok', url);
  }
  const plain = await run(() => reply(200, allow('*'), 'ok'),
    { url: 'http://b.example/x', view: 'http://app.example', href: 'http://app.example/index.html' });
  assert.equal(plain.props().at(-1).responseText, 'ok');
});

test('the answer names the address after the redirects, without a fragment; a refused one names none', async () => {
  const t = await run((r, n) => n === 1 ? reply(302, { location: '/landing?a=1#top' }) : reply(200, {}, 'ok'), { url: 'https://app.example/go#part' });
  assert.equal(t.props().at(-1).responseURL, 'https://app.example/landing?a=1');
  const refused = await run(() => reply(200, {}, 'no'), { url: 'https://b.example/x' });
  assert.equal(refused.props().at(-1).status, 0);
  assert.equal(refused.props().at(-1).responseURL, undefined);
});

test('the answer names no default port', async () => {
  for (const [location, named] of [['https://app.example:443/login', 'https://app.example/login'],
    ['https://app.example:0443/login', 'https://app.example/login'], ['https://app.example:8443/login', 'https://app.example:8443/login']]) {
    const t = await run((r, n) => n === 1 ? reply(302, { location }) : reply(200, allow('*'), 'ok'), { url: 'https://app.example/go' });
    assert.equal(t.props().at(-1).responseURL, named, location);
  }
  const plain = await run(() => reply(200, allow('*'), 'ok'),
    { url: 'http://app.example:80/x', view: 'http://app.example', href: 'http://app.example/index.html' });
  assert.equal(plain.props().at(-1).responseURL, 'http://app.example/x');
});

test('a chain that left the page origin and came back shows only the safe and the exposed headers', async () => {
  const answers = [reply(302, { location: 'https://b.example/x' }), reply(302, { location: 'https://app.example/y', ...allow('*') }),
    reply(200, { ...allow('*'), 'x-shown': '1', 'x-hidden': '2', 'access-control-expose-headers': 'x-shown' }, 'ok')];
  const t = await run((r, n) => answers[n - 1], { url: 'https://app.example/go' });
  const last = t.props().at(-1);
  assert.equal(last.responseText, 'ok');
  assert.equal(last.headers['x-shown'], '1');
  assert.equal(last.headers['x-hidden'], undefined);
});

test('the headers of another origin are only the safe and the exposed ones', async () => {
  const names = async (url, expose, withCredentials) => {
    const headers = { 'content-type': 'text/plain; charset=utf-8', 'cache-control': 'no-store', 'x-shown': '1', 'x-hidden': '2',
      'set-cookie': 's=1', ...allow('https://app.example', credentials) };
    if (expose !== null) headers['access-control-expose-headers'] = expose;
    const t = await run(() => reply(200, headers, 'ok'), { url, withCredentials });
    const states = t.props().filter((p) => p.headers !== undefined);
    assert.equal(states.length, 2);
    assert.deepEqual(states[0].headers, states[1].headers);
    assert.equal(states[1].responseText, 'ok');
    return Object.keys(states[1].headers).sort();
  };
  const other = 'https://other.example/x';
  assert.deepEqual(await names(other, null, false), ['cache-control', 'content-type']);
  assert.deepEqual(await names(other, ' x-SHOWN , set-cookie', false), ['cache-control', 'content-type', 'x-shown']);
  const all = await names(other, '*', false);
  assert.ok(all.includes('x-shown') && all.includes('x-hidden') && !all.includes('set-cookie'), String(all));
  assert.deepEqual(await names(other, '*', true), ['cache-control', 'content-type']);
  assert.ok((await names('https://app.example/x', null, false)).includes('x-hidden'));
});

test('an empty referer from the page sends none', async () => {
  const { cylAjaxReferer } = await import('../src/main/ets/CYLJSBridgeAjaxModule.ts');
  assert.equal(cylAjaxReferer('', 'https://a.test', 'https://a.test/x'), null);
  assert.equal(cylAjaxReferer('', 'https://a.test', 'https://b.test/x'), null);
});

test('the states before the last one name the address after the redirects', async () => {
  const t = await run((r, n) => n === 1 ? reply(302, { location: '/landing#top' }) : reply(200, {}, 'ok'), { url: 'https://app.example/go' });
  const named = t.props().filter((p) => p.readyState >= 2).map((p) => [p.readyState, p.responseURL]);
  assert.deepEqual(named, [2, 3, 4].map((state) => [state, 'https://app.example/landing']));
});

test('a new page keeps a sent keepalive request running, with no message to the page', async () => {
  const answers = [];
  const t = make(() => new Promise((resolve) => answers.push(resolve)));
  const events = [];
  t.mod.eventHandler = (event, info) => events.push([event, info]);
  t.call('open', { id: 1, method: 'GET', url: '/kept', href: page, async: true, keepalive: true });
  t.call('send', { id: 1 });
  t.call('open', { id: 2, method: 'GET', url: '/other', href: page, async: true });
  t.call('send', { id: 2 });
  t.call('open', { id: 3, method: 'GET', url: '/never-sent', href: page, async: true, keepalive: true });
  const before = t.scripts.length;
  t.mod.cancelAll(true);
  assert.deepEqual(t.aborted, [token(2)]);
  answers.forEach((resolve) => resolve(reply(200)));
  await new Promise((resolve) => setTimeout(resolve, 5));
  assert.equal(t.scripts.length, before);
  // [EN] Only the keepalive request is reported; nothing of its body reaches a page. [CN] 只上报 keepalive 请求；其 body 不交给任何页面。
  assert.deepEqual(events.map(([event, info]) => [event, info.status, info.size]), [['requestFinished', 200, 0]]);
});

test('cancelAll of a switched-off hook ends keepalive requests too', () => {
  const t = make(() => new Promise(() => {}));
  t.call('open', { id: 1, method: 'GET', url: '/kept', href: page, async: true, keepalive: true });
  t.call('send', { id: 1 });
  t.mod.cancelAll();
  assert.deepEqual(t.aborted, [token(1)]);
});

// [EN] The pools of the real transport: kept requests to a silent server leave the slots of the new page free.
// [CN] 真实传输层的并发池：发往无响应服务器的保留请求不占用新页面的名额。
test('keepalive requests have their own slots, so six silent ones do not block the next page', async () => {
  const { CYLAjaxPools } = await import('../src/main/ets/CYLAjaxSlots.ts');
  const pools = new CYLAjaxPools(6, 2);
  const started = [], flags = [];
  const transport = {
    send: (r) => { flags.push(r.keepalive === true); return pools.run(r.token, r.keepalive === true, () => { started.push(r.url); return new Promise(() => {}); }); },
    abort: (t) => pools.abort(t),
  };
  const mod = new m.CYLJSBridgeAjaxModule(() => {}, transport, { cookieHeader: () => null, setCookie: () => {} }, codec);
  const call = (name, params) => mod.methods.get(name)(params, null, 'https://example.com');
  const send = (id, url, keepalive) => { call('open', { id, method: 'GET', url, href: page, async: true, keepalive }); call('send', { id }); };
  for (let id = 1; id <= 6; id++) send(id, '/kept' + id, true);
  mod.cancelAll(true);
  send(7, '/next', false);
  await new Promise((resolve) => setTimeout(resolve, 5));
  assert.equal(started.at(-1), 'https://example.com/next');
  assert.equal(started.length, 3);
  assert.deepEqual(flags.slice(0, 6), Array(6).fill(true));
});

test('the preflight of a keepalive request uses its slots too', async () => {
  const t = make(() => new Promise(() => {}));
  t.call('open', { id: 1, method: 'PUT', url: 'https://other.example/x', href: page, async: true, keepalive: true });
  t.call('send', { id: 1 });
  assert.deepEqual([t.sent[0].method, t.sent[0].keepalive], ['OPTIONS', true]);
});

// [EN] `abort` reaches the keepalive slots too: a running request is cancelled, a waiting one never starts. [CN] `abort` 同样作用于 keepalive 名额：运行中的请求被取消，等待中的不会启动。
test('abort reaches the running and the waiting keepalive requests', async () => {
  const { CYLAjaxPools } = await import('../src/main/ets/CYLAjaxSlots.ts');
  const pools = new CYLAjaxPools(6, 2);
  const log = [];
  for (const id of ['1', '2', '3', '4']) {
    pools.run(id, true, (onAbort) => new Promise((resolve, reject) => {
      log.push('start ' + id);
      onAbort(() => { log.push('cancel ' + id); reject(new Error('aborted')); });
    })).catch(() => log.push('end ' + id));
  }
  await new Promise((resolve) => setImmediate(resolve));
  pools.abort('3');
  pools.abort('1');
  await new Promise((resolve) => setImmediate(resolve));
  assert.deepEqual([...log].sort(), ['cancel 1', 'end 1', 'end 3', 'start 1', 'start 2', 'start 4']);
});

// [EN] `ajaxMaxResponseBytes` with binary answers: the limit itself passes as bytes, one byte more is an error with no data.
// [CN] 二进制应答与 `ajaxMaxResponseBytes`：恰好等于上限按字节返回，多一个字节则报错且不带数据。
test('a binary answer at ajaxMaxResponseBytes arrives whole, one byte above it is refused', async () => {
  const bytes = (n) => Uint8Array.from({ length: n }, (_, i) => (i * 7 + 200) % 256);
  for (const responseType of ['arraybuffer', 'blob']) {
    for (const [size, fits] of [[16, true], [17, false]]) {
      const t = make(() => ({ ...reply(200, { 'Content-Type': 'application/octet-stream' }), body: bytes(size) }));
      t.mod.maxResponseBytes = 16;
      t.call('open', { id: 1, method: 'GET', url: '/bin', href: page, async: true });
      t.call('send', { id: 1, responseType });
      await t.done();
      assert.equal(t.sent[0].maxResponseBytes, 16);
      const last = t.props().at(-1);
      const name = responseType + ' ' + size;
      if (fits) {
        assert.equal(last.status, 200, name);
        assert.equal(last.responseText, '', name);
        assert.deepEqual(Buffer.from(last.responseBase64, 'base64'), Buffer.from(bytes(size)), name);
      } else {
        assert.equal(last.errorType, 'error', name);
        assert.equal(last.status, 0, name);
        assert.equal('responseBase64' in last, false, name);
      }
    }
  }
});

// [EN] `requestFinished` / `requestFailed`: one for each hooked request, none for a request the page aborts.
// [CN] `requestFinished` / `requestFailed`：每个被接管请求恰好一个；页面中止的请求没有。
const observed = (answer) => {
  const t = make(answer);
  const events = [];
  t.mod.eventHandler = (event, info) => events.push([event, info]);
  return { ...t, events };
};

test('a finished request is reported with its method, final address, status, body size and time, and nothing else', async () => {
  const t = observed((r, n) => n === 1 ? reply(302, { Location: '/home#top' }) : reply(200, {}, 'home'));
  t.call('open', { id: 1, method: 'post', url: 'https://user:secret@example.com/session', href: page, async: true });
  t.call('send', { id: 1, bodyType: 'String', value: 'x' });
  await t.done();
  assert.equal(t.events.length, 1);
  const [event, info] = t.events[0];
  assert.equal(event, 'requestFinished');
  assert.deepEqual(Object.keys(info).sort(), ['method', 'size', 'status', 'time', 'url']);
  assert.deepEqual([info.method, info.url, info.status, info.size], ['POST', 'https://example.com/home', 200, 4]);
  assert.ok(Number.isInteger(info.time) && info.time >= 0);
});

test('a status of 400 or more is a finished request', async () => {
  const t = observed(() => reply(503, {}, 'busy'));
  t.call('open', { id: 1, method: 'GET', url: '/x', href: page, async: true });
  t.call('send', { id: 1 });
  await t.done();
  assert.deepEqual(t.events.map(([event, info]) => [event, info.status]), [['requestFinished', 503]]);
});

test('every failure and refusal is one requestFailed with the address and a text', async () => {
  const t = observed(() => Promise.reject(Object.assign(new Error('down'), { code: 7 })));
  const only = async (id, url) => {
    await new Promise((resolve) => setTimeout(resolve, 5));
    assert.equal(t.events.length, 1, url);
    const [event, info] = t.events.pop();
    assert.equal(event, 'requestFailed');
    assert.deepEqual(Object.keys(info).sort(), ['error', 'url']);
    assert.equal(info.url, url);
    assert.ok(info.error.length > 0, id);
  };
  t.call('open', { id: 1, method: 'GET', url: '/down', href: page, async: true });
  t.call('send', { id: 1 });
  await new Promise((resolve) => setTimeout(resolve, 5));
  // [EN] The app gets the real message, as on iOS; the page keeps its fixed text. [CN] App 得到原始错误消息（同 iOS）；页面仍是固定文本。
  assert.match(t.events[0][1].error, /down/);
  assert.equal(t.props().at(-1).statusText, 'network error 7');
  await only(1, 'https://example.com/down');
  t.call('open', { id: 2, method: 'BREW', url: '/brew#x', href: page, async: true });
  await only(2, 'https://example.com/brew');
  t.call('open', { id: 3, method: 'GET', url: '/sync', href: page, async: false });
  t.call('send', { id: 3 }, () => {});
  await only(3, 'https://example.com/sync');
  t.mod.pageHooked = () => false;
  t.call('open', { id: 4, method: 'GET', url: '/outside', href: page, async: true });
  t.call('send', { id: 4 });
  await only(4, 'https://example.com/outside');
});

// [EN] The hook's `xhr.timeout` timer ends a request with `abort` and `timedOut`: a failure for the app, as on iOS. [CN] hook 的 `xhr.timeout` 计时器以带 `timedOut` 的 `abort` 结束请求：对 App 而言是失败（同 iOS）。
test('a page timeout is one failed request; the next request with the same id is not marked', async () => {
  const answers = [];
  const t = observed(() => new Promise((resolve) => answers.push(resolve)));
  t.call('open', { id: 1, method: 'GET', url: '/slow', href: page, async: true });
  t.call('send', { id: 1 });
  t.call('abort', { id: 1, timedOut: true });
  answers[0](reply(200));
  await new Promise((resolve) => setTimeout(resolve, 5));
  assert.deepEqual(t.events, [['requestFailed', { url: 'https://example.com/slow', error: 'The request timed out.' }]]);
  t.events.length = 0;
  t.call('open', { id: 1, method: 'GET', url: '/next', href: page, async: true });
  t.call('send', { id: 1 });
  answers[1](reply(200, {}, 'ok'));
  await new Promise((resolve) => setTimeout(resolve, 5));
  assert.deepEqual(t.events.map(([event]) => event), ['requestFinished']);
});

// [EN] The native request has the same limit as the page and can give up first. [CN] 原生请求与页面时限相同，可能先放弃。
test('a native HTTP timeout ends as a timeout, with the same report', async () => {
  const t = observed(() => { throw Object.assign(new Error('Timeout was reached'), { code: 1007900028 }); });
  t.call('open', { id: 1, method: 'GET', url: '/slow', href: page, async: true });
  t.call('send', { id: 1, timeout: 1000 });
  await new Promise((resolve) => setTimeout(resolve, 5));
  assert.deepEqual(t.events, [['requestFailed', { url: 'https://example.com/slow', error: 'The request timed out.' }]]);
  assert.equal(t.props().at(-1).errorType, 'timeout');
});

// [EN] The page's timer can run out while it still reads a large body: `send` never comes. [CN] 页面读取大请求体时计时器可能已到期：`send` 不会到来。
test('a page timeout before send is one failed request, and nothing is sent afterwards', async () => {
  let sends = 0;
  const t = observed(() => { sends++; return reply(200); });
  t.call('open', { id: 1, method: 'POST', url: '/upload', href: page, async: true });
  t.call('abort', { id: 1, timedOut: true });
  t.call('send', { id: 1 });
  t.call('abort', { id: 1, timedOut: true });
  await new Promise((resolve) => setTimeout(resolve, 5));
  assert.deepEqual(t.events, [['requestFailed', { url: 'https://example.com/upload', error: 'The request timed out.' }]]);
  assert.equal(sends, 0);
});

test('a request the page aborts reports nothing, and a handler that throws does not stop the answer', async () => {
  const answers = [];
  const t = observed(() => new Promise((resolve) => answers.push(resolve)));
  t.call('open', { id: 1, method: 'GET', url: '/a', href: page, async: true });
  t.call('send', { id: 1 });
  t.call('abort', { id: 1 });
  answers[0](reply(200));
  await new Promise((resolve) => setTimeout(resolve, 5));
  assert.deepEqual(t.events, []);
  t.mod.eventHandler = () => { throw new Error('the app'); };
  t.call('open', { id: 2, method: 'GET', url: '/b', href: page, async: true });
  t.call('send', { id: 2 });
  answers[1](reply(200, {}, 'ok'));
  await new Promise((resolve) => setTimeout(resolve, 5));
  assert.equal(t.props().at(-1).responseText, 'ok');
});

test('a page switch of an allowed page is told to the app, with the page’s address', () => {
  const t = observed(reply(200, {}, 'ok'));
  t.mod.pageAddress = () => 'https://user:secret@example.com/a#b';
  const answers = [];
  t.call('setAjaxHookEnabled', { enable: 0 }, (r) => answers.push(r.enabled));
  t.call('setAjaxHookEnabled', { enable: 1 }, (r) => answers.push(r.enabled), 'https://frame.example');
  assert.deepEqual(answers, [false, true]);
  assert.deepEqual(t.events, [['pageSwitchedHook', { enabled: false, url: 'https://example.com/a' }], ['pageSwitchedHook', { enabled: true, url: 'https://example.com/a' }]]);
});

test('a switch of the app, a sync one or one of a page outside the rules is not reported', () => {
  const t = observed(reply(200, {}, 'ok'));
  t.mod.pageHooked = (caller) => caller !== 'https://ads.example';
  const answers = [];
  const cb = (r) => answers.push(r.enabled);
  t.call('setAjaxHookEnabled', { enable: 1 }, cb, null);
  t.call('setAjaxHookEnabled', { enable: 1 }, cb, 'https://ads.example');
  t.mod.methods.get('setAjaxHookEnabled')({ enable: 1 }, cb, 'https://example.com', true);
  assert.deepEqual(answers, [false, false]);
  assert.deepEqual(t.events, []);
});

// [EN] A page given with loadData: the web view reports `about:blank` for the caller and the page shown, so the top page is asked. [CN] 以 loadData 给出的页面：WebView 对调用方与当前页面都只报告 `about:blank`，因此向顶层页面询问。
const rules = await import('../src/main/ets/CYLAjaxPageRules.ts');
async function aboutCall(included, excluded, ask, { anyOrigin = true, caller = 'about:blank' } = {}) {
  const t = make(() => reply(200, { 'Access-Control-Allow-Origin': '*' }, 'x'), caller);
  if (ask !== null) t.mod.askTopOrigin = ask;
  if (anyOrigin) m.cylAjaxServeOtherOrigins?.(t.mod);
  t.mod.pageAddress = () => 'about:blank';
  t.mod.pageHooked = (from, shown) => rules.cylAjaxHookApplies(included, excluded, from, shown);
  t.call('open', { id: 1, method: 'GET', url: 'https://api.example/x', async: true });
  t.call('send', { id: 1 });
  await t.done();
  return t.sent.length;
}

test('an about: caller of a loadData page is judged by the address of the top page', async () => {
  const top = async () => '"https://b.example/"';
  assert.equal(await aboutCall(['https://a.example'], [], top), 0);
  assert.equal(await aboutCall(['*'], ['https://b.example'], top), 0);
  assert.equal(await aboutCall(['https://b.example'], [], top), 1);
  assert.equal(await aboutCall(['https://a.example'], [], async () => 'null'), 0, 'a data: page');
  assert.equal(await aboutCall(['*'], ['https://b.example'], async () => { throw new Error('no page'); }), 0, 'no answer');
  assert.equal(await aboutCall(['*'], ['https://b.example'], null), 0, 'nothing to ask');
});

test('asking for the rules does not refuse a frame of another origin', async () => {
  const top = async () => '"https://b.example/"';
  assert.equal(await aboutCall(['*'], ['https://ads.example'], top, { caller: 'https://other.example/f' }), 1);
  assert.equal(await aboutCall(['*'], ['https://ads.example'], () => new Promise(() => {}), { caller: 'https://other.example/f' }), 1, 'does not wait');
  assert.equal(await aboutCall(['*'], ['https://ads.example'], top, { anyOrigin: false, caller: 'https://other.example/f' }), 0, 'below API 20');
});
