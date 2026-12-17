<!-- CYL-TODO-BEGIN -->
> [!done] DONE (29 of 29 steps; re-checked 2026-12-13, task 21, third pass; 2026-12-17, task 30, fourth pass) / 复核后全部完成（2026-12-17 第四轮复核，任务 30）
> 
> **Evaluation / 评估:** The note is the production design of the hook: request flow, cookie hook, synchronous requests, pages that must not be hooked, fallback plans, limits. The first pass closed it with documents. The second pass replayed its cases: 5 defects were found and fixed (switch lost on the next page, bridge script lost when a user script was replaced, un-hooked page lost its body while a hooked web view was alive, registration kept after the last hooked web view, cookie default path), and the features the core does not have are listed as TODO.
> 
> Rule for a closed step / 关闭步骤的规则：a test that ran (its name and platform), or, for a pure "record" step, the document row. "Code, untested" and "document only" are TODO. / 必须有实际运行过的测试（名称与平台）；纯“记录”类步骤以文档行为准。“有代码未测试”“只有文档”一律为 TODO。

| # | Platform | Step | Evidence | Status |
|:--|:--|:--|:--|:--|
| 1 | All | List the items from the text and from the two mind maps (the Mermaid diagrams below hold them) | 本笔记“复核”一节的条目表 | done |
| 2 | iOS | Map the note's switch names to the core's: cookie hook, document get / set, hook off for one page | 记录类步骤 / record step: `docs/AjaxHook.md` “Switch names” 表；其中“名单”“通知”两项在内核中不存在，见新增行 | done |
| 3 | iOS | Pages that must not be hooked: confirm the per web view switch unregisters the URL protocol when no engine needs it, and test it | iOS 测试（已运行）：`testAPageThatIsNotHookedKeepsItsBodyWhileAHookedWebViewIsAlive`、`testAPlainWKWebViewKeepsItsBodyWhileTheInterceptionIsPaused`、`testTheSwitchTurnedOffHoldsOnTheNextPage`、`testTheSwitchTurnedOnAfterAPageHoldsOnTheNextPage`、`testRequestsLeaveURLProtocolWhenTheHookIsSwitchedOff`。首次运行 4 项失败 → 修复内核后通过 （2026-12-17 复核，任务 30）：已被取代：URL protocol 的注册 / 注销已移除（#25）；页面是否被 hook 由 `enableAjaxHook` 与页面规则决定，`testAPageThatIsNotHookedKeepsItsBodyWhileAHookedWebViewIsAlive`、`testTheSwitchTurnedOffHoldsOnTheNextPage`、`testTheSwitchTurnedOnAfterAPageHoldsOnTheNextPage` 仍在；`testAPlainWKWebViewKeepsItsBodyWhileTheInterceptionIsPaused` 与 `testRequestsLeaveURLProtocolWhenTheHookIsSwitchedOff` 已移除 | done |
| 4 | iOS | Write the FAQ entry "Offline packages and browser cache": serve resources with `Cache-Control: no-cache`, or the request never reaches native code | 记录类步骤 / record step: `docs/FAQ.md` “Offline resources”（含“离线包与 hook 同开同关”）。`no-cache` 的效果未用测试验证，见新增行 | done |
| 5 | iOS | Record the verdict on `WKURLSchemeHandler` and its private redirect call: not used by the core (private API, off by rule) | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 6 | iOS | Record the size advice of the mind map in `docs/AjaxHook.md`: bodies cross the bridge as base64, keep them near 1 MB | 记录类步骤 / record step（无需测试，以文档行为准）: `docs/AjaxHook.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 7 | Android | Confirm one bridge script source serves iOS and Android (`scripts/sync-bridge-js.js`) and the hook is off by default | `CrossPlatform/bridge-js/test/conformance.test.js`（JS 35 项通过，校验各端脚本副本与 `TS/src` 一致）；Android `CYLJSBridgeConfig(enableAjaxHook = false)` 为默认值，仪器测试 `theCookieHooksOfTheIOSCoreAreOff` 通过 | done |
| 8 | HarmonyOS | Record the verdict: bridge script shared, Ajax hook not ported (ArkWeb keeps bodies) | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 9 | Flutter | Record: `enableAjaxHook` parameter, Android side | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 10 | React Native | Record: `CYLWebViewHost.config`, Android side | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 11 | Mini Program | Record: not applicable | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 12 | All | Update `docs/Enhancements.md`, the changelog and the README; close this note | 记录类步骤 / record step: 其余步骤均已关闭（第三轮复核，2026-12-13），本笔记关闭 | done |
| 13 | iOS | 请求流程：`fetch` 经过 hook 且 body 保留 | `testFetchPostBodyReachesTheServer` | done |
| 14 | iOS | “是否携带 id → 匹配 body → 从 URL 删除 id”：服务端永远看不到请求 id | `testTheRequestIdNeverReachesTheServer` | done |
| 15 | iOS | “网络请求串了”：同一时刻 40 个 POST（页面 + iframe）各自拿回自己的 body | `testManyRequestsAtOnceEachKeepTheirOwnBody` | done |
| 16 | iOS | 同步请求示例（`i18n.init` 的 `getAsync:false`）：页面解析期间的同步 GET，绝对与相对 URL | `testASynchronousGetWhileThePageIsParsedAnswersInPlace` | done |
| 17 | iOS | Cookie hook 图：`document.cookie` set → App 存储；get ← App 存储；参数修复（缺省 path） | `testCookieSetByThePageReachesTheAppStoreThroughTheHook`、`testCookieSetByTheAppIsReadByThePageThroughTheHook`、`testCookieSetInASubdirectoryGetsThatDirectoryAsItsPath`（修复：缺省 path 由 "/" 改为页面目录） | done |
| 18 | iOS | 被拦截请求的 cookie 以 App 存储为准（绝对 URL，确实经过内核的 URLProtocol） | `testCookieDeletedBySetCookieIsNotSentAgainWithAbsoluteURLs`；说明：相对 URL 的 GET 不带请求 id（上游行为），由 App 进程的默认加载器处理，cookie 同样取自 App 存储 （2026-12-17 复核，任务 30）：不再有 URLProtocol，请求由原生发送，cookie 仍以 App 存储为准；`testCookieDeletedBySetCookieIsNotSentAgainWithAbsoluteURLs` 仍在 | done |
| 19 | iOS | “不 hook 的页面”入口：START 注销 / END 注册（笔记用通知） | 新增 `CYLJSBridgeConfig.pauseAjaxHookInterception()` / `resumeAjaxHookInterception()`（计数），未使用 NSNotification；`testAPlainWKWebViewKeepsItsBodyWhileTheInterceptionIsPaused` （2026-12-17 复核，任务 30）：已被取代：`pauseAjaxHookInterception()` / `resumeAjaxHookInterception()` 随 #25 移除（没有可暂停的拦截），对应测试已移除 | done |
| 20 | iOS | 兜底方案一：H5 自己关闭 hook（`CYLJSBridgeConfig.enableAjaxHook(0)`） | 第三轮已实现：页面的调用先发给 App（`ajax.setAjaxHookEnabled`），App 关闭页面标志、等已缓存的 body 用完（最多 2 秒）再停止拦截。`testThePageTurnsTheHookOffAndKeepsItsBody` 通过（不再是预期失败）、`testAPageCannotTurnOnAHookTheAppHasOff` | done |
| 21 | iOS | 白名单 / 黑名单：同步请求白名单与总开关“默认全关逐步放量”、`document.get` / `set` 白名单、第三方页面 cookie hook 黑名单、服务端下发名单（兜底方案二） | 第三轮已实现：`CYLJSBridgeConfig.ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules` / `cookieHookExcludedPageRules`（运行期可改，可由服务端下发的名单赋值）。`testAPageOnTheBlackListIsNotHooked`、`testOnlyPagesOnTheWhiteListAreHooked`、`testAPageOnTheCookieBlackListDoesNotReachTheAppStore`。同步请求白名单不再需要：同步请求的回调顺序已修复（`testSynchronousRequestOver512KBKeepsItsOrderAndBody`） （2026-12-17 复核，任务 30）：三个名单属性与三项测试仍在；`testSynchronousRequestOver512KBKeepsItsOrderAndBody` 仍在 | done |
| 22 | iOS | 代理请求中“取 / 存 cookie”的可选开关（流程图虚线） | 第三轮已实现：`CYLJSBridgeConfig.syncsCookiesForInterceptedRequests`。`testTheCookieStepOfInterceptedRequestsCanBeSwitchedOff` （2026-12-17 复核，任务 30）：已被取代：`syncsCookiesForInterceptedRequests` 与 `testTheCookieStepOfInterceptedRequestsCanBeSwitchedOff` 随 #25 移除（请求不再经过 URL protocol，没有“取 / 存 cookie”这一步可开关） | done |
| 23 | iOS | 异常上报、埋点、body 大小阈值上报与线上调整 | 第三轮已实现：`ajaxHookEventHandler` + `CYLJSBridgeAjaxHookEvent`（body 缺失、body 被丢弃、body 超过 `ajaxHookBodySizeReportThreshold`、请求失败、页面切换 hook）。`testTheHookReportsItsEvents` （2026-12-17 复核，任务 30）：`ajaxHookEventHandler` 与 `testTheHookReportsItsEvents` 仍在，`requestFailed` 现已上报；`ajaxHookBodySizeReportThreshold` 与 body 缓存事件已移除（#25） | done |
| 24 | iOS | 跨域 POST：自定义 header 触发 OPTIONS 预检，预检是否拿走缓存的 body | 第三轮发现并修复缺陷：预检请求带着真实请求的 id，会拿走它的 body。现在预检不带 body、不动缓存。`testCrossOriginPostWithAPreflightKeepsItsBody`、`testCrossOriginSimplePostKeepsItsBody` | done |
| 25 | iOS | “网络库”代理（`ajaxDelegateManager`） | `testTheNetworkLibraryDelegateSendsTheRequest`（`ajaxDelegateManager` 的读写已加锁） | done |
| 26 | iOS | 边界场景“不支持 console 调试” | `testConsoleIsNotHooked`（内核不 hook console）；调试方法写入 `docs/FAQ.md` Debugging a page | done |
| 27 | iOS | `Cache-Control: no-cache` 能让 WebView 每次都请求 | `testNoCacheResourcesAreRequestedEveryTimeAndCachedOnesAreNot` | done |
| 28 | Android | 仓库内由页面驱动原生 `ajax` 模块的测试（POST、fetch、同步请求）；运行期切换开关 | 第三轮：`CYLJSBridgeEngine.isAjaxHookEnabled`（运行期开关，自下一个页面起生效）。`aPagesPostFetchAndSynchronousRequestAreSentByNativeCode`、`theAjaxHookIsTurnedOnAndOffWhileTheAppRuns`、`aPooledWebViewGetsThePoolsAjaxHookSettingBack`（Android API 35 模拟器（WebView 124）） | done |
| 29 | HarmonyOS / Flutter / React Native | 在设备上运行以上用例 | HarmonyOS 模拟器（Mate 70 Pro，未签名 HAP）：hook 关闭时 `POST /echo` 的 XHR、fetch、表单三种 body 均到达服务端（记录请求的本地服务）。Flutter 与 React Native 示例在 Android 模拟器上六项检查通过 | done |

<!-- CYL-TODO-END -->
这个是@iTeaTime(技术清谈) 群里的 卡洛斯 写的博客, [http://karosli.com/2019/08/30/一站式解决WKWebView各类问题/](http://karosli.com/2019/08/30/%E4%B8%80%E7%AB%99%E5%BC%8F%E8%A7%A3%E5%86%B3WKWebView%E5%90%84%E7%B1%BB%E9%97%AE%E9%A2%98/)
  
以下是我的补充:
![UIWebView__WKWebView____JS__(2020).xmind](<assets/UIWebView__WKWebView____JS__(2020).xmind>)

```mermaid
flowchart LR
   N1["<b>UIWebView</b><br/><b>To</b><br/><b>WKWebView:</b><br/><b>Offline</b><br/><b>Package</b><br/><b>Solutions</b><br/><b>Compared</b><br/><b>2020-10-09</b><br/><b>iTeaTime</b><br/><b>@ChenYilong</b>"]:::root
   N2["<b>Problems</b><br/><b>To</b><br/><b>Solve</b>"]:::group
   N3["Offline<br/>packages<br/>in<br/>WKWebView"]:::con
   N4["After<br/>interception<br/>the<br/>POST<br/>ajax<br/>body<br/>is<br/>lost"]:::con
   N5["Cookie<br/>sync<br/>breaks<br/>after<br/>interception"]:::con
   N6["WebKit<br/>source<br/>forbids<br/>hooking<br/>requests<br/>that<br/>carry<br/>a<br/>body"]:::con
   N7["<b>Solutions</b><br/><b>Compared</b>"]:::group
   N8["<b>1</b><br/><b>Body</b><br/><b>In</b><br/><b>A</b><br/><b>Header</b>"]:::topic
   N9["H5<br/>puts<br/>the<br/>body<br/>in<br/>a<br/>request<br/>header;<br/>native<br/>reads<br/>it,<br/>rebuilds<br/>the<br/>request,<br/>sends<br/>it<br/>with<br/>NSURLSession"]:::principle
   N10["Stable,<br/>low<br/>risk,<br/>more<br/>front-end<br/>control"]:::pro
   N11["Many<br/>front-end<br/>changes"]:::con
   N12["Custom<br/>header<br/>rules:<br/>the<br/>server<br/>must<br/>join"]:::con
   N13["Needs<br/>Access-Control-Allow-Headers<br/>and<br/>Access-Control-Allow-Methods"]:::con
   N14["A<br/>custom<br/>header<br/>causes<br/>an<br/>OPTIONS<br/>preflight<br/>request"]:::con
   N15["The<br/>browser<br/>sends<br/>it<br/>before<br/>native<br/>can<br/>intercept"]:::con
   N16["OPTIONS<br/>asks<br/>the<br/>server<br/>whether<br/>the<br/>header<br/>is<br/>allowed"]:::con
   N17["An<br/>unsupported<br/>method<br/>is<br/>blocked<br/>inside<br/>the<br/>browser"]:::con
   N18["Allow-Methods:<br/>OPTIONS<br/>GET<br/>POST<br/>PUT<br/>DELETE"]:::con
   N19["Allow-Headers:<br/>KK-BODY"]:::con
   N20["Header<br/>already<br/>allowed:<br/>no<br/>OPTIONS<br/>is<br/>sent"]:::con
   N21["Third-party<br/>servers<br/>will<br/>never<br/>add<br/>this<br/>header"]:::con
   N22["Without<br/>an<br/>iOS-only<br/>switch,<br/>bulk<br/>data<br/>hits<br/>the<br/>server<br/>header<br/>limit"]:::con
   N23["Server<br/>limits<br/>header<br/>size"]:::con
   N24["Headers<br/>are<br/>not<br/>made<br/>for<br/>bulk<br/>data"]:::con
   N25["Sent<br/>straight<br/>to<br/>the<br/>backend:<br/>risk<br/>of<br/>413"]:::con
   N26["Without<br/>an<br/>iOS<br/>switch<br/>only<br/>KB-size<br/>bodies<br/>work"]:::con
   N27["Extra<br/>logic:<br/>only<br/>iOS<br/>puts<br/>the<br/>body<br/>in<br/>the<br/>header"]:::con
   N28["Usual<br/>limit<br/>8K;<br/>over<br/>16K<br/>returns<br/>413<br/>Entity<br/>Too<br/>Large"]:::con
   N29["Apache<br/>2.0<br/>2.2:<br/>8K"]:::con
   N30["nginx:<br/>4K<br/>to<br/>8K"]:::con
   N31["IIS:<br/>8K<br/>to<br/>16K"]:::con
   N32["Tomcat:<br/>8K<br/>to<br/>48K"]:::con
   N33["Native<br/>removes<br/>the<br/>header<br/>body<br/>before<br/>sending,<br/>so<br/>no<br/>413"]:::con
   N34["Adds<br/>a<br/>413<br/>failure<br/>risk"]:::con
   N35["Performance<br/>cost"]:::con
   N36["Network:<br/>one<br/>extra<br/>OPTIONS<br/>request"]:::con
   N37["Native:<br/>extra<br/>OPTIONS,<br/>then<br/>base64<br/>back<br/>to<br/>object"]:::con
   N38["H5:<br/>object<br/>to<br/>base64<br/>before<br/>sending"]:::con
   N39["Native<br/>header<br/>limit"]:::con
   N40["Keep<br/>the<br/>header<br/>under<br/>2M"]:::con
   N41["A<br/>2M<br/>request<br/>is<br/>delayed"]:::con
   N42["A<br/>10M<br/>request<br/>times<br/>out"]:::con
   N43["Fails<br/>for<br/>third-party<br/>pages<br/>such<br/>as<br/>ads"]:::con
   N44["<b>2</b><br/><b>Modify</b><br/><b>WebKit</b><br/><b>Source:</b><br/><b>NOT</b><br/><b>FEASIBLE</b>"]:::rejected
   N45["Patch<br/>WebKit<br/>so<br/>the<br/>POST<br/>body<br/>survives<br/>interception"]:::principle
   N46["WKWebView<br/>networking<br/>runs<br/>in<br/>its<br/>own<br/>process;<br/>the<br/>app<br/>cannot<br/>hook<br/>WebKit"]:::con
   N47["<b>3</b><br/><b>Native</b><br/><b>Bridge</b><br/><b>Takes</b><br/><b>Over</b><br/><b>Everything</b>"]:::topic
   N48["H5<br/>ajax<br/>requests<br/>are<br/>forwarded<br/>through<br/>a<br/>JSAPI<br/>and<br/>sent<br/>by<br/>native"]:::principle
   N49["Solves<br/>the<br/>lost<br/>body"]:::pro
   N50["Solves<br/>every<br/>web-container<br/>problem<br/>for<br/>good"]:::pro
   N51["Strong<br/>front-end<br/>control"]:::pro
   N52["React<br/>Native<br/>and<br/>Weex<br/>work<br/>this<br/>way"]:::pro
   N53["No<br/>server<br/>work<br/>needed"]:::pro
   N54["H5<br/>has<br/>an<br/>integration<br/>cost"]:::con
   N55["<b>4</b><br/><b>Custom</b><br/><b>Scheme</b>"]:::topic
   N56["Replace<br/>http<br/>or<br/>https<br/>with<br/>a<br/>custom<br/>scheme<br/>before<br/>the<br/>request"]:::principle
   N57["NSURLProtocol<br/>registers<br/>only<br/>the<br/>custom<br/>scheme,<br/>so<br/>its<br/>body<br/>loss<br/>does<br/>not<br/>matter"]:::pro
   N58["H5<br/>ajax<br/>still<br/>uses<br/>http<br/>and<br/>https"]:::pro
   N59["No<br/>server<br/>work<br/>needed"]:::pro
   N60["H5<br/>with<br/>legacy<br/>code<br/>pays<br/>a<br/>change<br/>cost"]:::con
   N61["<b>5</b><br/><b>Local</b><br/><b>Web</b><br/><b>Server</b>"]:::topic
   N62["H5<br/>uses<br/>full<br/>paths<br/>for<br/>requests<br/>and<br/>relative<br/>paths<br/>for<br/>resources"]:::principle
   N63["No<br/>server<br/>work<br/>needed"]:::pro
   N64["Fits<br/>offline<br/>resource<br/>loading<br/>only"]:::con
   N65["Best<br/>for<br/>purely<br/>offline<br/>apps"]:::con
   N66["<b>6</b><br/><b>Inject</b><br/><b>Ajax</b><br/><b>Hook</b><br/><b>JS</b><br/><b>Code</b>"]:::chosen
   N67["Front-end<br/>hook"]:::principle
   N68["Built<br/>on<br/>Ajax-hook:<br/>mature,<br/>used<br/>by<br/>Meituan<br/>and<br/>Didi"]:::principle
   N69["Hook<br/>every<br/>XMLHttpRequest<br/>at<br/>open<br/>and<br/>send;<br/>a<br/>JSAPI<br/>forwards<br/>url<br/>and<br/>data<br/>to<br/>native"]:::principle
   N70["Option<br/>1:<br/>hook<br/>every<br/>ajax<br/>API"]:::principle
   N71["Option<br/>2:<br/>hook<br/>open<br/>and<br/>send,<br/>plus<br/>URLProtocol"]:::principle
   N72["UC<br/>and<br/>mPaaS<br/>use<br/>option<br/>2"]:::principle
   N73["Solves<br/>the<br/>lost<br/>body"]:::pro
   N74["No<br/>change<br/>to<br/>H5<br/>ajax<br/>code"]:::pro
   N75["Full<br/>cookie<br/>control:<br/>fixes<br/>cookie<br/>sync"]:::pro
   N76["Feasible"]:::pro
   N77["No<br/>server<br/>work<br/>needed"]:::pro
   N78["Body<br/>size<br/>grows<br/>to<br/>MB<br/>level;<br/>under<br/>1M<br/>base64<br/>is<br/>cheap"]:::pro
   N79["Native<br/>must<br/>test<br/>the<br/>full<br/>hook<br/>heavily"]:::con
   N80["Every<br/>H5<br/>release<br/>is<br/>tested<br/>inside<br/>native<br/>too"]:::con
   N81["Agree<br/>on<br/>this<br/>with<br/>the<br/>front<br/>end<br/>first"]:::con
   N82["The<br/>bridge<br/>is<br/>the<br/>bottleneck:<br/>it<br/>answers<br/>no<br/>other<br/>call<br/>while<br/>a<br/>POST<br/>body<br/>crosses"]:::con
   N83["After<br/>native<br/>has<br/>the<br/>body<br/>there<br/>is<br/>no<br/>bottleneck"]:::con
   N84["Serialization<br/>cost"]:::con
   N85["1M<br/>of<br/>base64<br/>takes<br/>about<br/>30<br/>ms<br/>on<br/>iPhone<br/>7<br/>Plus"]:::con
   N86["Formats<br/>the<br/>bridge<br/>supports<br/>go<br/>as<br/>they<br/>are;<br/>others<br/>are<br/>encoded"]:::con
   N87["H5:<br/>object<br/>to<br/>base64"]:::con
   N88["Native:<br/>base64<br/>to<br/>object"]:::con
   N89["Still<br/>more<br/>feasible<br/>than<br/>1M<br/>inside<br/>a<br/>header"]:::con
   N90["Team<br/>adoption:<br/>headers<br/>are<br/>familiar,<br/>ajax<br/>hook<br/>is<br/>not"]:::con
   N91["<b>Fallback</b><br/><b>Plan</b>"]:::group
   N92["The<br/>hook<br/>breaks<br/>online:<br/>how<br/>does<br/>the<br/>front<br/>end<br/>switch<br/>it<br/>off"]:::con
   N93["A<br/>switch<br/>that<br/>changes<br/>at<br/>run<br/>time"]:::principle
   N94["<b>Plan</b><br/><b>1:</b><br/><b>H5</b><br/><b>Owns</b><br/><b>The</b><br/><b>Switch</b>"]:::topic
   N95["Each<br/>H5<br/>release<br/>decides<br/>whether<br/>native<br/>may<br/>hook:<br/>finest<br/>control"]:::principle
   N96["Is<br/>this<br/>page<br/>an<br/>offline<br/>package,<br/>which<br/>hook<br/>policy"]:::principle
   N97["Global<br/>enum<br/>switch,<br/>POST<br/>interception"]:::principle
   N98["H5<br/>controls<br/>it<br/>by<br/>releasing;<br/>no<br/>native<br/>work"]:::pro
   N99["The<br/>switch<br/>API<br/>is<br/>added<br/>only<br/>when<br/>a<br/>fallback<br/>is<br/>needed"]:::pro
   N100["H5<br/>must<br/>add<br/>code"]:::con
   N101["<b>Plan</b><br/><b>2:</b><br/><b>Native</b><br/><b>Delivers</b><br/><b>The</b><br/><b>Switch</b>"]:::topic
   N102["Native<br/>switches<br/>the<br/>hook<br/>per<br/>link;<br/>H5<br/>notices<br/>nothing"]:::principle
   N103["Like<br/>a<br/>white<br/>list<br/>or<br/>black<br/>list;<br/>offline<br/>setups<br/>already<br/>have<br/>one"]:::pro
   N104["Less<br/>front-end<br/>control;<br/>more<br/>people<br/>must<br/>coordinate"]:::con
   N105["<b>Native</b><br/><b>Work</b><br/><b>Items</b>"]:::group
   N106["Exception<br/>reporting"]:::detail
   N107["Event<br/>tracking"]:::detail
   N108["Network<br/>library"]:::detail
   N109["Body<br/>over<br/>the<br/>1M<br/>threshold<br/>overloads<br/>the<br/>container"]:::con
   N110["Report<br/>online<br/>and<br/>compute<br/>the<br/>threshold;<br/>adjust<br/>it<br/>at<br/>run<br/>time"]:::con
   N111["Server<br/>alarm"]:::con
   N112["Fallback"]:::con
   N113["Should<br/>business<br/>teams<br/>limit<br/>themselves"]:::con
   N114["Who<br/>decides<br/>what<br/>may<br/>go<br/>into<br/>an<br/>offline<br/>package"]:::con
   N115["JS<br/>script:<br/>delivered<br/>at<br/>run<br/>time<br/>or<br/>built<br/>into<br/>native"]:::note
   N116["License:<br/>CC<br/>BY-SA<br/>4.0"]:::note

   N1 --> N2
   N2 --> N3
   N3 --> N4
   N2 --> N5
   N2 --> N6
   N1 --> N7
   N7 --> N8
   N8 -->|"principle"| N9
   N8 -->|"pro"| N10
   N8 -->|"con"| N11
   N8 -->|"con"| N12
   N12 --> N13
   N13 --> N14
   N13 --> N15
   N13 --> N16
   N13 --> N17
   N13 --> N18
   N13 --> N19
   N13 --> N20
   N13 --> N21
   N12 --> N22
   N8 -->|"con"| N23
   N23 --> N24
   N23 --> N25
   N25 --> N26
   N25 --> N27
   N23 --> N28
   N28 --> N29
   N28 --> N30
   N28 --> N31
   N28 --> N32
   N23 --> N33
   N8 -->|"con"| N34
   N8 -->|"con"| N35
   N35 --> N36
   N35 --> N37
   N35 --> N38
   N8 -->|"con"| N39
   N39 --> N40
   N39 --> N41
   N39 --> N42
   N8 -->|"con"| N43
   N7 --> N44
   N44 -->|"principle"| N45
   N44 -->|"con"| N46
   N7 --> N47
   N47 -->|"principle"| N48
   N47 -->|"pro"| N49
   N47 -->|"pro"| N50
   N47 -->|"pro"| N51
   N47 -->|"pro"| N52
   N47 -->|"pro"| N53
   N47 -->|"con"| N54
   N7 --> N55
   N55 -->|"principle"| N56
   N55 -->|"pro"| N57
   N55 -->|"pro"| N58
   N55 -->|"pro"| N59
   N55 -->|"con"| N60
   N7 --> N61
   N61 -->|"principle"| N62
   N61 -->|"pro"| N63
   N61 -->|"con"| N64
   N61 -->|"con"| N65
   N7 --> N66
   N66 -->|"principle"| N67
   N67 --> N68
   N67 --> N69
   N67 --> N70
   N67 --> N71
   N71 --> N72
   N66 -->|"pro"| N73
   N66 -->|"pro"| N74
   N66 -->|"pro"| N75
   N66 -->|"pro"| N76
   N66 -->|"pro"| N77
   N66 -->|"pro"| N78
   N66 -->|"con"| N79
   N79 --> N80
   N79 --> N81
   N66 -->|"con"| N82
   N82 --> N83
   N66 -->|"con"| N84
   N84 --> N85
   N84 --> N86
   N84 --> N87
   N84 --> N88
   N84 --> N89
   N66 -->|"con"| N90
   N66 --> N91
   N91 -->|"problem"| N92
   N91 -->|"idea"| N93
   N91 --> N94
   N94 -->|"principle"| N95
   N95 --> N96
   N95 --> N97
   N94 -->|"pro"| N98
   N94 -->|"pro"| N99
   N94 -->|"con"| N100
   N91 --> N101
   N101 -->|"principle"| N102
   N101 -->|"pro"| N103
   N101 -->|"con"| N104
   N66 --> N105
   N105 --> N106
   N105 --> N107
   N105 --> N108
   N105 --> N109
   N109 --> N110
   N109 --> N111
   N109 --> N112
   N109 --> N113
   N109 --> N114
   N105 --> N115
   N1 --> N116

   classDef root fill:#FF6B6B,stroke:#CC0000,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:20px,rx:15,ry:15;
   classDef group fill:#7E57C2,stroke:#4527A0,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef topic fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef chosen fill:#F72585,stroke:#B5179E,stroke-width:4px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef rejected fill:#9E9E9E,stroke:#424242,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef principle fill:#FFD166,stroke:#F7B801,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef pro fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef con fill:#FF8A65,stroke:#D84315,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef detail fill:#4ECDC4,stroke:#2A9D8F,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef note fill:#E1BEE7,stroke:#8E24AA,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef decision fill:#FFF176,stroke:#F9A825,stroke-width:3px,color:#000000,font-weight:bold,font-size:16px;
   classDef store fill:#90CAF9,stroke:#1565C0,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px;
   classDef web fill:#9575CD,stroke:#5E35B1,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef native fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef front fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
