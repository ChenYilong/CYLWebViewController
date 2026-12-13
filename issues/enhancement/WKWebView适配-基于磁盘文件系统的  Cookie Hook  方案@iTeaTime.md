<!-- CYL-TODO-BEGIN -->
> [!todo] TODO (2 of 14 steps open; re-checked 2026-12-13, task 21, third pass) / 复核后仍有 2 步未完成（共 14 步）
> 
> **Evaluation / 评估:** Cookie sync between the WebKit process and the app: the cookie file on disk with a private API (declined), the `document.cookie` hook, session cookies. Re-checked in task 21: the hook is now tested from a page in both directions and a wrong default path was fixed; the Android `flush()` step had no test and is open again.
> 
> Rule for a closed step / 关闭步骤的规则：a test that ran (its name and platform), or, for a pure "record" step, the document row. "Code, untested" and "document only" are TODO. / 必须有实际运行过的测试（名称与平台）；纯“记录”类步骤以文档行为准。“有代码未测试”“只有文档”一律为 TODO。

| # | Platform | Step | Evidence | Status |
|:--|:--|:--|:--|:--|
| 1 | All | List the items: disk sync with `_saveCookies`, `document.cookie` hook, sync after a native response, session cookies, cleanup on exit | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 2 | iOS | Confirm the `document.cookie` set / get hook is in the core (`CYLJSBridgeCookieHook.ts`, `enableCookieSetHook`, `enableCookieGetHook`) | `testCookieSetByThePageReachesTheAppStoreThroughTheHook`、`testCookieSetByTheAppIsReadByThePageThroughTheHook`、`testCookieSetInASubdirectoryGetsThatDirectoryAsItsPath`（第一轮只引用文档） | done |
| 3 | iOS | Keep the verdict on `Cookies.binarycookies` and `_saveCookies`: declined, public `WKHTTPCookieStore` is used; no private API added | 记录类步骤 / record step: 源码中没有 `_saveCookies` 与 `Cookies.binarycookies`（grep）；`docs/Enhancements.md` 对应行 | done |
| 4 | iOS | Add a package test: a session cookie (no expiry) set by the page reaches `HTTPCookieStorage` after navigation, with no fake expiry | `testSessionCookieSetByThePageReachesTheAppStore` passes (iOS 26.5 simulator) | done |
| 5 | iOS | Write the result of that test in the row "session cookies" (the 24 hour trick and the exit cleanup are not needed, or are) | 记录类步骤 / record step（无需测试，以文档行为准）: row "Session cookies": not needed, the cookie arrives as a session cookie | done |
| 6 | Android | Confirm the native Ajax module stores `Set-Cookie` in `CookieManager` and reads it back (session cookies included) | Android unit test `cookiesAreSentFromTheStoreAndSavedToIt` | done |
| 7 | Android | Make cookies written by the native Ajax module durable: call `CookieManager.flush()` after storing a response cookie | 第三轮：`scripts/android-cookie-restart-test.sh`（写入阶段杀死自身进程，新进程读到 `cylDurable=1`，未 flush 的对照 cookie 丢失）。未试过设备重启 | done |
| 8 | HarmonyOS | Record the equivalent: `WebCookieManager` (`configCookieSync`, `saveCookieAsync`); no page hook is needed | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 9 | Flutter | Record: Android core; the Dart side adds nothing | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 10 | React Native | Record: Android core; the JavaScript side adds nothing | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 11 | Mini Program | Record: not applicable, `web-view` cookies belong to WeChat | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 12 | All | Add the cookie rows and platform verdicts to `docs/Enhancements.md`; close this note | 不能关闭：第 14 步仍未完成（第三轮复核，2026-12-13） | TODO |
| 13 | Android | Prove on a real WebView that the note's problems do not exist on Android and that the native `ajax` module shares cookies with the page (added after the owner's review: the rows above for the other platforms had a document as their only evidence) | `CYLWebViewCookieInstrumentedTest`: 7 tests pass on an Android 15 emulator (WebView 124); section "其他端的处理" at the end of this file | done |
| 14 | HarmonyOS | Run the same four cases (page to app, app to page, session cookie, hooks off) on a device | HarmonyOS 模拟器（Mate 70 Pro，未签名 HAP）已运行（hook 关闭）：页面设置的 cookie 随下一个请求到达服务端，服务端设置的 cookie 页面可读，`HttpOnly` 对页面不可见。发现缺口：`aa force-stop` 之后 cookie（含 `max-age=3600`）丢失，原因未确定；需要调用 `WebCookieManager.saveCookieAsync()` 的构建与正常退出的对照。未提交：该包属于另一个会话 | TODO |

