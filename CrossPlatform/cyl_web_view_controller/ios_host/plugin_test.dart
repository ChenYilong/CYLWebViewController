// [EN] Runs on an iOS simulator in the throwaway host app of scripts/flutter-ios-host.sh: the real plugin shows a page
//      from a local server, the page calls Dart, and the answers are checked.
// [CN] 在 scripts/flutter-ios-host.sh 生成的临时宿主 App 中于 iOS 模拟器运行：真实插件显示本地服务器上的页面，页面调用
//      Dart，并检查应答。
import 'dart:convert';
import 'dart:io';

import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const page = '''
<!doctype html><html><body><p>page</p><script>
var results = {};
function done(name, value) {
  results[name] = value;
  if (Object.keys(results).length === 5) CYLJSBridge.call('demo', 'report', results);
}
function start() {
  CYLJSBridge.on('hello', function (data) { done('event', data.from); });
  CYLJSBridge.call('demo', 'echo', {text: 'hi 你好'}, function (data) { done('echo', data.text); });
  CYLJSBridge.call('demo', 'nope', {}, function (data) { done('method', data.error); });
  CYLJSBridge.call('nomodule', 'x', {}, function (data) { done('module', data.error); });
  done('sync', CYLJSBridge.syncCall('demo', 'echo', {text: 'sync'}) == null);
  CYLJSBridge.call('demo', 'ready', {});
}
if (window.CYLJSBridge) start(); else document.addEventListener('CYLJSBridgeReady', start);
</script></body></html>
''';

const idlePage = '''
<!doctype html><html><body><script>
function start() { CYLJSBridge.call('native', 'echo', {}); }
if (window.CYLJSBridge) start(); else document.addEventListener('CYLJSBridgeReady', start);
</script></body></html>
''';

const fetchPage = '''
<!doctype html><html><body><script>
function start() { fetch('/data'); }
if (window.CYLJSBridge) start(); else document.addEventListener('CYLJSBridgeReady', start);
</script></body></html>
''';

const countPage = '''
<!doctype html><html><body><script>
var tries = 0;
function count() {
  CYLJSBridge.call('native', 'alive', {}, function (data) {
    if (data.count > 1 && ++tries < 50) return setTimeout(count, 200);
    CYLJSBridge.call('demo', 'report', {alive: data.count});
  });
}
if (window.CYLJSBridge) count(); else document.addEventListener('CYLJSBridgeReady', count);
</script></body></html>
''';

