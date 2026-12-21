# [EN] Rules of the `minified` build type only (CI builds it to guard cylwebview/consumer-rules.pro; it is never shipped).
#      R8 reports `AppBarLayout` of Material as missing in com.cyl.refresh (the CYL refresh library the address field uses):
#      not Ktor, not fixed here (docs/Local-Server.md, pitfall 1), so this build silences it.
# [CN] 仅用于 `minified` 构建类型的规则（CI 构建它以守住 cylwebview/consumer-rules.pro；不会发布）。
#      R8 报告 com.cyl.refresh（地址栏使用的 CYL refresh 库）中缺少 Material 的 `AppBarLayout`：与 Ktor 无关，这里不修复
#      （docs/Local-Server.md 陷阱 1），所以此构建中将其静默。
-dontwarn com.google.android.material.**
