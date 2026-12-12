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
 * [CN] 测试服务器，用于本地页面做不了的检查：cookie（仅 http）与桥的来源限制。
 *      "localhost" 与 "127.0.0.1" 是同一进程提供的两个来源，无需第二台机器。
 *      /slow.html 4 秒后才应答（加载状态），/tall.html 比屏幕高（只在顶部才能下拉刷新）；每个请求都会打印
 *      （"REQUEST GET /path"），刷新表现为第二行。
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
const page = (body) => '<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><body style="font:14px sans-serif">' + body;

http.createServer((request, response) => {
  const url = new URL(request.url, 'http://' + request.headers.host);
  const other = (request.headers.host.startsWith('localhost') ? '127.0.0.1' : 'localhost') + ':' + port;
  if (url.pathname !== '/log') console.log('REQUEST ' + request.method + ' ' + url.pathname);
  if (url.pathname === '/log') {
    console.log('RESULT ' + decodeURIComponent(url.search.slice(1)));
    response.end('ok');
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
