// [EN] Runs on an iOS simulator in the throwaway host app of scripts/flutter-ios-host.sh: the real plugin shows a page
//      from a local server, the page calls Dart, and the answers are checked.
// [CN] 在 scripts/flutter-ios-host.sh 生成的临时宿主 App 中于 iOS 模拟器运行：真实插件显示本地服务器上的页面，页面调用
//      Dart，并检查应答。
import 'dart:convert';
import 'dart:io';

import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';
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
}
