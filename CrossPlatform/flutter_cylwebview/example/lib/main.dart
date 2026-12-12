import 'package:cyl_collection_view_classify_menu/cyl_collection_view_classify_menu.dart';
import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';
import 'package:flutter/widgets.dart';

/// [EN] Two optional cases, chosen when the app is built (default: the shared demo page, no prerender):
///      `--dart-define=CYL_DEMO_PAGE=<address>` shows that page instead (the content height case is
///      `file:///android_asset/web/height.html`, or the same file from a local server), and
///      `--dart-define=CYL_DEMO_PRERENDER=true` loads it off screen before the first frame.
/// [CN] 两个可选用例，在构建 App 时选择（默认：共用演示页面，不预渲染）：`--dart-define=CYL_DEMO_PAGE=<地址>` 改为显示该页面
///      （内容高度用例为 `file:///android_asset/web/height.html`，或由本地服务器提供的同一文件）；
///      `--dart-define=CYL_DEMO_PRERENDER=true` 在第一帧之前离屏加载它。
const String cylDemoPage = String.fromEnvironment('CYL_DEMO_PAGE', defaultValue: 'file:///android_asset/web/index.html');
const bool cylDemoPrerender = bool.fromEnvironment('CYL_DEMO_PRERENDER');

Future<void> main() async {
  if (cylDemoPrerender) {
    WidgetsFlutterBinding.ensureInitialized();
    final started = await CYLWebViewPreloader.prerender(cylDemoPage);
    // [EN] The web view screen opens when the hidden page has finished (at most 10 seconds later).
    // [CN] 隐藏页面加载完成后（最多等 10 秒）才打开 WebView 页面。
    var finished = false;
    for (var i = 0; i < 100 && !finished; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      finished = await CYLWebViewPreloader.hasFinishedPrerendering(cylDemoPage);
    }
    debugPrint('CYLWebViewDemo prerender started=$started finished=$finished $cylDemoPage');
  }
  runApp(const DemoPage());
}

/// [EN] Shows the shared demo page (Example-Shared/web/index.html). The page calls the module "demo": the native module
///      of that name (android/.../MainActivity.kt) answers `deviceInfo` itself, because the page calls it synchronously,
///      and maps the other methods to the Dart module "demoDart" below.
/// [CN] 展示共用演示页面（Example-Shared/web/index.html）。页面调用 "demo" 模块：同名原生模块（android/.../MainActivity.kt）
///      自己应答 `deviceInfo`（页面同步调用它），并把其余方法映射到下面的 Dart 模块 "demoDart"。
///
/// [EN] The address field above the page is the native one of the core's container (CYLSearch's `CYLSearchBarView`), so
///      there is no Dart text field. The self-check results are shown as a CollectionViewClassifyMenu tag list below the
///      page ([cylCheckListConfiguration]; docs/instructions/examples.md, rule 14).
/// [CN] 网页上方的地址栏是核心容器的原生地址栏（CYLSearch 的 `CYLSearchBarView`），因此没有 Dart 输入框。自检结果以
///      CollectionViewClassifyMenu 标签列表显示在网页下方（[cylCheckListConfiguration]；docs/instructions/examples.md 规则 14）。
class DemoPage extends StatefulWidget {
  const DemoPage({super.key});

  @override
  State<DemoPage> createState() => _DemoPageState();
}

/// [EN] The configuration of the tag list for the page's `report` data: one tag per check, its state in the icon (the
///      app's drawables `cyl_check_passed` and `cyl_check_failed`) and in the subtitle, which a long press shows; the
///      section title has the pass count. The look is the library's default style with its default Liquid Glass (tags and
///      section board) and nothing else (docs/instructions/examples.md, rule 18: a wrong look is fixed in the library).
/// [CN] 由页面 `report` 数据生成的标签列表配置：每项检查一个标签，状态体现在图标（App 的 drawable `cyl_check_passed` 与
///      `cyl_check_failed`）与副标题（长按显示）中；分区标题含通过数量。外观为库的默认样式加其默认液态玻璃（标签与分组底板），
///      不设置其他任何值（docs/instructions/examples.md 规则 18：外观不对在库中修复）。
Map<String, Object?> cylCheckListConfiguration(Map<String, Object?> report) {
  final passed = report.values.where((value) => value == true).length;
  return {
    'selectionMode': 'none',
    'longPressAction': 'callout',
    'style': {'backgroundStyle': 'liquidGlass', 'sectionBackgroundStyle': 'liquidGlass'},
    'sections': [
      {
        'title': 'Self-check: $passed of ${report.length} passed',
        'items': [
          for (final check in report.entries)
            {
              'title': check.key,
              'subtitle': check.value == true ? '${check.key}: passed' : '${check.key}: failed',
              'image': check.value == true ? 'cyl_check_passed' : 'cyl_check_failed',
            },
        ],
      },
    ],
  };
}

class _DemoPageState extends State<DemoPage> {
  final CYLWebViewController _controller = CYLWebViewController();
  String _status = 'waiting for the bridge';
  Map<String, Object?>? _report;

  @override
  void initState() {
    super.initState();
    _controller.onBridgeReady = () => setState(() => _status = 'bridge ready');
    // [EN] What the native container reports; also in the log (`adb logcat -s flutter`). [CN] 原生容器报告的内容；同时写入日志（`adb logcat -s flutter`）。
    _controller.onAddressChanged = (address) => debugPrint('CYLWebViewDemo address $address');
    _controller.onLoadStateChanged = (state) {
      if (state.phase == CYLWebViewLoadPhase.progress) return;
      debugPrint('CYLWebViewDemo load ${state.phase.name} ${state.url} ${state.description ?? ''}');
      // [EN] A new page: the results of the page before it go away. [CN] 新页面：上一个页面的结果不再显示。
      if (state.phase == CYLWebViewLoadPhase.started) setState(() => _report = null);
    };
    _controller.registerModule(CYLJSBridgeModule(name: 'demoDart', methods: {
      'echo': (params) => params,
      'sendEvent': (params) async {
        final name = params?['name'];
        await _controller.dispatchEvent(name is String ? name : 'demoEvent', {'from': 'native'});
        return null;
      },
      // [EN] The content height case (Example-Shared/web/height.html): the page's height in CSS px, answered with
      //      the same data so that the page knows it arrived.
      // [CN] 内容高度用例（Example-Shared/web/height.html）：页面高度（CSS px），原样应答，让页面知道已送达。
      'contentHeight': (params) {
        debugPrint('CYLWebViewDemo contentHeight ${params?['height']}');
        setState(() => _status = 'content height ${params?['height']} px');
        return params;
      },
      // [EN] The page's self-check. [CN] 页面自检结果。
      'report': (params) {
        debugPrint('CYLWebViewDemo report $params');
        final passed = params?.values.where((value) => value == true).length ?? 0;
        setState(() {
          _status = '$passed of ${params?.length ?? 0} checks pass';
          _report = params;
        });
        return null;
      },
    }));
    // [EN] Example-Shared is an Android assets folder of this app (android/app/build.gradle.kts). [CN] Example-Shared 是本 App 的 Android assets 目录。
    _controller.loadUrl(cylDemoPage);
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
            Expanded(child: CYLWebView(controller: _controller, useWebViewPool: true, usePrerenderedPage: cylDemoPrerender)),
            if (_report case final report?)
              CylTagListView(configuration: cylCheckListConfiguration(report), sizesToContent: true),
          ]),
        ),
      ),
    );
  }
}
