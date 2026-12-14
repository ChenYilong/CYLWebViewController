# Example / 示例

**[EN]** The React Native example of CYLWebViewController. It loads the demo page every platform shares
(`Example-Shared/web/index.html`; `android/app/build.gradle` adds `Example-Shared` to the app's assets) and implements
its `demo` module: `echo`, `sendEvent`, `report` and `contentHeight` in `src/CYLExamplePages.tsx`, `deviceInfo` natively in
`android/app/src/main/java/cylwebview/example/MainApplication.kt`, because the page calls it with `syncCall`.

The root is CYLTabBarController's tab bar on the shared configuration (Browser, Demos, plus button = Self-check, Events,
About). Every input box is CYLSearch's field and every tag is a tag of CollectionViewClassifyMenu; a tap on the Browser
tab's address field opens a page with the recent and popular addresses. The three libraries come by commit
(`package.json` `cylCommits`): run `scripts/fetch-classifymenu.sh`, `scripts/fetch-cyltabbar.sh` and
`scripts/fetch-cylsearch.sh` before `yarn`. What ran and what is missing: `docs/Examples.md`, "React Native example design".

Android only (iOS: `../ios/README.md`). From the package folder (`..`):

```sh
yarn
yarn example start      # Metro
yarn example android    # build and run
```

The page shows "6 of 6 checks pass" when the bridge works (7 of 7 over http); the report is also in
`adb logcat -s ReactNativeJS`.
From master (merged 2026-12-13; `docs/Examples.md`, "Merge of master into feat/cross-platform"): every web view comes
from the core's pool (`CYLWebViewHost.usesWebViewPool`, `MainApplication.kt`), and two optional cases are chosen by intent
extras (`MainActivity.kt`); both act on the Browser tab. `--es cylDemoPage file:///android_asset/web/height.html` makes the
content height page the tab's first page (the log has `CYLWebViewDemo contentHeight 3000`, then `4500`, and a tag under the
page shows the value), and `--ez cylDemoPrerender true` with it loads that page off screen before React Native starts
(`CYLWebViewHost.usesPrerenderedPages`).

**[CN]** CYLWebViewController 的 React Native 示例。加载各平台共用的演示页面（`Example-Shared/web/index.html`；
`android/app/build.gradle` 把 `Example-Shared` 加入 App 的 assets），并实现其 `demo` 模块：`echo`、`sendEvent`、`report`、`contentHeight` 在
`src/CYLExamplePages.tsx`，`deviceInfo` 以原生方式实现于 `MainApplication.kt`，因为页面用 `syncCall` 调用它。

根页面是 CYLTabBarController 的 TabBar，读取共享配置（Browser、Demos、PlusButton = Self-check、Events、About）。每个输入框都是
CYLSearch 的输入框，每个标签都是 CollectionViewClassifyMenu 的标签；点击 Browser 页的地址栏会打开列出最近与常用地址的页面。
三个库按 commit 获取（`package.json` 的 `cylCommits`）：执行 `yarn` 前先运行 `scripts/fetch-classifymenu.sh`、
`scripts/fetch-cyltabbar.sh`、`scripts/fetch-cylsearch.sh`。已运行与缺失的内容见 `docs/Examples.md`「React Native example design」。

仅 Android（iOS 见 `../ios/README.md`）。在包目录（`..`）执行上面的命令。桥工作正常时页面显示 "6 of 6 checks pass"（http 下为 7 of 7）；
报告也可通过 `adb logcat -s ReactNativeJS` 查看。
来自 master（2026-12-13 合并；见 `docs/Examples.md`「Merge of master into feat/cross-platform」）：每个 WebView 都取自核心的复用池
（`CYLWebViewHost.usesWebViewPool`，`MainApplication.kt`）；另有两个由 intent extra 选择的可选用例（`MainActivity.kt`），均作用于 Browser 页。
`--es cylDemoPage file:///android_asset/web/height.html` 把内容高度页面作为该页的第一个页面（日志依次为 `CYLWebViewDemo contentHeight 3000`、
`4500`，页面下方的标签显示该数值）；同时加上 `--ez cylDemoPrerender true` 则在 React Native 启动之前离屏加载该页面
（`CYLWebViewHost.usesPrerenderedPages`）。