```

![Untitled.png](assets/Untitled.png)

```mermaid
flowchart LR
   N1["<b>Offline</b><br/><b>Package</b><br/><b>Solutions</b><br/><b>For</b><br/><b>WKWebView:</b><br/><b>Overview</b>"]:::root
   N2["<b>1</b><br/><b>Body</b><br/><b>In</b><br/><b>A</b><br/><b>Header</b>"]:::topic
   N3["Body<br/>travels<br/>in<br/>a<br/>request<br/>header;<br/>native<br/>rebuilds<br/>the<br/>request"]:::principle
   N4["Stable<br/>and<br/>low<br/>risk"]:::pro
   N5["Server<br/>must<br/>allow<br/>the<br/>header;<br/>413<br/>risk;<br/>KB-size<br/>bodies<br/>only"]:::con
   N6["Fails<br/>for<br/>third-party<br/>pages"]:::con
   N7["<b>2</b><br/><b>Modify</b><br/><b>WebKit</b><br/><b>Source:</b><br/><b>NOT</b><br/><b>FEASIBLE</b>"]:::rejected
   N8["Patch<br/>WebKit<br/>to<br/>keep<br/>the<br/>POST<br/>body"]:::principle
   N9["Networking<br/>is<br/>in<br/>another<br/>process"]:::con
   N10["<b>3</b><br/><b>Native</b><br/><b>Bridge</b><br/><b>Takes</b><br/><b>Over</b>"]:::topic
   N11["A<br/>JSAPI<br/>forwards<br/>every<br/>ajax<br/>request<br/>to<br/>native"]:::principle
   N12["Fixes<br/>the<br/>body<br/>and<br/>the<br/>container<br/>problems"]:::pro
   N13["H5<br/>integration<br/>cost"]:::con
   N14["<b>4</b><br/><b>Custom</b><br/><b>Scheme</b>"]:::topic
   N15["Requests<br/>use<br/>a<br/>custom<br/>scheme,<br/>not<br/>http<br/>or<br/>https"]:::principle
   N16["Body<br/>loss<br/>on<br/>the<br/>custom<br/>scheme<br/>does<br/>not<br/>matter"]:::pro
   N17["Legacy<br/>H5<br/>pays<br/>a<br/>change<br/>cost"]:::con
   N18["<b>5</b><br/><b>Local</b><br/><b>Web</b><br/><b>Server</b>"]:::topic
   N19["Full<br/>request<br/>paths,<br/>relative<br/>resource<br/>paths"]:::principle
   N20["No<br/>server<br/>work"]:::pro
   N21["Offline<br/>resources<br/>only"]:::con
   N22["<b>6</b><br/><b>Inject</b><br/><b>Ajax</b><br/><b>Hook</b><br/><b>JS:</b><br/><b>FLAGGED</b>"]:::chosen
   N23["Hook<br/>XMLHttpRequest<br/>open<br/>and<br/>send;<br/>native<br/>sends<br/>the<br/>request"]:::principle
   N24["No<br/>H5<br/>change;<br/>MB-size<br/>body;<br/>cookie<br/>control"]:::pro
   N25["Bridge<br/>bottleneck;<br/>heavy<br/>native<br/>testing"]:::con
   N26["<b>Fallback:</b><br/><b>a</b><br/><b>run-time</b><br/><b>switch,</b><br/><b>owned</b><br/><b>by</b><br/><b>H5</b><br/><b>or</b><br/><b>delivered</b><br/><b>by</b><br/><b>native</b>"]:::group

   N1 --> N2
   N2 -->|"principle"| N3
   N2 -->|"pro"| N4
   N2 -->|"con"| N5
   N2 -->|"con"| N6
   N1 --> N7
   N7 -->|"principle"| N8
   N7 -->|"con"| N9
   N1 --> N10
   N10 -->|"principle"| N11
   N10 -->|"pro"| N12
   N10 -->|"con"| N13
   N1 --> N14
   N14 -->|"principle"| N15
   N14 -->|"pro"| N16
   N14 -->|"con"| N17
   N1 --> N18
   N18 -->|"principle"| N19
   N18 -->|"pro"| N20
   N18 -->|"con"| N21
   N1 --> N22
   N22 -->|"principle"| N23
   N22 -->|"pro"| N24
   N22 -->|"con"| N25
   N22 --> N26

   classDef root fill:#FF6B6B,stroke:#CC0000,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:20px,rx:15,ry:15;
   classDef group fill:#7E57C2,stroke:#4527A0,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef topic fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef chosen fill:#F72585,stroke:#B5179E,stroke-width:4px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef rejected fill:#9E9E9E,stroke:#424242,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef principle fill:#FFD166,stroke:#F7B801,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef pro fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef con fill:#FF8A65,stroke:#D84315,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef detail fill:#4ECDC4,stroke:#2A9D8F,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef note fill:#E1BEE7,stroke:#8E24AA,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef decision fill:#FFF176,stroke:#F9A825,stroke-width:3px,color:#000000,font-weight:bold,font-size:16px;
   classDef store fill:#90CAF9,stroke:#1565C0,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px;
   classDef web fill:#9575CD,stroke:#5E35B1,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef native fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef front fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
