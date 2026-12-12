#import <Flutter/Flutter.h>

/// [EN] TODO: registers nothing yet. The iOS side (the platform view `com.cyl.webview/CYLWebView` on the
///      CYLWebViewController core) is written by the Mac session after the iOS rename (docs/CrossPlatform.md, decision 4).
/// [CN] TODO：目前不注册任何内容。iOS 侧（基于 CYLWebViewController 核心的平台视图 `com.cyl.webview/CYLWebView`）
///      在 iOS 重命名完成后由 Mac 会话编写（docs/CrossPlatform.md 决策 4）。
@interface CYLFlutterWebViewPlugin : NSObject <FlutterPlugin>
@end
