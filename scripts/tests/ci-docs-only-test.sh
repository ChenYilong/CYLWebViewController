#!/bin/bash
# Usage: bash scripts/tests/ci-docs-only-test.sh
#
# [EN] Test cases of scripts/ci-docs-only.sh, the rule that lets a documents-only push skip the macOS jobs. Each case
#      makes commits in a new temporary repository and checks the printed answer. Runs on any machine with git and bash
#      (CI: the shellcheck job of ios.yml).
# [CN] scripts/ci-docs-only.sh 的测试用例：该规则让只改文档的推送跳过 macOS 任务。每个用例在新的临时仓库中提交并检查输出。
#      任何装有 git 与 bash 的机器都可运行（CI：ios.yml 的 shellcheck 任务）。
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/ci-docs-only.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cd "$WORK"
git init -q
git config user.email ci@example.invalid
git config user.name ci
mkdir -p docs Sources
echo a > README.md; echo a > Sources/A.swift
git add -A; git commit -qm base
BASE="$(git rev-parse HEAD)"

FAILURES=0
expect() {
    local name="$1" wanted="$2" got
    got="$(bash "$SCRIPT" "$3" "${4:-HEAD}")"
    if [[ "$got" = "docs_only=$wanted" ]]; then
        echo "ok - $name"
    else
        echo "not ok - $name: wanted docs_only=$wanted, got $got"
        FAILURES=$((FAILURES + 1))
    fi
}

expect "no change at all runs CI" false "$BASE"
echo b > README.md; echo b > docs/Guide.md; echo b > LICENSE
git add -A; git commit -qm docs
expect "Markdown, docs/ and LICENSE only" true "$BASE"
DOCS="$(git rev-parse HEAD)"
echo b > Sources/A.swift; git add -A; git commit -qm code
expect "a source change runs CI" false "$DOCS"
expect "documents then code runs CI" false "$BASE"
git mv Sources/A.swift docs/A.md; git commit -qm move
expect "moving code into docs/ counts as code" false "$(git rev-parse HEAD~1)"
mkdir -p .github/workflows; echo b > .github/workflows/ci.yml; git add -A; git commit -qm ci
expect "a workflow change runs CI" false "$(git rev-parse HEAD~1)"
expect "an empty reference runs CI" false ""
expect "an all-zero reference runs CI" false "0000000000000000000000000000000000000000"
expect "an unknown reference runs CI" false "1111111111111111111111111111111111111111"

if [[ "$FAILURES" -gt 0 ]]; then
    echo "$FAILURES case(s) failed"
    exit 1
fi
echo "ci-docs-only: all cases pass"