```

ajax hook有两个边界场景：  
1、三方sdk，添加发送通知的能力  
2、己方h5和小程序，可以结合通知能力和黑名单机制
![Untitled 1.png](<assets/Untitled 1.png>)

```mermaid
flowchart LR
   subgraph APP["<b>APP: WKWebView Stack</b>"]
      direction TB
      HookOn1["<b>Page</b><br/><b>1</b><br/><br/>ajax<br/>hook<br/>supported"]:::native
      HookOn2["<b>Page</b><br/><b>2</b><br/><br/>ajax<br/>hook<br/>supported"]:::native
   end
   subgraph BIZ["<b>Business Side</b>"]
      direction TB
      First["<b>First</b><br/><b>Page</b><br/><br/>without<br/>ajax<br/>hook<br/>support"]:::con
      Nth["<b>Nth</b><br/><b>Page</b><br/><br/>without<br/>ajax<br/>hook<br/>support"]:::con
      Last["<b>Last</b><br/><b>Page</b><br/><br/>without<br/>ajax<br/>hook<br/>support"]:::con
   end
   subgraph WEB["<b>Ajax Hook Web Container</b>"]
      direction TB
      Start["<b>START</b><br/><br/>ForceUnregisterNSURLProtocol:<br/>switch<br/>the<br/>ajax<br/>hook<br/>interception<br/>off"]:::principle
      End["<b>END</b><br/><br/>ForceRegisterNSURLProtocol:<br/>switch<br/>the<br/>ajax<br/>hook<br/>interception<br/>back<br/>on"]:::pro
   end
   Title["Fix<br/>For<br/>Pages<br/>That<br/>Do<br/>Not<br/>Work<br/>With<br/>The<br/>Ajax<br/>Hook"]:::root
   Title --> HookOn1
   HookOn1 --> HookOn2
   HookOn2 -->|"push"| First
   First -->|"business sends a notification"| Start
   First --> Nth
   Nth --> Last
   Last -->|"pop"| HookOn2
   Last -->|"business sends a notification"| End
   style APP fill:#E3F2FD,stroke:#1565C0,stroke-width:2px,color:#000000,font-size:18px,rx:15,ry:15
   style BIZ fill:#FFF3E0,stroke:#EF6C00,stroke-width:2px,color:#000000,font-size:18px,rx:15,ry:15
   style WEB fill:#E8F5E9,stroke:#2E7D32,stroke-width:2px,color:#000000,font-size:18px,rx:15,ry:15

   classDef root fill:#FF6B6B,stroke:#CC0000,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:20px,rx:15,ry:15;
   classDef group fill:#7E57C2,stroke:#4527A0,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef topic fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef chosen fill:#F72585,stroke:#B5179E,stroke-width:4px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef rejected fill:#9E9E9E,stroke:#424242,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef principle fill:#FFD166,stroke:#F7B801,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef pro fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef con fill:#FF8A65,stroke:#D84315,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef detail fill:#4ECDC4,stroke:#2A9D8F,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef note fill:#E1BEE7,stroke:#8E24AA,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef decision fill:#FFF176,stroke:#F9A825,stroke-width:3px,color:#000000,font-weight:bold,font-size:16px;
   classDef store fill:#90CAF9,stroke:#1565C0,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px;
   classDef web fill:#9575CD,stroke:#5E35B1,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef native fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef front fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
