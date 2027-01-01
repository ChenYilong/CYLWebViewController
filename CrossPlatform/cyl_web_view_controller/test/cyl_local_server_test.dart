import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// [EN] The Dart side of the local server: what it sends and what it answers per platform.
/// [CN] 本地服务器的 Dart 侧：发送的内容，以及各平台的返回。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.cyl.webview/CYLLocalServer');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <String>[];

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add('${call.method} ${call.arguments}');
      return switch (call.method) { 'start' => {'port': 4321, 'token': 'made'}, 'isRunning' => true, _ => null };
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('start, origin, isRunning and stop on Android and iOS', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final server = await CYLLocalServer.start(token: 't');
    expect(server!.port, 4321);
    expect(server.token, 'made');
    expect(server.origin(), 'http://127.0.0.1:4321');
    expect(server.origin(host: 'localhost'), 'http://localhost:4321');
    expect(await CYLLocalServer.isRunning(), isTrue);
    await CYLLocalServer.stop();
    await CYLLocalServer.start(exampleRoutes: true, allowedHosts: ['api.cyl.test']);
    expect(calls, [
      'start {token: t, exampleRoutes: false, allowedHosts: []}',
      'isRunning null',
      'stop null',
      'start {token: null, exampleRoutes: true, allowedHosts: [api.cyl.test]}',
    ]);
  });

  test('on another platform there is no server and nothing is sent', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(await CYLLocalServer.start(), isNull);
    expect(await CYLLocalServer.isRunning(), isFalse);
    await CYLLocalServer.stop();
    expect(calls, isEmpty);
  });
}
