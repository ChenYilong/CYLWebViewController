# cyl_web_view_controller_example

**[EN]** Shows the shared demo page (`Example-Shared/web/index.html`) in a `CYLWebView`. The page is an Android asset:
`android/app/build.gradle.kts` adds `Example-Shared` as an assets folder, as `Example-Android/app` does. The `demo` module
is in `android/app/src/main/kotlin/.../MainActivity.kt` (`deviceInfo`, answered synchronously) and in `lib/main.dart`
(`echo`, `sendEvent`, `report`, reached through the native module's method mapper). Run on Android: `flutter run`.
There is no `ios` folder yet (docs/CrossPlatform.md, decision 4).

**[CN]** 在 `CYLWebView` 中展示共用演示页面（`Example-Shared/web/index.html`）。页面是 Android asset：
`android/app/build.gradle.kts` 把 `Example-Shared` 加为 assets 目录，与 `Example-Android/app` 相同。`demo` 模块分两处：
`MainActivity.kt`（`deviceInfo`，同步应答）与 `lib/main.dart`（`echo`、`sendEvent`、`report`，经原生模块的方法映射到达）。
在 Android 上运行：`flutter run`。目前没有 `ios` 目录（docs/CrossPlatform.md 决策 4）。
