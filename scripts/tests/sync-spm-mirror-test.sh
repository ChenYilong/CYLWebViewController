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
# [EN] Without a SHA the tip on origin is published, not a local ref that happens to be named origin/master.
# [CN] 未指定 SHA 时发布 origin 上的分支头，而不是恰好名为 origin/master 的本地引用。
git branch -q origin/master "$UNPUSHED"
sync_tip() { bash scripts/sync-spm-mirror.sh "$1" > "$WORK/log" 2>&1; }
published_pushed_only() { ! git -C "$WORK/mirror.git" show master:Package.swift | grep -q unpushed; }
check "the branch tip syncs next to a local ref named origin/master" sync_tip master
check "the local ref named origin/master is not published" published_pushed_only
git branch -q -D origin/master
git push -q origin "$PUSHED:refs/tags/a-tag"
tag_refused() { ! CYL_SPM_SOURCE_SHA="$PUSHED" sync_tip a-tag; }
check "a tag name is not accepted as the branch" tag_refused
# [EN] A clone whose refspec does not update origin/master: the check must use what was just fetched.
# [CN] refspec 不更新 origin/master 的克隆：检查必须使用刚拉取到的内容。
git config remote.origin.fetch '+refs/heads/none:refs/remotes/origin/none'
git update-ref -d refs/remotes/origin/master
check "a pushed commit syncs in a clone with a narrow refspec" sync "$PUSHED" 0.0.3

# [EN] The skills under docs/instructions, with symlinks at the old paths, reach the mirror as real files at the old paths.
# [CN] 位于 docs/instructions 下、旧路径为符号链接的技能文件，以真实文件出现在镜像仓库的旧路径。
mkdir -p docs/instructions/skills/own docs/instructions/integrator-skills/use .agents .claude-plugin
echo own > docs/instructions/skills/own/SKILL.md
echo use > docs/instructions/integrator-skills/use/SKILL.md
echo '{"skills": ["./docs/instructions/integrator-skills/use"]}' > .claude-plugin/plugin.json
ln -s ../docs/instructions/skills .agents/skills
ln -s instructions/integrator-skills docs/skills
git add -A; git commit -qm moved
git push -q origin master
MOVED="$(git rev-parse HEAD)"
mirror_files() { git -C "$WORK/mirror.git" ls-tree -r master; }
real_file() { local files; files=$(mirror_files) && grep -q "^100644 .*[[:space:]]$1\$" <<<"$files"; }
no_symlinks() { local files; files=$(mirror_files) && ! grep -q '^120000 ' <<<"$files"; }
no_instructions() { local files; files=$(mirror_files) && ! grep -q 'docs/instructions/' <<<"$files"; }
check "a commit with moved skills syncs" sync "$MOVED" 0.0.4
check "the maintainer skill is a real file at the old path" real_file .agents/skills/own/SKILL.md
check "the integrator skill is a real file at the old path" real_file docs/skills/use/SKILL.md
check "the mirror holds no symlink" no_symlinks
check "the mirror holds no docs/instructions" no_instructions
plugin_path() { git -C "$WORK/mirror.git" show master:.claude-plugin/plugin.json | grep -qF '"./docs/skills/use"'; }
check "the mirror's plugin.json names the mirror's skill path" plugin_path
# [EN] A commit from before the move still syncs. [CN] 移动之前的提交仍可同步。
rm .agents/skills docs/skills
mv docs/instructions/skills .agents/skills
mv docs/instructions/integrator-skills docs/skills
echo '{"skills": ["./docs/skills/use"]}' > .claude-plugin/plugin.json
git add -A; git commit -qm old-layout
git push -q origin master
check "a commit with the old layout syncs" sync "$(git rev-parse HEAD)" 0.0.5
check "the old layout keeps the maintainer skill" real_file .agents/skills/own/SKILL.md
check "the old layout keeps the integrator skill" real_file docs/skills/use/SKILL.md
check "the old layout keeps its plugin.json path" plugin_path

if [ "$FAILURES" -ne 0 ]; then
    cat "$WORK/log"
    exit 1
fi
