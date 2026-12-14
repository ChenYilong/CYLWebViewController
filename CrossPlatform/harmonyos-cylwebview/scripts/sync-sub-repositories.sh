#!/bin/sh
# [EN] Checks the HarmonyOS libraries this project depends on out into vendor/, at the commits written in oh-package.json5
#      (docs/instructions/examples.md, rule 5: by commit, never by version, branch or tag). The mechanism is
#      CYLSearchViewController's own (its harmonyos/scripts/sync-sub-repositories.sh): `file:` dependencies under a
#      git-ignored vendor/ folder. Run it before `ohpm install` and `hvigorw assembleHap`.
#
#      vendor/CYLSearchViewController/ has the shape of that repository's harmonyos/ folder, so the `file:../vendor/…`
#      dependencies written in its cylsearch/oh-package.json5 resolve unchanged:
#        cylsearch                       <- CYLSearchViewController harmonyos/cylsearch        (cylSearchViewControllerCommit)
#        vendor/cylplaceholder           <- CYLTableViewPlaceHolder CrossPlatform/harmonyos-cylplaceholder/cylplaceholder
#                                           (cylTableViewPlaceHolderCommit)
#        vendor/classifymenu             <- CollectionViewClassifyMenu harmony/classifymenu    (collectionViewClassifyMenuCommit)
#        vendor/cylbadge, cylutils, cylanimateditem, cyldeallocblockexecutor
#                                        <- CYLTabBarController CrossPlatform/harmonyos-cyltabbar/…  (cylTabBarControllerCommit)
#        vendor/cyltabbar, cylanimateditem_lottie, cylanimateditemrive
#                                        <- CYLTabBarController CrossPlatform/harmonyos-cyltabbar/…  (cylTabBarControllerCommit)
#      The library module cylwebview depends on cylsearch only (docs/instructions/lifecycle.md, rule 6); the other
#      modules are cylsearch's own dependencies, and the example uses classifymenu for its tag lists and cyltabbar
#      (the tab bar library, with the two engine modules its oh-package.json5 names) for its root (docs/Examples.md).
#
#      A local clone is used when CYL_SEARCH_DIR, CYL_PLACEHOLDER_DIR, CYL_CLASSIFYMENU_DIR or CYL_TABBAR_DIR points at
#      one that has the commit (read with `git archive`, the clone is not changed); otherwise only the pinned commit is
#      fetched into a bare cache in $TMPDIR.
# [CN] 把本项目依赖的鸿蒙库按 oh-package.json5 中写明的提交检出到 vendor/（docs/instructions/examples.md 规则 5：按提交依赖，
#      不按版本、分支或标签）。做法与 CYLSearchViewController 自身相同：git 忽略的 vendor/ 目录加 `file:` 依赖。
#      在 `ohpm install` 与 `hvigorw assembleHap` 之前运行。vendor/CYLSearchViewController/ 与该仓库 harmonyos/ 目录结构一致，
#      因此其 cylsearch/oh-package.json5 中的 `file:../vendor/…` 依赖无需修改。库模块 cylwebview 只依赖 cylsearch
#      （docs/instructions/lifecycle.md 规则 6）；示例另用 classifymenu 展示标签列表，用 cyltabbar（TabBar 库及其
#      oh-package.json5 中写明的两个引擎模块）作为根页面（docs/Examples.md）。设置 CYL_SEARCH_DIR 等环境变量可使用本地克隆（只读）。
#
# Usage: sh CrossPlatform/harmonyos-cylwebview/scripts/sync-sub-repositories.sh
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
PINS="$ROOT/oh-package.json5"
BASE="$ROOT/vendor/CYLSearchViewController"

pin() {
  sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\([0-9a-f]*\)\".*/\1/p" "$PINS" | head -n 1
}