const hookPage = '''
<!doctype html><html><body><script>
function call(name, data) {
  return new Promise(function (resolve) { CYLJSBridge.call('native', name, data || {}, resolve); });
}
function microphone() {
  return navigator.mediaDevices.getUserMedia({audio: true}).then(function () { return 'granted'; }, function (error) { return error.name; });
}
async function start() {
  var results = {sync: CYLJSBridge.syncCall('native', 'echo', {text: 'native 你好'}).text};
  results.byDefault = await microphone();
  await call('handleMicrophone');
  results.handled = await microphone();
  results.asked = (await call('asked')).count;
  results.alive = (await call('alive')).count;
  CYLJSBridge.call('demo', 'report', results);
}
if (window.CYLJSBridge) start(); else document.addEventListener('CYLJSBridgeReady', start);
</script></body></html>
''';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a page is shown and its calls are answered', (tester) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response.headers.contentType = ContentType.html;
      request.response.write(request.uri.path == '/two' ? '<p>two</p>' : page);
      request.response.close();
    });
    final url = 'http://127.0.0.1:${server.port}/one';

    final controller = CYLWebViewController();
    Map<Object?, Object?>? report;
    var readyCount = 0;
    final phases = <CYLWebViewLoadPhase>[];
    controller.onBridgeReady = () => readyCount++;
    controller.onLoadStateChanged = (state) => phases.add(state.phase);
    controller.registerModule(CYLJSBridgeModule(name: 'demo', methods: {
      'echo': (data) async => {'text': data?['text']},
      'ready': (data) async {
        controller.dispatchEvent('hello', {'from': 'dart'});
        return null;
      },
      'report': (data) async {
        report = data;
        return null;
      },
    }));
    await controller.loadUrl(url);
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: CYLWebView(controller: controller)));

    Future<void> waitFor(bool Function() done, String what) async {
      for (var i = 0; i < 600 && !done(); i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(done(), isTrue, reason: '$what; phases: $phases, report: $report, address: ${controller.address}');
    }

    await waitFor(() => report != null, 'the page reports');
    expect(report, {'echo': 'hi 你好', 'method': 'methodNotFound', 'module': 'moduleNotFound', 'sync': true, 'event': 'dart'});
    await waitFor(() => phases.contains(CYLWebViewLoadPhase.finished), 'the load finishes');
    expect(readyCount, 1);
    expect(controller.address, url);
    expect(jsonDecode((await controller.evaluateJavascript('document.body.firstElementChild.textContent'))!), 'page');

    // [EN] A second page, then Back. [CN] 第二个页面，然后后退。
    await controller.loadUrl('http://127.0.0.1:${server.port}/two');
    await waitFor(() => controller.canGoBack && controller.loadState?.phase == CYLWebViewLoadPhase.finished, 'the second page');
    expect(await controller.goBack(), isTrue);
    await waitFor(() => controller.address == url, 'Back reaches the first page');

    // [EN] A refused connection: failed, then finished. [CN] 连接被拒绝：先 failed，再 finished。
    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close();
    await tester.pump(const Duration(seconds: 2));
    phases.clear();
    await controller.loadUrl('http://127.0.0.1:$port/');
    await waitFor(() => phases.contains(CYLWebViewLoadPhase.failed) && phases.last == CYLWebViewLoadPhase.finished, 'the failed load');
    expect(phases.where((phase) => phase == CYLWebViewLoadPhase.finished), hasLength(1));

    await tester.pumpWidget(const SizedBox());
    await server.close(force: true);
  });

  testWidgets('the native hook answers a sync call, the app decides about the microphone, views are released', (tester) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response.headers.contentType = ContentType.html;
      request.response.write(request.uri.path == '/idle' ? idlePage : hookPage);
      request.response.close();
    });
    final url = 'http://127.0.0.1:${server.port}/';

    Future<void> waitFor(bool Function() done, String what) async {
      for (var i = 0; i < 600 && !done(); i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(done(), isTrue, reason: what);
    }

    Future<void> show(Key key) async {
      final controller = CYLWebViewController();
      var ready = false;
      controller.onBridgeReady = () => ready = true;
      await controller.loadUrl('${url}idle');
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: CYLWebView(key: key, controller: controller)));
      await waitFor(() => ready, 'the page is ready');
    }

    for (var i = 0; i < 20; i++) {
      await show(ValueKey(i));
      await tester.pumpWidget(const SizedBox());
    }

    final controller = CYLWebViewController();
    Map<Object?, Object?>? report;
    controller.registerModule(CYLJSBridgeModule(name: 'demo', methods: {
      'report': (data) async {
        report = data;
        return null;
      },
    }));
    await controller.loadUrl(url);
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: CYLWebView(controller: controller)));
    await waitFor(() => report != null, 'the page reports');
    expect(report, {'sync': 'native 你好', 'byDefault': 'NotAllowedError', 'handled': 'NotAllowedError', 'asked': 1, 'alive': 1});

    await tester.pumpWidget(const SizedBox());
    await server.close(force: true);
  });

  testWidgets('a mapped host name is reached through HTTPDNS', (tester) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response.headers.contentType = ContentType.html;
      request.response.write(idlePage);
      request.response.close();
    });

    expect(await CYLWebViewHttpDns.enable({'cyl-mapped.test': '127.0.0.1'}), isTrue);
    expect(await CYLWebViewHttpDns.isEnabled(), isTrue);
    final controller = CYLWebViewController();
    var ready = false;
    controller.onBridgeReady = () => ready = true;
    await controller.loadUrl('http://cyl-mapped.test:${server.port}/');
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: CYLWebView(controller: controller)));
    for (var i = 0; i < 300 && !ready; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(ready, isTrue, reason: 'the mapped page ran; load: ${controller.loadState}');

    await CYLWebViewHttpDns.disable();
    expect(await CYLWebViewHttpDns.isEnabled(), isFalse);
    await tester.pumpWidget(const SizedBox());
    await server.close(force: true);
  });

  testWidgets('the local server answers with its token and a second token is refused', (tester) async {
    final server = (await CYLLocalServer.start(exampleRoutes: true))!;
    final client = HttpClient();
    Future<int> status(String path) async {
      final response = await (await client.getUrl(Uri.parse('${server.origin()}$path'))).close();
      await response.drain<void>();
      return response.statusCode;
    }

    expect(await status('/status/418'), 403);
    expect(await status('/status/418?token=${server.token}'), 418);
    await expectLater(CYLLocalServer.start(token: 'other', exampleRoutes: true), throwsA(isA<PlatformException>()));
    expect(await CYLLocalServer.isRunning(), isTrue);
    await CYLLocalServer.stop();
    expect(await CYLLocalServer.isRunning(), isFalse);
    client.close();
  });

  testWidgets('a prerendered page is shown without a second request, and a pooled web view works', (tester) async {
    var requests = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      if (request.uri.path == '/hidden') requests++;
      request.response.headers.contentType = ContentType.html;
      request.response.write(idlePage);
      request.response.close();
    });

    Future<void> waitFor(Future<bool> Function() done, String what) async {
      var ok = false;
      for (var i = 0; i < 300 && !(ok = await done()); i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(ok, isTrue, reason: what);
    }

    Future<void> show(String path, {bool pool = false, bool prerendered = false}) async {
      final controller = CYLWebViewController();
      var ready = false;
      controller.onBridgeReady = () => ready = true;
      final phases = <CYLWebViewLoadPhase>[];
      controller.onLoadStateChanged = (state) => phases.add(state.phase);
      await controller.loadUrl('http://127.0.0.1:${server.port}$path');
      await tester.pumpWidget(Directionality(
          textDirection: TextDirection.ltr,
          child: CYLWebView(key: ValueKey(path), controller: controller, useWebViewPool: pool, usePrerenderedPage: prerendered)));
      await waitFor(() async => ready && phases.contains(CYLWebViewLoadPhase.finished), '$path is ready; $phases');
      await tester.pumpWidget(const SizedBox());
    }

    final hidden = 'http://127.0.0.1:${server.port}/hidden';
    expect(await CYLWebViewPreloader.prerender(hidden), isTrue);
    await waitFor(() => CYLWebViewPreloader.hasFinishedPrerendering(hidden), 'the hidden page loads');
    await show('/hidden', prerendered: true);
    expect(requests, 1);
    await show('/pooled-one', pool: true);
    await show('/pooled-two', pool: true);
    await CYLWebViewPreloader.discardPrerenderedPages();
    await server.close(force: true);
  });

  testWidgets('a hooked request is reported as an Ajax hook event', (tester) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response.headers.contentType = ContentType.html;
      request.response.write(request.uri.path == '/data' ? 'data' : fetchPage);
      request.response.close();
    });
    final events = <String, Map<String, Object?>>{};
    await CYLJSBridgeConfig.setAjaxHookEventHandler((event, info) => events[event] = info);
    final controller = CYLWebViewController();
    await controller.loadUrl('http://127.0.0.1:${server.port}/');
    await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr, child: CYLWebView(controller: controller, enableAjaxHook: true)));
    for (var i = 0; i < 300 && !events.containsKey('requestFinished'); i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(events['requestFinished']?['status'], 200, reason: '$events');
    await CYLJSBridgeConfig.setAjaxHookEventHandler(null);
    await tester.pumpWidget(const SizedBox());
    await server.close(force: true);
  });

  testWidgets('pooled and prerendered web views are released with their widgets', (tester) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response.headers.contentType = ContentType.html;
      request.response.write(request.uri.path == '/count' ? countPage : idlePage);
      request.response.close();
    });
    final base = 'http://127.0.0.1:${server.port}';

    Future<void> waitFor(Future<bool> Function() done, String what) async {
      var ok = false;
      for (var i = 0; i < 300 && !(ok = await done()); i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(ok, isTrue, reason: what);
    }

    Future<void> show(String path, {bool pool = false, bool prerendered = false}) async {
      final controller = CYLWebViewController();
      var ready = false;
      controller.onBridgeReady = () => ready = true;
      await controller.loadUrl('$base$path');
      await tester.pumpWidget(Directionality(
          textDirection: TextDirection.ltr,
          child: CYLWebView(key: ValueKey(path), controller: controller, useWebViewPool: pool, usePrerenderedPage: prerendered)));
      await waitFor(() async => ready, '$path is ready');
      await tester.pumpWidget(const SizedBox());
    }

    for (var i = 0; i < 3; i++) {
      await show('/pooled$i', pool: true);
    }
    expect(await CYLWebViewPreloader.prerender('$base/early'), isTrue);
    await waitFor(() => CYLWebViewPreloader.hasFinishedPrerendering('$base/early'), 'the hidden page loads');
    await show('/early', pool: true, prerendered: true);

    // [EN] A plain widget counts: a pooled one would make the pool take the leaked web views back first. [CN] 用普通组件计数：复用池组件会先让池回收泄漏的 WebView。
    final controller = CYLWebViewController();
    Map<Object?, Object?>? report;
    controller.registerModule(CYLJSBridgeModule(name: 'demo', methods: {
      'report': (data) async {
        report = data;
        return null;
      },
    }));
    await controller.loadUrl('$base/count');
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: CYLWebView(controller: controller)));
    await waitFor(() async => report != null, 'the page counts');
    expect(report, {'alive': 1});
    await tester.pumpWidget(const SizedBox());
    await server.close(force: true);
  });
}
