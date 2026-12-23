# [EN] Consumer rules of cylwebview, applied to the app's R8 build.
#      Ktor (the engine of CYLLocalServer) names java.lang.management in a debugger check; Android has no such package, and the check
#      never runs there. Without this rule R8 stops with "Missing class java.lang.management.ManagementFactory".
# [CN] cylwebview 的消费者规则，随 App 的 R8 构建一起生效。
#      Ktor（CYLLocalServer 的引擎）在一处调试器检测中引用了 java.lang.management；Android 没有这个包，该检测在 Android 上不会执行。
#      没有这条规则时 R8 会因 "Missing class java.lang.management.ManagementFactory" 而中止。
-dontwarn java.lang.management.**

# [EN] The CYL refresh library (com.cyl.refresh, used by the address field) names Material's AppBarLayout, a compileOnly
#      dependency of CYLTableViewPlaceHolder that ships no rule. An app without Material stops in R8 without this.
# [CN] CYL refresh 库（com.cyl.refresh，地址栏使用）引用了 Material 的 AppBarLayout；它是 CYLTableViewPlaceHolder 的 compileOnly
#      依赖且未附带规则。没有这条规则时，未使用 Material 的 App 会在 R8 阶段中止。
-dontwarn com.google.android.material.appbar.**
