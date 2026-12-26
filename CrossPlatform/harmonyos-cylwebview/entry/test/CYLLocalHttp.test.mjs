// [EN] node --test --experimental-strip-types entry/test/CYLLocalHttp.test.mjs : the HTTP parser, router and writer of the
//      HarmonyOS local server (CYLLocalHttp.ts) and the example's endpoints (CYLExampleLocalRoutes.ts), no socket.
// [CN] 同上：鸿蒙本地服务的 HTTP 解析器、路由器与响应写出（CYLLocalHttp.ts）以及示例接口（CYLExampleLocalRoutes.ts），不含 socket。
import test from 'node:test';
import assert from 'node:assert/strict';
import '../../cylwebview/test/cyl-ts-import.mjs';

const H = await import('../src/main/ets/example/CYLLocalHttp.ts');
const R = await import('../src/main/ets/example/CYLExampleLocalRoutes.ts');

const bytes = (text) => new Uint8Array(Buffer.from(text, 'latin1'));
const utf8 = (text) => new Uint8Array(Buffer.from(text, 'utf8'));
const asText = (u8) => Buffer.from(u8).toString('utf8');

function parse(text, chunk = 0) {
  const parser = new H.CYLRequestParser();
  const data = typeof text === 'string' ? bytes(text) : text;
  if (chunk === 0) {
    parser.feed(data);
  } else {
    for (let i = 0; i < data.length; i += chunk) {
      parser.feed(data.slice(i, i + chunk));
    }
  }
  return parser;
}

function router(token) {
  const r = new H.CYLLocalRouter(token);
  R.cylRegisterExampleRoutes(r, (host) => 'http://' + host + ':4321');
  return r;
}

function get(r, target, headers = '') {
  const parser = parse('GET ' + target + ' HTTP/1.1\r\nHost: 127.0.0.1:4321\r\n' + headers + '\r\n');
  assert.equal(parser.state, H.CYL_PARSE_DONE, 'parse ' + target + ': ' + parser.reason);
  return r.handle(parser.request);
}

test('a request line, headers (lower case, repeated joined) and the query', () => {
  const p = parse('GET /echo/a%20b?x=1&y=%E4%B8%AD+z HTTP/1.1\r\nHost: localhost:80\r\nX-A: 1\r\nx-a: 2\r\n\r\n');
  assert.equal(p.state, H.CYL_PARSE_DONE);
  assert.equal(p.request.method, 'GET');
  assert.equal(p.request.path, '/echo/a%20b');
  assert.equal(p.request.query, 'x=1&y=%E4%B8%AD+z');
  assert.equal(p.request.host, 'localhost:80');
  assert.equal(p.request.header('x-a'), '1, 2');
  assert.equal(p.request.param('x'), '1');
  assert.equal(p.request.param('y'), '中 z');
  assert.equal(p.request.param('none'), undefined);
  assert.equal(p.request.body.length, 0);
});

test('a Content-Length body, also split into chunks of 1, 3 and 7 bytes', () => {
  const body = '{"a":1,"b":"中"}';
  const text = 'POST /echo HTTP/1.1\r\nHost: h\r\nContent-Type: application/json\r\nContent-Length: ' + utf8(body).length + '\r\n\r\n';
  const whole = new Uint8Array([...bytes(text), ...utf8(body)]);
  for (const chunk of [0, 1, 3, 7]) {
    const p = parse(whole, chunk);
    assert.equal(p.state, H.CYL_PARSE_DONE, 'chunk ' + chunk);
    assert.equal(p.request.bodyText, body);
    assert.equal(p.request.body.length, utf8(body).length);
  }
});

test('the request is not done until its body is complete; bytes after it are ignored', () => {
  const p = new H.CYLRequestParser();
  assert.equal(p.feed(bytes('POST /echo HTTP/1.1\r\nContent-Length: 5\r\n\r\nab')), H.CYL_PARSE_MORE);
  assert.equal(p.feed(bytes('cdeEXTRA')), H.CYL_PARSE_DONE);
  assert.equal(p.request.bodyText, 'abcde');
  assert.equal(p.feed(bytes('more')), H.CYL_PARSE_DONE);
});