```

![iTeaTime-omnigraffle-v0.1.zip](assets/iTeaTime-omnigraffle-v0.1.zip)
  
  
协商缓存是浏览器的，只要资源没有失效，就不会发请求出去。  
可以再上传资源到 cdn 时，设置一下 cache-control 为 no-cache  
告诉浏览器不走协商缓存来避免  
浏览器不发出请求，客户端无法拦截，也就没有判断是否走离线包的机会
![ajax_hook.xmind](assets/ajax_hook.xmind)

```mermaid
flowchart LR
   N1["<b>Ajax</b><br/><b>Hook</b><br/><b>Supports</b><br/><b>Synchronous</b><br/><b>Requests</b><br/><b>@iTeaTime</b><br/><b>2021-02-25</b>"]:::root
   N2["<b>Business</b><br/><b>Need</b>"]:::group
   N3["<b>Requirement</b>"]:::topic
   N4["let<br/>a<br/>=<br/>func()<br/>must<br/>work;<br/>an<br/>asynchronous<br/>request<br/>cannot<br/>return<br/>like<br/>that"]:::detail
   N5["Blocking<br/>return<br/>across<br/>processes"]:::detail
   N6["<b>Example</b><br/><b>Scenes</b>"]:::topic
   N7["i18n.init<br/>with<br/>getAsync<br/>false<br/>inside<br/>a<br/>script<br/>tag"]:::note
   N8["Third-party<br/>game<br/>page:<br/>act.9game.cn"]:::note
   N9["Taobao<br/>and<br/>Tmall<br/>pages:<br/>tmall.com"]:::note
   N10["<b>Edge</b><br/><b>Case</b>"]:::topic
   N11["Console<br/>debugging<br/>is<br/>not<br/>supported"]:::con
   N12["The<br/>web<br/>container<br/>puts<br/>every<br/>intercepted<br/>request<br/>in<br/>one<br/>queue"]:::con
   N13["A<br/>synchronous<br/>request<br/>blocks<br/>in<br/>the<br/>queue;<br/>an<br/>asynchronous<br/>one<br/>does<br/>not"]:::con
   N14["A<br/>function<br/>outside<br/>the<br/>queue<br/>is<br/>not<br/>blocked<br/>by<br/>a<br/>synchronous<br/>ajax<br/>request"]:::con
   N15["console<br/>is<br/>outside<br/>the<br/>interception<br/>range"]:::con
   N16["Only<br/>network<br/>requests<br/>and<br/>cookie<br/>operations<br/>are<br/>in<br/>the<br/>queue"]:::con
   N17["WebKit<br/>and<br/>the<br/>app<br/>are<br/>two<br/>processes"]:::con
   N18["Across<br/>processes<br/>there<br/>are<br/>no<br/>code<br/>lines,<br/>only<br/>tasks"]:::con
   N19["Sync<br/>and<br/>async<br/>have<br/>meaning<br/>only<br/>inside<br/>the<br/>queue"]:::con
   N20["Sync:<br/>the<br/>next<br/>task<br/>starts<br/>after<br/>the<br/>request<br/>ends<br/>in<br/>the<br/>app<br/>process"]:::con
   N21["Async:<br/>the<br/>next<br/>task<br/>starts<br/>without<br/>waiting"]:::con
   N22["<b>New</b><br/><b>Switches</b>"]:::group
   N23["<b>White</b><br/><b>Lists</b>"]:::topic
   N24["Synchronous<br/>request<br/>white<br/>list"]:::pro
   N25["Master<br/>switch:<br/>all<br/>off<br/>by<br/>default,<br/>opened<br/>step<br/>by<br/>step"]:::pro
   N26["document.get<br/>synchronous<br/>white<br/>list"]:::pro
   N27["Helper<br/>switch:<br/>works<br/>only<br/>when<br/>the<br/>master<br/>switch<br/>is<br/>on"]:::pro
   N28["document.set<br/>synchronous<br/>white<br/>list"]:::pro
   N29["Helper<br/>switch:<br/>works<br/>only<br/>when<br/>the<br/>master<br/>switch<br/>is<br/>on"]:::pro
   N30["<b>Black</b><br/><b>List</b>"]:::topic
   N31["Cookie<br/>hook<br/>black<br/>list"]:::con
   N32["For<br/>third-party<br/>pages:<br/>the<br/>last<br/>fallback"]:::con
   N33["<b>Configurations</b><br/><b>In</b><br/><b>Use</b>"]:::topic
   N34["95<br/>percent<br/>of<br/>pages"]:::principle
   N35["enableCookieHook<br/>YES"]:::principle
   N36["enableWKDocumentSyncSet<br/>NO"]:::principle
   N37["enableWKDocumentGet<br/>NO"]:::principle
   N38["4<br/>percent<br/>of<br/>pages"]:::principle
   N39["enableCookieHook<br/>YES"]:::principle
   N40["enableWKDocumentSyncSet<br/>NO"]:::principle
   N41["enableWKDocumentGet<br/>YES"]:::principle
   N42["1<br/>percent<br/>of<br/>pages"]:::principle
   N43["enableCookieHook<br/>NO"]:::principle
   N44["enableWKDocumentSyncSet<br/>NO"]:::principle
   N45["enableWKDocumentGet<br/>NO"]:::principle
   N46["<b>How</b><br/><b>It</b><br/><b>Works</b>"]:::group
   N47["<b>WebKit</b><br/><b>blocking</b><br/><b>function</b><br/><b>prompt</b><br/><b>carries</b><br/><b>the</b><br/><b>data:</b><br/><b>a</b><br/><b>blocking</b><br/><b>call</b><br/><b>across</b><br/><b>processes</b>"]:::chosen

   N1 --> N2
   N2 --> N3
   N3 --> N4
   N3 --> N5
   N2 --> N6
   N6 --> N7
   N6 --> N8
   N6 --> N9
   N2 --> N10
   N10 --> N11
   N11 --> N12
   N11 --> N13
   N11 --> N14
   N11 --> N15
   N11 --> N16
   N11 --> N17
   N11 --> N18
   N11 --> N19
   N11 --> N20
   N11 --> N21
   N1 --> N22
   N22 --> N23
   N23 --> N24
   N24 --> N25
   N23 --> N26
   N26 --> N27
   N23 --> N28
   N28 --> N29
   N22 --> N30
   N30 --> N31
   N31 --> N32
   N22 --> N33
   N33 --> N34
   N34 --> N35
   N34 --> N36
   N34 --> N37
   N33 --> N38
   N38 --> N39
   N38 --> N40
   N38 --> N41
   N33 --> N42
   N42 --> N43
   N42 --> N44
   N42 --> N45
   N1 --> N46
   N46 --> N47

   classDef root fill:#FF6B6B,stroke:#CC0000,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:20px,rx:15,ry:15;
   classDef group fill:#7E57C2,stroke:#4527A0,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef topic fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef chosen fill:#F72585,stroke:#B5179E,stroke-width:4px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef rejected fill:#9E9E9E,stroke:#424242,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef principle fill:#FFD166,stroke:#F7B801,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef pro fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef con fill:#FF8A65,stroke:#D84315,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef detail fill:#4ECDC4,stroke:#2A9D8F,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef note fill:#E1BEE7,stroke:#8E24AA,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef decision fill:#FFF176,stroke:#F9A825,stroke-width:3px,color:#000000,font-weight:bold,font-size:16px;
   classDef store fill:#90CAF9,stroke:#1565C0,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px;
   classDef web fill:#9575CD,stroke:#5E35B1,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef native fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef front fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
