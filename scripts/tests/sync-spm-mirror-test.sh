#!/bin/bash
# Usage: bash scripts/tests/sync-spm-mirror-test.sh
#
# [EN] Test cases of scripts/sync-spm-mirror.sh: only a commit that is on the pushed branch reaches the mirror. The source
#      origin and the mirror are local bare repositories in a new temporary folder; the real mirror is never contacted.
# [CN] scripts/sync-spm-mirror.sh 的测试用例：只有已推送分支上的提交能进入镜像仓库。源远端与镜像都是新临时目录中的本地裸仓库，
#      绝不访问真实镜像。
set -euo pipefail
SCRIPTS="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
export GIT_AUTHOR_NAME=ci GIT_AUTHOR_EMAIL=ci@example.invalid GIT_COMMITTER_NAME=ci GIT_COMMITTER_EMAIL=ci@example.invalid
unset CYL_SPM_MIRROR_TOKEN CYL_SPM_MIRROR_TAG CYL_SPM_SOURCE_SHA
export CYL_SPM_MIRROR_URL="$WORK/mirror.git"

git init -q --bare "$WORK/origin.git"
git init -q --bare "$WORK/mirror.git"
git init -q "$WORK/source"
cd "$WORK/source"
git checkout -q -b master
mkdir scripts
cp "$SCRIPTS/sync-spm-mirror.sh" "$SCRIPTS/spm-mirror-README.md" scripts/
echo '// package' > Package.swift
git add -A; git commit -qm pushed
git remote add origin "$WORK/origin.git"
git push -q origin master
PUSHED="$(git rev-parse HEAD)"
echo '// unpushed' >> Package.swift
git commit -qam unpushed
UNPUSHED="$(git rev-parse HEAD)"

FAILURES=0
check() {
    local name="$1"; shift
    if "$@"; then
        echo "ok - $name"
    else
        echo "not ok - $name"
        FAILURES=$((FAILURES + 1))
    fi
}
sync() { CYL_SPM_SOURCE_SHA="$1" CYL_SPM_MIRROR_TAG="$2" bash scripts/sync-spm-mirror.sh master > "$WORK/log" 2>&1; }

refused() { ! sync "$@"; }
mirror_refs() { git ls-remote "$WORK/mirror.git" "$@"; }
empty() { [ -z "$(mirror_refs)" ]; }
tagged() { [ -n "$(mirror_refs "refs/tags/$1")" ]; }

check "an unpushed commit is refused" refused "$UNPUSHED" 0.0.1
check "the mirror stays empty" empty
check "a pushed commit syncs" sync "$PUSHED" 0.0.2
check "the mirror is tagged" tagged 0.0.2
# [EN] A clone whose refspec does not update origin/master: the check must use what was just fetched.
# [CN] refspec 不更新 origin/master 的克隆：检查必须使用刚拉取到的内容。
git config remote.origin.fetch '+refs/heads/none:refs/remotes/origin/none'
git update-ref -d refs/remotes/origin/master
check "a pushed commit syncs in a clone with a narrow refspec" sync "$PUSHED" 0.0.3

if [ "$FAILURES" -ne 0 ]; then
    cat "$WORK/log"
    exit 1
fi
