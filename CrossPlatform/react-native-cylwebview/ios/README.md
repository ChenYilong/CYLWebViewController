# iOS

**[EN]** Swift Package Manager only (`npx react-native spm`), iOS 17, new architecture. No CocoaPods: `../Cylwebview.podspec` exists only because
React Native links an iOS library only when it finds one. The package takes the iOS library from the same checkout, so install it as a link into
the repository (`npm install <path to this folder>`); a copy from the npm registry does not build. The app sets its deployment target to 17.0.

- `Objc/CylwebviewView.mm`: the Fabric view and the method tables of the native modules (no logic). `Objc/include/CYLRNHostViewProtocol.h`.
- `Swift/`: the view (`CYLWebBrowserViewController` without tab bar), the modules `CYLWebViewHttpDns`, `CYLLocalServer`, `CYLWebViewHostControl`,
  and `CYLWebViewHost` for the host app: `allowedOriginRules`, `enableAjaxHook`, `usesWebViewPool`, `onWebViewCreated`.
- Not on iOS: `CYLWebViewHost.usesPrerenderedPages` of Android. A page gets no camera or microphone unless `onWebViewCreated` allows it.
- Check: `scripts/react-native-ios-host.sh`.

**[CN]** 仅支持 Swift Package Manager（`npx react-native spm`），iOS 17，新架构。不支持 CocoaPods：`../Cylwebview.podspec` 仅因 React Native 找到
podspec 时才链接 iOS 库而存在。本包从同一份检出取 iOS 库，因此需以链接方式安装（`npm install <本目录路径>`）；npm 仓库中的副本无法构建。
App 的部署目标需设为 17.0。

- `Objc/CylwebviewView.mm`：Fabric 视图与原生模块的方法表（不含逻辑）。`Objc/include/CYLRNHostViewProtocol.h`。
- `Swift/`：视图（不带 TabBar 的 `CYLWebBrowserViewController`）、模块 `CYLWebViewHttpDns`、`CYLLocalServer`、`CYLWebViewHostControl`，
  以及供宿主 App 使用的 `CYLWebViewHost`：`allowedOriginRules`、`enableAjaxHook`、`usesWebViewPool`、`onWebViewCreated`。
- iOS 没有 Android 的 `CYLWebViewHost.usesPrerenderedPages`。除非 `onWebViewCreated` 允许，页面无法使用摄像头与麦克风。
- 验证脚本：`scripts/react-native-ios-host.sh`。