<!-- CYL-TODO-END -->
[2020-10-29 22:12:24]
## 基于磁盘文件系统的 Cookie Hook 方案
  
为什么要基于磁盘进行cookie同步?为什么要涉及私有API?
因为涉及到了跨进程通信: 涉及WK进程、主进程;
如果所有 Cookie 操作都是在同一个进程内部，那么使用 `NSHTTPCookieStorage` 、 `WKHTTPCookieStore` (iOS11+)等公开API即可,
不用`_saveCookies`这个私有api，同一个进程会有内存缓存。
  
我们的最终目的:WK进程、主进程 总是保持cookie一致;
那么我们将需要解决的问题进行拆分:
## 问题一：如何从wk进程到主进程进行cookie同步
  
整体思路:
`WKWebView`实例不会将Cookie自动同步到主进程。只有主进程的cookie才会自动同步到wk进程，但是有延时。
~~`WKWebView`实例会将Cookie存储于主进程的NSHTTPCookieStorage中，但存储时机有延迟.~~
`WKWebView`实例会将Cookie实时保存在了 `Cookies.binarycookies` 里, 产生了cookie不同步的问题.需要及时进行同步操作.所以可以从磁盘文件中读取并同步到NSHTTPCookieStorage.
方法: merge `Cookies.binarycookies`(wk进程cookie文件) 内容到主进程的`NSHTTPCookieStorage` .
  
`Cookies.binarycookies`(wk进程cookie文件)可以通过 hook `containerURLForSecurityApplicationGroupIdentifier` 拿到，通过处理可以拿到WK对应的 `NSHTTPCookieStorage` , 这时将WK对应的`NSHTTPCookieStorage` merge 到主进程对应的`NSHTTPCookieStorage` ,
然后通过`_saveCookies` 进行磁盘操作,
这样就同步保持一致;
  
下面详细介绍下代码:
  
WK 的 cookies 存储的文件是 Cookies.binarycookies.
如何把 WK cookie 同步到主进程 (NSHTTPCookieStorage):
  
1. 如何获取：
    
    ```objectivec
    [NSHTTPCookieStorage sharedCookieStorageForGroupContainerIdentifier:@"xxgroupIdentifier"]; //iOS9+
    ```
    
    底层会调用
    
    ```objectivec
    [NSFileManager containerURLForSecurityApplicationGroupIdentifier:@"xxgroupIdentifier"];//iOS7+
    ```
    
    所以可以hook这个方法，根据指定的 identifier 来获取WK的 cookies文件
    
    ```objectivec
    - (NSURL *)hook_containerURLForSecurityApplicationGroupIdentifier:(NSString *)identifier {
        if ([identifier isEqualToString:@"WKCookies"]) {//这个identifier根据自己的项目情况来自定义
            return [NSURL fileURLWithPath:[NSHomeDirectory() stringByAppendingPathComponent:@"Cookies.binarycookies"]];
        }
        return [self hook_containerURLForSecurityApplicationGroupIdentifier:identifier];
    }
    ```
    
