#!/bin/bash
# [EN] Builds the React Native plugin for the iOS simulator in a throwaway app that uses only this plugin, with Swift
#      Package Manager (no CocoaPods). With a simulator UDID it also runs the app and checks what it reports.
#      Usage: scripts/react-native-ios-host.sh [work folder] [simulator UDID]
# [CN] 在仅使用本插件的临时 App 中以 Swift Package Manager（不用 CocoaPods）为 iOS 模拟器构建 React Native 插件。给出模拟器
#      UDID 时同时运行 App 并检查其上报结果。用法：scripts/react-native-ios-host.sh [工作目录] [模拟器 UDID]
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd -P)"
plugin="$root/CrossPlatform/react-native-cylwebview"
work="${1:-$(mktemp -d)}"
udid="${2:-}"
mkdir -p "$work"
work="$(cd "$work" && pwd -P)"
app="$work/CylHost"
rm -rf "$app"
cd "$work"
npx --yes @react-native-community/cli@20.2.0 init CylHost --version 0.88.0 --skip-git-init --install-pods false
cd "$app"
# [EN] A link, not a copy: the Swift package takes the core from the repository. No scripts: the plugin's `prepare`
#      builds `lib/` with its development tools, and Metro reads the sources instead.
# [CN] 用链接而非复制：Swift 包从仓库中取库核心。不运行脚本：插件的 `prepare` 用其开发工具构建 `lib/`，而 Metro 直接读取源码。
npm install --ignore-scripts "$plugin"

# [EN] Metro: follow the link, and read the plugin's TypeScript sources. [CN] Metro：跟随链接，并读取插件的 TypeScript 源码。
cat > metro.config.js <<JS
const path = require('node:path');
const { getDefaultConfig, mergeConfig } = require('@react-native/metro-config');
module.exports = mergeConfig(getDefaultConfig(__dirname), {
  watchFolders: ['$plugin'],
  resolver: {
    nodeModulesPaths: [path.join(__dirname, 'node_modules')],
    unstable_conditionNames: ['react-native-cylwebview-source', 'require', 'react-native'],
  },
});
JS

server_log="$work/server.log"
server_pid=""
trap '[ -z "$server_pid" ] || kill "$server_pid" 2>/dev/null || true' EXIT
port=8099
if [ -n "$udid" ]; then
  node "$plugin/ios_host/server.js" > "$server_log" &
  server_pid=$!
  for _ in $(seq 50); do grep -q '^port ' "$server_log" && break; sleep 0.2; done
  port="$(sed -n 's/^port //p' "$server_log")"
fi
sed "s/__PORT__/$port/" "$plugin/ios_host/App.tsx" > App.tsx

# [EN] The app registers a native module through the plugin's hook, so the hook is compiled from an app and tested.
# [CN] App 通过插件的钩子注册原生模块，使钩子在 App 侧得到编译与测试。
delegate=ios/CylHost/AppDelegate.swift
sed -i '' -e 's/^import UIKit$/import CYLWebViewController\
import CYLWebViewReactNative\
import UIKit/' -e 's/^    true$/    CYLHostHooks.install()\
    return true/' "$delegate"
grep -q 'CYLHostHooks.install' "$delegate" || { echo "the AppDelegate template changed" >&2; exit 1; }
cat "$plugin/ios_host/AppHooks.swift" >> "$delegate"
/usr/libexec/PlistBuddy -c 'Add :NSMicrophoneUsageDescription string Test' ios/CylHost/Info.plist
/usr/libexec/PlistBuddy -c 'Add :NSAppTransportSecurity:NSAllowsArbitraryLoadsInWebContent bool true' ios/CylHost/Info.plist
# [EN] The library needs iOS 17; the app template has a lower target. [CN] 库需要 iOS 17；App 模板的版本更低。
sed -i '' 's/IPHONEOS_DEPLOYMENT_TARGET = [0-9.]*;/IPHONEOS_DEPLOYMENT_TARGET = 17.0;/' ios/CylHost.xcodeproj/project.pbxproj

# [EN] The template's project is set up for CocoaPods; `--deintegrate` converts it. [CN] 模板工程为 CocoaPods 配置；`--deintegrate` 将其转换。
npx react-native spm add --deintegrate
xcodebuild build -project ios/CylHost.xcodeproj -scheme CylHost -configuration Release \
  -destination "generic/platform=iOS Simulator" -derivedDataPath "$work/dd" CODE_SIGNING_ALLOWED=NO -quiet
echo "BUILD SUCCEEDED"
if [ -n "$udid" ]; then
  built="$work/dd/Build/Products/Release-iphonesimulator/CylHost.app"
  bundle="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$built/Info.plist")"
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl uninstall "$udid" "$bundle" 2>/dev/null || true
  xcrun simctl install "$udid" "$built"
  # [EN] Without this the system asks the user, and the test would wait for a tap. [CN] 否则系统会询问用户，测试将等待点击。
  xcrun simctl privacy "$udid" grant microphone "$bundle"
  xcrun simctl launch "$udid" "$bundle"
  status=0
  wait "$server_pid" || status=$?
  server_pid=""
  cat "$server_log"
  xcrun simctl terminate "$udid" "$bundle" 2>/dev/null || true
  exit "$status"
fi
