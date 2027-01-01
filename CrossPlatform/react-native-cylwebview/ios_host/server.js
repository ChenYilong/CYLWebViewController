// [EN] Pages and expected results of the React Native iOS host test. Prints its port; exits 0 when every check matched.
// [CN] React Native iOS 宿主测试的页面与预期结果。打印端口；全部检查匹配时以 0 退出。
'use strict';
const http = require('node:http');
const { isDeepStrictEqual } = require('node:util');

const bridge = (body) => `<!doctype html><html><head><title>page</title></head><body><script>
function start() { ${body} }
if (window.CYLJSBridge) start(); else document.addEventListener('CYLJSBridgeReady', start);
</script></body></html>`;

const pages = {
  '/calls': bridge(`
    var results = {};
    function done(name, value) {
      results[name] = value;
      if (Object.keys(results).length === 5) CYLJSBridge.call('demo', 'report', results);
    }
    CYLJSBridge.on('hello', function (data) { done('event', data.from); });
    CYLJSBridge.call('demo', 'echo', {text: 'hi 你好'}, function (data) { done('echo', data.text); });
    CYLJSBridge.call('demo', 'nope', {}, function (data) { done('method', data.error); });
    CYLJSBridge.call('nomodule', 'x', {}, function (data) { done('module', data.error); });
    done('sync', CYLJSBridge.syncCall('demo', 'echo', {text: 'sync'}) == null);
    CYLJSBridge.call('demo', 'ready', {});`),
  '/two': '<p>two</p>',
  '/idle': bridge(`CYLJSBridge.call('native', 'echo', {});`),
  '/hook': bridge(`
    function call(name) { return new Promise(function (resolve) { CYLJSBridge.call('native', name, {}, resolve); }); }
    function microphone() {
      return navigator.mediaDevices.getUserMedia({audio: true}).then(function () { return 'granted'; }, function (error) { return error.name; });
    }
    (async function () {
      var results = {sync: CYLJSBridge.syncCall('native', 'echo', {text: 'native 你好'}).text};
      results.byDefault = await microphone();
      await call('handleMicrophone');
      results.handled = await microphone();
      results.asked = (await call('asked')).count;
      results.alive = (await call('alive')).count;
      CYLJSBridge.call('demo', 'report', results);
    })();`),
  '/fetch': bridge(`fetch('/data');`),
  '/data': 'data',
};

const expected = (base) => ({
  calls: { echo: 'hi 你好', method: 'methodNotFound', module: 'moduleNotFound', sync: true, event: 'js' },
  ready: 1,
  address: `${base}/calls`,
  evaluate: 'page',
  back: true,
  failed: ['started', 'failed', 'finished'],
  hook: { sync: 'native 你好', byDefault: 'NotAllowedError', handled: 'NotAllowedError', asked: 1, alive: 1 },
  dnsEnabled: [true, true],
  dnsDisabled: false,
  localServer: [403, 418, true],
  localServerStopped: false,
  ajaxHook: [200, true],
});

const results = {};
const server = http.createServer((request, response) => {
  if (request.method !== 'POST') {
    const page = pages[request.url.split('?')[0]];
    response.writeHead(page === undefined ? 404 : 200, { 'Content-Type': 'text/html; charset=utf-8', Connection: 'close' });
    response.end(page);
    return;
  }
  let body = '';
  request.setEncoding('utf8');
  request.on('data', (chunk) => (body += chunk));
  request.on('end', () => {
    response.end('ok');
    const { name, value } = JSON.parse(body);
    if (name !== 'done') {
      results[name] = value;
      console.log(`${name}: ${JSON.stringify(value)}`);
      return;
    }
    const want = expected(`http://127.0.0.1:${server.address().port}`);
    const wrong = [...new Set([...Object.keys(want), ...Object.keys(results)])].filter(
      (key) => !isDeepStrictEqual(results[key], want[key])
    );
    console.log(wrong.length ? `FAILED: ${wrong.join(', ')}` : `All ${Object.keys(want).length} checks passed.`);
    process.exit(wrong.length ? 1 : 0);
  });
});
server.listen(0, '127.0.0.1', () => console.log(`port ${server.address().port}`));
setTimeout(() => {
  console.log('FAILED: timeout');
  process.exit(1);
}, 600000).unref();
