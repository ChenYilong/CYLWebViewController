# Page load lifecycle: visuals and libraries / 网页加载生命周期：视觉展示与依赖库

Rules: [docs/instructions/lifecycle.md](instructions/lifecycle.md) (tag `lifecycle`), with the owner's prompt of 2026-12-12 verbatim.

## Task (2026-12-12)

| | 100 | 60 |
|:---|:---|:---|
| Rules written (15) | tag file, `AGENTS.md` heading and table row, skill, this document | tag file |
| Core depends on CYLSearch (25) | every non-iOS platform, the Flutter and React Native plugins build | Android core, the plugins still build |
| Progress, error page, pull to refresh from cylplaceholder through CYLSearch (35) | every non-iOS platform, gaps closed in cylplaceholder then CYLSearch, shown on emulators | Android, with what the libraries have today; gaps listed |
| Page and JavaScript lifecycle through CYLDealloc (25) | every non-iOS platform, gaps closed in CYLDealloc, shown by a test | Android; gaps listed |

## Status per platform / 各平台状态

| Platform | Core depends on CYLSearch | Address field in the core | Progress HUD | Error page | Pull to refresh | Lifecycle through CYLDealloc |
|:---|:---|:---|:---|:---|:---|:---|
| Android | TODO | TODO (in the example today) | TODO | TODO | TODO | TODO |
| HarmonyOS | TODO | TODO | TODO | TODO | TODO | TODO |
| Flutter | TODO | TODO | TODO | TODO | TODO | TODO |
| React Native | TODO | TODO | TODO | TODO | TODO | TODO |
| Mini Program | TODO | TODO | TODO | TODO | TODO | TODO |
| iOS | TODO (Mac) | TODO (Mac) | TODO (Mac) | TODO (Mac) | TODO (Mac) | TODO (Mac) |

## Log / 记录

- 2026-12-12: rules written (15 of 15). Nothing implemented yet.