test('malformed requests are 400', () => {
  for (const text of ['GET /x\r\n\r\n', 'get /x HTTP/1.1\r\n\r\n', 'GET x HTTP/1.1\r\n\r\n', 'GET http://h/x HTTP/1.1\r\n\r\n',
    'GET /x FTP/1.0\r\n\r\n', 'GET /x HTTP/1.1\r\nno colon\r\n\r\n', 'POST /x HTTP/1.1\r\nContent-Length: -1\r\n\r\n',
    'POST /x HTTP/1.1\r\nContent-Length: abc\r\n\r\n']) {
    const p = parse(text);
    assert.equal(p.state, H.CYL_PARSE_ERROR, text);
    assert.equal(p.status, 400, text);
  }
});

test('size limits: 431 for a big head, 413 for a big body, 501 for chunked', () => {
  let p = parse('GET /x HTTP/1.1\r\nX: ' + 'a'.repeat(H.CYL_MAX_HEAD_BYTES) + '\r\n\r\n');
  assert.equal(p.status, 431);
  p = new H.CYLRequestParser();
  p.feed(bytes('GET /x HTTP/1.1\r\nX: ' + 'a'.repeat(H.CYL_MAX_HEAD_BYTES + 10)));
  assert.equal(p.status, 431, 'a head that never ends is refused once it is too long');
  p = parse('GET /x HTTP/1.1\r\n' + 'H: 1\r\n'.repeat(H.CYL_MAX_HEADER_LINES + 1) + '\r\n');
  assert.equal(p.status, 431);
  p = parse('POST /x HTTP/1.1\r\nContent-Length: ' + (H.CYL_MAX_BODY_BYTES + 1) + '\r\n\r\n');
  assert.equal(p.status, 413);
  p = parse('POST /x HTTP/1.1\r\nContent-Length: ' + H.CYL_MAX_BODY_BYTES + '\r\n\r\n');
  assert.equal(p.state, H.CYL_PARSE_MORE, 'exactly the limit is accepted');
  p = parse('POST /x HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nhello\r\n0\r\n\r\n');
  assert.equal(p.status, 501);
  assert.equal(H.cylErrorResponse(p).status, 501);
  p = parse('POST /x HTTP/1.1\r\nTransfer-Encoding: identity\r\nContent-Length: 1\r\n\r\nx');
  assert.equal(p.state, H.CYL_PARSE_DONE);
});

test('longest prefix wins; no route is 404; a throwing handler is 500', () => {
  const r = new H.CYLLocalRouter();
  r.route('/a/', () => H.CYLLocalResponse.text('short'));
  r.route('/a/b/', () => H.CYLLocalResponse.text('long'));
  r.route('/boom', () => { throw new Error('bad'); });
  const at = (path) => r.handle(parse('GET ' + path + ' HTTP/1.1\r\n\r\n').request);
  assert.equal(asText(at('/a/x').body), 'short');
  assert.equal(asText(at('/a/b/x').body), 'long');
  assert.equal(at('/nope').status, 404);
  const boom = at('/boom');
  assert.equal(boom.status, 500);
  assert.match(asText(boom.body), /handler failed: bad/);
  r.route('/a/', () => H.CYLLocalResponse.text('replaced'));
  assert.equal(asText(at('/a/x').body), 'replaced');
});

test('a route matches whole path parts, as on iOS and Android', () => {
  const r = new H.CYLLocalRouter();
  r.route('/echo', () => H.CYLLocalResponse.text('echo'));
  r.route('/dir/', () => H.CYLLocalResponse.text('dir'));
  const at = (path) => r.handle(parse('GET ' + path + ' HTTP/1.1\r\n\r\n').request);
  for (const path of ['/echo', '/echo?a=1', '/echo/', '/echo/x']) assert.equal(at(path).status, 200, path);
  for (const path of ['/echoes', '/echo.json', '/dir']) assert.equal(at(path).status, 404, path);
  assert.equal(at('/dir/a').status, 200);
});

test('/cookies answers as /cookie does', () => {
  for (const path of ['/cookie', '/cookies']) {
    const answer = get(router(undefined), path, 'Cookie: cylJs=1\r\n');
    assert.equal(answer.status, 200, path);
    assert.ok(asText(answer.body).includes('cylJs=1'), path);
  }
});

