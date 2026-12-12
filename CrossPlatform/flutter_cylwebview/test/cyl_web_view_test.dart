import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('$cylWebViewType/7');
  final sent = <MethodCall>[];

  setUp(() {
    sent.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      sent.add(call);
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  /// [EN] What native code gets back for a method it invokes on the channel. [CN] 原生在 channel 上调用方法后得到的结果。
  Future<Object?> fromNative(String method, [Object? arguments]) async {
    Object? result;
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall(method, arguments)),
      (reply) => result = reply == null ? 'not implemented' : channel.codec.decodeEnvelope(reply),
    );
    return result;
  }

  CYLJSBridgeModule module(String name) => CYLJSBridgeModule(name: name, methods: {'echo': (params) => params});

  test('calls made before the view exists are sent when it does: modules, then the page', () async {
    final controller = CYLWebViewController();
    controller.registerModule(module('a'));
    await controller.loadUrl('https://example.com/');
    controller.registerModule(module('b'));
    await controller.dispatchEvent('dropped');
    expect(sent, isEmpty);

    controller.attach(7);
    await pumpEventQueue();
    expect(sent.map((call) => call.method), ['registerModule', 'registerModule', 'loadUrl']);
    expect(sent[0].arguments, {'name': 'a', 'methods': ['echo'], 'mapper': <String, String>{}});
    expect(sent[2].arguments, {'url': 'https://example.com/'});
  });

  test('calls made after the view exists are sent at once', () async {
    final controller = CYLWebViewController()..attach(7);
    controller.registerModule(module('late'));
    await controller.loadUrl('about:blank');
    await controller.dispatchEvent('tick', {'n': 1});
    expect(sent.map((call) => call.method), ['registerModule', 'loadUrl', 'dispatchEvent']);
    expect(sent[2].arguments, {'eventName': 'tick', 'data': '{"n":1}'});
  });

  test('a call from native code reaches the Dart module and is answered', () async {
    final controller = CYLWebViewController()..registerModule(module('demo'));
    controller.attach(7);
    expect(await fromNative('call', {'module': 'demo', 'method': 'echo', 'data': '{"a":1}'}), '{"a":1}');
    expect(await fromNative('call', {'module': 'none', 'method': 'echo', 'data': null}), isNull);
    expect(await fromNative('unknown'), 'not implemented');
  });

  test('the first message of each page makes the bridge ready', () async {
    var ready = 0;
    final controller = CYLWebViewController()..onBridgeReady = () => ready++;
    controller.attach(7);
    expect(controller.isBridgeReady, isFalse);
    await fromNative('bridgeReady');
    expect(controller.isBridgeReady, isTrue);
    expect(ready, 1);
    await fromNative('pageStarted');
    expect(controller.isBridgeReady, isFalse);
    await fromNative('bridgeReady');
    expect(controller.isBridgeReady, isTrue);
    expect(ready, 2);
  });

  test('a detached controller sends and receives nothing', () async {
    final controller = CYLWebViewController()..attach(7);
    controller.detach(8);
    await controller.loadUrl('about:blank');
    expect(sent, hasLength(1));
    controller.detach(7);
    await controller.dispatchEvent('tick');
    expect(sent, hasLength(1));
  });

  testWidgets('platforms other than Android show a text', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await tester.pumpWidget(CYLWebView(controller: CYLWebViewController()));
    expect(find.textContaining('only Android'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });
}