2. 获取到之后，就按照正常NSHTTPCookieStorage对象操作同步就好
3. 同步完成如何保证立马写入磁盘：调用私有api: NSHTTPCookieStorage 同步 cookie 到 WK cookie;
    
    ```objectivec
    NSHTTPCookieStorage._saveCookies
    ```
    
  
下面详细介绍下基于前端 Cookie Hook 的 Cookie 同步方案
  
## 什么时候需要同步cookie
  
如何确定需要进行WK进程到主进程的cookie同步的时机?
  
需要在h5 的 cookies改变时,因为是在wk进程, 网络拦截之后, 请求是在主进程了, WK进程需要及时拿到最新的 set cookies 数据.
  
cookie hook方案主要是为了解决 cookie 不同步的问题, 因为cookie处理是独立进程, 和主进程不能及时同步. 需要cookie hook达到及时进行主进程cookie同步效果.
1. 在主进程接到服务端 response 的时候就马上调用一次同步cookie的接口, 这样cookie就能及时同步到WK进程中, document.cookie就能及时访问到新增加的cookie
2. 重写cookie 的get 和set 方法, 在js 端有cookie 发生改变的时候, 通过 jsbridge 发送到主进程, 把这个 cookie 也写到主进程一份 (可以基于JS注入 通过JSBridge交互)
  
hook 前端，发现前端有cookies改变，就通知主进程更新一下
具体 Cookie Hook 方案如何 Hook setCookie 方法的代码:
  
