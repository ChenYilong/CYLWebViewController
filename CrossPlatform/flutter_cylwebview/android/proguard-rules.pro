# [EN] R8 rules the plugin hands to the app. The refresh library refers to Material's AppBarLayout, a compileOnly dependency
#      that an app without Material does not have.
# [CN] 插件交给 App 的 R8 规则。刷新库引用了 Material 的 AppBarLayout（compileOnly 依赖），未使用 Material 的 App 中没有它。
-dontwarn com.google.android.material.appbar.**
