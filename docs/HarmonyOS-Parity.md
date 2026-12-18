# HarmonyOS parity: the Ajax hook (UNVERIFIED, static code) / 鸿蒙对齐：Ajax hook（未验证，静态代码）

## Task record / 任务记录 (Task 32, 2026-12-18)

**Prompt (verbatim) / 原始提示：** "go ahead and open the HarmonyOS parity PR. 静态编写代码，等符合测试条件时一次性测试。一次性交付合适session进行测试任务。无须等待ci结果，无须等待其他session处理。代码编写优先，测试 CI放最后统一 … 请advisor制定测试条件满足的标准，并请sonnet执行代码编写与测试任务。继续:能做的是把这些平台的代码也静态写出来,但全是标记未验证 静态编写代码完成我手动验证"

**[EN]** Write the HarmonyOS code statically, mark all of it unverified, hand the test run over once, wait for neither CI nor
other sessions. **[CN]** 静态编写鸿蒙代码，全部标记未验证，一次性交付测试，不等 CI 也不等其他会话。

### Scope / 范围

| Item | State |
|:---|:---|
| `ajaxHook`: page XMLHttpRequest and fetch sent by native code (`CYLJSBridgeConfig.enableAjaxHook`, `CYLJSBridgeEngine.isAjaxHookActive`) | **written**, node-tested logic, **not compiled, not run** |
| Transport interface for HTTPDNS / own network library (`CYLJSBridgeConfig.ajaxTransport`) | written; default `CYLNetHttpAjaxTransport` over `@ohos.net.http` |
| `eventLog`: `CYLJSBridgeAjaxModule.onRequestFinished` | written (callback only) |
| Example: `ajaxHook` tag live in the Test panel (rebuilds the browser) | written, **not compiled** |
| Excluded page rules, hook without bridge | TODO (ArkWeb `scriptRules` only includes) |
| Synchronous XMLHttpRequest | **limit**: `onPrompt` cannot wait for the network; ends with an error |
| `webViewPool` | TODO: ArkWeb preload API not read yet (do not rely on memory) |
| `hostMapping` (own CONNECT proxy on `TCPSocketServer` + `ProxyController.applyProxyOverride`, #58) | TODO, large; separate PR |
| Cookie hooks, `removeCookiesMissingInWebView` | n/a: one cookie store |
| `offlinePackage` | n/a: `onInterceptRequest` is the app's |
| `remoteBridgeScript` | no platform has it |

### Files / 文件

- `cylwebview/src/main/ets/CYLJSBridgeAjaxModule.ts`: the `ajax` module (pure TypeScript; network, cookies and codecs are interfaces): methods create / open / setRequestHeader / overrideMimeType / send / abort, redirect loop (301/302 POST and 303 become GET, 307/308 keep body, cookies per hop, `Authorization` dropped across origins), CORS and preflight as Android, body building (String, Blob, ArrayBuffer, FormData: urlencoded, text/plain, multipart).
- `cylwebview/src/main/ets/CYLJSBridgeAjaxNative.ets`: `CYLNetHttpAjaxTransport` (`@ohos.net.http`), `CYLWebCookieStore` (`WebCookieManager`), `CYLAjaxNativeCodec` (`util`).
- `CYLJSBridgeEngine.ets`: `enableAjaxHook`, `ajaxTransport`, `isAjaxHookActive`, `ajax`; the hook script `rawfile/cylwebview/CYLJSBridgeAjaxHook.js` (written by `scripts/sync-bridge-js.js`, `--check` guards it).
- Tests: `cylwebview/test/CYLJSBridgeAjaxModule.test.mjs` (9), `scripts/shared-scenarios.test.js` now checks the HarmonyOS identifiers.

## Test conditions / 测试条件 (set by the advisor)

| Gate | Condition | State |
|:---|:---|:---|
| G1 code complete | each in-scope item has core code, example wiring, JSON `api`, docs, CHANGELOG, an UNVERIFIED mark | met for `ajaxHook` and `eventLog` |
| G2 Linux checks | HarmonyOS core node tests, panel logic, shared scenarios and checks, bridge-js tests, `sync-bridge-js.js --check` | see the PR |
| G3 toolchain | a machine with `hvigorw` and an emulator | **not available in this session** |
| G4 pass criteria | `hvigorw assembleHap` has no CompileArkTS error; the tag `ajaxHook` flips and the page loads again; `githubLogin` runs with the hook ON and OFF; a POST body reaches the server with the hook ON | open |

## Hand-off for the one test run / 一次性测试交付

No session with the HarmonyOS toolchain is reachable from this one (`ListAgents`: none; the earlier session that built #55 is not listed).
Prompt for whoever has `hvigorw` and an emulator:

"Check out the branch of the HarmonyOS parity PR. 1) `hvigorw assembleHap`: fix CompileArkTS errors (first suspects, in order:
`WebCookieManager.fetchCookieSync/configCookieSync` signatures, `http.HttpRequestOptions` fields, `util.Base64Helper`, the CVCM delegate
name `menuDidChangeSelectedItems` in `CYLExamplePages.ets`). 2) Check that `net.http` does not follow redirects itself and that `set-cookie`
arrives as several values; if it follows, the redirect and cookie rules of the module are bypassed. 3) Run the example, open Test, switch
`ajaxHook` ON, run `githubLogin`, then OFF. 4) Report each gate G4 as pass or fail in the PR."

## Score / 评分 (own estimate)

Written and node-tested: 60. Compiled: 0. Run: 0. **Estimate 60/100**; `DONE` only at 100.

TODO: compile; device run; redirect behaviour of `net.http`; `abort(token)` maps ids to tokens (now ends every running call); excluded pages; `webViewPool`; `hostMapping`.
