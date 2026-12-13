#!/usr/bin/env bash
# [EN] A cookie the native `ajax` module received survives the end of the process (Android, CookieManager.flush()),
#      and a script the preloader fetched is served from the HTTP cache in the next process.
#      Runs CYLWebViewCookieRestartInstrumentedTest in two processes on the device ANDROID_SERIAL names: the write phase
#      (which kills its own process: "Process crashed" is expected), a force-stop, and the read phase in a new process.
#      Needs a running device or emulator and the Gradle of Example-Android (GRADLE, default: gradle on PATH).
# [CN] 原生 `ajax` 模块收到的 Cookie 在进程结束后仍然存在（Android，CookieManager.flush()）；
#      预加载器取得的脚本在下一个进程中由 HTTP 缓存提供。
#      在 ANDROID_SERIAL 指定的设备上分两个进程运行 CYLWebViewCookieRestartInstrumentedTest：写入阶段（会杀死自身进程，
#      出现 "Process crashed" 属预期）、force-stop，然后在新进程中执行读取阶段。需要运行中的设备或模拟器，以及 Example-Android 的 Gradle
#      （GRADLE，默认使用 PATH 中的 gradle）。
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
gradle_bin="${GRADLE:-gradle}"
adb_bin="${ADB:-adb}"
package="com.cyl.webview.test"
runner="$package/androidx.test.runner.AndroidJUnitRunner"
class="com.cyl.webview.CYLWebViewCookieRestartInstrumentedTest"

"$gradle_bin" -p "$root/Example-Android" :cylwebview:installDebugAndroidTest -q

echo "== write phase (the process kills itself) =="
"$adb_bin" shell am instrument -w -e cylPhase write -e class "$class#phaseWrite_aCookieOfANativeRequestIsWrittenAndTheProcessIsKilled" "$runner" || true
"$adb_bin" shell am force-stop "$package"

echo "== read phase (new process) =="
output="$("$adb_bin" shell am instrument -w -e cylPhase read -e class "$class#phaseRead_theCookieIsThereInANewProcess" "$runner")"
echo "$output"
"$adb_bin" logcat -d -s CYLCookieRestart:I | tail -n 4

echo "== preload phase, then the real page in a new process =="
"$adb_bin" shell am instrument -w -e cylPhase preload -e class "$class#phasePreload_thePreloaderFetchesTheScript" "$runner"
"$adb_bin" shell am force-stop "$package"
cache_output="$("$adb_bin" shell am instrument -w -e cylPhase afterPreload -e class "$class#phaseAfterPreload_theRealPageGetsTheScriptFromTheCache" "$runner")"
echo "$cache_output"
"$adb_bin" logcat -d -s CYLCookieRestart:I | tail -n 1
"$adb_bin" uninstall "$package" >/dev/null || true

if echo "$output" | grep -q "OK (1 test)" && echo "$cache_output" | grep -q "OK (1 test)"; then
  echo "PASS: the cookie of the native request and the preloaded script are there after the restart"
else
  echo "FAIL: see the output above" >&2
  exit 1
fi
