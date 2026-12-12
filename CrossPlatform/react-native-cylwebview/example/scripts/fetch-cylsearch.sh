#!/bin/sh
# Usage: scripts/fetch-cylsearch.sh     (run once before `yarn`, and again after the pinned commit changes)
#
# [EN] Checks out CYLSearchViewController at the pinned commit into vendor/CYLSearchViewController (not committed): only its React Native
#      package, CrossPlatform/react-native-cylsearch. That package lives inside the repository, which is not a yarn workspace, so it
#      cannot be a git dependency; the example depends on it by path (package.json, "portal:"), as scripts/fetch-classifymenu.sh
#      does for the tag list. The commit is "cylCommits" in package.json (docs/instructions/examples.md, rule 5); it is the
#      commit Example-Android/gradle.properties names (cyl.search.commit), because the Kotlin side of the package names the Android
#      library by a Maven coordinate that android/settings.gradle replaces with the source build at that commit.
# [CN] 把 CYLSearchViewController 按固定提交检出到 vendor/CYLSearchViewController（不提交），只取其 React Native 包 CrossPlatform/react-native-cylsearch。
#      该包位于仓库内部，而仓库不是 yarn workspace，不能作为 git 依赖；示例按路径依赖它（package.json 的 "portal:"），
#      与 scripts/fetch-classifymenu.sh 对标签列表的做法相同。提交写在 package.json 的 "cylCommits" 中
#      （docs/instructions/examples.md 规则 5），与 Example-Android/gradle.properties 中的提交（cyl.search.commit）相同：
#      该包的 Kotlin 侧通过 Maven 坐标引用 Android 库，android/settings.gradle 把它替换为该提交处的源码构建。
set -eu
cd "$(dirname "$0")/.."
COMMIT=$(sed -n 's/^ *"CYLSearchViewController": "\([0-9a-f]*\)".*/\1/p' package.json)
[ -n "$COMMIT" ] || { echo "cylCommits.CYLSearchViewController not found in package.json"; exit 1; }
DIR=vendor/CYLSearchViewController
if [ ! -d "$DIR/.git" ]; then
  mkdir -p vendor
  git init -q "$DIR"
  git -C "$DIR" remote add origin https://github.com/ChenYilong/CYLSearchViewController.git
fi
if [ "$(git -C "$DIR" rev-parse HEAD 2>/dev/null || true)" != "$COMMIT" ]; then
  git -C "$DIR" sparse-checkout set CrossPlatform/react-native-cylsearch
  git -C "$DIR" -c http.version=HTTP/1.1 fetch -q --depth 1 --filter=blob:none origin "$COMMIT"
  git -C "$DIR" checkout -q --detach FETCH_HEAD
fi
echo "CYLSearchViewController $COMMIT in $DIR"