代码来自节选自清谈群友@[karosLi](https://github.com/karosLi/KKJSBridge/commit/a451088cbe178ef3b43667ec0498c5378121de65) 的开源库 h[ttps://github.com/karosLi/KKJSBridge/](https://github.com/karosLi/KKJSBridge/commit/a451088cbe178ef3b43667ec0498c5378121de65)
```jsx
/**
     * hook document.cookie
     */
    class _COOKIE {
      // 静态属性和方法
      public static readonly moduleName: string = 'cookie';
      /**
       * 通过重新定义 cookie 属性来进行 cookie hook
       */
      public static hookCookie: Function = () => {
        try {
          var cookieDesc = Object.getOwnPropertyDescriptor(Document.prototype, 'cookie') ||
                       Object.getOwnPropertyDescriptor(HTMLDocument.prototype, 'cookie');
          if (cookieDesc && cookieDesc.configurable) {
              Object.defineProperty(document, 'cookie', {
                configurable: true,
                enumerable: true,
                get: function () {
                  // console.log('getCookie');
                  return cookieDesc.get.call(document);
                },
                set: function (val) {
                  // console.log('setCookie');
                  cookieDesc.set.call(document, val);
                  window.YourJSBridge.call(_COOKIE.moduleName, 'setCookie', {
                    "cookie" : val
                  });
                }
              });
          }
        } catch(e) {
          console.log('this browser does not support reconfigure document.cookie property', e);
        }
      };
    }
  
    window._COOKIE = _COOKIE;
    window._COOKIE.hookCookie();
```
  
## 问题二：如何从主进程到wk进程进行cookie同步
  
从主进程copy到wk进程同步, 在iOS11+里 copy NSHTTPCookieStorage 到 WKHTTPCookieStore就可以.
  
iOS11- 方案:
通过与上文相同的方法拿到`Cookies.binarycookies`(wk进程cookie文件), 通过处理可以拿到WK对应的 `NSHTTPCookieStorage` 对象, 让将主进程的`NSHTTPCookieStorage` 对象 merge 到 WK进程的`NSHTTPCookieStorage` 对象,
然后通过`_saveCookies` 进行磁盘操作,
这样就同步保持一致;
  
## 同步cookies的注意点
1. 在写入过程中session cookies., 无法写入磁盘并生效 所以需要在写入前临时把 session cookies 转换成持久化 cookies
    
    ```java
        NSMutableDictionary *cookieProperties = [[cookie properties] mutableCopy];
        if (![cookieProperties objectForKey:NSHTTPCookieExpires]) {
            // 设置超时时间
            [cookieProperties setObject:[NSDate dateWithTimeInterval:60*60*24 sinceDate:[NSDate date]]  forKey:NSHTTPCookieExpires];
            // 移除session Cookie 的标记
            [cookieProperties removeObjectForKey:NSHTTPCookieDiscard];
            //添加一个柿记，以后删除需要用到
            [cookieProperties setObject:WKFakeCookies forKey:NSHTTPCookieComment];
        }
    ```
    
2. 在app退出时, 需要手动清除这些 session cookies
    
    ```java
        NSMutableDictionary *cookieProperties = [[cookie properties] mutableCopy];
        if ([[cookie comment] isEqualToString:WKFakeCookies]) {
            //移除过期时间
            [cookieProperties removeObjectForKey:NSHTTPCookieExpires];
            [cookieProperties removeObjectForKey:NSHTTPCookieComment];
        }
    ```
    
  
## 脑图(暂未更新)
![Untitled.png](assets/Untitled.png)

<!-- CYL-ANSWER-BEGIN -->
## 其他端的处理：是否存在同样的问题、如何解决、代码、验收标准、测试用例 (2026-12-13)

> [!note] 先说结论
> 本笔记的代码全部是 iOS 的，因为问题本身是 iOS 特有的：WKWebView 的页面在 WebContent/Networking 进程里有一份 Cookie，App 进程的 `NSHTTPCookieStorage` 是另一份，两份之间要靠代码同步。
> **Android 与 HarmonyOS 的 WebView 和 App 共用同一份 Cookie 存储，笔记里的“问题一、问题二”在这两端不存在**，所以不需要 `document.cookie` hook，不需要读磁盘文件，也不需要私有 API。但“session cookie 不落盘”“原生请求与页面共用 Cookie”这两点在其他端仍然要处理。
> 此前我只在 `docs/Enhancements.md` 里写了一行结论就把其他端标成 done，没有任何真实 WebView 上的测试。本次在 Android 真实 WebView 上补了 7 个测试并全部通过；HarmonyOS 只核对了 SDK 里的 API，**没有在设备上测试**，顶部表格为它新增的一步保持 TODO。

### 各端总表

| 笔记中的问题 | iOS（笔记原文针对的平台） | Android | HarmonyOS | Flutter | React Native | 小程序 |
|:--|:--|:--|:--|:--|:--|:--|
| 问题一：页面 → App 的 Cookie 同步 | 存在。`document.cookie` set hook + 页面跳转时复制 `WKHTTPCookieStore` | **不存在**：同一份 `CookieManager`。已测试 | 设计上不存在：同一份 `WebCookieManager`。未在设备上测试 | Android 用 Android 核心；iOS 端尚未可用 | Android 用 Android 核心；iOS 端尚未编写 | 不适用 |
| 问题二：App → 页面的 Cookie 同步 | 存在。`WKHTTPCookieStore.setCookie` + 文档开始时注入的 Cookie 脚本 | **不存在**。已测试 | 设计上不存在。未在设备上测试 | 同上 | 同上 | 不适用 |
| 同步时机：原生收到响应后页面要立刻看到 | 存在。请求被拦截后由 App 进程发出 | 仅在开启 `enableAjaxHook` 时相关；原生模块直接读写 `CookieManager`。已测试 | 没有请求 hook，请求由 ArkWeb 自己发出 | 同上 | 同上 | 不适用 |
| session cookie 无法落盘（24 小时技巧 + 退出清理） | 不需要：公开 API 能同步 session cookie，且保持为 session cookie | 不需要：session cookie 在内存中共享，进程结束即消失（与浏览器一致）。已测试 | 同 Android（`clearSessionCookieSync` 单独清除）。未测试 | 同上 | 同上 | 不适用 |
| 读磁盘 `Cookies.binarycookies` + `_saveCookies` 私有 API | 不采用（库的最低版本已有 `WKHTTPCookieStore`） | 不存在该文件；落盘用公开的 `CookieManager.flush()` | 落盘用公开的 `saveCookieAsync()` | 同上 | 同上 | 不适用 |

### Android

**问题是否存在**：页面与 App 之间不存在。`android.webkit.CookieManager` 是进程内唯一的 Cookie 存储，页面的 `document.cookie`、WebView 自己的网络请求、App 调用的 `CookieManager.getCookie/setCookie` 读写的都是它。

**Android 上真正要处理的三件事**：

1. **不能照搬 iOS 的 hook。** 桥接脚本与 iOS 共用，其中的 `document.cookie` hook 在 Android 上必须关闭，否则每次读写 Cookie 都会多一次无意义的原生调用。处理：非 iOS 平台在桥接脚本后追加一段尾部脚本（`CrossPlatform/bridge-js/CYLJSBridgeTail.js`，打包进 `Example-Android/cylwebview/src/main/assets/cylwebview/CYLJSBridge.js`）：

   ```js
   (function () {
     if (window.CYLJSBridgeConfig) {
       window.CYLJSBridgeConfig.enableCookieSetHook(false);
       window.CYLJSBridgeConfig.enableCookieGetHook(false);
     }
   })();
   ```

2. **原生代发的请求要和页面共用 Cookie。** 这是 Android 上与笔记“什么时候需要同步”对应的部分：开启 `CYLJSBridgeConfig(enableAjaxHook = true)` 后，页面的 XHR/fetch 由原生 `HttpURLConnection` 发出，它默认不认识 WebView 的 Cookie。处理：原生模块通过 `CYLJSBridgeAjaxCookieStore` 读写 `CookieManager`（`Example-Android/cylwebview/src/main/kotlin/com/cyl/webview/CYLJSBridgeAjaxCookieStore.kt`）：

   ```kotlin
   class CYLJSBridgeWebKitCookieStore : CYLJSBridgeAjaxCookieStore {
       // 发请求前：取页面的 Cookie 作为 Cookie 请求头
       override fun cookieHeader(url: String): String? =
           CookieManager.getInstance().getCookie(url)?.takeIf { it.isNotEmpty() }

       // 收到响应（含每一跳重定向）后：把 Set-Cookie 写回同一份存储，页面立刻可见
       override fun setCookie(url: String, setCookieHeader: String) {
           CookieManager.getInstance().setCookie(url, setCookieHeader)
           CookieManager.getInstance().flush()   // 立刻落盘，对应笔记里 _saveCookies 的作用，但用的是公开 API
       }
   }
   ```

3. **落盘。** `CookieManager` 的持久化 Cookie 是异步写盘的，进程被杀可能丢失最近的写入。处理：上面的 `flush()`。session cookie 不会落盘，这是预期行为，不需要笔记里“改成 24 小时过期、退出时再清掉”的做法。

**验收标准与测试用例**（`Example-Android/cylwebview/src/androidTest/kotlin/com/cyl/webview/CYLWebViewCookieInstrumentedTest.kt`，真实 WebView，设备内起一个 127.0.0.1 的 HTTP 服务）：

| 测试用例 | 对应笔记 | 验收标准 | 结果 |
|:--|:--|:--|:--|
| `theCookieHooksOfTheIOSCoreAreOff` | Cookie Hook 方案 | 页面里 `CYLJSBridgeConfig.cookieSetHook` 与 `cookieGetHook` 都为 false | 通过 |
| `aCookieSetByThePageIsInTheAppStoreAtOnce` | 问题一 | 页面执行 `document.cookie = 'cylPage=1'` 后，`CookieManager.getCookie(url)` 立刻包含它，中间没有任何同步代码 | 通过 |
| `aCookieSetByTheAppIsSeenByThePageAtOnce` | 问题二 | App 调用 `CookieManager.setCookie` 后，页面的 `document.cookie` 立刻包含它 | 通过 |
| `aSessionCookieIsSharedAndStaysASessionCookie` | 注意点 1、2 | 响应设置的无过期时间 Cookie 两侧都可见；`removeSessionCookies` 只删掉它，带过期时间的保留（说明它仍是 session cookie，没有被伪造过期时间） | 通过 |
| `aRequestSentByNativeCodeSharesCookiesWithThePage` | 什么时候需要同步 | 开启 `enableAjaxHook`：原生发出的请求带有页面设置的 Cookie；响应的 `Set-Cookie` 在请求结束时已在 `document.cookie` 与 `CookieManager` 中 | 通过 |
| `aCookieDeletedByAResponseIsGoneOnBothSides` | （Ajax hook 笔记的 Set-Cookie 删除问题） | 原生请求收到 `Max-Age=0` 后，页面、App、下一个请求三处都不再有该 Cookie | 通过 |
| `anHttpOnlyCookieIsInTheStoreAndHiddenFromThePage` | HttpOnly | HttpOnly Cookie 在 App 存储中并随原生请求发出，页面脚本读不到 | 通过 |

运行环境：Android 15 模拟器（API 35），系统 WebView 124。命令：`gradle -p Example-Android :cylwebview:connectedDebugAndroidTest`，7 个测试，0 失败。另有 JVM 单元测试 `cookiesAreSentFromTheStoreAndSavedToIt`、`aRedirect302TurnsAPostIntoAGetAndKeepsItsCookie`（用假的 Cookie 存储验证原生模块的读写时机，54 个单元测试 0 失败）。

**未覆盖**：`flush()` 之后杀进程再启动、Cookie 是否仍在（需要重启 App 的测试，没有做）；第三方 Cookie（`setAcceptThirdPartyCookies`）；App 自己的 OkHttp 等网络库与 WebView 之间的 Cookie 同步——这是 Android 上与 iOS“两份存储”最像的情况，但它在本库之外，本库没有处理，宿主需要给自己的网络库接一个基于 `CookieManager` 的 CookieJar。

### HarmonyOS

**问题是否存在**：设计上不存在。ArkWeb 的页面与 App 通过 `webview.WebCookieManager` 读写同一份存储。下面的 API 名称已对照本机 SDK（API 20 的 `@ohos.web.webview.d.ts`）核实，不是凭记忆写的：

```ts
import { webview } from '@kit.ArkWeb';

// App → 页面（对应问题二）：写入后页面的 document.cookie 可见
webview.WebCookieManager.configCookieSync('https://example.com', 'token=1; Path=/');

// 页面 → App（对应问题一）：直接读，不需要 hook
const cookies: string = webview.WebCookieManager.fetchCookieSync('https://example.com');

// 落盘（对应 _saveCookies，但是公开 API）
await webview.WebCookieManager.saveCookieAsync();

// 只清 session cookie（对应“退出时清除 session cookies”）
webview.WebCookieManager.clearSessionCookieSync();
```

**本库的处理**：与 Android 相同的尾部脚本关闭两个 Cookie hook（`CrossPlatform/harmonyos-cylwebview/cylwebview/src/main/resources/rawfile/cylwebview/CYLJSBridge.js`）；本库在 HarmonyOS 上没有请求 hook，请求由 ArkWeb 自己发出，所以没有“原生代发请求要共用 Cookie”的问题，核心里没有 Cookie 相关代码。

**验收标准**（与 Android 的前四个用例相同）：页面写、App 读得到；App 写、页面读得到；session cookie 两侧可见且 `clearSessionCookieSync` 只清它；两个 hook 为 false。

**测试情况**：只有演示页面的 `cookie` 自检（页面内 `document.cookie` 写入后读回）于 2026-12-12 在 Mate 70 Pro 模拟器上经 http 通过。**页面与 App 之间的四个用例没有在设备上运行**，该包也没有设备测试工程（没有 `ohosTest`）。这一步在顶部表格中保持 TODO。

### Flutter

- Android：`CYLFlutterWebView.kt` 内嵌的就是 Android 核心（`com.cyl.webview`），Dart 侧只把 `enableAjaxHook` 传下去，Cookie 行为与上面的 Android 完全相同，Dart 侧没有 Cookie 代码。

  ```dart
  CYLWebView(
    controller: controller,
    enableAjaxHook: true, // 原生代发请求，读写 WebView 的 CookieManager
  )
  ```

- iOS：**该包的 iOS 端尚未可用**：`ios/` 目录已有插件骨架，但 Dart 组件在非 Android 平台只显示一段文字（见 `lib/src/cyl_web_view.dart` 的类注释）。接通后内嵌的是 iOS 核心，笔记里的 iOS 方案（hook + `WKHTTPCookieStore`）会原样生效，目前没有可测的东西。
- 测试情况：没有 Flutter 自己的 Cookie 测试；依据是它使用的 Android 核心已通过上面 7 个用例，以及演示页面的 `cookie` 自检在 Flutter Android 示例里经 http 为 true（2026-12-12）。

### React Native

- Android：view manager 内嵌 Android 核心，同 Flutter。
- iOS：**该包的 iOS 端尚未编写**（`CrossPlatform/react-native-cylwebview/ios/README.md` 标为 TODO，`CYLWebView` 在 iOS 上会抛错），所以 iOS 上目前谈不上 Cookie 处理。
- 测试情况：同 Flutter，只有演示页面的 `cookie` 自检。

### 微信小程序

不适用。`web-view` 组件里页面的 Cookie 属于微信内置的浏览器内核，小程序没有任何读写它的 API，小程序自己的 `wx.request` 也不带这些 Cookie。需要共享登录态时，只能由小程序把凭证放在 `web-view` 的 `src` 查询参数里传给页面（或页面通过 `wx.miniProgram.postMessage` 传回），本库没有、也无法提供 Cookie 同步。没有测试用例。

### iOS 对照（笔记原文各点现在的处理与测试）

| 笔记中的点 | 现在的处理 | 测试 |
|:--|:--|:--|
| 页面改 Cookie 时通知主进程（`document.cookie` set hook） | `TS/src/hook/CYLJSBridgeCookieHook.ts`，`enableCookieSetHook` | `testCookieScriptIsNotDuplicated` 等 |
| 主进程收到响应后同步 | 请求被拦截后由 App 进程发出，`HTTPCookieStorage` 是唯一来源 | `testCookieDeletedBySetCookieIsNotSentAgain`、`testCookieEmptiedBySetCookieIsSentEmpty`、`testCookieSetByA307ResponseIsSaved` |
| WK → 主进程 | 页面跳转时复制 `WKHTTPCookieStore`（公开 API） | `testSessionCookieSetByThePageReachesTheAppStore` |
| session cookie 改成 24 小时 | 不需要 | 同上：Cookie 以 session cookie 的形式到达，没有伪造过期时间 |
| `Cookies.binarycookies` + `_saveCookies` | 不采用 | 无（没有代码） |

### 仍未验证

- HarmonyOS 的页面与 App 之间的 Cookie 用例没有在设备上运行。
- Flutter、React Native 没有各自的 Cookie 测试，结论来自它们内嵌的 Android 核心。
- Android 的测试只在一个模拟器（Android 15，WebView 124）上运行过，没有真机、没有旧版本系统的结果。
<!-- CYL-ANSWER-END -->

<!-- CYL-REVIEW-BEGIN -->
## 第三轮复核（2026-12-13，任务 21）

> 第三轮补齐了第二轮列出的实现与测试。本笔记开头的步骤表已按第三轮重新标记；下方“复核”一节是第二轮的记录，其中被第三轮改变的条目列在下面的“第三轮条目表”。
> 运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过；HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）。

### 第三轮条目表

| 条目 | 内容 | 第三轮的处理与代码 | 实际运行过的测试 | 状态 |
|:--|:--|:--|:--|:--|
| 5 | 原生请求响应后的同步 | Android：`CookieManager.flush()` 的效果用两个进程验证 | `scripts/android-cookie-restart-test.sh`（新进程读到 cookie，未 flush 的对照 cookie 丢失） | 完成（未试设备重启） |

### 仍未完成 2 步（共 14 步）

| # | 平台 | 步骤 | 现状与所需 |
|:--|:--|:--|:--|
| 12 | All | Add the cookie rows and platform verdicts to `docs/Enhancements.md`; close this note | 不能关闭：第 14 步仍未完成（第三轮复核，2026-12-13） |
| 14 | HarmonyOS | Run the same four cases (page to app, app to page, session cookie, hooks off) on a device | HarmonyOS 模拟器（Mate 70 Pro，未签名 HAP）已运行（hook 关闭）：页面设置的 cookie 随下一个请求到达服务端，服务端设置的 cookie 页面可读，`HttpOnly` 对页面不可见。发现缺口：`aa force-stop` 之后 cookie（含 `max-age=3600`）丢失，原因未确定；需要调用 `WebCookieManager.saveCookieAsync()` 的构建与正常退出的对照。未提交：该包属于另一个会话 |

## 复核（2026-12-13，任务 21）

> 复核方法：重读原文与全部图片，把每个条目对到代码（文件）与**实际运行过**的测试；没有运行证据的一律重新标为 TODO。运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过。HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）；Flutter / React Native 的 Android 侧示例已在模拟器上运行（第三轮）；它们的 iOS 侧尚未编写。

### 结论

第一轮第 2 步“确认 hook 在内核中”只引用了文档；本轮补了由页面驱动的三项测试，并由此**发现并修复 1 个缺陷**（`document.cookie = 'a=1'` 的缺省 path 原为 "/"，现为页面目录，避免两个存储里出现同名不同 path 的 cookie）。第 7 步（Android `flush()`）没有测试，重新标为 TODO。

| # | 条目 | iOS | Android | 其他端 | 验收标准 | 测试（已运行） | 状态 |
|:--|:--|:--|:--|:--|:--|:--|:--|
| 1 | WK 进程 → 主进程：hook `document.cookie` 的 set | `CYLJSBridgeCookieHook.ts` + `CYLJSBridgeModuleCookie.swift` | 单一存储，不需要 | HarmonyOS 单一存储；小程序不适用 | 页面写入后，不经复制，App 存储中恰好一个该 cookie | `testCookieSetByThePageReachesTheAppStoreThroughTheHook` | 完成 |
| 2 | 主进程 → WK 进程：hook get | 同上 | 不需要 | 同上 | App 写入的 cookie 页面可读；HttpOnly 不可读 | `testCookieSetByTheAppIsReadByThePageThroughTheHook` | 完成 |
| 3 | 磁盘文件 + `_saveCookies` | 不采用（私有 API）；使用公开的 `WKHTTPCookieStore` | — | — | 源码中无该调用 | grep | 完成（记录） |
| 4 | session cookie 的 24 小时技巧与退出清理 | 不需要 | 不需要 | — | 无过期时间的 cookie 以 session cookie 到达 App 存储 | `testSessionCookieSetByThePageReachesTheAppStore` | 完成 |
| 5 | 原生请求响应后的同步 | 逐跳保存 `Set-Cookie`（本轮修复重定向，见 sso 笔记） | 原生模块写 `CookieManager` 并 `flush()` | — | 下一次页面加载带上 cookie | iOS 登录链 14 项；Android `CYLWebViewCookieInstrumentedTest` 7 项 | 完成；Android 重启后持久化 TODO（第二轮的记录；现状见上方第三轮条目表 5） |
<!-- CYL-REVIEW-END -->