test('an asset name is percent-decoded once; two dots are a name, a backslash is refused', () => {
  const asked = [];
  const r = new H.CYLLocalRouter();
  r.route('/web/', (req) => H.cylAssetResponse(req, '/web/', 'web', (file) => { asked.push(file); return utf8(file); }));
  const at = (path) => r.handle(parse('GET ' + path + ' HTTP/1.1\r\n\r\n').request);
  for (const path of ['/web/a..b.txt', '/web/my%20file+1.txt', '/web/%E4%B8%AD.txt', '/web/%252e%252e/x', '/web/sub%2fx.js']) {
    assert.equal(at(path).status, 200, path);
  }
  assert.deepEqual(asked, ['web/a..b.txt', 'web/my file+1.txt', 'web/中.txt', 'web/%2e%2e/x', 'web/sub/x.js']);
  asked.length = 0;
  for (const path of ['/web/a%5cb', '/web/a\\b']) assert.equal(at(path).status, 404, path);
  assert.deepEqual(asked, []);
  assert.equal(at('/web/my%20file+1.txt').contentType, 'text/plain; charset=utf-8');
});

test('a token is required as query parameter or x-cyl-token header, else 403', () => {
  const r = router('s3cret');
  assert.equal(get(r, '/cookie').status, 403);
  assert.equal(get(r, '/cookie?token=wrong').status, 403);
  assert.equal(get(r, '/cookie?token=s3cret').status, 200);
  assert.equal(get(r, '/cookie', 'X-CYL-Token: s3cret\r\n').status, 200);
  assert.equal(get(router(undefined), '/cookie').status, 200);
});

test('.. is rejected plain and percent-encoded (400), also with a backslash', () => {
  const r = router();
  for (const target of ['/web/../secret', '/web/%2e%2e/secret', '/web/%2E%2E%2Fsecret', '/web/..%2fsecret', '/web/.%2e/x',
    '/web/..%5csecret', '/web/a/..', '/web/%00', '/web/%zz']) {
    assert.equal(get(r, target).status, 400, target);
  }
  assert.ok(H.cylIsSafePath('/web/local/echo.html'));
  assert.ok(H.cylIsSafePath('/web/a..b/c...txt'));
  assert.ok(H.cylIsSafePath('/web/%E4%B8%AD.html'));
});

test('the asset route: index.html for a folder, MIME by extension, 404 for a missing file', () => {
  const files = new Map([['web/local/index.html', utf8('<p>中</p>')], ['web/a.wasm', new Uint8Array([0, 97, 115, 109])]]);
  const r = new H.CYLLocalRouter();
  r.route('/web/', (req) => H.cylAssetResponse(req, '/web/', 'web', (file) => files.get(file)));
  const at = (path) => r.handle(parse('GET ' + path + ' HTTP/1.1\r\n\r\n').request);
  const index = at('/web/local/');
  assert.equal(index.status, 200);
  assert.equal(index.contentType, 'text/html; charset=utf-8');
  assert.equal(asText(index.body), '<p>中</p>');
  assert.equal(at('/web/a.wasm').contentType, 'application/wasm');
  const missing = at('/web/none.html');
  assert.equal(missing.status, 404);
  assert.equal(asText(missing.body), 'not found: web/none.html');
  assert.equal(at('/web/%2e%2e/x').status, 400);
  assert.equal(H.cylMimeOf('x.unknown'), 'application/octet-stream');
  assert.equal(H.cylMimeOf('A.JS'), 'text/javascript; charset=utf-8');
});

