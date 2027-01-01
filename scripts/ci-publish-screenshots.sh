#!/bin/bash
# Usage: scripts/ci-publish-screenshots.sh push <folder with .png files>
#        scripts/ci-publish-screenshots.sh comment <folder with .png files> <image repository commit>
#   (in GitHub Actions: job "Screenshot comment" of .github/workflows/pr-screenshots.yml, after job "Demo screenshots")
#   push:    env SCREENSHOT_TOKEN (the SWIFT_MIRROR_TOKEN secret), PR_NUMBER, HEAD_SHA. Writes sha=<image repository commit> to GITHUB_OUTPUT.
#   comment: env GH_TOKEN, GITHUB_REPOSITORY, GITHUB_RUN_ID, GITHUB_SERVER_URL, PR_NUMBER, HEAD_SHA.
#   IMAGE_REPO_URL: tests only (scripts/tests/ci-publish-screenshots-test.sh).
#
# [EN] Shows a pull request's demo screenshots inline, with the design of CollectionViewClassifyMenu's
#      scripts/ci-screenshot-comment.sh. The images live in the image repository https://github.com/ChenYilong/ChenYilong,
#      branch master, never in this repository: CYLWebViewController/docs/assets/ci-pr-<number>-<name>.png, one file per
#      screenshot and pull request, overwritten by each run. One comment per pull request is created or updated. Only `push`
#      sees SCREENSHOT_TOKEN: git gets it through a credential helper, never through a URL, an argument, a file or the log.
#      Never force pushes.
# [CN] 在 PR 中内嵌显示 Demo 截图，设计与 CollectionViewClassifyMenu 的 scripts/ci-screenshot-comment.sh 相同。图片放在图片仓库
#      https://github.com/ChenYilong/ChenYilong 的 master 分支，从不放入本仓库：CYLWebViewController/docs/assets/ci-pr-<编号>-<名称>.png，
#      每个 PR 的每张截图一个文件，每次运行覆盖。每个 PR 只创建或更新一条评论。只有 `push` 能看到 SCREENSHOT_TOKEN：git 经由
#      credential helper 获得它，从不写入 URL、参数、文件或日志。从不强制推送。
set -euo pipefail
IMAGE_REPO_URL=${IMAGE_REPO_URL:-https://github.com/ChenYilong/ChenYilong.git}
ASSETS=CYLWebViewController/docs/assets
RAW=https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/$ASSETS
MARKER='<!-- cyl-example-screenshots -->'
PUSH_RETRY_SECONDS=${PUSH_RETRY_SECONDS:-10}
CLONE=
trap 'if [[ -n "$CLONE" ]]; then rm -rf "$CLONE"; fi' EXIT

# [EN] Sets SHOT_PATHS to the non-empty PNG files of a folder, sorted. [CN] 把 SHOT_PATHS 设为目录中非空 PNG 文件的排序结果。
list_shots() {
  SHOT_PATHS=()
  while IFS= read -r path; do
    SHOT_PATHS+=("$path")
  done < <(find "$1" -type f -name '*.png' -size +0 | LC_ALL=C sort)
  [[ ${#SHOT_PATHS[@]} -gt 0 ]] || { echo "::error::No screenshot under $1" >&2; exit 1; }
}

# [EN] Reports a failed step as an error line on the run page, then stops the job. [CN] 把失败的步骤报告为运行页面上的错误行，然后停止任务。
fail_step() {
  echo "::error::$*" >&2
  exit 1
}

# [EN] Commits the screenshots to master of the image repository, overwriting this pull request's files of the same name,
#      and writes that commit to GITHUB_OUTPUT. Names that a later run no longer makes stay, as in cvcm.
#      push is called without `||`, so set -e stays on inside it: each known step reports its own failure with fail_step.
# [CN] 把截图提交到图片仓库的 master（覆盖本 PR 同名文件），并把该提交写入 GITHUB_OUTPUT。后续运行不再生成的文件名保留，与 cvcm 相同。
#      push 不在 `||` 中调用，因此其中 set -e 仍然生效：每个已知步骤都用 fail_step 报告自己的失败。
push() {
  [[ -n "${SCREENSHOT_TOKEN:-}" ]] || { echo "::error::The secret SWIFT_MIRROR_TOKEN is empty; nothing pushed." >&2; exit 1; }
  : "${PR_NUMBER:?}" "${HEAD_SHA:?}" "${GITHUB_OUTPUT:?}"
  list_shots "$1"
  local prefix="ci-pr-$PR_NUMBER-" attempt base sha path
  CLONE=$(mktemp -d)
  export GIT_TERMINAL_PROMPT=0
  # [EN] The image repository is large: clone without blobs and check out only this pull request's files.
  # [CN] 图片仓库很大：不下载 blob 地克隆，只检出本 PR 的文件。
  git -c http.version=HTTP/1.1 clone -q --depth 1 --filter=blob:none --no-checkout --single-branch --branch master \
    "$IMAGE_REPO_URL" "$CLONE/repo" >&2
  git -C "$CLONE/repo" sparse-checkout set --no-cone "/$ASSETS/$prefix*" >&2 \
    || fail_step "could not restrict the checkout to this pull request's files"
  git -C "$CLONE/repo" checkout -q master >&2 || fail_step "could not check out master of $IMAGE_REPO_URL"
  for attempt in 1 2 3; do
    base=$(git -C "$CLONE/repo" rev-parse HEAD)
    mkdir -p "$CLONE/repo/$ASSETS"
    for path in "${SHOT_PATHS[@]}"; do
      cp "$path" "$CLONE/repo/$ASSETS/$prefix$(basename "$path")" || fail_step "could not copy $(basename "$path")"
    done
    git -C "$CLONE/repo" add -A -- "$ASSETS" >&2 || fail_step "git add failed in the image repository checkout"
    if git -C "$CLONE/repo" diff --cached --quiet; then
      echo "No image changed; nothing to push." >&2
      break
    fi
    git -C "$CLONE/repo" -c user.name='github-actions[bot]' \
      -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
      commit -q -m "chore(ci): demo screenshots of PR $PR_NUMBER at $HEAD_SHA" >&2 \
      || fail_step "could not commit the screenshots"
    # shellcheck disable=SC2016 # git's own shell expands the variable, so the token never reaches an argument
    if git -C "$CLONE/repo" -c http.version=HTTP/1.1 -c credential.helper= \
      -c 'credential.helper=!f() { echo username=x-access-token; echo "password=$SCREENSHOT_TOKEN"; }; f' \
      push -q origin HEAD:master >&2; then
      break
    fi
    # [EN] A refused push is retried on the newest head of master after a pause that grows with each attempt. A lost race
    #      and a network error look the same here, so both are retried; a missing access fails after the last attempt.
    # [CN] 推送被拒后，在 master 最新提交上重试，每次等待更久。竞争失败与网络错误在这里无法区分，因此两者都重试；
    #      没有权限则在最后一次尝试后失败。
    [[ $attempt -lt 3 ]] || { echo "::error::Could not push to master of ChenYilong/ChenYilong after 3 attempts (token access, branch protection or the network); nothing pushed." >&2; exit 1; }
    echo "Push attempt $attempt failed; retrying on the newest head of master" >&2
    git -C "$CLONE/repo" reset -q --hard "$base" >&2 || fail_step "could not reset to the previous head"
    sleep $((attempt * PUSH_RETRY_SECONDS))
    git -C "$CLONE/repo" -c http.version=HTTP/1.1 pull -q --ff-only origin master >&2 \
      || echo "Pull attempt $attempt failed" >&2
  done
  sha=$(git -C "$CLONE/repo" rev-parse HEAD) || fail_step "could not read the commit that holds the screenshots"
  [[ "$sha" =~ ^[0-9a-f]{40}$ ]] || fail_step "not a commit: $sha"
  # [EN] Every image must be in that commit before the comment links to it. [CN] 评论链接图片之前，每张图片都必须在该提交中。
  for path in "${SHOT_PATHS[@]}"; do
    git -C "$CLONE/repo" cat-file -e "$sha:$ASSETS/$prefix$(basename "$path")" \
      || fail_step "$(basename "$path") is not in commit $sha"
  done
  echo "Image repository commit: $sha" >&2
  echo "sha=$sha" >> "$GITHUB_OUTPUT"
}

# [EN] Creates or updates the one comment of this pull request; the image links point to the pushed commit's files on master.
# [CN] 创建或更新本 PR 的那一条评论；图片链接指向 master 上已推送的文件。
comment() {
  : "${GITHUB_REPOSITORY:?}" "${GITHUB_RUN_ID:?}" "${GITHUB_SERVER_URL:?}" "${PR_NUMBER:?}" "${HEAD_SHA:?}"
  local image_sha=$2 prefix="ci-pr-$PR_NUMBER-" name column=0 ids id body
  local table path
  list_shots "$1"
  # [EN] Four images per row. [CN] 每行四张。
  table="<table>"$'\n'
  for path in "${SHOT_PATHS[@]}"; do
    name=$(basename "$path" .png)
    if [[ $column -eq 0 ]]; then table+="<tr>"$'\n'; fi
    table+="<td><img src=\"$RAW/$prefix$name.png\" width=\"180\" alt=\"$name\"><br>$name</td>"$'\n'
    column=$(((column + 1) % 4))
    if [[ $column -eq 0 ]]; then table+="</tr>"$'\n'; fi
  done
  if [[ $column -ne 0 ]]; then table+="</tr>"$'\n'; fi
  table+="</table>"
  body="$MARKER"$'\n'"### Demo screenshots"$'\n\n'
  body+="Commit $HEAD_SHA, [run $GITHUB_RUN_ID]($GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID)."$'\n\n'
  body+="$table"$'\n\n'
  body+="The image links follow \`master\` of ChenYilong/ChenYilong and are not pinned to a commit: a later run overwrites them. Full size: the \`demo-screenshots\` artifact of the run. Images of this run: [$image_sha](https://github.com/ChenYilong/ChenYilong/commit/$image_sha)."

  ids=$(gh api --paginate "repos/$GITHUB_REPOSITORY/issues/$PR_NUMBER/comments" \
    --jq ".[] | select(.user.login == \"github-actions[bot]\" and (.body | startswith(\"$MARKER\"))) | .id")
  id=$(printf '%s\n' "$ids" | sed -n '1p')
  if [[ -n "$id" ]]; then
    gh api --method PATCH "repos/$GITHUB_REPOSITORY/issues/comments/$id" -f body="$body" > /dev/null
    echo "Updated comment $id"
  else
    gh api --method POST "repos/$GITHUB_REPOSITORY/issues/$PR_NUMBER/comments" -f body="$body" > /dev/null
    echo "Created the comment"
  fi
}

case "${1:-}" in
  push) push "${2:?usage: scripts/ci-publish-screenshots.sh push <folder>}" ;;
  comment) comment "${2:?usage: scripts/ci-publish-screenshots.sh comment <folder> <image repository commit>}" "${3:?image repository commit}" ;;
  *) echo "usage: scripts/ci-publish-screenshots.sh push <folder> | comment <folder> <image repository commit>" >&2; exit 2 ;;
esac
