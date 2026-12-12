# Examples and demos (tag: `examples`)

Full text of the `examples` rules. [AGENTS.md](../../AGENTS.md) keeps the summary; the design, the dependency matrix and the
status per platform are in [docs/Examples.md](../Examples.md). Added 2026-12-12 by the owner. Read this file when a task
touches an example or a demo of any platform.

- Prompt (verbatim, 2026-12-12): "advisor 为各个平台设计example 演示，最大限度地利用Example 中使用CYLTabBar，CVCM， CYLSearch 。为instructions文件更新example tag 新增或者更新该tag文档，为所有平台设计example"
- Prompt (English): "Advisor: design example demos for every platform that use CYLTabBar, CVCM and CYLSearch as much as possible in the
  example. Update the example tag of the instruction files: add or update its document. Design the example for all platforms."

## Rules

1. **One design, every platform.** Every example (iOS demo, `Example-Android`, `CrossPlatform/*/example`, the HarmonyOS entry,
   the Mini Program example) has the same four parts, named in [docs/Examples.md](../Examples.md): a CYLTabBarController root
   with a raised plus button, a Browser tab with a CYLSearchBarView in the navigation bar, a Demos tab that is a
   CollectionViewClassifyMenu tag list, and the self-check page behind the plus button.
2. **The tag list replaces every grouped list.** Sections and tags come from `Example-Shared/catalog/cyl_webview_catalog.json`
   (one file, never a copy that differs). Liquid Glass tags on a gradient page (the colours come from the Mac session,
   never invented), fold at 3 rows with the tail control, a long press shows the subtitle in a bubble, a tap opens the demo.
3. **The tab bar comes from a configuration file** (`Example-Shared/Configurations/cyl_tabbar_configuration.json`): tabs
   and plus button with its own page, raised plus button. No tabs written only in code.
4. **The search field is CYLSearchBarView** with the navigation preset and the default search button; never a system
   search bar or a text field of your own. Tapping it on the Browser tab pushes the second-level page whose recent and
   popular entries are tag lists. The field's text is the address of the page the web view loads.
5. **Depend on the three libraries by commit, never by version, branch or tag**, with the mechanism the sibling projects
   use on the platform (Android: `pinnedCheckout` in `settings.gradle.kts` with `cyl.tabbar.commit`, `cyl.classifymenu.commit`,
   `cyl.search.commit` in `gradle.properties`; Flutter: git `ref` and `path`; React Native: `portal:` under `vendor/`;
   HarmonyOS: `file:` under `vendor/`; Mini Program: the commit keys in `package.json`). Take the newest commit on any
   branch (`git log --remotes -1`), and name it in the report.
6. **A missing capability goes into the core of the library that owns it**, never worked around in the example. A platform
   where a library does not exist yet stays TODO in the status table of [docs/Examples.md](../Examples.md); do not fake it.
7. **The example calls only the public API** of CYLWebViewController (`CYLJSBridge…`) and the three libraries, and it runs
   the shared self-check page (`Example-Shared/web/index.html`) unchanged.
8. **Evidence per platform**: a screenshot of the Browser tab (tab bar, search bar), of the Demos tab (tag list) and of
   the self-check result, taken on an emulator or simulator; images go to the image repository (documentation tag).
9. **iOS belongs to the Mac session.** A Windows session writes the iOS parts as TODO rows and tells the Mac session; it
   does not edit the demo project.