```

  
![Untitled 2.png](<assets/Untitled 2.png>)

```mermaid
flowchart LR
   subgraph FE["<b>Business: Front End</b>"]
      direction TB
      Send["Send<br/>Request"]:::front
      Raw["<b>Original</b><br/><b>Request</b><br/><br/>XHR<br/>Fetch<br/>Ajax<br/>Axios"]:::front
      Back["Data<br/>Returned"]:::front
   end
   subgraph JS["<b>Ajax Hook Web Container: JS Script</b>"]
      direction TB
      Conv["<b>Convert</b><br/><br/>to<br/>XMLHttpRequest<br/>open<br/>and<br/>send"]:::web
      D1{"Switch<br/>On?"}:::decision
      D2{"HTTP<br/>Or<br/>HTTPS?"}:::decision
      D3{"Has<br/>A<br/>Body?"}:::decision
      Ser["Serialize<br/>The<br/>Body"]:::web
      Bridge["Send<br/>The<br/>Body<br/>To<br/>Native<br/>Through<br/>The<br/>Bridge"]:::web
      AddId["<b>Add</b><br/><b>An</b><br/><b>Id</b><br/><br/>to<br/>the<br/>URL:<br/>?MyRequestId=123"]:::web
   end
   subgraph NA["<b>APP: Native Main Process</b>"]
      direction TB
      Deser["Deserialize"]:::native
      BodyDB[("Body<br/>Store")]:::store
      D4{"Carries<br/>An<br/>Id?"}:::decision
      Match["Match<br/>The<br/>Body<br/>By<br/>Request<br/>Id"]:::native
      DelId["Delete<br/>The<br/>Id<br/>From<br/>The<br/>URL"]:::native
      Proxy["<b>Ajax</b><br/><b>Proxy</b><br/><b>Request</b><br/><br/>the<br/>network<br/>library<br/>sends<br/>it"]:::native
      R302["302<br/>Request"]:::native
      Resp["<b>Receive</b><br/><b>The</b><br/><b>Response</b><br/><br/>Set-Cookie<br/>header"]:::native
      CookieDB[("Cookie<br/>Store")]:::store
   end
   Send --> Raw
   Raw --> Conv
   Conv --> D1
   D1 -->|"no"| Raw
   D1 -->|"yes"| D2
   D2 -->|"no"| Raw
   D2 -->|"yes"| D3
   D2 -->|"yes"| AddId
   D3 -->|"yes"| Ser
   Ser --> Bridge
   Bridge --> Deser
   Deser --> BodyDB
   AddId -->|"intercepted request"| D4
   D4 -->|"yes"| Match
   Match <--> BodyDB
   Match --> DelId
   DelId --> Proxy
   Proxy --> R302
   R302 --> Resp
   CookieDB -->|"read"| Proxy
   CookieDB -.->|"read: optional"| R302
   Resp -.->|"save: optional"| CookieDB
   Resp --> Back
   style FE fill:#E8F5E9,stroke:#2E7D32,stroke-width:2px,color:#000000,font-size:18px,rx:15,ry:15
   style JS fill:#EDE7F6,stroke:#5E35B1,stroke-width:2px,color:#000000,font-size:18px,rx:15,ry:15
   style NA fill:#E3F2FD,stroke:#1565C0,stroke-width:2px,color:#000000,font-size:18px,rx:15,ry:15

   classDef root fill:#FF6B6B,stroke:#CC0000,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:20px,rx:15,ry:15;
   classDef group fill:#7E57C2,stroke:#4527A0,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef topic fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef chosen fill:#F72585,stroke:#B5179E,stroke-width:4px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef rejected fill:#9E9E9E,stroke:#424242,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef principle fill:#FFD166,stroke:#F7B801,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef pro fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef con fill:#FF8A65,stroke:#D84315,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef detail fill:#4ECDC4,stroke:#2A9D8F,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef note fill:#E1BEE7,stroke:#8E24AA,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef decision fill:#FFF176,stroke:#F9A825,stroke-width:3px,color:#000000,font-weight:bold,font-size:16px;
   classDef store fill:#90CAF9,stroke:#1565C0,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px;
   classDef web fill:#9575CD,stroke:#5E35B1,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef native fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef front fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
