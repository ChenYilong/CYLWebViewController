import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';
import 'package:flutter/widgets.dart';

void main() => runApp(const DemoPage());

/// [EN] Shows the shared demo page (Example-Shared/web/index.html). The page calls the module "demo": the native module
///      of that name (android/.../MainActivity.kt) answers `deviceInfo` itself, because the page calls it synchronously,
///      and maps the other methods to the Dart module "demoDart" below.
/// [CN] 展示共用演示页面（Example-Shared/web/index.html）。页面调用 "demo" 模块：同名原生模块（android/.../MainActivity.kt）
///      自己应答 `deviceInfo`（页面同步调用它），并把其余方法映射到下面的 Dart 模块 "demoDart"。
class DemoPage extends StatefulWidget {
  const DemoPage({super.key});

  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  final CYLWebViewController _controller = CYLWebViewController();
  String _status = 'waiting for the bridge';

  @override
  void initState() {
    super.initState();
    _controller.onBridgeReady = () => setState(() => _status = 'bridge ready');
    _controller.registerModule(CYLJSBridgeModule(name: 'demoDart', methods: {
      'echo': (params) => params,
      'sendEvent': (params) async {
        final name = params?['name'];
        await _controller.dispatchEvent(name is String ? name : 'demoEvent', {'from': 'native'});
        return null;
      },
      // [EN] The page's self-check. [CN] 页面自检结果。
      'report': (params) {
        debugPrint('CYLWebViewDemo report $params');
        final passed = params?.values.where((value) => value == true).length ?? 0;
        setState(() => _status = '$passed of ${params?.length ?? 0} checks pass');
        return null;
      },
    }));
    // [EN] Example-Shared is an Android assets folder of this app (android/app/build.gradle.kts). [CN] Example-Shared 是本 App 的 Android assets 目录。
    _controller.loadUrl('file:///android_asset/web/index.html');
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text('CYLWebView: $_status', style: const TextStyle(color: Color(0xFF222222), fontSize: 16)),
            ),
            Expanded(child: CYLWebView(controller: _controller)),
          ]),
        ),
      ),
    );
  }
}
