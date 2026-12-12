import 'dart:convert';

import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';
import 'package:cyl_web_view_controller/src/cyl_jsbridge_script.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final register = CYLJSBridgeModuleRegister();
  final dispatcher = CYLJSBridgeMessageDispatcher(register);
  final demo = CYLJSBridgeModule(
    name: 'demo',
    methods: {
      'echo': (params) => params,
      'later': (params) async => {'n': (params!['n'] as int) + 1},
      'silent': (params) => null,
    },
    methodInvokeMapper: const {'oldName': 'other.newName'},
  );
  register.registerModule(demo);
  register.registerModule(CYLJSBridgeModule(name: 'other', methods: {'newName': (params) => {'from': 'other'}}));

  test('a forwarded call is answered with JSON text', () async {
    const text = 'it\'s "quoted"\n 你好';
    final answer = await dispatcher.handleCall({'module': 'demo', 'method': 'echo', 'data': jsonEncode({'text': text})});
    expect(jsonDecode(answer!), {'text': text});
    expect(await dispatcher.handleCall({'module': 'demo', 'method': 'later', 'data': '{"n":1}'}), '{"n":2}');
  });

  test('a method that returns null answers without data', () async {
    expect(await dispatcher.handleCall({'module': 'demo', 'method': 'silent', 'data': '{}'}), 'null');
    expect(await dispatcher.handleCall({'module': 'demo', 'method': 'echo', 'data': null}), 'null');
  });

  test('unknown module, unknown method and broken arguments return null (native answers the error)', () async {
    expect(await dispatcher.handleCall({'module': 'none', 'method': 'echo', 'data': '{}'}), isNull);
    expect(await dispatcher.handleCall({'module': 'demo', 'method': 'none', 'data': '{}'}), isNull);
    expect(await dispatcher.handleCall({'module': 'demo'}), isNull);
    expect(await dispatcher.handleCall('not a map'), isNull);
    expect(await dispatcher.handleCall(null), isNull);
  });

  test('the method mapper is left to the native dispatcher', () async {
    // [EN] Native code sends the mapped name; mapping here as well would make two levels. [CN] 原生发来的已是映射后的名称；此处再映射就成了两层。
    expect(await dispatcher.handleCall({'module': 'demo', 'method': 'oldName', 'data': '{}'}), isNull);
    expect(await dispatcher.handleCall({'module': 'other', 'method': 'newName', 'data': '{}'}), '{"from":"other"}');
  });

  test('data is an object or null', () {
    expect(CYLJSBridgeMessageDispatcher.decodeData('{"a":{"b":[1,null]}}'), {
      'a': {
        'b': [1, null],
      },
    });
    expect(CYLJSBridgeMessageDispatcher.decodeData('[1]'), isNull);
    expect(CYLJSBridgeMessageDispatcher.decodeData('"text"'), isNull);
    expect(CYLJSBridgeMessageDispatcher.decodeData('not json'), isNull);
    expect(CYLJSBridgeMessageDispatcher.decodeData(null), isNull);
  });

  test('a module is encoded with its method names and mapper', () {
    expect(CYLJSBridgeMessageDispatcher.encodeModule(demo), {
      'name': 'demo',
      'methods': ['echo', 'later', 'silent'],
      'mapper': {'oldName': 'other.newName'},
    });
  });

  test('an event carries its name and data', () {
    expect(CYLJSBridgeMessageDispatcher.encodeEvent('tick', {'n': 1}), {'eventName': 'tick', 'data': '{"n":1}'});
    expect(CYLJSBridgeMessageDispatcher.encodeEvent('empty', null), {'eventName': 'empty', 'data': null});
  });

  test('registering a name again replaces the module', () {
    final modules = CYLJSBridgeModuleRegister();
    modules.registerModule(const CYLJSBridgeModule(name: 'a', methods: {}));
    final second = CYLJSBridgeModule(name: 'a', methods: {'m': (params) => null});
    modules.registerModule(second);
    expect(modules.getModule('a'), same(second));
    expect(modules.modules, [second]);
    expect(modules.getModule('b'), isNull);
  });

  test('the synced bridge script has the wire names', () {
    for (final name in ['CYLJSBridgeMessage', 'CYLJSBridgeNative', '_handleMessageFromNative', 'CYLJSBridgeReady']) {
      expect(cylJSBridgeScript, contains(name));
    }
  });
}
