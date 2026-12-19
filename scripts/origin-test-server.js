#!/usr/bin/env node
/**
 * [EN] A test server for the checks a local page cannot do: cookies (http only) and the origin limit of the bridge.
 *      "localhost" and "127.0.0.1" are two origins served by this one process, so no second machine is needed.
 *        node scripts/origin-test-server.js [port]          (default 8765; every result a page sends is printed)
 *        adb reverse tcp:8765 tcp:8765                      (Android) / hdc rport tcp:8765 tcp:8765 (HarmonyOS)
 *      Pages: /index.html (the shared demo page), /probe.html?name=x (reports whether the bridge is there and what a
 *      raw sync call returns; where the native object is there it also posts a raw message to demo.report, which the
 *      app logs as "report {"rawPost":name}" when it arrives), /frame.html (a probe, and a probe from the other origin
 *      in an iframe), /slow.html (answers after 4 seconds: the loading state), /tall.html (taller than the screen:
 *      pull to refresh only at the top). Every request is printed ("REQUEST GET /path"): a reload shows as a second line.
 *      /ajax.html checks the native "ajax" module (Android, CYLJSBridgeConfig(enableAjaxHook = true); the demo:
 *      `adb shell am start -n com.cyl.webview.example/.MainActivity --es url http://localhost:8765/ajax.html --ez ajaxHook true`):
 *      it sends requests to /ajax/… and reports one boolean per check, to this server ("RESULT …") and to demo.report
 *      (the app logs "report {…}"). docs/AjaxHook.md lists the checks.
 * [CN] 测试服务器，用于本地页面做不了的检查：cookie（仅 http）与桥的来源限制。
 *      "localhost" 与 "127.0.0.1" 是同一进程提供的两个来源，无需第二台机器。
 *      /slow.html 4 秒后才应答（加载状态），/tall.html 比屏幕高（只在顶部才能下拉刷新）；每个请求都会打印
 *      （"REQUEST GET /path"），刷新表现为第二行。
 *      /ajax.html 检查原生 "ajax" 模块（Android，CYLJSBridgeConfig(enableAjaxHook = true)）：向 /ajax/… 发送请求，
 *      每项检查上报一个布尔值，发给本服务（"RESULT …"）与 demo.report（App 打印 "report {…}"）。检查项见 docs/AjaxHook.md。
 */
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const port = Number(process.argv[2]) || 8765;

