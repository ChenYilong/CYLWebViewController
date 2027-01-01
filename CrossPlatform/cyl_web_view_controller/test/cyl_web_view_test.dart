import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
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

  test('goBack, reload and stopLoading go to the view and answer what it says', () async {
    var canGoBack = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      sent.add(call);
      return call.method != 'goBack' || canGoBack;
    });
    final controller = CYLWebViewController()..attach(7);
    expect(await controller.goBack(), isFalse);
    canGoBack = true;
    expect(await controller.goBack(), isTrue);
    expect(await controller.reload(), isTrue);
    expect(await controller.stopLoading(), isTrue);
    expect(sent.map((call) => call.method), ['goBack', 'goBack', 'reload', 'stopLoading']);
  });

  // [EN] Before the view exists, and on a platform without one (iOS): the answer is false, and nothing is kept for later.
  // [CN] 原生视图创建之前，以及没有原生视图的平台（iOS）：应答为 false，且不留到以后发送。
  test('goBack, reload and stopLoading answer false without a native view', () async {
    final controller = CYLWebViewController();
    expect(await controller.goBack(), isFalse);
    expect(await controller.reload(), isFalse);
    expect(await controller.stopLoading(), isFalse);
    controller.attach(7);
    await pumpEventQueue();
    expect(sent, isEmpty);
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

  test('the address and the load state follow what native code reports', () async {
    final addresses = <String?>[];
    final states = <CYLWebViewLoadState>[];
    final controller = CYLWebViewController()
      ..onAddressChanged = addresses.add
      ..onLoadStateChanged = states.add;
    controller.attach(7);
    expect(controller.address, isNull);
    expect(controller.loadState, isNull);
    await fromNative('addressChanged', {'url': 'http://localhost/a'});
    await fromNative('addressChanged', {'url': 'http://localhost/a'});
    await fromNative('loadStateChanged', {'state': 'started', 'url': 'http://localhost/a', 'progress': null, 'description': null});
    await fromNative('loadStateChanged', {'state': 'progress', 'url': null, 'progress': 40, 'description': null});
    await fromNative('loadStateChanged', {'state': 'failed', 'url': 'http://localhost/a', 'progress': null, 'description': 'HTTP 404'});
    await fromNative('loadStateChanged', {'state': 'unknown'});
    await fromNative('loadStateChanged', 'text');
    final histories = <List<bool>>[];
    controller.onHistoryChanged = (canGoBack, canGoForward) => histories.add([canGoBack, canGoForward]);
    await fromNative('historyChanged', {'canGoBack': true, 'canGoForward': false});
    await fromNative('historyChanged', 'text');
    expect(histories, [
      [true, false],
    ]);
    expect(controller.canGoBack, isTrue);
    expect(controller.canGoForward, isFalse);
    expect(addresses, ['http://localhost/a']);
    expect(controller.address, 'http://localhost/a');
    expect(states, const [
      CYLWebViewLoadState(phase: CYLWebViewLoadPhase.started, url: 'http://localhost/a'),
      CYLWebViewLoadState(phase: CYLWebViewLoadPhase.progress, progress: 40),
      CYLWebViewLoadState(phase: CYLWebViewLoadPhase.failed, url: 'http://localhost/a', description: 'HTTP 404'),
    ]);
    expect(controller.loadState, states.last);
  });

  test('the switches of the address field and of pull to refresh are sent to the native view', () async {
    final controller = CYLWebViewController();
    controller.setAddressBarVisible(false);
    expect(sent, isEmpty);
    controller.attach(7);
    controller.setAddressBarVisible(false);
    controller.setRefreshEnabled(false);
    expect(sent.map((call) => call.method), ['setAddressBarVisible', 'setRefreshEnabled']);
    expect(sent[0].arguments, {'visible': false});
    expect(sent[1].arguments, {'enabled': false});
  });

  test('a tap on the address field is reported, and a chosen address is submitted to the native view', () async {
    var taps = 0;
    final controller = CYLWebViewController()..onAddressBarTap = () => taps++;
    await controller.submitAddress('dropped');
    expect(sent, isEmpty);
    controller.attach(7);
    expect(await fromNative('addressBarTapped'), isNull);
    expect(taps, 1);
    await controller.submitAddress('localhost:8765/index.html');
    expect(sent.single.method, 'submitAddress');
    expect(sent.single.arguments, {'text': 'localhost:8765/index.html'});
  });

  test('a detached controller forgets the history without reporting it', () async {
    final controller = CYLWebViewController()..attach(7);
    final histories = <bool>[];
    controller.onHistoryChanged = (canGoBack, canGoForward) => histories.add(canGoBack);
    await fromNative('historyChanged', {'canGoBack': true, 'canGoForward': true});
    controller.detach(7);
    expect(controller.canGoBack, isFalse);
    expect(controller.canGoForward, isFalse);
    expect(histories, [true]);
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

  testWidgets('platforms other than Android and iOS show a text', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await tester.pumpWidget(CYLWebView(controller: CYLWebViewController()));
    expect(find.textContaining('only Android and iOS'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('on Android the creation parameters carry the pool switch', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (call) async => call.method == 'create' ? 1 : null);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: CYLWebView(controller: CYLWebViewController(), useWebViewPool: true),
    ));
    final view = tester.widget<AndroidView>(find.byType(AndroidView));
    expect((view.creationParams as Map)['useWebViewPool'], true);
    expect((view.creationParams as Map)['enableAjaxHook'], false);
    expect((view.creationParams as Map)['usePrerenderedPage'], false);
    expect((view.creationParams as Map)['ajaxSameSiteHosts'], isEmpty);
    expect((view.creationParams as Map)['ajaxMaxResponseBytes'], 0);
    await tester.pumpWidget(const SizedBox());
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('keepsServerErrorPage is off by default, goes into the creation parameters and reaches the view when it changes', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (call) async => call.method == 'create' ? 1 : null);
    final controller = CYLWebViewController();
    Widget page(bool keeps) =>
        Directionality(textDirection: TextDirection.ltr, child: CYLWebView(controller: controller, keepsServerErrorPage: keeps));
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: CYLWebView(controller: controller)));
    expect((tester.widget<AndroidView>(find.byType(AndroidView)).creationParams as Map)['keepsServerErrorPage'], false);
    controller.attach(7);
    await tester.pump();
    sent.clear();
    await tester.pumpWidget(page(true));
    await tester.pumpWidget(page(true));
    await tester.pumpWidget(page(false));
    await tester.pump();
    expect(sent.map((call) => '${call.method} ${(call.arguments as Map)['keeps']}'),
        ['setKeepsServerErrorPage true', 'setKeepsServerErrorPage false']);
    await tester.pumpWidget(const SizedBox());
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('on Android the creation parameters carry the Ajax settings', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (call) async => call.method == 'create' ? 1 : null);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: CYLWebView(
        controller: CYLWebViewController(),
        ajaxSameSiteHosts: const {'www.example.com', 'api.example.org'},
        ajaxMaxResponseBytes: 5000000000,
      ),
    ));
    final view = tester.widget<AndroidView>(find.byType(AndroidView));
    expect((view.creationParams as Map)['ajaxSameSiteHosts'], ['www.example.com', 'api.example.org']);
    expect((view.creationParams as Map)['ajaxMaxResponseBytes'], 5000000000);
    await tester.pumpWidget(const SizedBox());
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    debugDefaultTargetPlatformOverride = null;
  });

  // [EN] The preloader's calls go over its own channel; the widget passes the switch as a creation parameter.
  // [CN] 预加载器的调用走它自己的 channel；组件把开关作为创建参数传给原生。
  testWidgets('prerender goes to the preloader channel and the widget passes usePrerenderedPage', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    const preloader = MethodChannel('com.cyl.webview/CYLWebViewPreloader');
    messenger.setMockMethodCallHandler(preloader, (call) async {
      calls.add(call);
      return call.method == 'discardPrerenderedPages' ? null : true;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (call) async => call.method == 'create' ? 1 : null);
    expect(await CYLWebViewPreloader.prerender('https://example.com/a'), true);
    expect(await CYLWebViewPreloader.hasFinishedPrerendering('https://example.com/a'), true);
    await CYLWebViewPreloader.discardPrerenderedPages();
    expect(calls.map((c) => c.method).toList(), ['prerender', 'hasFinishedPrerendering', 'discardPrerenderedPages']);
    expect((calls.first.arguments as Map)['url'], 'https://example.com/a');
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: CYLWebView(controller: CYLWebViewController(), usePrerenderedPage: true),
    ));
    final view = tester.widget<AndroidView>(find.byType(AndroidView));
    expect((view.creationParams as Map)['usePrerenderedPage'], true);
    await tester.pumpWidget(const SizedBox());
    messenger.setMockMethodCallHandler(preloader, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    debugDefaultTargetPlatformOverride = null;
  });

  // [EN] The connect timeout and several addresses per host, with the names of the Android core. [CN] 连接超时与每个域名的多个地址，名称与 Android 核心一致。
  testWidgets('HTTPDNS passes connectTimeoutMillis and setHostAddresses on Android and iOS only', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    const channel = MethodChannel('com.cyl.webview/CYLWebViewHttpDns');
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await CYLWebViewHttpDns.setConnectTimeoutMillis(3000);
    await CYLWebViewHttpDns.setHostAddresses({'example.com': ['1.2.3.4']});
    expect(calls, isEmpty);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await CYLWebViewHttpDns.setConnectTimeoutMillis(3000);
    await CYLWebViewHttpDns.setConnectTimeoutMillis(null);
    await CYLWebViewHttpDns.setHostAddresses({'example.com': ['1.2.3.4', '5.6.7.8']});
    expect(calls.map((c) => c.method).toList(), ['setConnectTimeoutMillis', 'setConnectTimeoutMillis', 'setHostAddresses']);
    expect(calls[0].arguments, {'connectTimeoutMillis': 3000});
    expect(calls[1].arguments, {'connectTimeoutMillis': null});
    expect(calls[2].arguments, {'hostAddresses': {'example.com': ['1.2.3.4', '5.6.7.8']}});
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  // [EN] The page rules of the Ajax hook go to the Android core. [CN] Ajax hook 的页面规则传给 Android 核心。
  testWidgets('the Ajax hook page rules reach their channel on Android and iOS only', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    const channel = MethodChannel('com.cyl.webview/CYLJSBridgeConfig');
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await CYLJSBridgeConfig.setAjaxHookIncludedPageRules({'https://a.example'});
    await CYLJSBridgeConfig.setAjaxHookExcludedPageRules({'https://b.example'});
    expect(calls, isEmpty);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await CYLJSBridgeConfig.setAjaxHookIncludedPageRules({'https://a.example'});
    await CYLJSBridgeConfig.setAjaxHookExcludedPageRules(<String>{});
    expect(calls.map((c) => c.method).toList(), ['setAjaxHookIncludedPageRules', 'setAjaxHookExcludedPageRules']);
    expect(calls[0].arguments, {'rules': ['https://a.example']});
    expect(calls[1].arguments, {'rules': <String>[]});
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  // [EN] HTTPDNS calls go over their own channel on Android and iOS and do nothing elsewhere.
  // [CN] HTTPDNS 调用在 Android 与 iOS 上走自己的 channel，其他平台不做任何事。
  testWidgets('HTTPDNS goes to its channel on Android and iOS and is a no-op elsewhere', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    const channel = MethodChannel('com.cyl.webview/CYLWebViewHttpDns');
    // [EN] The native value: the host app may have set it in Kotlin, or it may survive a hot restart. [CN] 原生侧的值：宿主 App 可能在 Kotlin 中设置过，或热重启后仍保留。
    var nativeFallback = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'getFallbackToSystemDns') return nativeFallback;
      if (call.method == 'setFallbackToSystemDns') nativeFallback = (call.arguments as Map)['fallbackToSystemDns'] as bool;
      return call.method == 'enable' || call.method == 'isEnabled' ? true : null;
    });
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(await CYLWebViewHttpDns.enable({'example.com': '1.2.3.4'}), false);
    expect(await CYLWebViewHttpDns.isEnabled(), false);
    await CYLWebViewHttpDns.setHostMappings({});
    await CYLWebViewHttpDns.disable();
    expect(calls, isEmpty);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(await CYLWebViewHttpDns.fallbackToSystemDns, false, reason: 'read from the native side, no set call before');
    calls.clear();
    nativeFallback = true;
    expect(await CYLWebViewHttpDns.enable({'example.com': '1.2.3.4'}), true);
    await CYLWebViewHttpDns.setHostMappings({'example.com': '5.6.7.8'});
    expect(await CYLWebViewHttpDns.isEnabled(), true);
    await CYLWebViewHttpDns.disable();
    expect(calls.map((c) => c.method).toList(), ['enable', 'setHostMappings', 'isEnabled', 'disable']);
    expect((calls[0].arguments as Map)['hostMappings'], {'example.com': '1.2.3.4'});
    expect((calls[1].arguments as Map)['hostMappings'], {'example.com': '5.6.7.8'});
    // [EN] The system-DNS fallback is optional: absent from `enable` unless given, its own call otherwise. [CN] 系统 DNS 回退是可选的：不传则 `enable` 不带该参数，否则有独立调用。
    expect((calls[0].arguments as Map).containsKey('fallbackToSystemDns'), false);
    calls.clear();
    expect(await CYLWebViewHttpDns.enable({'example.com': '1.2.3.4'}, fallbackToSystemDns: false), true);
    await CYLWebViewHttpDns.setFallbackToSystemDns(true);
    expect(calls.map((c) => c.method).toList(), ['enable', 'setFallbackToSystemDns']);
    expect((calls[0].arguments as Map)['fallbackToSystemDns'], false);
    expect((calls[1].arguments as Map)['fallbackToSystemDns'], true);
    // [EN] The getter asks the native side. [CN] 读取方法向原生侧查询。
    expect(await CYLWebViewHttpDns.fallbackToSystemDns, true);
    await CYLWebViewHttpDns.setFallbackToSystemDns(false);
    expect(await CYLWebViewHttpDns.fallbackToSystemDns, false);
    await CYLWebViewHttpDns.setFallbackToSystemDns(true);
    calls.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await CYLWebViewHttpDns.setFallbackToSystemDns(false);
    expect(calls, isEmpty);
    expect(await CYLWebViewHttpDns.fallbackToSystemDns, true, reason: 'other platforms: nothing was set');
    expect(calls, isEmpty);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('the ajax hook event handler receives requestFinished, on Android and iOS only', () async {
    const config = MethodChannel('com.cyl.webview/CYLJSBridgeConfig');
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(config, (call) async {
      calls.add(call);
      return null;
    });
    Future<void> event() => messenger.handlePlatformMessage(
          config.name,
          config.codec.encodeMethodCall(const MethodCall('ajaxHookEvent', {
            'event': 'requestFinished',
            'info': {'method': 'GET', 'url': 'https://a.example/x', 'status': 200, 'size': 3, 'time': 5},
          })),
          (_) {},
        );
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final seen = <String>[];
    await CYLJSBridgeConfig.setAjaxHookEventHandler((name, info) => seen.add('$name ${info['method']} ${info['status']} ${info['size']} ${info['time']}'));
    await event();
    expect(seen, ['requestFinished GET 200 3 5']);
    await CYLJSBridgeConfig.setAjaxHookEventHandler(null);
    await event();
    expect(seen.length, 1);
    expect(calls.map((c) => (c.arguments as Map)['enabled']), [true, false]);
    calls.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await CYLJSBridgeConfig.setAjaxHookEventHandler((name, info) {});
    expect(calls, isEmpty);
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(config, null);
  });
}
