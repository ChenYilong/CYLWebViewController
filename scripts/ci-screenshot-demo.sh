#!/bin/bash
# Usage: scripts/ci-screenshot-demo.sh      after scripts/ci-build-example.sh CYLWebViewControllerDemo
#
# [EN] Installs the built demo on an iPhone simulator of the newest iOS runtime and saves build/screenshots/home.png
#      (the home screen) and browser.png (the browser screen on https://example.com). SCREENSHOT_DELAY (seconds,
#      default 8) waits for the first frame.
# [CN] 把构建好的 Demo 安装到最新 iOS 运行时的 iPhone 模拟器上，保存 build/screenshots/home.png（首页）与
#      browser.png（打开 https://example.com 的浏览器页面）。SCREENSHOT_DELAY（秒，默认 8）等待首帧。
set -euo pipefail
cd "$(dirname "$0")/.."
SHOTS="$PWD/build/screenshots"
mkdir -p "$SHOTS"

APP=$(find build/DerivedData/CYLWebViewControllerDemo/Build/Products -maxdepth 2 -name "*.app" | head -1)
[[ -n "$APP" ]] || { echo "error: no built .app; run scripts/ci-build-example.sh first" >&2; exit 1; }
BUNDLE_ID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP/Info.plist")

UDID=$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
devices = json.load(sys.stdin)["devices"]
def version(runtime):
    match = re.search(r"iOS-(\d+)-(\d+)", runtime)
    return (int(match.group(1)), int(match.group(2))) if match else (0, 0)
for runtime in sorted(devices, key=version, reverse=True):
    if version(runtime) < (17, 0):
        continue
    for device in devices[runtime]:
        if device["name"].startswith("iPhone"):
            print(device["udid"]); sys.exit(0)
sys.exit(1)') || { echo "error: no iPhone simulator with iOS 17 or later" >&2; xcrun simctl list devices available >&2; exit 1; }

xcrun simctl bootstatus "$UDID" -b
xcrun simctl install "$UDID" "$APP"

# [EN] shot <name> [launch arguments]. [CN] shot <名称> [启动参数]。
shot() {
  local name=$1
  shift
  xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE_ID" "$@"
  sleep "${SCREENSHOT_DELAY:-8}"
  xcrun simctl io "$UDID" screenshot "$SHOTS/$name.png"
  [[ -s "$SHOTS/$name.png" ]] || { echo "error: empty screenshot $name.png" >&2; exit 1; }
}

shot home
shot browser -CYLDemoOpenBrowser https://example.com