const probeScript = `
(function () {
  var name = new URLSearchParams(location.search).get('name') || (window.top === window ? 'top' : 'iframe');
  function send(result) { result.name = name; result.origin = location.origin; fetch('/log?' + encodeURIComponent(JSON.stringify(result))); }
  function probe() {
    var result = { bridge: !!window.CYLJSBridge, nativeObject: !!window.CYLJSBridgeNative };
    // A raw sync call, as a page without the bridge script could write it.
    try { result.syncCall = window.prompt('CYLJSBridge', JSON.stringify({ module: 'demo', method: 'deviceInfo', data: {} })); }
    catch (error) { result.syncCall = 'threw: ' + error.message; }
    send(result);
    // A raw message, as a frame without the bridge script could post it. It arrived when the app logs report {"rawPost":name}.
    if (window.CYLJSBridgeNative) {
      try { window.CYLJSBridgeNative.postMessage(JSON.stringify({ module: 'demo', method: 'report', data: { rawPost: name } })); send({ rawPost: 'sent' }); }
      catch (error) { send({ rawPost: 'threw: ' + error.message }); }
    }
    if (window.CYLJSBridge) window.CYLJSBridge.call('demo', 'echo', { from: name }, function (data) { send({ callAnswered: data }); });
    document.body.appendChild(document.createTextNode(name + ' ' + JSON.stringify(result)));
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', probe); else probe();
})();
`;
// [EN] The checks of /ajax.html. Each one ends with done(name, passed); the report is sent when all have ended.
// [CN] /ajax.html 的检查项。每项以 done(name, passed) 结束；全部结束后发送报告。
const ajaxScript = `
(function () {
  var results = {};
  var pending = 0;
  var started = false;
  function finish() {
    var text = JSON.stringify(results);
    document.body.appendChild(document.createTextNode(text));
    new Image().src = '/log?' + encodeURIComponent(text);
    if (window.CYLJSBridge) window.CYLJSBridge.call('demo', 'report', results);
  }
  function done(name, passed) { results[name] = passed === true; pending -= 1; if (pending === 0) finish(); }
  function check(name, run) {
    pending += 1;
    try { run(function (passed) { done(name, passed); }); } catch (error) { results[name + 'Error'] = String(error); done(name, false); }
  }
  // [EN] One request; the callback gets the xhr and the events it fired at DONE and after. [CN] 发一个请求；回调得到 xhr 及其在 DONE 及之后触发的事件。
  function request(method, url, body, setup, callback) {
    var xhr = new XMLHttpRequest();
    var events = [];
    xhr.open(method, url);
    xhr.onreadystatechange = function () { if (xhr.readyState === 4) events.push('readystatechange'); };
    ['load', 'error', 'timeout', 'abort'].forEach(function (type) { xhr.addEventListener(type, function () { events.push(type); }); });
    xhr.addEventListener('loadend', function () { events.push('loadend'); setTimeout(function () { callback(xhr, events.join(',')); }, 0); });
    if (setup) setup(xhr);
    xhr.send(body);
    return xhr;
  }
  function run() {
    if (started) return;
    started = true;
    results.hooked = !!(window._CYLJSBridgeAjaxProxy && window._CYLJSBridgeAjaxProxy.version);
    check('post', function (end) {
      request('POST', '/ajax/echo', 'a=1', function (xhr) { xhr.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded'); }, function (xhr, events) {
        var answer = JSON.parse(xhr.responseText);
        results.sentByNative = answer.secFetch === false;
        end(xhr.status === 200 && answer.method === 'POST' && answer.body === 'a=1' && events === 'readystatechange,load,loadend');
      });
    });
    check('responseHeader', function (end) {
      request('GET', '/ajax/echo', null, null, function (xhr) { end(xhr.getResponseHeader('x-cyl-TRACE') === 'ajax-1'); });
    });
    check('json', function (end) {
      request('GET', '/ajax/echo', null, function (xhr) { xhr.responseType = 'json'; }, function (xhr) { end(!!xhr.response && xhr.response.method === 'GET'); });
    });
    check('typedArray', function (end) {
      request('POST', '/ajax/echo', new Uint8Array([120, 97, 61, 49, 120]).subarray(1, 4), null, function (xhr) { end(JSON.parse(xhr.responseText).body === 'a=1'); });
    });
    check('blob', function (end) {
      request('POST', '/ajax/echo', new Blob(['b=', '2']), null, function (xhr) { end(JSON.parse(xhr.responseText).body === 'b=2'); });
    });
    check('formData', function (end) {
      var form = new FormData();
      form.append('a', '1');
      form.append('f', new Blob(['hello'], { type: 'text/plain' }), 'f.txt');
      request('POST', '/ajax/echo', form, null, function (xhr) {
        var answer = JSON.parse(xhr.responseText);
        end(answer.contentType.indexOf('multipart/form-data; boundary=') === 0 && answer.body.indexOf('filename="f.txt"') > 0 && answer.body.indexOf('hello') > 0 && answer.body.indexOf('name="a"') > 0);
      });
    });
    check('patch', function (end) {
      request('PATCH', '/ajax/echo', 'p=1', null, function (xhr) { var answer = xhr.status === 200 && JSON.parse(xhr.responseText); end(!!answer && answer.method === 'PATCH' && answer.body === 'p=1'); });
    });
    check('redirect302', function (end) {
      request('POST', '/ajax/r302', 'a=1', null, function (xhr) { var answer = JSON.parse(xhr.responseText); end(answer.method === 'GET' && answer.body === ''); });
    });
    check('redirect307', function (end) {
      request('POST', '/ajax/r307', 'a=1', null, function (xhr) { var answer = JSON.parse(xhr.responseText); end(answer.method === 'POST' && answer.body === 'a=1'); });
    });
    check('cookie', function (end) {
      var value = 'v' + Date.now();
      request('GET', '/ajax/setcookie?value=' + value, null, null, function () {
        var pageSees = document.cookie.indexOf('cylajax=' + value) >= 0;
        request('GET', '/ajax/echo', null, null, function (xhr) { end(pageSees && JSON.parse(xhr.responseText).cookie.indexOf('cylajax=' + value) >= 0); });
      });
    });
    // [EN] A cookie set by the 302 itself (a login redirect) must reach the next hop and the page. [CN] 302 自己设置的 Cookie（登录跳转）须带到下一跳并对页面可见。
    check('redirectCookie', function (end) {
      var value = 'h' + Date.now();
      request('GET', '/ajax/r302cookie?value=' + value, null, null, function (xhr) {
        end(JSON.parse(xhr.responseText).cookie.indexOf('cylhop=' + value) >= 0 && document.cookie.indexOf('cylhop=' + value) >= 0);
      });
    });
    // [EN] Two Set-Cookie headers of one answer must both be kept. [CN] 同一应答的两个 Set-Cookie 头都必须保留。
    check('twoCookies', function (end) {
      var value = 't' + Date.now();
      request('GET', '/ajax/twocookies?value=' + value, null, null, function () {
        end(document.cookie.indexOf('cyla=' + value) >= 0 && document.cookie.indexOf('cylb=' + value) >= 0);
      });
    });
    check('networkError', function (end) {
      request('GET', 'http://localhost:1/refused', null, null, function (xhr, events) { end(xhr.status === 0 && events === 'readystatechange,error,loadend'); });
    });
    check('timeout', function (end) {
      var start = Date.now();
      request('GET', '/ajax/slow', null, function (xhr) { xhr.timeout = 500; }, function (xhr, events) { end(events === 'readystatechange,timeout,loadend' && Date.now() - start < 2500); });
    });
    check('abort', function (end) {
      var xhr = request('GET', '/ajax/slow', null, null, function (xhr, events) { end(events === 'readystatechange,abort,loadend' && xhr.readyState === 0); });
      setTimeout(function () { xhr.abort(); }, 400);
    });
    check('reuse', function (end) {
      var first = null;
      var xhr = request('POST', '/ajax/echo', 'first', null, function () {
        // [EN] The listeners of the first request stay on the xhr: this runs again after the second one. [CN] 第一次请求的监听仍在 xhr 上：第二次请求结束后会再次执行到这里。
        if (first !== null) { end(first === 'first' && JSON.parse(xhr.responseText).body === 'second'); return; }
        first = JSON.parse(xhr.responseText).body;
        xhr.open('POST', '/ajax/echo');
        xhr.send('second');
      });
    });
    check('sync', function (end) {
      var xhr = new XMLHttpRequest();
      xhr.open('POST', '/ajax/echo', false);
      xhr.send('s=1');
      end(xhr.readyState === 4 && xhr.status === 200 && JSON.parse(xhr.responseText).body === 's=1');
    });
    check('fetch', function (end) {
      fetch('/ajax/echo', { method: 'POST', body: 'f=1' }).then(function (response) { return response.json(); })
        .then(function (answer) { end(answer.method === 'POST' && answer.body === 'f=1' && answer.secFetch === false); }, function () { end(false); });
    });
  }
  // [EN] With the hook on the bridge is there at document start; without it the page still runs, and "hooked" is false.
  // [CN] 开启 hook 时桥在文档开始时就已存在；未开启时页面照常运行，"hooked" 为 false。
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', run); else run();
})();
`;

