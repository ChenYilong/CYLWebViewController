#!/bin/sh
# Usage: scripts/unit-tests.sh [simulator name]     e.g. scripts/unit-tests.sh "iPhone 17"
#
# [EN] Runs the package tests (Tests/CYLWebViewControllerTests: EndToEnd, Issue) of the CYLWebViewController-Package scheme (the one that has the test action) on an
#      iOS simulator, on a Mac with Xcode (docs/instructions/testing.md: the tests need WebKit, so `swift test` does not
#      run them). Without a name, the first available iPhone of the newest runtime. A new, empty derived data folder for
#      every run (AGENTS.md, tag macos). Exits with xcodebuild's status; the log is build/unit-tests.log.
#      Adapted from CYLTabBarController's scripts/unit-tests.sh (2026-12-12).
# [CN] 在 iOS 模拟器上运行 CYLWebViewController scheme 的包测试（Tests/CYLWebViewControllerTests：EndToEnd、Issue），需要装有 Xcode
#      的 Mac（docs/instructions/testing.md：测试依赖 WebKit，`swift test` 无法运行）。不传名字时使用最新运行时中第一个可用的 iPhone。
#      每次运行使用新的空 derived data 文件夹（AGENTS.md，macos 标签）。退出码为 xcodebuild 的结果；日志为 build/unit-tests.log。
#      改编自 CYLTabBarController 的 scripts/unit-tests.sh（2026-12-12）。
set -eu
cd "$(dirname "$0")/.."
DEVICE_NAME="${1:-}"
mkdir -p build

DEVICE_ID=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
name = sys.argv[1]
devices = json.load(sys.stdin)["devices"]
for runtime in sorted(devices, reverse=True):
    if "iOS" not in runtime:
        continue
    for device in devices[runtime]:
        if (name and device["name"] == name) or (not name and device["name"].startswith("iPhone")):
            print(device["udid"]); sys.exit(0)
sys.exit(1)' "$DEVICE_NAME") || { echo "No iPhone simulator${DEVICE_NAME:+ named $DEVICE_NAME}"; xcrun simctl list devices available; exit 1; }
echo "Simulator: $DEVICE_ID"
# [EN] Boot the simulator and wait until it has finished booting: xcodebuild would boot it on its own, and the tests
#      would then start while the system is still starting its services. [CN] 先启动模拟器并等待启动完成：否则由 xcodebuild
#      启动，测试会在系统服务仍在启动时开始。
xcrun simctl boot "$DEVICE_ID" 2>/dev/null || true
xcrun simctl bootstatus "$DEVICE_ID" > /dev/null
xcodebuild -version

DERIVED_DATA=$(mktemp -d "${TMPDIR:-/tmp}/cyl-unit-tests.XXXXXX")
trap 'rm -rf "$DERIVED_DATA"' EXIT

set +e
xcodebuild test \
  -scheme CYLWebViewController-Package \
  -destination "id=$DEVICE_ID" \
  -derivedDataPath "$DERIVED_DATA" \
  CODE_SIGNING_ALLOWED=NO > build/unit-tests.log 2>&1
STATUS=$?
set -e
# [EN] The result of every test case, then the failures with their reasons. [CN] 每个测试用例的结果，然后是失败原因。
grep -E "^Test Case .*(passed|failed)|error: -\[|Executed [0-9]+ tests|^CYLWebKitWarmUp" build/unit-tests.log || true
if [ "$STATUS" -ne 0 ]; then
  echo "xcodebuild test failed ($STATUS). Last lines:"
  tail -n 40 build/unit-tests.log
fi
exit "$STATUS"
