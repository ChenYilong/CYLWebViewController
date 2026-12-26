#!/bin/sh
# Usage: scripts/ios-scenarios-test.sh   (macOS, no simulator)
# [EN] Compiles the Foundation-only logic of the iOS Test panel with its test and runs it on the Mac.
# [CN] 把 iOS 测试面板只依赖 Foundation 的逻辑与其测试一起编译，在 Mac 上运行。
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
out=$(mktemp -d "${TMPDIR:-/tmp}/cyl-ios-scenarios.XXXXXX")
trap 'rm -rf "$out"' EXIT
swiftc "$root/CYLWebViewControllerDemo/CYLWebViewControllerDemo/CYLExampleScenarios.swift" "$root/CYLWebViewControllerDemo/CYLWebViewControllerDemo/CYLExampleShowcaseModel.swift" "$root/CYLWebViewControllerDemo/CYLWebViewControllerDemo/CYLExampleSentBy.swift" "$root/scripts/ios-scenarios-test/main.swift" -o "$out/test"
"$out/test" "$root/Example-Shared/catalog/cyl_webview_scenarios.json"