test('the response: status line, Content-Length counts bytes, repeated Set-Cookie, no-store, HEAD without a body', () => {
  const response = H.CYLLocalResponse.text('中文', 200, 'text/plain; charset=utf-8',
    [new H.CYLHeaderPair('Set-Cookie', 'a=1; Path=/'), new H.CYLHeaderPair('Set-Cookie', 'b=2; Path=/')]);
  const out = asText(H.cylSerializeResponse(response, 'GET'));
  assert.ok(out.startsWith('HTTP/1.1 200 OK\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: 6\r\nConnection: close\r\n'));
  assert.ok(out.includes('Cache-Control: no-store\r\n'));
  assert.equal(out.split('Set-Cookie: ').length - 1, 2);
  assert.ok(out.endsWith('\r\n\r\n中文'));
  const head = asText(H.cylSerializeResponse(response, 'HEAD'));
  assert.ok(head.includes('Content-Length: 6'));
  assert.ok(head.endsWith('\r\n\r\n'));
  const own = H.CYLLocalResponse.text('x', 200, 'text/plain', [new H.CYLHeaderPair('cache-control', 'max-age=5')]);
  assert.ok(!asText(H.cylSerializeResponse(own, 'GET')).includes('no-store'));
  assert.ok(asText(H.cylSerializeResponse(H.CYLLocalResponse.text('', 418), 'GET')).startsWith("HTTP/1.1 418 I'm a teapot"));
  assert.ok(asText(H.cylSerializeResponse(H.CYLLocalResponse.text('', 299), 'GET')).startsWith('HTTP/1.1 299 Status'));
});

test('UTF-8 and form coding: surrogate pairs, bad bytes, URLEncoder and URLDecoder behaviour', () => {
  assert.equal(asText(H.cylUtf8Encode('a中😀')), 'a中😀');
  assert.equal(H.cylUtf8Encode('😀').length, 4);
  assert.equal(H.cylUtf8Decode(utf8('a中😀')), 'a中😀');
  assert.equal(H.cylUtf8Decode(new Uint8Array([0x61, 0xff, 0xe4, 0xb8])), 'a��');
  assert.equal(H.cylFormEncode('(none)'), '%28none%29');
  assert.equal(H.cylFormEncode('a b+c=中'), 'a+b%2Bc%3D%E4%B8%AD');
  assert.equal(H.cylFormDecode('a+b%2Bc%3D%E4%B8%AD'), 'a b+c=中');
  assert.equal(H.cylFormDecode('100%'), '100%');
});

test('example /echo: JSON with method, content type, body and the length in bytes', () => {
  const r = router();
  const parser = parse(new Uint8Array([...bytes('POST /echo HTTP/1.1\r\nContent-Type: application/json\r\nContent-Length: 8\r\n\r\n'), ...utf8('{"b":"中"}').slice(0, 8)]));
  const body = JSON.parse(asText(r.handle(parser.request).body));
  assert.equal(body.method, 'POST');
  assert.equal(body.contentType, 'application/json');
  assert.equal(body.length, 8);
  const plain = r.handle(parse('GET /echo HTTP/1.1\r\n\r\n').request);
  assert.equal(plain.contentType, 'application/json; charset=utf-8');
  assert.equal(asText(plain.body), '{"method":"GET","contentType":null,"body":"","length":0,"sentBy":"app"}');
  const utf = r.handle(parse(new Uint8Array([...bytes('POST /echo HTTP/1.1\r\nContent-Length: 3\r\n\r\n'), ...utf8('中')])).request);
  assert.equal(JSON.parse(asText(utf.body)).body, '中');
  assert.equal(JSON.parse(asText(utf.body)).length, 3);
});

test('example /status/<n>, /slow, /cookie, /dns', () => {
  const r = router();
  assert.equal(get(r, '/status/503').status, 503);
  assert.equal(asText(get(r, '/status/503').body), 'status 503');
  assert.equal(get(r, '/status/200').status, 200);
  assert.equal(get(r, '/status/abc').status, 400);
  assert.equal(get(r, '/status/99').status, 400);
  assert.equal(get(r, '/status/1000').status, 400);
  assert.equal(get(r, '/slow?ms=1500').delayMs, 1500);
  assert.equal(asText(get(r, '/slow?ms=1500').body), 'slow done after 1500 ms');
  assert.equal(get(r, '/slow').delayMs, 1000);
  assert.equal(get(r, '/slow?ms=abc').delayMs, 1000);
  assert.equal(get(r, '/slow?ms=99999').delayMs, 10000);
  assert.equal(get(r, '/slow?ms=-5').delayMs, 0);
  const none = get(r, '/cookie');
  assert.equal(asText(none.body), 'Cookie header the server got: (none)');
  assert.deepEqual(none.headers.map((h) => [h.name, h.value]), [['Set-Cookie', 'cylLocal=1; Path=/; Max-Age=60']]);
  assert.equal(asText(get(r, '/cookie', 'Cookie: a=1; b=2\r\n').body), 'Cookie header the server got: a=1; b=2');
  assert.equal(asText(get(r, '/dns').body), 'host 127.0.0.1:4321');
  assert.equal(get(r, '/dns').contentType, 'text/plain; charset=utf-8');
});

