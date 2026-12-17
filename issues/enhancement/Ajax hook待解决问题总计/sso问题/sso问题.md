<!-- CYL-TODO-BEGIN -->
> [!todo] TODO (2 of 17 steps open; re-checked 2026-12-13, task 21, third pass; 2026-12-17, task 30, fourth pass) / 复核后仍有 2 步未完成（共 17 步）（2026-12-17 第四轮复核，任务 30）
> 
> **Evaluation / 评估:** A debugging log of a single sign-on page: with cookies chosen by URL the login failed, with all cookies it worked. The first pass closed it with one path test of `fixRequest` and never replayed a redirect chain. The second pass replays a login chain over two hosts in both hook modes: 2 defects were found and fixed (a stale `Cookie` header carried across redirects; native XMLHttpRequest cookies missing in the web view's store). The note's own failing variant needs that login system and cannot be replayed here.
> 
> Rule for a closed step / 关闭步骤的规则：a test that ran (its name and platform), or, for a pure "record" step, the document row. "Code, untested" and "document only" are TODO. / 必须有实际运行过的测试（名称与平台）；纯“记录”类步骤以文档行为准。“有代码未测试”“只有文档”一律为 TODO。

| # | Platform | Step | Evidence | Status |
|:--|:--|:--|:--|:--|
| 1 | All | List the items without any private host name or cookie value: path matching of cookies, HttpOnly cookies, cookies saved during redirects | 本笔记“复核”一节的条目表（N1–N10） | done |
| 2 | iOS | Read how the core chooses cookies for a request (`fixRequest`, the cookie module) and write it in the row | 本笔记“复核”一节“内核如何选择 cookie” | done |
| 3 | iOS | Add a package test: a cookie with path `/cas` and one with `/cas/` are both sent to `/cas/login` | `testCookiesWithAndWithoutTrailingSlashPathAreSent`（仅 `fixRequest`）+ 登录链测试：path 为 `/idp` 与 `/idp/` 的两个 cookie 都到达 `/idp/login/check` | done |
| 4 | iOS | If the test shows a cookie is dropped, fix the path matching in the core | 发现并修复：重定向后的请求带着按第一个 URL 写入的旧 `Cookie` 头（身份提供方的 cookie 被发给业务站点；下一跳缺少重定向刚设置的 cookie）。修复位置：`CYLJSBridgeAjaxURLProtocol` 与 `CYLJSBridgeXMLHttpRequest` 的 `willPerformHTTPRedirection` （2026-12-17 复核，任务 30）：修复所在的 `CYLJSBridgeAjaxURLProtocol` 已移除；`CYLJSBridgeXMLHttpRequest` 的 `willPerformHTTPRedirection` 仍在，`testLoginChainThrough30xCarriesTheCookiesOfEveryHop` 系列（301 / 302 / 303 / 307 / 308）仍在 | done |
| 5 | iOS | Confirm `Set-Cookie` of every redirect hop is stored (301 / 302 / 303 path of the URL protocol) | `CYLWebViewControllerLoginRedirectTests`（默认模式）与 `CYLWebViewControllerLoginRedirectAjaxHookModeTests`（`.ajaxHook` 模式）各 7 项：301 / 302 / 303 / 307 / 308、XHR 登录、关闭 hook 后的 WebView 存储。首次运行 13 项失败 → 修复后全部通过 （2026-12-17 复核，任务 30）：`CYLWebViewControllerLoginRedirectAjaxHookModeTests` 类已不存在（只剩一种模式）；`CYLWebViewControllerLoginRedirectTests` 现有 7 项：301 / 302 / 303 / 307 / 308、XHR 登录、关闭 hook 后的 WebView 存储 | done |
| 6 | iOS | Write a FAQ entry "Single sign-on pages": what the hook does with cookies, how to switch the hook off for one web view | 记录类步骤 / record step: `docs/FAQ.md` “Single sign-on pages”（已按测试结果重写） | done |
| 7 | Android | Confirm the native Ajax module asks `CookieManager` per URL (the system does the path matching) and stores cookies on every redirect hop | 第三轮：真实 WebView 上跨两个主机的链路 `aRedirectChainOverTwoHostsSendsAndStoresTheCookiesOfEachHop`（127.0.0.1 → localhost → 127.0.0.1，每一跳只带该主机与 path 的 cookie；需要 `withCredentials = true`） | done |
| 8 | HarmonyOS | Record: ArkWeb sends cookies itself; nothing to add | 记录类步骤 / record step（阅读代码 + 模拟器运行）: 包内没有任何 cookie 代码（grep 无 `WebCookieManager`），重定向与 cookie 完全由 ArkWeb 处理，不涉及库代码。HarmonyOS 模拟器（Mate 70 Pro，未签名 HAP）运行确认：页面与服务端共用一个存储，下一个请求带上页面与服务端设置的 cookie，`HttpOnly` 对页面不可见。跨主机链路未单独运行（其中没有库代码） | done |
| 9 | Flutter | Record: Android core | Android 侧使用内核，第 7 行已关闭；Flutter 示例已在模拟器上运行（六项检查通过）。Flutter 的 iOS 侧尚未编写，属于包的范围，记录在 `docs/CrossPlatform.md` | done |
| 10 | React Native | Record: Android core | Android 侧使用内核，第 7 行已关闭；React Native 示例已在模拟器上运行（六项检查通过）。iOS 侧尚未编写，属于包的范围，记录在 `docs/CrossPlatform.md` | done |
| 11 | Mini Program | Record: not applicable | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 12 | All | Add the rows and platform verdicts to `docs/Enhancements.md`; close this note | 不能关闭：第 17 步仍未完成（第三轮复核，2026-12-13） | TODO |
| 13 | iOS | 两个存储不一致（笔记截图）：关闭 hook 后 App 的 cookie 复制到 WebView 存储，之后的导航带上它们 | `testCookiesOfTheChainAreInTheWebViewStoreOnceTheHookIsOff`（两种模式） | done |
| 14 | iOS | `.ajaxHook` 模式：原生 XHR 登录得到的 cookie 写入 WebView 存储 | `testLoginSentByXHRCarriesTheCookiesAfterTheRedirect`（`.ajaxHook` 模式） （2026-12-17 复核，任务 30）：`.ajaxHook` 模式现为唯一模式；`testLoginSentByXHRCarriesTheCookiesAfterTheRedirect` 仍在 | done |
| 15 | iOS | `Secure` cookie 在 https 下的发送（笔记中的票据与会话 cookie 都是 Secure） | 内核负责的部分（只是请求头，不需要 TLS）已测：`testSecureCookieAndTwoCookiesOfOneNameInTheRequestHeader`（https 请求头带 `Secure` cookie，http 不带；`fixRequest` 与注入脚本同样）。没有发出真实的 https 请求：TLS 传输由 `URLSession` 完成，不是内核代码；真实 TLS 登录仍是保留的限制（见 126 行与 `docs/Enhancements.md`） | done |
| 16 | iOS | 同一请求头中出现两个同名 cookie（笔记第二组日志） | `testSecureCookieAndTwoCookiesOfOneNameInTheRequestHeader`：path 不同的同名 cookie 各出现一次，path 长的在前（RFC 6265 5.4）；`docs/FAQ.md` Single sign-on pages | done |
| 17 | iOS | 笔记自身的失败变体（按 URL 过滤时登录失败） | 无法重放：需要原登录系统；本地链路在按 URL 选择 cookie 的现有实现下通过 （2026-12-17 复核，任务 30）：仍无法重放：需要原登录系统，仓库与环境中都没有；按 `docs` 的约定属于“不可复现，写明原因”，但笔记要求的是笔记自身的失败变体，故保持 TODO，由负责人决定是否以“不可复现”关闭 | TODO |

<!-- CYL-TODO-END -->
输入SSO账号密码好, 进行完整登陆后, 携带的cookie:
```
apdid=9e33fea0-0f17-4ef6-a384-d80020e182782b098990c663b8f94030d2a5bbd6ee00:1615622764:1; appver=1.0.0.13; c=a; countryCode=US; demo.api_st=CgtkZW1vLmFwaS5zdBKAAZUpL662Bs3xfkdxkSW-48gZmWLuD9oP-DUJnvmmpeWz2vMQaSwFOC0v9lzN6ysatCbKEDmQDsbJ4GlgT9ahe45HzDNMwYCE9CbEIi8UEWOscZTJU9VrH-1Gn2AbcinGV3R0jOoIuOZsAaqdM2FKnMVjSK_mq0HOkQ5-M0E9C3eNGhKChFl8WHRXhI-KQjfERVo-7wgiIMyh41GDvHmbFTMlsd-1xMatbs4tR6S4Y-DlOXOTK1cjKAowAQ; did=0000-1111-2222-3333; kpf=IPHONE; kpn=demo; language=en; lat=39%25C2%25B054%25E2%2580%25B227%25E2%2580%25B2%25E2%2580%25B2; lon=116%25C2%25B023%25E2%2580%25B217%25E2%2580%25B2; mod=x86_64; net=WIFI; sys=iOS_14.4; userId=446618; ver=1.0

apdid=9e33fea0-0f17-4ef6-a384-d80020e182782b098990c663b8f94030d2a5bbd6ee00:1615622764:1; appver=1.0.0.13; c=a; countryCode=US; demo.api_st=CgtkZW1vLmFwaS5zdBKAAZUpL662Bs3xfkdxkSW-48gZmWLuD9oP-DUJnvmmpeWz2vMQaSwFOC0v9lzN6ysatCbKEDmQDsbJ4GlgT9ahe45HzDNMwYCE9CbEIi8UEWOscZTJU9VrH-1Gn2AbcinGV3R0jOoIuOZsAaqdM2FKnMVjSK_mq0HOkQ5-M0E9C3eNGhKChFl8WHRXhI-KQjfERVo-7wgiIMyh41GDvHmbFTMlsd-1xMatbs4tR6S4Y-DlOXOTK1cjKAowAQ; did=0000-1111-2222-3333; kpf=IPHONE; kpn=demo; language=en; lat=39%25C2%25B054%25E2%2580%25B227%25E2%2580%25B2%25E2%2580%25B2; lon=116%25C2%25B023%25E2%2580%25B217%25E2%2580%25B2; mod=x86_64; net=WIFI; sys=iOS_14.4; userId=446618; ver=1.0
```
  
  
不区分URL返回cookie,全部返回, 正常显示:
```
accessproxy_session=73c06b4c-8ac9-454f-9657-457276485b4f; demo.api_st=CgtkZW1vLmFwaS5zdBKAAdksF8JBGhbJjEqFwTZB4mO2F-wax8-bS6lXjm61Slv68i0FY0Vujp412l6p9uR77X9XhTQxSTRSJNDgWE6Uxs4nj3szQWh-z3YBFTa-7cCgYQc1ooBhxE8Ytmc3gF2SQ2BeN0qNGsBczC4yjwRO5nri23N9eMkedeQ8OMgllwqUGhKlxZy1IoEts4lw1y61RiERu5AiIMhLko4X11JY2JIVXMcZKb3IRn6bwkyRhO9zApp4nnEoKAowAQ; lon=116%25C2%25B023%25E2%2580%25B217%25E2%2580%25B2; kpf=IPHONE; net=WIFI; appver=1.0.0.13; kpn=demo; c=a; countryCode=US; userId=446618; mod=x86_64; ver=1.0; language=en; did=0000-1111-2222-3333; sys=iOS_14.4; lat=39%25C2%25B054%25E2%2580%25B227%25E2%2580%25B2%25E2%2580%25B2; JSESSIONID=40F773C52D03E38D6FC9B53B71B15DA0; TGC=TGT-22-NdXIaDX1zhw4fr4kkD1ZRfdOGeJltsZy3uxoiIyqNRLQMvvAA0vySy8kaacL6eZB1mc-kssso; demo.api_st=CgtkZW1vLmFwaS5zdBKAAdksF8JBGhbJjEqFwTZB4mO2F-wax8-bS6lXjm61Slv68i0FY0Vujp412l6p9uR77X9XhTQxSTRSJNDgWE6Uxs4nj3szQWh-z3YBFTa-7cCgYQc1ooBhxE8Ytmc3gF2
```
  
![Untitled.png](assets/Untitled.png)
仅仅区分URL返回cookie, 无法显示:
  
```
JSESSIONID=8BDDD2D03A0B95509EAD226A6C59AD99; accessproxy_session=903618e2-d396-4c0f-b65b-2ca11276ee73; _did=web_471113126FF8B94; apdid=9e33fea0-0f17-4ef6-a384-d80020e182782b098990c663b8f94030d2a5bbd6ee00:1615622764:1
```
  
![Untitled 1.png](<assets/Untitled 1.png>)
cookie merge 方案
  
  
```
TGC=TGT-26-aEwLOlPnyhOI7t8zDKyvWY8DWoR4FCdiwseSw7XERLwaxJqR1JHrpD-neWbHNDkhxzo-kssso; accessproxy_session=71a2495f-0e93-4135-ae1f-5cbcff1981b9; JSESSIONID=CED4DB93258D3439E1799110748DAA11; Value=71a2495f-0e93-4135-ae1f-5cbcff1981b9; Name=accessproxy_session; apdid=05b409c7-28db-4006-9318-949c3c3d8d9b435978df26d6a1a13a52a0ca665aba95:1615624107:1
```
  
![Untitled 2.png](<assets/Untitled 2.png>)
  
  
  
  
  
```
JSESSIONID=EE22A0BB711E70D25EC807D20CF4B0E4; apdid=48873d09-8e7e-47db-9600-d51e186b1f23139acb61d53442afd755f03c94a489d2:1615627760:1; accessproxy_session=9775b043-8922-4c78-ad5e-f423d70088f5; appver=1.0.0.13; c=a; countryCode=US; demo.api_st=CgtkZW1vLmFwaS5zdBKAAVJmtF2p5br4ej0G1m5994nhKGpntg68-ZD0DnEqkraA-9a6awBRvTeR8NHa8OKHbF5wfjvfAFWyfMWObxe9HS0t7EhOk_4QGCTyWgX96USIP0CAGVJ0-D52RNdAwuKST8Pm5M2irwtBC2dRA2r0pzINo5P7gY-TJoQJjQ5-Iy92GhIz0Z2zLbGJyrQ5a2-yiTCb0ekiIHqZAfFnXtOQ-wKDE-Bah6qxGww_2-LT7FXqET-X2nqyKAowAQ; did=0000-1111-2222-3333; kpf=IPHONE; kpn=demo; language=en; lat=39%25C2%25B054%25E2%2580%25B227%25E2%2580%25B2%25E2%2580%25B2; lon=116%25C2%25B023%25E2%2580%25B217%25E2%2580%25B2; mod=x86_64; net=WIFI; sys=iOS_14.4; userId=446618; ver=1.0
```
  
  
  
```
Printing description of cookieWithoutHTTPONLY:
<__NSArrayM 0x600002f51230>(
<NSHTTPCookie
	version:0
	name:TGC
	value:TGT-72-nJIlR8Ik6cDVDixEd94O5ihQrK0pt6pqm6ryxTIpQwAJKBzuKNgfXadC-hC5F42-K8Q-kssso
	expiresDate:'2021-04-12 10:49:52 +0000'
	created:'2021-03-13 10:49:52 +0000'
	sessionOnly:FALSE
	domain:sso-dev.corp.kuaishou.com
	partition:none
	sameSite:none
	path:/cas/
	isSecure:TRUE
	isHTTPOnly: YES
 path:"/cas/" isSecure:TRUE isHTTPOnly: YES>,
<NSHTTPCookie
	version:0
	name:JSESSIONID
	value:35211071DAEDE96A203D35F831E59635
	expiresDate:'(null)'
	created:'2021-03-13 10:49:52 +0000'
	sessionOnly:TRUE
	domain:sso-dev.corp.kuaishou.com
	partition:none
	sameSite:none
	path:/cas
	isSecure:TRUE
	isHTTPOnly: YES
 path:"/cas" isSecure:TRUE isHTTPOnly: YES>,
<NSHTTPCookie
	version:0
	name:apdid
	value:5213440e-f989-4f16-a0f7-06d8fa4eefc93d1244c913716c8717d38f1e13708921:1615632592:1
	expiresDate:'2022-03-13 10:49:52 +0000'
	created:'2021-03-13 10:49:52 +0000'
	sessionOnly:FALSE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
	isHTTPOnly: YES
 path:"/" isSecure:FALSE isHTTPOnly: YES>,
<NSHTTPCookie
	version:0
	name:accessproxy_session
	value:de79966c-e7a5-4a2c-879d-ab8960b9194b
	expiresDate:'2021-03-13 22:49:52 +0000'
	created:'2021-03-13 10:49:52 +0000'
	sessionOnly:FALSE
	domain:.sso-dev.corp.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
	isHTTPOnly: YES
 path:"/" isSecure:FALSE isHTTPOnly: YES>,
<NSHTTPCookie
	version:0
	name:appver
	value:1.0.0.13
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:c
	value:a
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:countryCode
	value:US
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:demo.api_st
	value:CgtkZW1vLmFwaS5zdBKAAQxbWWFcI2Lp42iEwiXcc2nu0z9NxZg8eqKmbdGcCXx09Ee283UC6TONHXvsHg4_3s9qdXydcwgL0FfBjwQMQ99HFQ9HLIUpRi4AVb7WxTrMnEE90baOgj5MjsN4qj0cUYLKeJe0-UBa64q9_wCYD0imo1m9c29935KkITpzQTiXGhJCKeteoSQiWHGUv9m9PJFuIdUiIBEYTKXVckVtTD80p8qUoRIBR_f6UWjarlf02Xah2fc7KAowAQ
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:did
	value:0000-1111-2222-3333
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:kpf
	value:IPHONE
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:kpn
	value:demo
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:language
	value:en
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:lat
	value:39%25C2%25B054%25E2%2580%25B227%25E2%2580%25B2%25E2%2580%25B2
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:lon
	value:116%25C2%25B023%25E2%2580%25B217%25E2%2580%25B2
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:mod
	value:x86_64
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:net
	value:WIFI
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:sys
	value:iOS_14.4
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:userId
	value:446618
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>,
<NSHTTPCookie
	version:0
	name:ver
	value:1.0
	expiresDate:'(null)'
	created:'2021-03-13 10:49:27 +0000'
	sessionOnly:TRUE
	domain:.kuaishou.com
	partition:none
	sameSite:none
	path:/
	isSecure:FALSE
 path:"/" isSecure:FALSE>
)
```
[2021-03-15 22:45:34]
  
  
  
```
- (void)loadWithURLSessionWithRequest:(NSURLRequest *)request {
    NSURLSessionConfiguration *sessionConfig = [NSURLSessionConfiguration defaultSessionConfiguration];
    NSURLSession *newSession = [NSURLSession sessionWithConfiguration:sessionConfig delegate:self delegateQueue:nil];
    [[newSession dataTaskWithRequest:request completionHandler:^(NSData * _Nullable data, NSURLResponse * _Nullable response, NSError * _Nullable error) {
        if (error) {
//            completionHandler(request);
            return;
        }
        NSString *tmpHtml = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];

//        NSString * tmpHtml = [[NSAttributedString alloc] initWithData:data
//                                                              options:@{NSDocumentTypeDocumentAttribute: NSHTMLTextDocumentType,
//                                                                        NSCharacterEncodingDocumentAttribute: @(NSUTF8StringEncoding)}
//                                                   documentAttributes:nil error:nil];
        [self loadHTMLString:tmpHtml baseURL:response.URL];
//        completionHandler(request);

    }] resume];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest * _Nullable))completionHandler {

    // 同步服务器端响应头里的 Set-Cookie，既把 WKWebView cookie 同步到 NSHTTPCookieStorage。
//    NSHTTPURLResponse *response = (NSHTTPURLResponse *)response;
    NSArray *cookies = [NSHTTPCookie cookiesWithResponseHeaderFields:[response allHeaderFields] forURL:response.URL];
    for (NSHTTPCookie *cookie in cookies) {
        [[NSHTTPCookieStorage sharedHTTPCookieStorage] setCookie:cookie];
    }
    NSMutableURLRequest *newReq = [NSMutableURLRequest requestWithURL:request.URL];
    [KMYWKWebViewCookieManager syncRequestCookie:newReq];
    NSURLSessionConfiguration *sessionConfig = [NSURLSessionConfiguration defaultSessionConfiguration];
    NSURLSession *newSession = [NSURLSession sessionWithConfiguration:sessionConfig delegate:self delegateQueue:nil];
    [[newSession dataTaskWithRequest:newReq completionHandler:^(NSData * _Nullable data, NSURLResponse * _Nullable response, NSError * _Nullable error) {
        if (error) {
            completionHandler(request);
            return;
        }
        NSString *tmpHtml = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        [self loadHTMLString:tmpHtml baseURL:response.URL];
        completionHandler(request);
    }] resume];
//    let session = URLSession(configuration: sessionConfig, delegate: self, delegateQueue: nil)
//    sessionConfig.httpAdditionalHeaders = ["User-Agent" : "Mozilla/5.0 (iPhone; CPU iPhone OS 12_1_3 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/12.0 Mobile/15E148 Safari/604.1"]
//    session.dataTask(with: request) { (data, response, error) in
//         if let _ = error {
//
//         } else if let data = data, let tmpHtml = String(data: data, encoding: .utf8) {
//            DispatchQueue.main.async {
//                self.loadHTMLString(tmpHtml, baseURL: response?.url)
//            }
//        }
//    }.resume()

    // Identify the operation that runs this task and pass it the delegate method
//    NSOperation<SDWebImageDownloaderOperation> *dataOperation = [self operationWithTask:task];
//    if ([dataOperation respondsToSelector:@selector(URLSession:task:willPerformHTTPRedirection:newRequest:completionHandler:)]) {
//        [dataOperation URLSession:session task:task willPerformHTTPRedirection:response newRequest:request completionHandler:completionHandler];
//    } else {
//        if (completionHandler) {
//            completionHandler(request);
//        }
//    }
}
        // The original request was redirected but we still need to grab cookies

```

<!-- CYL-REVIEW-BEGIN -->
## 第三轮复核（2026-12-13，任务 21）

> 第三轮补齐了第二轮列出的实现与测试。本笔记开头的步骤表已按第三轮重新标记；下方“复核”一节是第二轮的记录，其中被第三轮改变的条目列在下面的“第三轮条目表”。
> 运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过；HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）。

### 第三轮条目表

| 条目 | 内容 | 第三轮的处理与代码 | 实际运行过的测试 | 状态 |
|:--|:--|:--|:--|:--|
| iOS | 见上 | 内核写入请求头的部分：https 带 `Secure` cookie、http 不带；同名不同 path 的 cookie 各出现一次，path 长的在前 | `testSecureCookieAndTwoCookiesOfOneNameInTheRequestHeader` | 完成（真实 TLS 登录与笔记的失败变体见步骤表第 17 行） |
| Android | `CookieManager` 单一存储；原生模块逐跳读写 | 真实 WebView 上跨两个主机的链路，每一跳只带该主机与 path 的 cookie | `aRedirectChainOverTwoHostsSendsAndStoresTheCookiesOfEachHop` | 完成 |
| HarmonyOS | `WebCookieManager` 单一存储 | 包内没有 cookie 代码，重定向与 cookie 由 ArkWeb 处理；模拟器确认页面与服务端共用一个存储 | 模拟器运行（记录请求的本地服务） | 完成（记录） |
| Flutter / React Native | Android 内核 | Android 内核（见 Android 行）；两个示例已在模拟器上运行 | 示例六项检查通过 | 完成 |

### 仍未完成 2 步（共 17 步）

| # | 平台 | 步骤 | 现状与所需 |
|:--|:--|:--|:--|
| 12 | All | Add the rows and platform verdicts to `docs/Enhancements.md`; close this note | 不能关闭：第 17 步仍未完成（第三轮复核，2026-12-13） |
| 17 | iOS | 笔记自身的失败变体（按 URL 过滤时登录失败） | 无法重放：需要原登录系统；本地链路在按 URL 选择 cookie 的现有实现下通过 |

## 复核（2026-12-13，任务 21）

> 复核方法：重读原文与全部图片，把每个条目对到代码（文件）与**实际运行过**的测试；没有运行证据的一律重新标为 TODO。运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过。HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）；Flutter / React Native 的 Android 侧示例已在模拟器上运行（第三轮）；它们的 iOS 侧尚未编写。

### 结论

第一轮标为“12/12 完成”不成立：证据只有一个不发请求的 path 测试。本轮在本地服务上重放了一条跨两个主机的登录链，**发现并修复 2 个内核缺陷**；仍有 8 行 TODO。

### 笔记中的条目

| # | 条目（位置） | 说明 |
|:--|:--|:--|
| N1 | 完整登录后携带的 cookie | 只有 App 注入的 cookie，缺票据、会话、代理会话 cookie |
| N2 | “不区分 URL 全部返回，正常显示” | 三个登录 cookie 都在；有一个 App cookie 重名 |
| N3 | “仅仅区分 URL 返回，无法显示” | 失败变体：缺票据 cookie 与上级域的 App cookie |
| N4 | “cookie merge 方案” | 出现名为 `Name` / `Value` 的 cookie，是实验代码把属性键当成了 cookie |
| N5 | 未标注的一组日志 | 无结论 |
| N6 | 存储转储（19 个 cookie） | 票据：path `/cas/`、Secure、HttpOnly、30 天；会话：path `/cas`、Secure、HttpOnly |
| N7 | 三张检查器截图 | 同名 cookie 在 WebView 存储与 App 存储中的属性不一致 |
| N8–N10 | `NSURLSession` + `loadHTMLString` 实验、每次重定向保存 cookie | 实验方案，内核未采用；“每跳保存 cookie”已实现 |

### 内核如何选择 cookie

- 默认模式（URLProtocol）：带请求 id 的请求由 `CYLJSBridgeAjaxURLProtocol` 发送，`CYLWebViewCookieManager.syncRequestCookie` 用 `HTTPCookieStorage.shared.cookies(for: url)` 写 `Cookie` 头；不带 id 的请求（导航、相对 URL 的 GET）由 App 进程默认加载器发送，同样读取 App 存储。WebView 自己的存储在 hook 开启期间不被写入。
- `.ajaxHook` 模式：XHR 由 `CYLJSBridgeXMLHttpRequest` 发送；导航由 WebKit 用自己的存储完成。
- `fixRequest` 只用于 `target=_blank`。

### 重放的登录链（测试服务，主机名与 cookie 名均为中性名称）

```
GET  A/app                → 302 → B/idp/login
GET  B/idp/login          → 200，Set-Cookie: cylSess=1; Path=/idp; HttpOnly
POST B/idp/login?s=<码>   → <码> → A/app/ticket，同时：
       Set-Cookie: cylTicket=1; Path=/idp/; HttpOnly; Expires=…
       Set-Cookie: cylProxy=1; Path=/; HttpOnly; Max-Age=3600
       Set-Cookie: cylSecure=1; Path=/; Secure
     A/app/ticket         → 303 → /app/home，Set-Cookie: cylApp=1; Path=/; HttpOnly
     location.href = B/idp/login/check   （用脚本跳转，不用 webView.load）
```

| 验收标准 | 修复前 | 修复后 |
|:--|:--|:--|
| 登录 POST 带 `cylSess` | 通过 | 通过 |
| `A/app/ticket` 不带 B 的任何 cookie | **失败**：带了 `cylSess` | 通过 |
| `A/app/home` 带 `cylApp` | **失败**：带的是旧请求头 | 通过 |
| 之后访问 `B/idp/login/check` 带 `cylSess`、`cylTicket`、`cylProxy`，不带 `cylSecure`（http） | 通过 | 通过 |
| `document.cookie` 看不到 HttpOnly cookie | 通过 | 通过 |
| App 存储中 path、HttpOnly、过期时间正确 | 通过 | 通过 |
| XHR 登录后重定向的下一跳带 `cylTicket`、`cylProxy` | **失败**（两种模式） | 通过 |
| `.ajaxHook` 模式下 XHR 登录后的页面导航带这些 cookie | **失败** | 通过 |

### 修复代码

```swift
// CYLJSBridgeAjaxURLProtocol.swift
CYLWebViewCookieManager.storeCookies(of: response)            // 先保存本跳的 Set-Cookie（所有状态码）
mutableRequest.setValue(nil, forHTTPHeaderField: "Cookie")    // 去掉按第一个 URL 写入的请求头
if response.statusCode == 307 || response.statusCode == 308 {
    CYLWebViewCookieManager.syncRequestCookie(mutableRequest) // 仍由本 session 跟随：按新 URL 重写
    completionHandler(mutableRequest as URLRequest)
    return
}
// 301 / 302 / 303 交回 WebView：之后每一跳由默认加载器从存储读取 cookie

// CYLJSBridgeXMLHttpRequest.swift（.ajaxHook 模式）新增 willPerformHTTPRedirection，
// 并把原生请求收到的 cookie 同时写入 WebView 的存储：
store.setCookie(cookie, completionHandler: nil)
```

### 各平台

| 平台 | 处理 | 测试 | 状态 |
|:--|:--|:--|:--|
| iOS | 见上 | 14 项登录链测试 + 1 项 path 测试 | 完成；https 下的 Secure、同名 cookie 为 TODO（第二轮的记录；现状见上方第三轮条目表 iOS） |
| Android | `CookieManager` 单一存储；原生模块逐跳读写 | JVM 单元测试（假存储，302）；`CYLWebViewCookieInstrumentedTest` 7 项（单跳） | 跨主机登录链 TODO（第二轮的记录；现状见上方第三轮条目表 Android） |
| HarmonyOS | `WebCookieManager` 单一存储 | 未运行 | TODO（第二轮的记录；现状见上方第三轮条目表 HarmonyOS） |
| Flutter / React Native | Android 内核 | 未运行 | TODO（第二轮的记录；现状见上方第三轮条目表 Flutter / React Native） |
| 小程序 | 不适用：cookie 属于微信 | — | 不适用 |
<!-- CYL-REVIEW-END -->