# sync <target under vendor/CYLSearchViewController> <url> <pin key> <path in repo> <local clone env var> [extra files...]
sync() {
  name=$1 url=$2 key=$3 path=$4 envvar=$5
  shift 5
  commit=$(pin "$key")
  [ -n "$commit" ] || { echo "$key not found in $PINS" >&2; exit 1; }
  eval "local_dir=\${$envvar:-}"
  if [ -n "$local_dir" ] && git -C "$local_dir" cat-file -e "$commit^{commit}" 2>/dev/null; then
    repo=$local_dir
  else
    repo="${TMPDIR:-/tmp}/cyl-harmony-$(basename "$url" .git | tr '[:upper:]' '[:lower:]')-shallow.git"
    if [ -d "$repo" ] && ! git -C "$repo" rev-parse --git-dir >/dev/null 2>&1; then rm -rf "$repo"; fi
    [ -d "$repo" ] || git init --bare -q "$repo"
    git -C "$repo" cat-file -e "$commit^{commit}" 2>/dev/null \
      || git -c http.version=HTTP/1.1 -C "$repo" fetch -q --depth 1 "$url" "$commit"
  fi
  target="$BASE/$name"
  rm -rf "$target"
  mkdir -p "$target"
  depth=$(printf '%s' "$path" | awk -F/ '{print NF}')
  # [EN] Through a file, not a pipe: sh has no pipefail, and a failed `git archive` must stop the script.
  # [CN] 经由文件而非管道：sh 没有 pipefail，`git archive` 失败时必须终止脚本。
  tarball="$target.tar"
  git -C "$repo" archive --format=tar -o "$tarball" "$commit" "$path"
  tar -x -C "$target" --strip-components="$depth" -f "$tarball"
  rm -f "$tarball"
  for extra in "$@"; do
    git -C "$repo" show "$commit:$extra" > "$target/$extra"
  done
  echo "$name $(printf '%s' "$commit" | cut -c1-9) -> vendor/CYLSearchViewController/$name"
}

TABBAR=https://github.com/ChenYilong/CYLTabBarController.git
sync cylsearch https://github.com/ChenYilong/CYLSearchViewController.git cylSearchViewControllerCommit \
  harmonyos/cylsearch CYL_SEARCH_DIR
sync vendor/cylplaceholder https://github.com/ChenYilong/CYLTableViewPlaceHolder.git cylTableViewPlaceHolderCommit \
  CrossPlatform/harmonyos-cylplaceholder/cylplaceholder CYL_PLACEHOLDER_DIR LICENSE
sync vendor/classifymenu https://github.com/ChenYilong/CollectionViewClassifyMenu.git collectionViewClassifyMenuCommit \
  harmony/classifymenu CYL_CLASSIFYMENU_DIR
sync vendor/cylbadge $TABBAR cylTabBarControllerCommit CrossPlatform/harmonyos-cyltabbar/cylbadge CYL_TABBAR_DIR LICENSE
sync vendor/cylutils $TABBAR cylTabBarControllerCommit CrossPlatform/harmonyos-cyltabbar/cylutils CYL_TABBAR_DIR LICENSE
sync vendor/cylanimateditem $TABBAR cylTabBarControllerCommit CrossPlatform/harmonyos-cyltabbar/cylanimateditem CYL_TABBAR_DIR
sync vendor/cyldeallocblockexecutor $TABBAR cylTabBarControllerCommit \
  CrossPlatform/harmonyos-cyltabbar/cyldeallocblockexecutor CYL_TABBAR_DIR
sync vendor/cyltabbar $TABBAR cylTabBarControllerCommit CrossPlatform/harmonyos-cyltabbar/cyltabbar CYL_TABBAR_DIR LICENSE
sync vendor/cylanimateditem_lottie $TABBAR cylTabBarControllerCommit \
  CrossPlatform/harmonyos-cyltabbar/cylanimateditem_lottie CYL_TABBAR_DIR
sync vendor/cylanimateditemrive $TABBAR cylTabBarControllerCommit \
  CrossPlatform/harmonyos-cyltabbar/cylanimateditemrive CYL_TABBAR_DIR LICENSE