// [EN] The routes /ajax.html calls. /ajax/echo answers what the server got, as JSON. [CN] /ajax.html 调用的路由。/ajax/echo 以 JSON 返回服务收到的内容。
function ajaxRoute(request, response, url) {
  const chunks = [];
  request.on('data', (chunk) => chunks.push(chunk));
  request.on('end', () => {
    const body = Buffer.concat(chunks).toString('utf8');
    const answer = () => JSON.stringify({
      method: request.method, body, contentType: request.headers['content-type'] || '', cookie: request.headers.cookie || '',
      secFetch: 'sec-fetch-mode' in request.headers,
    });
    if (url.pathname === '/ajax/echo') {
      response.setHeader('Content-Type', 'application/json; charset=utf-8');
      response.setHeader('X-CYL-Trace', 'ajax-1');
      response.end(answer());
    } else if (url.pathname === '/ajax/slow') {
      setTimeout(() => response.end('slow'), 3000);
    } else if (url.pathname === '/ajax/r302' || url.pathname === '/ajax/r307') {
      response.statusCode = url.pathname === '/ajax/r302' ? 302 : 307;
      response.setHeader('Location', '/ajax/echo');
      response.end();
    } else if (url.pathname === '/ajax/r302cookie') {
      response.statusCode = 302;
      response.setHeader('Set-Cookie', 'cylhop=' + (url.searchParams.get('value') || '1') + '; Path=/');
      response.setHeader('Location', '/ajax/echo');
      response.end();
    } else if (url.pathname === '/ajax/twocookies') {
      response.setHeader('Set-Cookie', ['cyla=' + url.searchParams.get('value') + '; Path=/', 'cylb=' + url.searchParams.get('value') + '; Path=/']);
      response.end('two');
    } else if (url.pathname === '/ajax/setcookie') {
      response.setHeader('Set-Cookie', 'cylajax=' + (url.searchParams.get('value') || '1') + '; Path=/');
      response.end('set');
    } else {
      response.statusCode = 404;
      response.end('not found');
    }
  });
}

