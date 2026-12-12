#!/bin/bash
# Usage: scripts/ci-build-example.sh [demo folder]     default: CYLWebViewControllerDemo
#
# [EN] Builds a demo project for the iOS simulator without signing, with a new derived data folder, and appends a row to
#      build/summary.md (demo, scheme, result, warnings). The demo uses the local package (`..`); it has no shared
#      scheme, so the scheme is the one xcodebuild creates for its app target, found with `xcodebuild -list -json`.
#      Simplified from CYLTabBarController's scripts/ci-build-example.sh (2026-12-12): no workspaces, no resources to fetch.
# [CN] 为 iOS 模拟器构建 Demo 工程（不签名，新的 derived data 文件夹），并在 build/summary.md 追加一行（Demo、scheme、结果、警告数）。
#      Demo 使用本地包（`..`）；它没有共享 scheme，因此使用 xcodebuild 为其 App target 自动生成的 scheme，由 `xcodebuild -list -json` 找到。
#      由 CYLTabBarController 的 scripts/ci-build-example.sh 简化而来（2026-12-12）：没有 workspace，也不需要下载资源。
set -euo pipefail
DEMO_DIR="${1:-CYLWebViewControllerDemo}"
cd "$(dirname "$0")/.."
ROOT="$PWD"
mkdir -p "$ROOT/build"
cd "$DEMO_DIR"

shopt -s nullglob
PROJECTS=(./*.xcodeproj)
shopt -u nullglob
if [[ ${#PROJECTS[@]} -eq 0 ]]; then
    echo "error: no .xcodeproj in $DEMO_DIR" >&2
    exit 1
fi
PROJECT="${PROJECTS[0]}"

LIST_JSON=$(xcodebuild -list -json -project "$PROJECT")
SCHEME=$(printf '%s' "$LIST_JSON" | python3 -c '
import json, sys
info = json.load(sys.stdin).get("project", {})
schemes = info.get("schemes") or info.get("targets") or []
want = sys.argv[1]
print(want if want in schemes else (schemes[0] if schemes else ""))
' "$(basename "$DEMO_DIR")")
if [[ -z "$SCHEME" ]]; then
    echo "error: no scheme found in $DEMO_DIR/$PROJECT" >&2
    printf '%s\n' "$LIST_JSON" >&2
    exit 1
fi

echo "Building $DEMO_DIR/$PROJECT, scheme $SCHEME"
set +e
xcodebuild build \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath "$ROOT/build/DerivedData/$DEMO_DIR" \
    CODE_SIGNING_ALLOWED=NO \
    COMPILER_INDEX_STORE_ENABLE=NO 2>&1 | tee "$ROOT/build/$DEMO_DIR.log"
STATUS=${PIPESTATUS[0]}
set -e

WARNINGS=$(grep -c ': warning: ' "$ROOT/build/$DEMO_DIR.log" || true)
echo "| $DEMO_DIR | \`$SCHEME\` | $([[ "$STATUS" -eq 0 ]] && echo ✅ || echo ❌) | $WARNINGS |" >> "$ROOT/build/summary.md"
exit "$STATUS"
