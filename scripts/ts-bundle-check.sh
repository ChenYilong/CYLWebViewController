#!/bin/bash
# Usage: scripts/ts-bundle-check.sh
#
# [EN] Rebuilds both bundles of the JavaScript side from TS/src (`npm run buildold`: src/indexold.ts → CYLJSBridgeAJAXHook.js,
#      the .ajaxHook mode; `npm run build`: src/index.ts → CYLJSBridgeAJAXProtocolHook.js, then copies both files into
#      Sources/CYLWebViewController/Resources/) and fails when the result differs from what is committed, so a change of
#      TS/src without a rebuild, or a hand edit of a built file, cannot pass (AGENTS.md, tag code). TS/ has no lock file,
#      so tslib may differ from the one the committed files were built with; tslib 2.9 ships CRLF line endings, so the
#      comparison ignores a CR at the end of a line. Every other difference fails.
# [CN] 由 TS/src 重新构建两个 JavaScript 包（`npm run buildold`：src/indexold.ts → CYLJSBridgeAJAXHook.js，即 .ajaxHook 模式；
#      `npm run build`：src/index.ts → CYLJSBridgeAJAXProtocolHook.js，并把两个文件拷贝到 Sources/CYLWebViewController/Resources/），结果与已提交内容不同时失败：只改 TS/src 不重新构建、或手改构建产物都无法通过
#      （AGENTS.md，code 标签）。TS/ 没有锁文件，tslib 版本可能与构建已提交文件时不同；tslib 2.9 使用 CRLF 换行，因此比较时忽略行尾的
#      CR。其他任何差异都会失败。
set -euo pipefail
cd "$(dirname "$0")/.."
(cd TS && npm install --no-audit --no-fund --ignore-scripts && npm run buildold && npm run build)
if git diff --ignore-cr-at-eol --exit-code --stat -- TS/dist Sources/CYLWebViewController/Resources; then
    echo "ts-bundle-check: the committed bundles are what TS/src builds"
else
    echo "ts-bundle-check: the committed bundles differ from what TS/src builds: run npm run buildold && npm run build in TS/ and commit" >&2
    git diff --ignore-cr-at-eol -- TS/dist Sources/CYLWebViewController/Resources | head -100 >&2
    exit 1
fi