test('example single sign-on chain: /sso/start -> /sso/hop -> /sso/final, each hop passes its Cookie header on', () => {
  const r = router();
  const start = get(r, '/sso/start');
  assert.equal(start.status, 302);
  const pairs = (res) => res.headers.map((h) => [h.name, h.value]);
  assert.deepEqual(pairs(start), [['Location', 'http://localhost:4321/sso/hop?start=%28none%29'], ['Set-Cookie', 'sid=chain; Path=/; Max-Age=60']]);
  const hop = get(r, '/sso/hop?start=%28none%29', 'Cookie: sid=chain\r\n');
  assert.deepEqual(pairs(hop), [['Location', 'http://127.0.0.1:4321/sso/final?start=%28none%29&hop=sid%3Dchain'], ['Set-Cookie', 'hop=chain; Path=/; Max-Age=60']]);
  const last = get(r, '/sso/final?start=%28none%29&hop=sid%3Dchain', 'Cookie: sid=chain; hop=chain\r\n');
  assert.deepEqual(pairs(last), [['Location', '/web/local/sso.html?start=%28none%29&hop=sid%3Dchain&final=sid%3Dchain%3B+hop%3Dchain']]);
});

test('addresses: {port} is replaced', () => {
  assert.equal(R.cylResolveLocalAddress('http://api.cyl.test:{port}/dns', 5555), 'http://api.cyl.test:5555/dns');
  assert.equal(R.cylResolveLocalAddress('http://127.0.0.1:{port}/web/', 1), 'http://127.0.0.1:1/web/');
});

test('a Host header outside the allow-list, or none, is a 403 (DNS rebinding)', () => {
  const r = new H.CYLLocalRouter('t', R.CYL_LOCAL_HOSTS);
  R.cylRegisterExampleRoutes(r, (host) => 'http://' + host + ':4321');
  const status = (head) => r.handle(parse('GET /dns?token=t HTTP/1.1\r\n' + head + '\r\n').request).status;
  assert.equal(status('Host: 127.0.0.1:4321\r\n'), 200);
  assert.equal(status('Host: LocalHost:4321\r\n'), 200);
  assert.equal(status('Host: api.cyl.test\r\n'), 200);
  assert.equal(status('Host: evil.example:4321\r\n'), 403);
  assert.equal(status('Host: 127.0.0.1.evil.example\r\n'), 403);
  assert.equal(status(''), 403);
});

test('the redirect chain passes the token on', () => {
  const r = router('s3cret');
  const location = (target) => get(r, target).headers.find((h) => h.name === 'Location').value;
  assert.match(location('/sso/start?token=s3cret'), /^http:\/\/localhost:4321\/sso\/hop\?start=.*&token=s3cret$/);
  assert.match(location('/sso/hop?start=a&token=s3cret'), /^http:\/\/127\.0\.0\.1:4321\/sso\/final\?.*&token=s3cret$/);
  assert.match(location('/sso/final?start=a&hop=b&token=s3cret'), /^\/web\/local\/sso\.html\?.*&token=s3cret$/);
});

test('the connection deadline: trickled bytes do not extend it, an answer gets its own delay', (t) => {
  t.mock.timers.enable({ apis: ['setTimeout'] });
  let expired = 0;
  const d = new H.CYLConnectionDeadline(() => expired++, 100);
  d.start();
  t.mock.timers.tick(99);
  assert.equal(expired, 0);
  t.mock.timers.tick(1);
  assert.equal(expired, 1);
  d.start();
  t.mock.timers.tick(90);
  d.answering(500);
  t.mock.timers.tick(599);
  assert.equal(expired, 1);
  t.mock.timers.tick(1);
  assert.equal(expired, 2);
  d.start();
  d.stop();
  t.mock.timers.tick(1000);
  assert.equal(expired, 2);
});

test('example /status/<n> may be read by a page of another origin', () => {
  const answer = get(router(), '/status/200');
  assert.ok(answer.headers.some((h) => h.name === 'Access-Control-Allow-Origin' && h.value === '*'));
});
