#!/bin/sh
# Usage: scripts/fetch-classifymenu.sh     (run once before `yarn`, and again after the pinned commit changes)
#
# [EN] Checks out CollectionViewClassifyMenu at the pinned commit into vendor/CollectionViewClassifyMenu (not committed):
#      only its React Native tag list, react-native/react-native-cyl-tag-list. That package lives inside the repository,
#      which is not a yarn workspace, so it cannot be a git dependency; the example depends on it by path (package.json,
#      "portal:"), as CYLSearchViewController's React Native example does with CYLTabBarController
#      (its scripts/fetch-cyltabbar.sh). The commit is "cylCommits" in package.json (docs/instructions/examples.md, rule 5).
#      The Kotlin side of the tag list names the Android library by a Maven coordinate; android/settings.gradle replaces
#      it with the source build at cyl.classifymenu.commit (Example-Android/gradle.properties).
# [CN] 把 CollectionViewClassifyMenu 按固定提交检出到 vendor/CollectionViewClassifyMenu（不提交），只取其 React Native 标签列表
#      react-native/react-native-cyl-tag-list。该包位于仓库内部，而仓库不是 yarn workspace，不能作为 git 依赖；示例按路径依赖它
#      （package.json 的 "portal:"），与 CYLSearchViewController 的 React Native 示例对 CYLTabBarController 的做法相同。
#      提交写在 package.json 的 "cylCommits" 中（docs/instructions/examples.md 规则 5）。标签列表的 Kotlin 侧通过 Maven 坐标引用
#      Android 库；android/settings.gradle 把它替换为 cyl.classifymenu.commit（Example-Android/gradle.properties）处的源码构建。
set -eu
cd "$(dirname "$0")/.."
COMMIT=$(sed -n 's/^ *"CollectionViewClassifyMenu": "\([0-9a-f]*\)".*/\1/p' package.json)
[ -n "$COMMIT" ] || { echo "cylCommits.CollectionViewClassifyMenu not found in package.json"; exit 1; }
DIR=vendor/CollectionViewClassifyMenu
if [ ! -d "$DIR/.git" ]; then
  mkdir -p vendor
  git init -q "$DIR"
  git -C "$DIR" remote add origin https://github.com/ChenYilong/CollectionViewClassifyMenu.git
fi
if [ "$(git -C "$DIR" rev-parse HEAD 2>/dev/null || true)" != "$COMMIT" ]; then
  git -C "$DIR" sparse-checkout set react-native/react-native-cyl-tag-list
  git -C "$DIR" -c http.version=HTTP/1.1 fetch -q --depth 1 --filter=blob:none origin "$COMMIT"
  git -C "$DIR" checkout -q --detach FETCH_HEAD
fi
echo "CollectionViewClassifyMenu $COMMIT in $DIR"
