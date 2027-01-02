#!/bin/bash
# [EN] Builds the Flutter plugin for the iOS simulator in a throwaway app that uses only this plugin (the example cannot
#      resolve on iOS yet: docs/CrossPlatform.md). With a simulator UDID it also runs the plugin's integration test.
#      Usage: scripts/flutter-ios-host.sh [work folder] [simulator UDID]
# [CN] 在仅使用本插件的临时 App 中为 iOS 模拟器构建 Flutter 插件（示例目前无法在 iOS 上解析依赖）。给出模拟器 UDID 时
#      同时运行插件的集成测试。用法：scripts/flutter-ios-host.sh [工作目录] [模拟器 UDID]
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd -P)"
plugin="$root/CrossPlatform/cyl_web_view_controller"
work="${1:-$(mktemp -d)}"
udid="${2:-}"
app="$work/cyl_ios_host"
rm -rf "$app"
flutter create --quiet --platforms=ios --project-name cyl_ios_host "$app"
cd "$app"
flutter pub add "cyl_web_view_controller:{\"path\":\"$plugin\"}" 'dev:integration_test:{"sdk":"flutter"}'
mkdir -p integration_test
cp "$plugin/ios_host/plugin_test.dart" integration_test/
# [EN] The app registers a native module through the plugin's hook, so the hook is compiled from an app and tested.
# [CN] App 通过插件的钩子注册原生模块，使钩子在 App 侧得到编译与测试。
sed -i '' -e 's/^import UIKit$/import UIKit\
import CYLWebViewController\
import cyl_web_view_controller/' -e 's/^    return super.application(/    CYLHostHooks.install()\
    return super.application(/' ios/Runner/AppDelegate.swift
cat "$plugin/ios_host/AppHooks.swift" >> ios/Runner/AppDelegate.swift
/usr/libexec/PlistBuddy -c 'Add :NSMicrophoneUsageDescription string Test' ios/Runner/Info.plist
# [EN] The library needs iOS 17; the app template has a lower target. [CN] 库需要 iOS 17；App 模板的版本更低。
sed -i '' 's/IPHONEOS_DEPLOYMENT_TARGET = [0-9.]*;/IPHONEOS_DEPLOYMENT_TARGET = 17.0;/' ios/Runner.xcodeproj/project.pbxproj
/usr/libexec/PlistBuddy -c 'Add :NSAppTransportSecurity dict' -c 'Add :NSAppTransportSecurity:NSAllowsLocalNetworking bool true' -c 'Add :NSAppTransportSecurity:NSAllowsArbitraryLoadsInWebContent bool true' ios/Runner/Info.plist
flutter build ios --config-only --simulator --debug
flutter build ios --simulator --debug
if [ -n "$udid" ]; then
  # [EN] Without this the system asks the user, and the test would wait for a tap. [CN] 否则系统会询问用户，测试将等待点击。
  xcrun simctl privacy "$udid" grant microphone com.example.cylIosHost
  flutter test integration_test/plugin_test.dart -d "$udid"
fi
