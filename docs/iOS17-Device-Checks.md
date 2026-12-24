# iOS 17 device checks / iOS 17 真机验收

[EN] What changed in the iOS 17 road, which of the old behaviours were really losses, how to test on a device, and the score that means "accepted".
[CN] iOS 17 方案改了什么、旧行为里哪些真是损失、如何在真机上测试，以及“验收通过”的评分标准。

## 1. Were they losses? / 算不算损失

[EN] The old road (NSURLProtocol + a private registration) lost POST bodies and had cookie problems across origins, so its hooks existed to repair that. On the iOS 17 road WebKit sends its own requests itself (through `proxyConfigurations` for HTTPDNS) and nothing registers `http` / `https`, so a body is not lost. A behaviour is a loss only if a page or an app can still see a difference.
[CN] 旧方案（NSURLProtocol + 私有注册）会丢 POST body、跨域 cookie 也有问题，旧 hook 就是为修复这些。iOS 17 方案里 WebKit 自己发送请求（HTTPDNS 走 `proxyConfigurations`），没有任何代码注册 `http` / `https`，body 不会丢。只有页面或 App 仍能看出差别的行为才算损失。

| Old behaviour | Purpose | Loss? | What was done | Demo check |
|:---|:---|:---|:---|:---|
| `navigator.sendBeacon` hook | keep the beacon body | **No** (WebKit sends it with the body; a hook through `fetch` would add a CORS check to a fire-and-forget request, so none was added) | test only | A6 |
| submit-button forms hook | keep the form body | **No** (same reason) | test only | A7 |
| app-to-page `document.cookie` read | one cookie store for hooked requests and the page | **Yes, decided (overrulable)**: the documented design "Ajax hook + cookie get hook" reads the app's store (`CYLJSBridgeConfig.swift`, default `cookieGetHook = true`); the owner asked for the same functions. The bundle never set the flag, so it was off. | the page script sets `CYLJSBridgeConfig.ajaxHook`; opt out with `enableCookieGetHook = false` (then C8 fails by design) | C2, C8 |
| `responseURL` after a redirect | page sees the final URL | **Yes** (a browser feature, not a body problem) | native state carries it | B2, B4 |
| `requestFailed` event | the app can monitor failures | **Yes** (observability) | reported by the native request | D1 |
| `readystatechange` 1 of a sync XHR | browser event order | **Yes**, minor | raised in `open` | D2 |
| page switch `enableAjaxHook(0 / 1)` | a page can opt out | **Yes** (not on the owner's list, found by the tests) | page call reaches the app again (`setAjaxHookEnabled`) | tests only |
| offline package | serve files without the network | **Yes**, and a design change | `CYLOfflinePackage`, scheme `cyl-offline://` | row "Offline package" |

## 2. How to test on a device / 真机怎么测

1. [EN] Run `CYLWebViewControllerDemo` (iOS 17+). [CN] 运行示例（iOS 17+）。
2. [EN] Row "iOS 17 checks: body, redirect, cookie": the app starts a server on the device itself (`127.0.0.1`, no network). The cases are data (`Example-Shared/catalog/cyl_webview_checks.json`), run by the shared page `Example-Shared/web/checks.html` (the strip at the bottom of the screen). The screen is a CollectionViewClassifyMenu tag list with Liquid Glass tags, one tag per case (A1–D3), grouped A–D, each group folded to 3 rows (the tail control expands it): tap **Run all** (top right); a tag shows a green check (PASS) or a red cross (FAIL); **long press** a tag for what was compared and why it matters; the summary ("23 PASS, 0 FAIL of 23") is the navigation title. [CN] 条目“iOS 17 checks”：App 在设备本机启动服务（`127.0.0.1`，无需网络）。用例是数据（`Example-Shared/catalog/cyl_webview_checks.json`），由共享页面 `Example-Shared/web/checks.html` 运行（屏幕底部的窄条）。界面是 CollectionViewClassifyMenu 液态玻璃标签列表，每个用例（A1–D3）一个标签，按 A–D 分组，每组折叠为 3 行（点尾部控件展开）：点右上角 **Run all**；标签显示绿色对勾（PASS）或红色叉号（FAIL）；**长按**标签查看比较的内容与意义；汇总（“23 PASS, 0 FAIL of 23”）就是导航标题。
3. [EN] Row "iOS 17 checks through the HTTPDNS proxy": the same page on the host `cyl-check.invalid`, which only exists through `CYLWebHostMapping`; all rows must PASS again (this is the proof that the page and the bridge's own requests use the proxy). [CN] 条目“iOS 17 checks through the HTTPDNS proxy”：同一页面，域名 `cyl-check.invalid` 只有经过 `CYLWebHostMapping` 才存在；所有行必须再次 PASS（证明页面与桥接自己的请求都走代理）。
4. [EN] Row "Offline package": the page comes from `cyl-offline://shop.example.com/`; all lines must be PASS. [CN] 条目“Offline package”：页面来自 `cyl-offline://shop.example.com/`，所有行都应为 PASS。
5. [EN] HTTPDNS with a real host (not in the page, it needs a real host): call `CYLWebHostMapping.setHostMappings(["your.host": "<ip>"])` once, open a page of that host, and check the server sees the request on that IP; then `CYLWebHostMapping.stop()` and wait about 3 seconds. [CN] HTTPDNS（页面里没有，需要真实域名）：调用一次 `CYLWebHostMapping.setHostMappings`，打开该域名的页面，确认服务端在该 IP 收到请求；再 `stop()` 并等待约 3 秒。

[EN] Cases: A body (A1 text, A2 200 KB, A3 FormData, A4 fetch, A5 sync, A6 beacon, A7 form), B redirect (B1 302, B2 responseURL, B3 307, B4 fetch url, B5 cookie of the 302), C cookie and other origin (C1 Set-Cookie, C2 document.cookie hides HttpOnly, C3 script-set cookie, C4 deletion, C5 cross-origin body, C6 credentials rule, C7 cross-origin redirect, C8 app-set cookie), D events (D1 requestFailed, D2 sync order, D3 async order).
[CN] 用例：A body（A1 文本、A2 200 KB、A3 FormData、A4 fetch、A5 同步、A6 beacon、A7 表单），B 重定向（B1 302、B2 responseURL、B3 307、B4 fetch url、B5 302 的 cookie），C cookie 与跨域（C1 Set-Cookie、C2 document.cookie 不含 HttpOnly、C3 脚本设置的 cookie、C4 删除、C5 跨域 body、C6 凭据规则、C7 跨域重定向、C8 App 设置的 cookie），D 事件（D1 requestFailed、D2 同步顺序、D3 异步顺序）。

## 3. Acceptance score / 验收评分（100 分，60 通过）

| Part / 项 | Points / 分 | Passes when / 通过条件 |
|:---|:---:|:---|
| A Body (7 cases) | 25 | A1–A7 PASS: A1 4, A2 4, A3 4, A4 3, A5 3, A6 3, A7 4 |
| B Redirect (5 cases) | 20 | B1–B5 PASS, 4 each |
| C Cookie and other origin | 25 | C1–C7 PASS: C1 4, C2 3, C3 3, C4 3, C5 3, C6 4, C7 3. C8 2 (cookie get hook on by default, decided in §1) |
| D Events (3 cases) | 10 | D1 4, D2 3, D3 3 |
| Offline package | 10 | every line of the offline page is PASS |
| No side effect | 10 | the same page through the proxy row: A–D all PASS (4); an unmapped host loads while the proxy is on (3); after `stop()` plus about 3 s the mapped fake host fails and a normal host loads (3) |
| **Total** | **100** | **accepted at 90 or more; 60–89 accepted with a list of fixes; below 60 rejected** |

- **[EN]** Known limit for the row "No side effect", same on `master`: after `CYLWebHostMapping.stop()`, or after a
  change of the mapping, a host loaded before can load again over tunnels WebKit opened earlier; at least two more loads were
  seen on iOS 26.5. New tunnels are not made. The proxy documents that open tunnels keep running until one side closes.
- **[CN]** “No side effect” 一行的已知限制，`master` 相同：`CYLWebHostMapping.stop()` 之后，或修改映射之后，此前加载过的主机仍可经
  WebKit 先前打开的隧道再次加载；在 iOS 26.5 上观察到至少两次额外加载。不会建立新隧道。代理的文档说明已打开的隧道会保持到任一端关闭。
