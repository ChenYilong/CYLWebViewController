# Example / 示例

**[EN]** The React Native example of CYLWebViewController. It loads the demo page every platform shares
(`Example-Shared/web/index.html`; `android/app/build.gradle` adds `Example-Shared` to the app's assets) and implements
its `demo` module: `echo`, `sendEvent` and `report` in `src/App.tsx`, `deviceInfo` natively in
`android/app/src/main/java/cylwebview/example/MainApplication.kt`, because the page calls it with `syncCall`.

Android only (iOS: `../ios/README.md`). From the package folder (`..`):

```sh
yarn
yarn example start      # Metro
yarn example android    # build and run
```

The page shows "5 of 5 checks pass" when the bridge works; the report is also in `adb logcat -s ReactNativeJS`.
Not built and not run yet (`../README.md`, "Verified").

**[CN]** CYLWebViewController 的 React Native 示例。加载各平台共用的演示页面（`Example-Shared/web/index.html`；
`android/app/build.gradle` 把 `Example-Shared` 加入 App 的 assets），并实现其 `demo` 模块：`echo`、`sendEvent`、`report` 在
`src/App.tsx`，`deviceInfo` 以原生方式实现于 `MainApplication.kt`，因为页面用 `syncCall` 调用它。

仅 Android（iOS 见 `../ios/README.md`）。在包目录（`..`）执行上面的命令。桥工作正常时页面显示 "5 of 5 checks pass"；
报告也可通过 `adb logcat -s ReactNativeJS` 查看。尚未构建、尚未运行（见 `../README.md`「已验证」）。
