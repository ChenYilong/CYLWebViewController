#!/bin/bash
# Usage: bash scripts/tests/ci-publish-screenshots-test.sh
#
# [EN] Runs scripts/ci-publish-screenshots.sh with a stand-in `gh` and a local bare repository as the image repository
#      (no network): the push to master, the unchanged and overwritten images, a lost race, a push that fails once, a
#      refused push, a failing git step, an image missing from the commit, the empty token, and the marked comment (the --jq
#      filter runs with jq). CI: the shellcheck job of ios.yml.
# [CN] 用假 gh 与本地裸仓库（代替图片仓库）运行 scripts/ci-publish-screenshots.sh（不联网）：推送到 master、图片未变与覆盖、
#      竞争失败、推送失败一次后重试、推送被拒、失败的 git 步骤、提交中缺少图片、空令牌，以及带标记的评论（--jq 过滤由 jq 执行）。
#      CI：ios.yml 的 shellcheck 任务。
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$ROOT/scripts/ci-publish-screenshots.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
REAL_GIT="$(command -v git)"
export REAL_GIT WORK
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=ci GIT_AUTHOR_EMAIL=ci@example.invalid \
  GIT_COMMITTER_NAME=ci GIT_COMMITTER_EMAIL=ci@example.invalid
export GITHUB_REPOSITORY=example/repo GITHUB_RUN_ID=5 GITHUB_SERVER_URL=https://github.com PR_NUMBER=7 HEAD_SHA=abc123
export GITHUB_OUTPUT="$WORK/output" FAKE_LOG="$WORK/gh.log" PUSH_RETRY_SECONDS=0
ASSETS=CYLWebViewController/docs/assets

mkdir "$WORK/bin"
cat > "$WORK/bin/gh" <<'GH'
#!/bin/sh
# [EN] Records the writes. For the listing, runs the --jq filter of the script on the comments in FAKE_COMMENTS.
jq_filter=""
previous=""
for arg in "$@"; do
  if [ "$previous" = "--jq" ]; then jq_filter=$arg; fi
  previous=$arg
done
case "$*" in
  *"--method PATCH"*) echo "PATCH $*" >> "$FAKE_LOG" ;;
  *"--method POST"*) echo "POST $*" >> "$FAKE_LOG" ;;
  *"/issues/7/comments"*) jq -r "$jq_filter" "$FAKE_COMMENTS" ;;
  *) echo "unexpected gh $*" >&2; exit 1 ;;
esac
GH
chmod +x "$WORK/bin/gh"
PATH="$WORK/bin:$PATH"

fail() { echo "FAIL $1" >&2; exit 1; }

# The stand-in image repository, with one unrelated image.
git init -q --bare "$WORK/images.git"
git -C "$WORK/images.git" symbolic-ref HEAD refs/heads/master
git -C "$WORK/images.git" config uploadpack.allowFilter true
git clone -q "$WORK/images.git" "$WORK/seed" 2> /dev/null
mkdir -p "$WORK/seed/$ASSETS"
echo keep > "$WORK/seed/$ASSETS/other.png"
git -C "$WORK/seed" add -A
git -C "$WORK/seed" commit -q -m seed
git -C "$WORK/seed" push -q origin HEAD:master
export IMAGE_REPO_URL="file://$WORK/images.git"

mkdir -p "$WORK/shots"
echo one > "$WORK/shots/home.png"
echo two > "$WORK/shots/browser.png"

count() { git -C "$WORK/images.git" rev-list --count master; }
show() { git -C "$WORK/images.git" show "master:$ASSETS/$1"; }
# Usage: run_push [<folder put first on PATH>]. The log goes to push.log.
run_push() {
  local extra=${1:-}
  : > "$GITHUB_OUTPUT"
  PATH="${extra:+$extra:}$PATH" SCREENSHOT_TOKEN=secret-value bash "$SCRIPT" push "$WORK/shots" > "$WORK/push.log" 2>&1
}

run_push || { cat "$WORK/push.log"; fail "first push"; }
[[ "$(count)" == 2 && "$(show ci-pr-7-home.png)" == one && "$(show ci-pr-7-browser.png)" == two && "$(show other.png)" == keep ]] \
  || fail "first push"
