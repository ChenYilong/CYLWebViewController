#import "CYLFlutterWebViewPlugin.h"

@implementation CYLFlutterWebViewPlugin

+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
    // [EN] TODO (Mac session, after the iOS rename; docs/CrossPlatform.md, decision 4): register the platform view
    //      `com.cyl.webview/CYLWebView` and its method channel `com.cyl.webview/CYLWebView/<viewId>`. The channel's methods
    //      are listed in the README of this package and in android/.../CYLFlutterWebView.kt. Nothing is registered now.
    // [CN] TODO（Mac 会话，iOS 重命名之后；docs/CrossPlatform.md 决策 4）：注册平台视图 `com.cyl.webview/CYLWebView` 及其
    //      method channel `com.cyl.webview/CYLWebView/<viewId>`。channel 的方法见本包 README 与 android/.../CYLFlutterWebView.kt。
    //      目前不注册任何内容。
}

@end
