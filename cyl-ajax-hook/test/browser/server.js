/*
 * Runs the scenarios of page.html against a real browser:
 *
 *   node test/browser/server.js [dist/ajaxhook.min.js]
 *
 * then open the printed URL in the browser to test (Chrome, Safari, a WebView...).
 * The page posts its results back; this script prints them, compares them with
 * the expected ones and exits (0 = all as expected).
 */
var http = require('http'), fs = require('fs'), path = require('path');
var lib = path.resolve(process.argv[2] || path.join(__dirname, '..', '..', 'dist', 'ajaxhook.js'));
var expected = {
  version: require('../../package.json').version,
  configJson: '/ok',
  a: ['200 hello world true'],        // response changed in onResponse
  b: ['1:0', '4:0'],                  // connection refused, onreadystatechange only (#134)
  c: ['error', 'loadend'],            // connection refused, addEventListener + removeEventListener
  d: ['stringify ok'],                // JSON.stringify of the proxy xhr (#95)
  e: ['hello'],                       // onFilter bypass (#118)
  f: 'abort ok',                      // callbacks reset to null, then abort (#40)
  g: ['rs 1', '{"a":1}'],             // xhr used again with withCredentials (#97)
  h: ['{"a":1}'],                     // responseType json
  i: ['loadend 4:0'],                 // timeout without ontimeout
  j: 'hello world',                   // XMLHttpRequest.prototype.open.apply(proxy) (#133)
  k: [true, true, true, 4],
  l: ['hello world!'],                // two proxies (#91)
  hooks2: ['req2', 'req /ok', 'res /ok 200', 'res2'],
  errors: []
};
var s = http.createServer(function (q, r) {
  var u = q.url.split('?')[0];
  if (u === '/page.html') { r.setHeader('content-type', 'text/html'); return r.end(fs.readFileSync(path.join(__dirname, 'page.html'))); }
  if (u === '/ajaxhook.js') { r.setHeader('content-type', 'text/javascript'); return r.end(fs.readFileSync(lib)); }
  if (u === '/ok') { r.setHeader('content-type', 'text/plain'); return r.end('hello'); }
  if (u === '/json') { r.setHeader('content-type', 'application/json'); return r.end('{"a":1}'); }
  if (u === '/slow') { return setTimeout(function () { r.end('late'); }, 5000); }
  if (u === '/report') {
    var b = '';
    q.on('data', function (c) { b += c; });
    q.on('end', function () {
      r.end('ok');
      var got = JSON.parse(b), failed = 0;
      Object.keys(expected).forEach(function (k) {
        var ok = JSON.stringify(got[k]) === JSON.stringify(expected[k]);
        if (!ok) failed++;
        console.log((ok ? 'ok   - ' : 'FAIL - ') + k + ' ' + JSON.stringify(got[k]) + (ok ? '' : '  expected ' + JSON.stringify(expected[k])));
      });
      console.log((Object.keys(expected).length - failed) + '/' + Object.keys(expected).length + ' as expected (' + lib + ')');
      setTimeout(function () { process.exit(failed ? 1 : 0); }, 100);
    });
    return;
  }
  r.statusCode = 404; r.end('not found');
});
s.listen(Number(process.env.PORT) || 0, '127.0.0.1', function () {
  console.error('open http://127.0.0.1:' + s.address().port + '/page.html');
});