```

  
  
![Untitled 3.png](<assets/Untitled 3.png>)

```mermaid
flowchart LR
   subgraph FE["<b>Business: Front End</b>"]
      direction TB
      Set["<b>document.cookie</b><br/><br/>set"]:::front
      Raw["Original<br/>Request"]:::front
      Get["<b>document.cookie</b><br/><br/>get"]:::front
   end
   subgraph JS["<b>Ajax Hook Web Container: JS Script</b>"]
      direction TB
      Hook["JS<br/>Script<br/>Intercepts<br/>The<br/>Request"]:::web
      D1{"Switch<br/>On?"}:::decision
      D2{"Standard<br/>Parameters?"}:::decision
      Fix["Repair<br/>The<br/>Parameters"]:::principle
      UpWK["Update<br/>The<br/>WebKit<br/>Process<br/>Cookie"]:::web
      WKDB[("Cookie<br/>Store:<br/>WebKit")]:::store
      Pass["Pass<br/>The<br/>Cookie<br/>To<br/>The<br/>Main<br/>Process<br/>Through<br/>JSBridge"]:::web
   end
   subgraph NA["<b>APP: Native Main Process</b>"]
      direction TB
      UpApp["Update<br/>The<br/>Main<br/>Process<br/>Cookie"]:::native
      AppDB[("Cookie<br/>Store:<br/>App")]:::store
   end
   Set --> Raw
   Raw --> Hook
   Hook --> D1
   D1 -->|"no"| Raw
   D1 -->|"yes"| D2
   D2 -->|"no"| Fix
   D2 -->|"yes"| UpWK
   Fix --> UpWK
   UpWK -->|"save"| WKDB
   UpWK --> Pass
   Pass --> UpApp
   UpApp -->|"save"| AppDB
   AppDB --> Get
   style FE fill:#E8F5E9,stroke:#2E7D32,stroke-width:2px,color:#000000,font-size:18px,rx:15,ry:15
   style JS fill:#EDE7F6,stroke:#5E35B1,stroke-width:2px,color:#000000,font-size:18px,rx:15,ry:15
   style NA fill:#E3F2FD,stroke:#1565C0,stroke-width:2px,color:#000000,font-size:18px,rx:15,ry:15

   classDef root fill:#FF6B6B,stroke:#CC0000,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:20px,rx:15,ry:15;
   classDef group fill:#7E57C2,stroke:#4527A0,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef topic fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef chosen fill:#F72585,stroke:#B5179E,stroke-width:4px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef rejected fill:#9E9E9E,stroke:#424242,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef principle fill:#FFD166,stroke:#F7B801,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef pro fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef con fill:#FF8A65,stroke:#D84315,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef detail fill:#4ECDC4,stroke:#2A9D8F,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef note fill:#E1BEE7,stroke:#8E24AA,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef decision fill:#FFF176,stroke:#F9A825,stroke-width:3px,color:#000000,font-weight:bold,font-size:16px;
   classDef store fill:#90CAF9,stroke:#1565C0,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px;
   classDef web fill:#9575CD,stroke:#5E35B1,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef native fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef front fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
```

![Untitled 4.png](<assets/Untitled 4.png>)

```mermaid
flowchart LR
   N1["<b>Synchronous</b><br/><b>Requests</b><br/><b>In</b><br/><b>The</b><br/><b>Ajax</b><br/><b>Hook:</b><br/><b>Overview</b>"]:::root
   N2["<b>Why</b>"]:::group
   N3["let<br/>a<br/>=<br/>func()<br/>must<br/>return<br/>a<br/>value<br/>at<br/>once"]:::detail
   N4["i18n<br/>scripts,<br/>third-party<br/>game<br/>pages,<br/>Tmall<br/>pages"]:::detail
   N5["<b>How</b>"]:::group
   N6["<b>WebKit</b><br/><b>prompt</b><br/><b>blocks</b><br/><b>across</b><br/><b>processes</b><br/><b>and</b><br/><b>carries</b><br/><b>the</b><br/><b>data</b>"]:::chosen
   N7["Console<br/>calls<br/>are<br/>outside<br/>the<br/>queue:<br/>no<br/>console<br/>debugging"]:::con
   N8["<b>Switches</b>"]:::group
   N9["Synchronous<br/>request<br/>white<br/>list:<br/>off<br/>by<br/>default"]:::pro
   N10["document.get<br/>white<br/>list"]:::pro
   N11["document.set<br/>white<br/>list"]:::pro
   N12["Cookie<br/>hook<br/>black<br/>list<br/>for<br/>third-party<br/>pages"]:::con
   N13["<b>Configurations</b>"]:::group
   N14["Cookie<br/>hook<br/>YES;<br/>sync<br/>set<br/>NO;<br/>document<br/>get<br/>NO"]:::principle
   N15["Cookie<br/>hook<br/>YES;<br/>sync<br/>set<br/>NO;<br/>document<br/>get<br/>YES"]:::principle
   N16["Cookie<br/>hook<br/>NO;<br/>sync<br/>set<br/>NO;<br/>document<br/>get<br/>NO"]:::principle

   N1 --> N2
   N2 -->|"need"| N3
   N2 -->|"where"| N4
   N1 --> N5
   N5 -->|"mechanism"| N6
   N5 -->|"limit"| N7
   N1 --> N8
   N8 -->|"master"| N9
   N8 -->|"helper"| N10
   N8 -->|"helper"| N11
   N8 -->|"fallback"| N12
   N1 --> N13
   N13 -->|"95 percent"| N14
   N13 -->|"4 percent"| N15
   N13 -->|"1 percent"| N16

   classDef root fill:#FF6B6B,stroke:#CC0000,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:20px,rx:15,ry:15;
   classDef group fill:#7E57C2,stroke:#4527A0,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef topic fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef chosen fill:#F72585,stroke:#B5179E,stroke-width:4px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef rejected fill:#9E9E9E,stroke:#424242,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef principle fill:#FFD166,stroke:#F7B801,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef pro fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef con fill:#FF8A65,stroke:#D84315,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef detail fill:#4ECDC4,stroke:#2A9D8F,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef note fill:#E1BEE7,stroke:#8E24AA,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef decision fill:#FFF176,stroke:#F9A825,stroke-width:3px,color:#000000,font-weight:bold,font-size:16px;
   classDef store fill:#90CAF9,stroke:#1565C0,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px;
   classDef web fill:#9575CD,stroke:#5E35B1,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef native fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef front fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
