#!/bin/bash
# Usage: scripts/ci-publish-screenshots.sh <folder with .png files>
#
# [EN] Adapted from CYLTableViewPlaceHolder's scripts/ci-publish-screenshots.sh: commits the screenshots to the
#      `ci-screenshots` branch of ChenYilong/ChenYilong under CYLWebViewController/pr-<N>/ios/ (replacing that folder's previous ones, never
#      force pushing), then shows them in the job summary and in one pull request comment that is updated in place.
#      A missing secret or a rejected push fails the job.
#      Needs SCREENSHOT_TOKEN (write access to ChenYilong/ChenYilong), GH_TOKEN (the comment), GITHUB_REPOSITORY,
#      GITHUB_RUN_ID, GITHUB_SERVER_URL, GITHUB_STEP_SUMMARY, PR_NUMBER; HEAD_SHA.
# [CN] 改编自 CYLTableViewPlaceHolder 的同名脚本：把截图提交到 ChenYilong/ChenYilong 的 `ci-screenshots` 分支的 CYLWebViewController/pr-<N>/ios/
#      目录（替换该目录原有截图，从不强制推送），再显示在任务摘要和一条原地更新的 PR 评论中。缺少密钥或推送被拒时任务失败。
set -euo pipefail
SOURCE=$(cd "${1:?usage: scripts/ci-publish-screenshots.sh <folder>}" && pwd)
IMAGE_REPO=ChenYilong/ChenYilong
BRANCH=ci-screenshots
[[ -n "${SCREENSHOT_TOKEN:-}" ]] || { echo "::error::The secret SWIFT_MIRROR_TOKEN is empty or missing in $GITHUB_REPOSITORY; nothing pushed." >&2; exit 1; }
MARKER="<!-- cyl-example-screenshots -->"
RUN_URL="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
FOLDER="CYLWebViewController/pr-${PR_NUMBER:?}/ios"

mapfile -t SHOT_PATHS < <(find "$SOURCE" -maxdepth 1 -name "*.png" -size +0 | sort)
[[ ${#SHOT_PATHS[@]} -gt 0 ]] || { echo "error: no screenshot in $SOURCE" >&2; exit 1; }

# [EN] Leaves the commit that holds the screenshots at HEAD of $work. Its output is never captured: the commit is read
#      afterwards with `git rev-parse`, so no other text can reach the image URLs. It is called with `||`, which turns
#      `set -e` off inside it, so every step returns on failure itself.
# [CN] 结束时 $work 的 HEAD 即保存截图的提交。不捕获本函数的输出：之后用 `git rev-parse` 读取提交，其他文字不会进入图片地址。
#      调用处带 `||`，函数内 `set -e` 失效，因此每一步失败时自行返回。
work=$(mktemp -d)
publish() {
  local attempt
  git -C "$work" init -q || return 1
  git -C "$work" config user.name "github-actions[bot]" || return 1
  git -C "$work" config user.email "41898282+github-actions[bot]@users.noreply.github.com" || return 1
  git -C "$work" remote add origin "https://x-access-token:$SCREENSHOT_TOKEN@github.com/$IMAGE_REPO.git" || return 1
  for attempt in 1 2 3 4; do
    # The branch is shared with other projects and already exists: a failed fetch never starts a new history.
    if ! git -C "$work" fetch -q --depth 1 origin "$BRANCH"; then
      echo "Fetch attempt $attempt failed" >&2
      sleep $((attempt * 2))
      continue
    fi
    git -C "$work" checkout -q -f -B "$BRANCH" FETCH_HEAD || return 1
    rm -rf "${work:?}/$FOLDER" || return 1
    mkdir -p "$work/$FOLDER" || return 1
    cp "${SHOT_PATHS[@]}" "$work/$FOLDER/" || return 1
    git -C "$work" add -A || return 1
    # Unchanged screenshots leave nothing to commit: the branch head already has them.
    git -C "$work" diff --cached --quiet || git -C "$work" commit -q -m "Screenshots of $FOLDER from run $GITHUB_RUN_ID of $GITHUB_REPOSITORY" || return 1
    if git -C "$work" push -q origin "$BRANCH"; then
      return 0
    fi
    echo "Push attempt $attempt was rejected; retrying on the new branch head" >&2
    sleep $((attempt * 2))
  done
  return 1
}

publish || { echo "::error::Could not push to $BRANCH of $IMAGE_REPO (token access, branch protection, or a git step above)." >&2; exit 1; }
SHA=$(git -C "$work" rev-parse HEAD)
[[ "$SHA" =~ ^[0-9a-f]{40}$ ]] || { echo "error: not a commit: $SHA" >&2; exit 1; }

BODY="$MARKER"$'\n'"### Demo screenshots"$'\n\n'
# [EN] No comment with a broken image: every file must be in the commit. [CN] 不发带坏图的评论：每个文件都必须在提交中。
for path in "${SHOT_PATHS[@]}"; do
  git -C "$work" cat-file -e "$SHA:$FOLDER/$(basename "$path")" || { echo "::error::$(basename "$path") is not in commit $SHA" >&2; exit 1; }
done
header="|" rule="|" row="|"
for path in "${SHOT_PATHS[@]}"; do
  shot=$(basename "$path")
  header+=" ${shot%.png} |"
  rule+=":---:|"
  row+=" <img src=\"https://raw.githubusercontent.com/$IMAGE_REPO/$SHA/$FOLDER/$shot\" width=\"240\" alt=\"${shot%.png}\"> |"
done
head_sha=${HEAD_SHA:-unknown}
BODY+="$header"$'\n'"$rule"$'\n'"$row"$'\n\n'"From [run $GITHUB_RUN_ID]($RUN_URL), commit ${head_sha:0:7}. Full size: the \`demo-screenshots\` artifact."$'\n'
printf '%s' "$BODY" >> "$GITHUB_STEP_SUMMARY"

# [EN] One comment per pull request, updated in place; only the bot's own comment is updated.
# [CN] 每个 PR 一条评论，原地更新；只更新机器人自己的评论。
existing=$(gh api "repos/$GITHUB_REPOSITORY/issues/$PR_NUMBER/comments" --paginate \
  --jq ".[] | select(.user.login == \"github-actions[bot]\" and (.body | startswith(\"$MARKER\"))) | .id" | head -1) || existing=""
if [[ -n "$existing" ]]; then
  gh api -X PATCH "repos/$GITHUB_REPOSITORY/issues/comments/$existing" -f body="$BODY" >/dev/null
else
  gh api "repos/$GITHUB_REPOSITORY/issues/$PR_NUMBER/comments" -f body="$BODY" >/dev/null
fi
