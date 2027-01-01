#!/bin/bash
# Usage: scripts/sync-spm-mirror.sh [<branch>]     e.g. scripts/sync-spm-mirror.sh master
#
# Copies Package.swift, Sources/, Tests/, LICENSE, the agent skills (published as .agents/skills/ and docs/skills/) and .claude-plugin/ (each when the commit has it) of a
#      PUSHED branch of this repository into the same-named branch of the source mirror ChenYilong/CYLWebViewController-Swift
#      (docs/instructions/learn-codebase/README.md, sections 9 and 10). A project that depends on the mirror clones the Swift package and the
#      agent skills, not the Android, Flutter, React Native, HarmonyOS and Mini Program sources. Never forces a push; the
#      branch must already be on origin, so the mirror never holds a commit the source does not. Everything in the mirror is
#      replaced by the archive (a file pushed by hand is deleted by the next sync), and its README.md is written from
#      scripts/spm-mirror-README.md. With CYL_SPM_MIRROR_TAG=<x.y.z> the mirror commit is also tagged. When the mirror already
#      has that tag, nothing is written: exit 0 if it was made from the same source commit (a rerun, also after the mirror's
#      branch has moved on), an error otherwise. A NEW tag on a commit that is not ahead of the source the branch was last
#      synced from only pushes the tag (on a commit of its own), never the branch.
#      Environment: CYL_SPM_MIRROR_URL (default: the real mirror; set it to a local bare repository for a dry run),
#      CYL_SPM_MIRROR_TOKEN (contents: write on the mirror only), CYL_SPM_MIRROR_TAG, CYL_SPM_SOURCE_SHA.
set -euo pipefail

BRANCH="${1:-$(git rev-parse --abbrev-ref HEAD)}"
MIRROR_URL="${CYL_SPM_MIRROR_URL:-https://github.com/ChenYilong/CYLWebViewController-Swift.git}"
TAG="${CYL_SPM_MIRROR_TAG:-}"
cd "$(dirname "$0")/.."
SRC="$PWD"
# HTTP/1.1 first (docs/instructions/git.md).
GIT=(git -c http.version=HTTP/1.1)
# Mirror commands: with CYL_SPM_MIRROR_TOKEN (a fine-grained token with contents: write on the mirror only, a release workflow would keep it as a secret) the token goes into an Authorization header, never into a URL or the log.
MGIT=("${GIT[@]}")
if [ -n "${CYL_SPM_MIRROR_TOKEN:-}" ]; then
    MGIT+=(-c "http.extraheader=Authorization: Basic $(printf 'x-access-token:%s' "$CYL_SPM_MIRROR_TOKEN" | base64 | tr -d '\n')")
fi

# CYL_SPM_SOURCE_SHA: sync exactly this commit (a release workflow would pass the tagged commit); otherwise the tip of the branch on origin.
if [ -n "${CYL_SPM_SOURCE_SHA:-}" ]; then
    SHA="$(git rev-parse --verify "$CYL_SPM_SOURCE_SHA^{commit}")"
    # FETCH_HEAD, not origin/<branch>: a clone with a narrow refspec does not update origin/<branch>.
    "${GIT[@]}" fetch -q origin "refs/heads/$BRANCH"
    git merge-base --is-ancestor "$SHA" FETCH_HEAD ||
        { echo "error: $SHA is not on origin/$BRANCH (push it first; a shallow clone needs full history, fetch-depth: 0)" >&2; exit 1; }
else
    "${GIT[@]}" fetch -q origin "refs/heads/$BRANCH"
    SHA="$(git rev-parse FETCH_HEAD)"
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/cyl-spm-mirror.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
mkdir "$WORK/archive" "$WORK/mirror"

# Look at the tag before writing the branch: syncing an already tagged, older commit would put the branch back.
if [ -n "$TAG" ]; then
    TAGS="$("${MGIT[@]}" ls-remote "$MIRROR_URL" "refs/tags/$TAG")" || { echo "error: cannot read the mirror's tags" >&2; exit 1; }
    if [ -n "$TAGS" ]; then
        "${MGIT[@]}" clone -q --depth 1 --branch "$TAG" "$MIRROR_URL" "$WORK/tagged" 2> /dev/null ||
            { echo "error: cannot read the mirror's tag $TAG" >&2; exit 1; }
        TAGGED="$(git -C "$WORK/tagged" log -1 --format=%s | sed -nE 's/^Sync from .*@([0-9a-f]{40}) .*/\1/p')"
        if [ "$TAGGED" = "$SHA" ]; then
            echo "Mirror tag $TAG was already made from $SHA; nothing written."
            exit 0
        fi
        echo "error: the mirror already has tag $TAG, made from '$TAGGED', not from $SHA" >&2
        exit 1
    fi
fi
# Package.swift is required; everything else only when the commit has it, so an old commit still syncs. Tests/ stays because the
# manifest declares test targets with those paths (SwiftPM rejects a manifest whose target folder is missing). The agent skills and
# the Claude Code plugin manifests travel with the package (docs/instructions/learn-codebase/README.md, sections 9 and 10).
git cat-file -e "$SHA:Package.swift" || { echo "error: $SHA has no Package.swift" >&2; exit 1; }
PATHS=(Package.swift)
for extra in Package.resolved Sources Tests LICENSE .agents/skills docs/skills docs/instructions/skills docs/instructions/integrator-skills .claude-plugin; do
    if git cat-file -e "$SHA:$extra" 2> /dev/null; then PATHS+=("$extra"); fi