```

  
  
iOS/Android JS脚本统一方案

> [!info] How to call functions in android and iOS swift from javascript in similar way  
> Thanks for contributing an answer to Stack Overflow!  
> [https://stackoverflow.com/questions/47829237/how-to-call-functions-in-android-and-ios-swift-from-javascript-in-similar-way](https://stackoverflow.com/questions/47829237/how-to-call-functions-in-android-and-ios-swift-from-javascript-in-similar-way)  
  
wkwebview 跟app 是独立的进程？ wkwebview网络通信也是单独的进程？是我理解有问题？
WK主要是三个进程，Network、Storage和WebContent，Network和Storage是共享的独立进程，WebContent是用到多少个WKWebView就会有多少WebContent进程
一个app有多个webview就有多个webcontent？
对，所有的webview都有独立的进程webcontent，这样一个webview崩了不会影响别的webview
nsurl protocol 拦截网络请求 可以拦截到network的进程的请求，但是它本身是在app进程内吗？
nsurl protocol 拦截网络请求 可以拦截到network的进程的请求，但是它本身是在app进程内吗？
  
一般情况下，所有webcontent的请求都会发送到Network进程处理，Network进程本身就有一个URLProtocol拦截，如果在App的进程用URLProtocol和私有API注册了，那Network进程的请求就会转发到App进程对应的URLProtocol
碰到一个奇怪的问题，后端说是app这边网络请求串了，这些都是nsurlprotocol拦截然后修改请求发出去的，我点了快200次也没复现，但是有的人会偶发。。。我再看看代码￼
你们是nsurlprotocol和WKURLSchemeHandler一起用吗？
那响应的结果还是会原路回去？
目前只用了nsurlprotocol这个. 这个会丢body.丢body，跨域问题一大堆，挺烦的
原路返回. WKURLSchemeHandler 这个不是也会丢吗？.比URLProtocol好一点，少量场景会丢，能用的范围广一些.这个重定向是坑
是的，H5都是get过来，然后原生修改为post发出去.
重定向能解.调私有API通知一下WebContent就行.
哪个私有api，我没搜到.WebContent只是不知道发生了重定向，所以最后展示有问题，WebKit源码是开源的，搜一下WKURLSchemeTask方法看一下，太细的不方便说了.,
WebContent只是不知道发生了重定向，所以最后展示有问题，WebKit源码是开源的，搜一下WKURLSchemeTask方法看一下，太细的不方便说了
  
  
![Untitled 5.png](<assets/Untitled 5.png>)

```mermaid
flowchart LR
   N1["<b>WKURLSchemeTaskPrivate:</b><br/><b>WebKit</b><br/><b>Private</b><br/><b>Protocol</b>"]:::root
   N2["<b>Declaration</b>"]:::group
   N3["WebKit/WKURLSchemeTask.h"]:::detail
   N4["WKURLSchemeTask"]:::detail
   N5["macOS<br/>10.13<br/>iOS<br/>11.0"]:::note
   N6["<b>Redirect</b><br/><b>Methods</b>"]:::group
   N7["<b>_willPerformRedirection:</b><br/><b>newRequest:</b><br/><b>completionHandler:</b>"]:::chosen
   N8["macOS<br/>12.0<br/>iOS<br/>15.0"]:::note
   N9["Send<br/>the<br/>server<br/>response<br/>and<br/>a<br/>proposed<br/>new<br/>request<br/>to<br/>the<br/>task"]:::principle
   N10["WebKit<br/>may<br/>change<br/>the<br/>proposed<br/>request"]:::principle
   N11["The<br/>completion<br/>handler<br/>returns<br/>the<br/>request<br/>to<br/>commit"]:::principle
   N12["Any<br/>other<br/>callback<br/>before<br/>the<br/>handler<br/>runs<br/>throws;<br/>only<br/>didFailWithError<br/>is<br/>allowed"]:::con
   N13["A<br/>callback<br/>after<br/>the<br/>app<br/>was<br/>told<br/>to<br/>stop<br/>the<br/>task<br/>throws"]:::con
   N14["<b>_didPerformRedirection:</b><br/><b>newRequest:</b>"]:::topic
   N15["Tells<br/>WebKit<br/>the<br/>task<br/>was<br/>redirected,<br/>for<br/>example<br/>an<br/>HTTP<br/>redirect"]:::principle
   N16["<b>Properties</b>"]:::group
   N17["BOOL<br/>_requestOnlyIfCached"]:::detail
   N18["macOS<br/>10.15<br/>iOS<br/>13.0"]:::note
   N19["WKFrameInfo<br/>_frame"]:::detail
   N20["macOS<br/>11.0<br/>iOS<br/>14.0"]:::note

   N1 --> N2
   N2 -->|"imports"| N3
   N2 -->|"extends"| N4
   N2 -->|"available"| N5
   N1 --> N6
   N6 --> N7
   N7 -->|"available"| N8
   N7 -->|"step 1"| N9
   N7 -->|"step 2"| N10
   N7 -->|"step 3"| N11
   N7 -->|"rule"| N12
   N7 -->|"rule"| N13
   N6 --> N14
   N14 -->|"use"| N15
   N1 --> N16
   N16 --> N17
   N17 -->|"available"| N18
   N16 --> N19
   N19 -->|"available"| N20

   classDef root fill:#FF6B6B,stroke:#CC0000,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:20px,rx:15,ry:15;
   classDef group fill:#7E57C2,stroke:#4527A0,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef topic fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef chosen fill:#F72585,stroke:#B5179E,stroke-width:4px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef rejected fill:#9E9E9E,stroke:#424242,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef principle fill:#FFD166,stroke:#F7B801,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef pro fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef con fill:#FF8A65,stroke:#D84315,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef detail fill:#4ECDC4,stroke:#2A9D8F,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef note fill:#E1BEE7,stroke:#8E24AA,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef decision fill:#FFF176,stroke:#F9A825,stroke-width:3px,color:#000000,font-weight:bold,font-size:16px;
   classDef store fill:#90CAF9,stroke:#1565C0,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px;
   classDef web fill:#9575CD,stroke:#5E35B1,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef native fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef front fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
```

都network进程处理的请求，urlprotocol只是拦截重新封装，这样的话应该是不会发生多个请求串的情况的吧，h5异步多个请求
看上去像是这个.
![Untitled 6.png](<assets/Untitled 6.png>)

```mermaid
flowchart LR
   Title["Network<br/>Redirect<br/>In<br/>WKURLSchemeHandler"]:::root
   Scene["<b>Scene</b><br/><br/>WKURLSchemeHandler<br/>has<br/>no<br/>public<br/>redirect<br/>API"]:::con
   Why["<b>Analysis</b><br/><br/>Apple<br/>made<br/>it<br/>for<br/>custom<br/>URL<br/>schemes,<br/>so<br/>it<br/>ignores<br/>network<br/>matters"]:::principle
   Fix["<b>Solution</b><br/><br/>The<br/>WebKit<br/>source<br/>has<br/>a<br/>private<br/>redirect<br/>method"]:::chosen
   Api["_didPerformRedirection:<br/>newRequest:"]:::native
   Impl["<b>Inside</b><br/><br/>Calls<br/>didPerformRedirection<br/>of<br/>the<br/>URL<br/>scheme<br/>task<br/>on<br/>the<br/>main<br/>run<br/>loop"]:::web
   Raise["Raises<br/>An<br/>Exception<br/>When<br/>Needed"]:::web
   Note1["<b>Caution</b><br/><b>1</b><br/><br/>It<br/>is<br/>a<br/>private<br/>API:<br/>obfuscate<br/>the<br/>name<br/>to<br/>pass<br/>review"]:::note
   Note2["<b>Caution</b><br/><b>2</b><br/><br/>It<br/>changes<br/>the<br/>request<br/>of<br/>WKURLSchemeTask<br/>directly;<br/>not<br/>a<br/>perfect<br/>fix"]:::note
   Title --> Scene
   Scene -->|"why"| Why
   Why -->|"so"| Fix
   Fix -->|"method"| Api
   Api --> Impl
   Impl --> Raise
   Fix -->|"but"| Note1
   Fix -->|"but"| Note2

   classDef root fill:#FF6B6B,stroke:#CC0000,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:20px,rx:15,ry:15;
   classDef group fill:#7E57C2,stroke:#4527A0,stroke-width:3px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef topic fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef chosen fill:#F72585,stroke:#B5179E,stroke-width:4px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef rejected fill:#9E9E9E,stroke:#424242,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:18px,rx:15,ry:15;
   classDef principle fill:#FFD166,stroke:#F7B801,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef pro fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef con fill:#FF8A65,stroke:#D84315,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef detail fill:#4ECDC4,stroke:#2A9D8F,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef note fill:#E1BEE7,stroke:#8E24AA,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef decision fill:#FFF176,stroke:#F9A825,stroke-width:3px,color:#000000,font-weight:bold,font-size:16px;
   classDef store fill:#90CAF9,stroke:#1565C0,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px;
   classDef web fill:#9575CD,stroke:#5E35B1,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef native fill:#118AB2,stroke:#073B4C,stroke-width:2px,color:#FFFFFF,font-weight:bold,font-size:16px,rx:15,ry:15;
   classDef front fill:#06D6A0,stroke:#039676,stroke-width:2px,color:#000000,font-weight:bold,font-size:16px,rx:15,ry:15;