[[ "$(cat "$GITHUB_OUTPUT")" == "sha=$(git -C "$WORK/images.git" rev-parse master)" ]] || fail "sha output"
echo "ok first push adds one commit and keeps other files"

run_push || fail "unchanged"
[[ "$(count)" == 2 ]] || fail "unchanged"
grep -qF 'No image changed' "$WORK/push.log" || fail "unchanged message"
echo "ok unchanged images make no commit"

echo three > "$WORK/shots/browser.png"
run_push || fail "overwrite"
[[ "$(count)" == 3 && "$(show ci-pr-7-browser.png)" == three ]] || fail "overwrite"
echo "ok a later run overwrites its files in one commit"

# Another run pushes first: a stand-in git pushes to the image repository just before the first push.
mkdir "$WORK/race"
cat > "$WORK/race/git" <<'GIT'
#!/bin/sh
case " $* " in
  *" push -q origin HEAD:master "*)
    if [ ! -e "$WORK/raced" ]; then
      : > "$WORK/raced"
      "$REAL_GIT" -C "$WORK/seed" pull -q origin master
      "$REAL_GIT" -C "$WORK/seed" commit -q --allow-empty -m other
      "$REAL_GIT" -C "$WORK/seed" push -q origin HEAD:master
    fi ;;
esac
exec "$REAL_GIT" "$@"
GIT
chmod +x "$WORK/race/git"
echo four > "$WORK/shots/browser.png"
run_push "$WORK/race" || { cat "$WORK/push.log"; fail "race"; }
[[ -e "$WORK/raced" && "$(count)" == 5 && "$(show ci-pr-7-browser.png)" == four ]] || fail "race"
echo "ok a lost race is retried on the new head, without force"

# A push that fails once while the head is unchanged (a network error, say) is retried.
printf '#!/bin/sh\nif [ ! -e "%s/flaked" ]; then : > "%s/flaked"; exit 1; fi\nexit 0\n' "$WORK" "$WORK" \
  > "$WORK/images.git/hooks/pre-receive"
chmod +x "$WORK/images.git/hooks/pre-receive"
echo five > "$WORK/shots/browser.png"
run_push || { cat "$WORK/push.log"; fail "one failed push"; }
[[ -e "$WORK/flaked" && "$(count)" == 6 && "$(show ci-pr-7-browser.png)" == five ]] || fail "one failed push"
echo "ok a push that fails once is retried and lands"

# Every push is refused: three tries, then a clear error, and nothing is written.
printf '#!/bin/sh\necho try >> "%s/tries"\nexit 1\n' "$WORK" > "$WORK/images.git/hooks/pre-receive"
echo six > "$WORK/shots/browser.png"
if run_push; then fail "refusal"; fi
grep -qF '::error::Could not push' "$WORK/push.log" || fail "refusal message"
[[ "$(wc -l < "$WORK/tries" | tr -d ' ')" == 3 && "$(count)" == 6 ]] || fail "refusal"
echo "ok a refused push is tried 3 times, then stops and writes nothing"

if grep -qF secret-value "$WORK/push.log" "$GITHUB_OUTPUT"; then fail "token in output"; fi
if SCREENSHOT_TOKEN='' bash "$SCRIPT" push "$WORK/shots" > "$WORK/empty.log" 2>&1; then fail "empty token"; fi
if ! grep -qF '::error::The secret SWIFT_MIRROR_TOKEN is empty' "$WORK/empty.log"; then fail "empty token message"; fi
[[ "$(count)" == 6 ]] || fail "empty token pushed"
echo "ok the token is never printed; an empty token stops before any push"

mkdir "$WORK/no-shots"
if SCREENSHOT_TOKEN=secret-value bash "$SCRIPT" push "$WORK/no-shots" > /dev/null 2>&1; then fail "no screenshot"; fi
echo "ok a folder without screenshots stops the push"

# A failing git step (the commit) stops the push with an error line, and no commit is reported.
rm -f "$WORK/images.git/hooks/pre-receive"
mkdir "$WORK/fail-commit"
cat > "$WORK/fail-commit/git" <<'GIT'
#!/bin/sh
case " $* " in
  *" commit -q -m "*) echo "injected commit failure" >&2; exit 1 ;;