const page = (body) => '<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><body style="font:14px sans-serif;word-break:break-all">' + body;

http.createServer((request, response) => {
  const url = new URL(request.url, 'http://' + request.headers.host);
  const other = (request.headers.host.startsWith('localhost') ? '127.0.0.1' : 'localhost') + ':' + port;
  if (url.pathname !== '/log') console.log('REQUEST ' + request.method + ' ' + url.pathname);
  if (url.pathname === '/log') {
    console.log('RESULT ' + decodeURIComponent(url.search.slice(1)));
    response.end('ok');
  } else if (url.pathname.startsWith('/ajax/')) {
    ajaxRoute(request, response, url);
  } else if (url.pathname === '/ajax.html') {
    response.setHeader('Content-Type', 'text/html; charset=utf-8');
    response.end(page('Ajax hook checks: <script>' + ajaxScript + '</script>'));
  } else if (url.pathname === '/index.html') {
    response.setHeader('Content-Type', 'text/html; charset=utf-8');
    response.end(fs.readFileSync(path.join(__dirname, '../Example-Shared/web/index.html')));
  } else if (url.pathname === '/probe.html') {
    response.setHeader('Content-Type', 'text/html; charset=utf-8');
    response.end(page('<script>' + probeScript + '</script>'));
  } else if (url.pathname === '/frame.html') {
    response.setHeader('Content-Type', 'text/html; charset=utf-8');
    response.end(page('<script>' + probeScript + '</script><iframe style="width:100%;height:200px" src="http://' + other + '/probe.html?name=iframe"></iframe>'));
  } else if (url.pathname === '/slow.html') {
    response.setHeader('Content-Type', 'text/html; charset=utf-8');
    setTimeout(() => response.end(page('slow page, answered after 4 seconds')), 4000);
  } else if (url.pathname === '/tall.html') {
    response.setHeader('Content-Type', 'text/html; charset=utf-8');
    response.end(page('top of the tall page<div style="height:3000px"></div>bottom'));
  } else {
    response.statusCode = 404;
    response.end('not found');
  }
}).listen(port, () => console.log('origin test server on http://localhost:' + port + ' and http://127.0.0.1:' + port));