```

<!-- CYL-REVIEW-BEGIN -->
## 第三轮复核（2026-12-13，任务 21）

> 第三轮补齐了第二轮列出的实现与测试。本笔记开头的步骤表已按第三轮重新标记；下方“复核”一节是第二轮的记录，其中被第三轮改变的条目列在下面的“第三轮条目表”。
> 运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过；HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）。

### 第三轮条目表

| 条目 | 内容 | 第三轮的处理与代码 | 实际运行过的测试 | 状态 |
|:--|:--|:--|:--|:--|
| 1 | 拦截后 POST body 丢失（思维导图） | HarmonyOS 已在模拟器上运行：hook 关闭时 XHR、fetch、表单的 POST body 均到达 | 模拟器运行（记录请求的本地服务） | 完成 |
| 7 | 兜底方案一 / 二、黑白名单、上报、埋点 | 已实现：页面开关（`pageRequestedAjaxHook`）、`ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules` / `cookieHookExcludedPageRules`、`ajaxHookEventHandler`、`ajaxHookBodySizeReportThreshold`、`syncsCookiesForInterceptedRequests`；Android：`CYLJSBridgeEngine.isAjaxHookEnabled` | `testThePageTurnsTheHookOffAndKeepsItsBody`、`testAPageCannotTurnOnAHookTheAppHasOff`、`testAPageOnTheBlackListIsNotHooked`、`testOnlyPagesOnTheWhiteListAreHooked`、`testAPageOnTheCookieBlackListDoesNotReachTheAppStore`、`testTheHookReportsItsEvents`、`testTheCookieStepOfInterceptedRequestsCanBeSwitchedOff`；Android `theAjaxHookIsTurnedOnAndOffWhileTheAppRuns` | 完成 |
| 8 | 离线包与浏览器缓存 | `no-cache` 的资源每次都请求，仍新鲜的缓存资源不再请求（实测） | `testNoCacheResourcesAreRequestedEveryTimeAndCachedOnesAreNot` | 完成 |

本笔记 29 步全部完成。

## 复核（2026-12-13，任务 21）

> 复核方法：重读原文与全部图片，把每个条目对到代码（文件）与**实际运行过**的测试；没有运行证据的一律重新标为 TODO。运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过。HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）；Flutter / React Native 的 Android 侧示例已在模拟器上运行（第三轮）；它们的 iOS 侧尚未编写。

### 结论

第一轮把本笔记标为“12/12 完成”不成立：当时没有任何测试重放本笔记自己的用例。本轮补测后**发现并修复 5 个内核缺陷**，其余未完成的步骤见上方步骤表（主要是笔记描述的线上功能内核并未实现）。

### 条目逐项

| # | 笔记条目（位置） | iOS 处理 | Android | 其他端 | 验收标准 | 测试（已运行） | 状态 |
|:--|:--|:--|:--|:--|:--|:--|:--|
| 1 | 拦截后 POST body 丢失（思维导图） | body 按请求 id 缓存并在 `CYLJSBridgeAjaxURLProtocol` 还原 | 默认不拦截，不丢 body；可选原生 `ajax` 模块 | HarmonyOS 不拦截；Flutter / RN 走 Android 内核；小程序不适用 | 服务端收到的 body 与页面发送的一致，且只有一个请求 | `testXHRPostBodyReachesTheServer`、`testFetchPostBodyReachesTheServer` | 完成（iOS）；Android 页面级测试 TODO（第二轮的记录；现状见上方第三轮条目表 1） |
| 2 | 请求流程图：加 id → 匹配 body → 删除 id | `CYLJSBridgeAjaxProtocolHook.ts` 加 id；`startLoading` 删除 | 不适用（无 id） | 同上 | 服务端请求行与请求头中不出现 `CYLJSBridge` | `testTheRequestIdNeverReachesTheServer` | 完成 |
| 3 | 302 请求取 / 存 cookie | 每一跳保存 `Set-Cookie` 并按新 URL 重写 `Cookie` 头（本轮修复，详见 sso 笔记） | 原生模块逐跳读写 `CookieManager` | 同上 | 下一跳带上重定向设置的 cookie，且不带别的主机的 cookie | `CYLWebViewControllerLoginRedirectTests` 7 项 ×2 模式 | 完成（iOS） |
| 4 | Cookie hook（set / get / 参数修复） | `CYLJSBridgeCookieHook.ts` + `CYLJSBridgeModuleCookie.swift` | 不适用：单一存储 | 不适用 | 页面写入后 App 存储中恰好一个同名 cookie；HttpOnly 对页面不可见 | 3 项，见上表 | 完成（iOS） |
| 5 | 同步请求（prompt 阻塞） | 同步 body 改由携带请求传递（≤512 KB），超出回退到 prompt | 模块在 prompt 内等待 | HarmonyOS 仅 syncCall；小程序返回 null | 回调顺序 1,2,3；解析期同步 GET 就地返回 | `testSynchronousRequestOrderInTheDefaultMode`、`testASynchronousGetWhileThePageIsParsedAnswersInPlace` | 完成（iOS） |
| 6 | 不 hook 的页面（START / END） | 见下方代码 | 开关为构造参数 | Flutter 按 widget；RN 进程级 | 被 hook 的 WebView 存活时，未 hook 页面的 POST body 不丢 | 第 3 行的 5 项 | 完成（iOS，有一条限制） |
| 7 | 兜底方案一 / 二、黑白名单、上报、埋点 | 未实现 | 未实现 | 未实现 | — | 预期失败测试 1 项 | TODO（第二轮的记录；现状见上方第三轮条目表 7） |
| 8 | 离线包与浏览器缓存 | FAQ（文档） | 同一建议 | 同一建议 | 未定义可执行标准 | 无 | 文档；`no-cache` 效果 TODO（第二轮的记录；现状见上方第三轮条目表 8） |
| 9 | 一套 JS 供各端使用 | `scripts/sync-bridge-js.js` | 生成 | 生成 | 各端副本与 `TS/src` 构建结果一致 | `conformance.test.js` | 完成 |
| 10 | `WKURLSchemeHandler` 重定向需私有 API | 未使用（内核用 `NSURLProtocol`） | — | — | 源码中无该私有调用 | grep | 完成（记录） |

### 本轮修复的缺陷与代码

1. **开关在下一个页面失效**：页面就绪后设置的 `enableAjaxHook` 只对当前页面执行脚本，下一个页面仍运行旧值的 user script。
2. **替换 user script 时 bridge 脚本丢失**：`userContentController.userScripts` 返回的是 WebKit 的活动数组，`removeAllUserScripts()` 之后“副本”也空了。
3. **未 hook 的页面丢 body**：`http` / `https` 注册作用于整个进程。
4. **最后一个被 hook 的 WebView 释放后注册仍保留**。
5. **cookie 缺省 path**：原为 "/"，现为页面目录。

```swift
// CYLJSBridgeConfig.swift：设置对当前页面与之后每个页面都有效
private func evaluateConfigScript(_ script: String, key: String) {
    if engine?.bridgeReady == true {
        CYLJSBridgeJSExecutor.evaluateJavaScript(script, in: engine?.webView, completionHandler: nil)
    }
    guard let controller = engine?.webView?.configuration.userContentController else { return }
    if let old = configUserScripts[key], controller.userScripts.contains(where: { $0 === old }) {
        let scripts = controller.userScripts.map { $0 }   // 必须真正复制
        controller.removeAllUserScripts()
        for userScript in scripts where userScript !== old { controller.addUserScript(userScript) }
    }
    let userScript = WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: false)
    controller.addUserScript(userScript)
    configUserScripts[key] = userScript
}

// 不 hook 的页面：其他 SDK 的界面出现 / 消失时
CYLJSBridgeConfig.pauseAjaxHookInterception()
CYLJSBridgeConfig.resumeAjaxHookInterception()
// hook 关闭的 CYLWebView 在 window 中显示期间自动完成这两次调用
// （CYLJSBridgeConfig.pausesAjaxHookForShownUnhookedWebView，默认 true）
```

限制：暂停期间，被盖住的已 hook WebView 同样不被拦截；同一屏内 hook 与未 hook 的 WebView 不能同时正常工作。
<!-- CYL-REVIEW-END -->