done
git archive "$SHA" "${PATHS[@]}" | tar -x -C "$WORK/archive"
# [EN] The skills live under docs/instructions and the old paths are symlinks to them. The mirror keeps the old paths with real files:
#      its install commands name those paths, and plugin.json is rewritten to them below. A commit from before the move has no
#      docs/instructions/ skill folders.
# [CN] 技能文件位于 docs/instructions 下，旧路径是指向它们的符号链接。镜像仓库在旧路径放真实文件：其安装命令使用这些路径，下面会把
#      plugin.json 改写为这些路径。移动之前的提交没有 docs/instructions/ 下的技能目录。
for pair in docs/instructions/skills:.agents/skills docs/instructions/integrator-skills:docs/skills; do
    from="$WORK/archive/${pair%%:*}"
    to="$WORK/archive/${pair#*:}"
    [ -d "$from" ] || continue
    rm -rf "$to"
    mkdir -p "$(dirname "$to")"
    mv "$from" "$to"
done
rmdir "$WORK/archive/docs/instructions" 2> /dev/null || true
# [EN] plugin.json names the source path; in the mirror the skill is at docs/skills/. A temporary file: BSD and GNU sed -i differ.
# [CN] plugin.json 使用源仓库路径；镜像仓库中技能位于 docs/skills/。经临时文件改写：BSD 与 GNU 的 sed -i 不同。
PLUGIN="$WORK/archive/.claude-plugin/plugin.json"
if [ -f "$PLUGIN" ]; then
    sed 's|\./docs/instructions/integrator-skills/|./docs/skills/|g' "$PLUGIN" > "$WORK/plugin.json"
    cp "$WORK/plugin.json" "$PLUGIN"
fi

if "${MGIT[@]}" ls-remote --exit-code --heads "$MIRROR_URL" "$BRANCH" > /dev/null 2>&1; then
    "${MGIT[@]}" clone -q --depth 1 --branch "$BRANCH" "$MIRROR_URL" "$WORK/mirror"
else
    "${MGIT[@]}" clone -q "$MIRROR_URL" "$WORK/mirror" 2> /dev/null || git -C "$WORK/mirror" init -q
    git -C "$WORK/mirror" checkout -q -B "$BRANCH"
fi
# A new tag on a commit that is not ahead of what the branch was last synced from (an older commit, or one unknown here) must not
# move the branch back: the tag then goes on its own commit, built on the branch head, and only the tag is pushed.
OLDER=0
if [ -n "$TAG" ]; then
    # An empty mirror has no commit to read: the first sync, nothing to protect.
    RECORDED="$( (git -C "$WORK/mirror" log -1 --format=%s 2> /dev/null || true) | sed -nE 's/^Sync from .*@([0-9a-f]{40}) .*/\1/p')"
    if [ -z "$RECORDED" ]; then
        ! git -C "$WORK/mirror" rev-parse -q --verify HEAD > /dev/null ||
            echo "warning: the mirror branch $BRANCH records no source commit; syncing it as usual" >&2
    elif [ "$RECORDED" != "$SHA" ] && ! git -C "$SRC" merge-base --is-ancestor "$RECORDED" "$SHA" 2> /dev/null; then
        OLDER=1
        echo "Mirror branch $BRANCH was synced from $RECORDED, which is not behind $SHA: the branch stays, only the tag is pushed."
    fi
fi
# Replace everything but .git (no rsync needed).
find "$WORK/mirror" -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
cp -R "$WORK/archive/." "$WORK/mirror/"
sed -e "s|@SHA@|$SHA|g" -e "s|@BRANCH@|$BRANCH|g" "$SRC/scripts/spm-mirror-README.md" > "$WORK/mirror/README.md"
cd "$WORK/mirror"
git add -A
if [ "$OLDER" = 1 ]; then
    # Allowed to be empty: the tag must name a commit that records this source.
    git commit -q --allow-empty -m "Sync from ChenYilong/CYLWebViewController@$SHA ($BRANCH)"
    git remote get-url origin > /dev/null 2>&1 || git remote add origin "$MIRROR_URL"
elif git diff --cached --quiet; then
    echo "Mirror branch $BRANCH is already at $SHA."
else
    git commit -q -m "Sync from ChenYilong/CYLWebViewController@$SHA ($BRANCH)"
    git remote get-url origin > /dev/null 2>&1 || git remote add origin "$MIRROR_URL"
    "${MGIT[@]}" push -q origin "HEAD:refs/heads/$BRANCH"
    echo "Mirror branch $BRANCH is now at $(git rev-parse --short HEAD) (source $SHA)."
fi
if [ -n "$TAG" ]; then
    git tag "$TAG"
    "${MGIT[@]}" push -q origin "refs/tags/$TAG"
    echo "Mirror tag $TAG is at $(git rev-parse --short HEAD)."
fi