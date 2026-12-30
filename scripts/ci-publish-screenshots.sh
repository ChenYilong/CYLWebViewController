#!/bin/bash
# Usage: scripts/ci-publish-screenshots.sh <folder with .png files>
#
# [EN] Adapted from CYLTableViewPlaceHolder's scripts/ci-publish-screenshots.sh: commits the screenshots to the
#      `ci-screenshots` branch under pr-<N>/ (replacing that folder's previous ones), then shows them in the job summary
#      and in one pull request comment that is updated in place. When the token cannot push (a pull request from a fork),
#      the summary only names the artifact.
#      Needs GH_TOKEN, GITHUB_REPOSITORY, GITHUB_RUN_ID, GITHUB_SERVER_URL, GITHUB_STEP_SUMMARY, PR_NUMBER; HEAD_SHA.
# [CN] 改编自 CYLTableViewPlaceHolder 的同名脚本：把截图提交到 `ci-screenshots` 分支的 pr-<N>/ 目录（替换该目录原有截图），
#      再显示在任务摘要和一条原地更新的 PR 评论中。令牌无法推送时（来自 fork 的 PR），摘要只给出 artifact 名称。
set -euo pipefail
SOURCE=$(cd "${1:?usage: scripts/ci-publish-screenshots.sh <folder>}" && pwd)
BRANCH=ci-screenshots
MARKER="<!-- cyl-example-screenshots -->"
RUN_URL="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
FOLDER="pr-${PR_NUMBER:?}"

mapfile -t SHOT_PATHS < <(find "$SOURCE" -maxdepth 1 -name "*.png" -size +0 | sort)
[[ ${#SHOT_PATHS[@]} -gt 0 ]] || { echo "error: no screenshot in $SOURCE" >&2; exit 1; }

# [EN] Prints the commit that holds the screenshots; nothing else may reach stdout, which becomes part of the image URLs.
# [CN] 输出保存截图的提交；其他内容不得写到 stdout，因为它会成为图片地址的一部分。
publish() {
  local work attempt
  work=$(mktemp -d)
  git -C "$work" init -q
  git -C "$work" config user.name "github-actions[bot]"
  git -C "$work" config user.email "41898282+github-actions[bot]@users.noreply.github.com"
  git -C "$work" remote add origin "https://x-access-token:$GH_TOKEN@github.com/$GITHUB_REPOSITORY.git"
  for attempt in 1 2 3 4; do
    if git -C "$work" fetch -q --depth 1 origin "$BRANCH" 2>/dev/null; then
      git -C "$work" checkout -q -f -B "$BRANCH" FETCH_HEAD
    else
      git -C "$work" checkout -q --orphan "$BRANCH"
      printf '# CI screenshots\n\nWritten by scripts/ci-publish-screenshots.sh; one folder per pull request.\n' > "$work/README.md"
    fi
    rm -rf "${work:?}/$FOLDER"
    mkdir -p "$work/$FOLDER"
    cp "${SHOT_PATHS[@]}" "$work/$FOLDER/"
    git -C "$work" add -A
    # Unchanged screenshots leave nothing to commit: the branch head already has them.
    git -C "$work" diff --cached --quiet || git -C "$work" commit -q -m "Screenshots of $FOLDER from run $GITHUB_RUN_ID" >&2
    if git -C "$work" push -q origin "$BRANCH" >&2; then
      git -C "$work" rev-parse HEAD
      return 0
    fi
    echo "Push attempt $attempt was rejected; retrying on the new branch head" >&2
    sleep $((attempt * 2))
  done
  return 1
}

SHA=$(publish) || { echo "warning: could not push to $BRANCH (read-only token?); see the artifact" >&2; SHA=""; }

BODY="$MARKER"$'\n'"### Demo screenshots"$'\n\n'
if [[ -z "$SHA" ]]; then
  BODY+="Download the \`demo-screenshots\` artifact from [this run]($RUN_URL)."$'\n'
else
  header="|" rule="|" row="|"
  for path in "${SHOT_PATHS[@]}"; do
    shot=$(basename "$path")
    header+=" ${shot%.png} |"
    rule+=":---:|"
    row+=" <img src=\"https://raw.githubusercontent.com/$GITHUB_REPOSITORY/$SHA/$FOLDER/$shot\" width=\"240\" alt=\"${shot%.png}\"> |"
  done
  head_sha=${HEAD_SHA:-unknown}
  BODY+="$header"$'\n'"$rule"$'\n'"$row"$'\n\n'"From [run $GITHUB_RUN_ID]($RUN_URL), commit ${head_sha:0:7}. Full size: the \`demo-screenshots\` artifact."$'\n'
fi
printf '%s' "$BODY" >> "$GITHUB_STEP_SUMMARY"

# [EN] One comment per pull request, updated in place; only the bot's own comment is updated.
# [CN] 每个 PR 一条评论，原地更新；只更新机器人自己的评论。
if [[ -n "$SHA" ]]; then
  existing=$(gh api "repos/$GITHUB_REPOSITORY/issues/$PR_NUMBER/comments" --paginate \
    --jq ".[] | select(.user.login == \"github-actions[bot]\" and (.body | startswith(\"$MARKER\"))) | .id" | head -1) || existing=""
  if [[ -n "$existing" ]]; then
    gh api -X PATCH "repos/$GITHUB_REPOSITORY/issues/comments/$existing" -f body="$BODY" >/dev/null
  else
    gh api "repos/$GITHUB_REPOSITORY/issues/$PR_NUMBER/comments" -f body="$BODY" >/dev/null
  fi
fi