esac
exec "$REAL_GIT" "$@"
GIT
chmod +x "$WORK/fail-commit/git"
echo seven > "$WORK/shots/browser.png"
if run_push "$WORK/fail-commit"; then fail "failing commit"; fi
grep -qF '::error::could not commit the screenshots' "$WORK/push.log" || fail "commit error line"
[[ -z "$(cat "$GITHUB_OUTPUT")" && "$(count)" == 6 ]] || fail "commit output"
echo "ok a failing git step stops with an error line and reports no commit"

# A commit without one of the images is never reported: the check stops the job before the comment.
mkdir "$WORK/no-file"
cat > "$WORK/no-file/git" <<'GIT'
#!/bin/sh
case " $* " in
  *" cat-file -e "*) exit 1 ;;
esac
exec "$REAL_GIT" "$@"
GIT
chmod +x "$WORK/no-file/git"
echo eight > "$WORK/shots/browser.png"
if run_push "$WORK/no-file"; then fail "missing image"; fi
grep -qF '::error::browser.png is not in commit' "$WORK/push.log" || fail "missing image message"
[[ -z "$(cat "$GITHUB_OUTPUT")" ]] || fail "missing image output"
echo "ok an image missing from the commit stops the job before the comment"

# A git step with no fail_step guard of its own (the clone) still stops the push: set -e is on inside push().
mkdir "$WORK/no-guard"
cat > "$WORK/no-guard/git" <<'GIT'
#!/bin/sh
case " $* " in
  *" clone "*) echo "injected clone failure" >&2; exit 128 ;;
esac
exec "$REAL_GIT" "$@"
GIT
chmod +x "$WORK/no-guard/git"
before=$(count)
if run_push "$WORK/no-guard"; then fail "unguarded git step"; fi
grep -qF 'injected clone failure' "$WORK/push.log" || fail "unguarded git step message"
if grep -qF 'could not restrict' "$WORK/push.log"; then fail "set -e is off inside push"; fi
[[ -z "$(cat "$GITHUB_OUTPUT")" && "$(count)" == "$before" ]] || fail "unguarded git step output"
echo "ok an unguarded git step stops the push under set -e, with no output"

echo '[]' > "$WORK/none.json"
: > "$FAKE_LOG"
FAKE_COMMENTS="$WORK/none.json" bash "$SCRIPT" comment "$WORK/shots" f00d > /dev/null
grep -q '^POST ' "$FAKE_LOG" || fail "create"
grep -qF '<!-- cyl-example-screenshots -->' "$FAKE_LOG" || fail "marker"
grep -qF "https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/$ASSETS/ci-pr-7-home.png" "$FAKE_LOG" || fail "image url"
if ! { grep -qF '<table>' "$FAKE_LOG" && grep -qF 'demo-screenshots' "$FAKE_LOG" && grep -qF 'not pinned to a commit' "$FAKE_LOG"; }; then
  fail "comment body"
fi
grep -qF 'commit/f00d' "$FAKE_LOG" || fail "image commit link"
echo "ok the first run creates one marked comment with the table and links"

# Someone else's quote of the marker (id 1) and a bot comment without it (id 2) must not be updated: only id 3.
cat > "$WORK/comments.json" <<'JSON'
[
  {"id": 1, "user": {"login": "someone"}, "body": "<!-- cyl-example-screenshots -->\nquoted by a person"},
  {"id": 2, "user": {"login": "github-actions[bot]"}, "body": "a bot comment without the marker"},
  {"id": 3, "user": {"login": "github-actions[bot]"}, "body": "<!-- cyl-example-screenshots -->\n### Demo screenshots"}
]
JSON
: > "$FAKE_LOG"
FAKE_COMMENTS="$WORK/comments.json" bash "$SCRIPT" comment "$WORK/shots" f00d > /dev/null
[[ "$(grep -c '^PATCH ' "$FAKE_LOG")" == 1 ]] || fail "update"
grep -qF 'issues/comments/3 ' "$FAKE_LOG" || fail "update id"
if grep -q '^POST ' "$FAKE_LOG"; then fail "update posted a new comment"; fi
echo "ok a later run updates only the bot's own marked comment"

echo "all publish tests passed"
