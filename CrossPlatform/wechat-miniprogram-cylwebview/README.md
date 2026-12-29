# cyl-web-view-controller-miniprogram

CYLWebViewController for WeChat Mini Program: `cyl-web-view`, a `web-view` component with a JSBridge engine,
`cyl-web-address-bar`, the address field for a page before it, and
`h5/CYLJSBridgeMiniProgram.js`, the transport file for the page. The page uses the same `window.CYLJSBridge` as on iOS and Android; the Mini Program side has the same modules and the same dispatcher
behaviour as the Android library. The bridge includes MIT licensed code (see [LICENSE](LICENSE)). Decisions and the feature table: [docs/CrossPlatform.md](../../docs/CrossPlatform.md).

**[CN]** CYLWebViewController 的微信小程序包：`cyl-web-view`（带 JSBridge 引擎的 `web-view` 组件）、`cyl-web-address-bar`（放在前一页面的地址栏）与页面端传输文件
`h5/CYLJSBridgeMiniProgram.js`。页面使用与 iOS、Android 相同的 `window.CYLJSBridge`；小程序端的模块与分发器行为
与 Android 库一致。桥含 MIT 协议代码（见 LICENSE）。决策与功能表见 docs/CrossPlatform.md。

**[EN]** Read "Limits" first. The `web-view` component gives a Mini Program very little, so this is a queued bridge,
not a live one. **[CN]** 请先阅读“限制”一节。`web-view` 组件给小程序的能力很少，因此这是一个排队的桥，而不是实时的桥。

## What to use it for / 适用范围

| | [EN] | [CN] |
|:---|:---|:---|
| Works while the page is shown | Events from the Mini Program to the page: `engine.dispatchEvent(name, data)` → `CYLJSBridge.on(name, ...)`. | 小程序发给页面的事件：`engine.dispatchEvent(name, data)` → `CYLJSBridge.on(name, ...)`。 |
| Works, late | One-way messages from the page to the Mini Program: `CYLJSBridge.call(module, method, data)` without a callback. The method runs when WeChat hands over the queue (back, share, destroy). | 页面发给小程序的单向消息：不带回调的 `CYLJSBridge.call(module, method, data)`。方法在微信交出队列时（后退、分享、销毁）才执行。 |
| Do not build on it | A call with a callback. Its answer reaches the page only when the queue was handed over by a share; after a back or a destroy the page is gone. | 带回调的调用。只有因分享而交出的队列，其应答才能回到页面；后退或销毁之后页面已不存在。 |
| Not available | `syncCall` (returns `null`). | `syncCall`（返回 `null`）。 |

## Trust / 信任

**[EN]** The messages for the page travel in the fragment of its address, and anyone can write an address. The page file
reads the fragment only inside a Mini Program, so a crafted link does nothing in a browser; inside a Mini Program it
cannot tell a message of the Mini Program from one in a link that the Mini Program was made to open (a path parameter,
a shared card). Treat the data of `CYLJSBridge.on(...)` and of callbacks as untrusted input on this platform: never take
a login state, a payment result or anything else that matters from it without asking your server. Do not put secrets
into events either: the fragment is part of the address until the page file has read it.

**[CN]** 发给页面的消息放在页面地址的片段中，而地址谁都可以构造。页面端文件只在小程序内读取片段，所以构造的链接在浏览器中无效；
但在小程序内，它无法区分“小程序发来的消息”与“小程序被诱导打开的链接中自带的消息”（路径参数、分享卡片）。
在本平台上请把 `CYLJSBridge.on(...)` 与回调得到的数据视为不可信输入：登录状态、支付结果等关键信息必须向你的服务器确认。
也不要在事件中放敏感信息：在页面端文件读取之前，片段是地址的一部分。

## Status / 状态

- **[EN]** Run: `npm test` (node --test; the dispatcher, the hash encoding in both directions, the component's logic
  with WeChat stubbed, the whole loop with the real bridge script in a fake page, the address rules, the history, the
  address field with a stand-in for `cyl-search-bar`, and the example's pages with WeChat stubbed).
  **[CN]** 已运行：`npm test`（分发器、双向 hash 编解码、以桩替代微信的组件逻辑、在模拟页面中用真实桥接脚本跑通的完整回路、
  地址规则、历史、以替身代替 `cyl-search-bar` 的地址栏，以及以桩替代微信的示例页面）。
- **[EN]** Not run: anything in WeChat. A `web-view` needs a Mini Program with a non-tourist AppID (the WeChat
  documentation, quoted from memory and not re-read for this change, also excludes personal accounts) and a configured business domain; the example has the placeholder
  AppID `touristappid`. So the behaviour of WeChat that the design depends on is unverified: see "Unverified".
  **[CN]** 未运行：任何在微信中的行为。`web-view` 需要非游客 AppID 的小程序（微信文档还排除个人主体小程序；此处凭记忆引用，本次未重新查阅）以及已配置的业务域名；
  示例使用占位 AppID `touristappid`。因此本设计所依赖的微信行为均未验证，见“未验证”一节。

- **[EN]** The WeChat documentation could not be fetched while this was written. Every statement about WeChat here is
  from memory of that documentation: when `bindmessage` fires (including "copy link"), the JSSDK version (1.3.2) and
  its address, the two ways to detect a Mini Program, the AppID and business domain rules. Check them against the
  current documentation. **[CN]** 编写时无法访问微信文档。这里关于微信的所有说法均凭对文档的记忆：`bindmessage` 的触发时机（含“复制链接”）、
  JSSDK 版本（1.3.2）及其地址、判断小程序环境的两种方式、AppID 与业务域名的规则。请对照最新文档核实。

## Limits / 限制

| | [EN] | [CN] |
|:---|:---|:---|
| Page to Mini Program | `wx.miniProgram.postMessage` only queues. WeChat fires `bindmessage` with the whole queue when the user goes back, shares (or copies the link, on newer base libraries), or the component is destroyed. A module method therefore runs late, not when the page calls it. | `wx.miniProgram.postMessage` 只是排队。微信在用户后退、分享（较新基础库还包括复制链接）或组件销毁时，才通过 `bindmessage` 一次交出全部消息。因此模块方法是延迟执行的。 |
| Callbacks | After a back or a destroy the page is gone. Only the answers to a queue that arrived on a share (or copy link) can reach the page. | 后退或销毁之后页面已不存在。只有在分享（或复制链接）时到达的那批消息，其应答才能回到页面。 |
| Mini Program to page | No API runs script in the page or posts to it. The only channel is `src`: callback answers and events travel in its hash, `#cyljsbridge=<encoded JSON array of {seq, sid, message}>`. The fragment of your own `src` stays in front (`#section-2&cyljsbridge=...`), and the page file puts it back once it has read the messages (`history.replaceState`), hiding that one `hashchange` from listeners added after it. So an anchor is kept, and a hash router should not see a route change; the router case was not run. Each message adds an entry to the page's history. The hash holds the last 16 messages; keep data small, a URL has a length limit. | 没有在页面中执行脚本或向页面发消息的接口。唯一通道是 `src`：回调应答与事件放在 hash 中。你自己的 `src` 中的片段保留在前（`#section-2&cyljsbridge=...`），页面端文件读完消息后会把它恢复（`history.replaceState`），并对在它之后添加的监听隐藏这一次 `hashchange`。因此锚点得以保留，hash 路由理应看不到路由变化；路由场景未运行验证。每条消息会在页面历史中增加一条记录。hash 保留最近 16 条消息；数据请保持精简，URL 有长度限制。 |
| Reload | The page file remembers, in `sessionStorage`, the last message it handled from this engine, and it removes the messages from the address after reading them. A reload, or a return to the address from the history, therefore delivers nothing twice. Without `sessionStorage` a reload of an address that still holds messages delivers them again. | 页面端文件在 `sessionStorage` 中记住已处理的本引擎的最后一条消息，并在读取后把消息从地址中移除。因此重新加载或从历史记录回到该地址时不会重复送达。没有 `sessionStorage` 时，重新加载仍带有消息的地址会再次送达。 |
| `syncCall` | Cannot work: `web-view` has no hook for `window.prompt`. Inside a Mini Program `CYLJSBridge.syncCall` returns `null` (the page file answers the prompt with an empty text, so no dialog is shown). | 无法支持：`web-view` 没有 `window.prompt` 的钩子。在小程序内 `CYLJSBridge.syncCall` 返回 `null`（页面端文件以空文本应答，不会弹出对话框）。 |
| Script injection | None. The page loads the JSSDK, the page file and the bridge script itself (below). A page you do not own cannot get the bridge. | 不支持。页面自己加载 JSSDK、页面端文件与桥接脚本（见下）。非自有页面无法获得桥。 |
| Bridge ready | `bridgeready` / `engine.isBridgeReady` mean "the first queue of the shown page arrived", not "the page has loaded". Once per page: when `bindload` reports another page, the next queue fires `bridgeready` again. | `bridgeready` / `engine.isBridgeReady` 的含义是“当前页面的第一批消息已到达”，而不是“页面已加载”。每个页面一次：`bindload` 报告另一个页面后，下一批消息会再次触发 `bridgeready`。 |
| Failures | A call with a callback for an unknown module or method, or whose method throws, is answered with `{error: "moduleNotFound" \| "methodNotFound" \| "failed", message}` (docs/CrossPlatform.md, "Failures"), when an answer can reach the page at all. | 带回调的调用若模块或方法不存在、或方法抛出异常，会以 `{error: "moduleNotFound" \| "methodNotFound" \| "failed", message}` 应答（前提是应答还能到达页面）。 |
| Layout | A `web-view` fills its page and covers every other component. So the address field, a progress HUD, an error page, pull to refresh and the check list cannot be on the page of the `cyl-web-view`: see "Address field, error page, check list". | `web-view` 铺满页面并覆盖其他所有组件。因此地址栏、进度 HUD、错误页、下拉刷新与检查列表都不能放在 `cyl-web-view` 所在页面：见“地址栏、错误页、检查列表”。 |
| Not included | Ajax hook, Cookie sync, web view pool: not applicable (docs/CrossPlatform.md). | 不包含 Ajax hook、Cookie 同步、WebView 池：不适用。 |

## Unverified / 未验证

**[EN]** These are assumptions about WeChat that no test here can check:
**[CN]** 以下是对微信行为的假设，这里的测试无法验证：

1. **[EN]** Changing only the hash of `src` does not reload the page and fires `hashchange` in it (a same-document
   navigation). This is what the whole channel towards the page rests on, and it must be seen in DevTools and on a
   phone before the package is relied on. If a client reloads instead, the page file still reads the hash at load, so
   events arrive, but every message reloads the page and the callbacks of the reloaded page are lost. **[CN]** 只改变 `src` 的 hash 不会重新加载页面，并在页面中触发 `hashchange`。
   若某个客户端改为重新加载，页面端文件在加载时仍会读取 hash，事件可以送达，但页面重载前的回调会丢失。
2. **[EN]** `bindload` reports the URL of the page the user navigated to (`detail.src`); the component adds the hash to
   that URL. **[CN]** `bindload` 会报告用户跳转到的页面地址（`detail.src`）；组件把 hash 加在该地址上。
3. **[EN]** Module objects with functions pass through the `modules` property unchanged. The example does not depend on
   it: it registers in code. **[CN]** 含函数的模块对象经 `modules` 属性传入时保持不变。示例不依赖这一点：它用代码注册。
4. **[EN]** The Mini Program detection in the page file (`window.__wxjs_environment === 'miniprogram'` or
   `miniProgram` in the user agent) and that `window.prompt` would otherwise show a dialog. The page file reads the
   hash only when this detection says "Mini Program": if it is wrong in some client, no message reaches the page there.
   **[CN]** 页面端文件对小程序环境的判断，以及不拦截时 `window.prompt` 会弹出对话框。页面端文件仅在判断为小程序时读取 hash：
   若某个客户端判断有误，消息在那里无法到达页面。
6. **[EN]** `history.replaceState` and `sessionStorage` behave in the `web-view` as in a browser.
   **[CN]** `history.replaceState` 与 `sessionStorage` 在 `web-view` 中的行为与浏览器一致。

5. **[EN]** WeChat on iOS shows the page in a WKWebView, which has a real `window.webkit.messageHandlers`. The shim of
   the bridge script adds its `CYLJSBridgeMessage` handler to that object; the fake page of the tests has no `webkit`.
   **[CN]** iOS 微信用 WKWebView 显示页面，其中存在真实的 `window.webkit.messageHandlers`。桥接脚本的垫片要把 `CYLJSBridgeMessage`
   加到该对象上；测试中的模拟页面没有 `webkit`。

7. **[EN]** The order of `bindmessage`, the `onUnload` of the page of the web-view and the `onShow` of the page before it
   when the user goes back. The example does not depend on it: the report goes to an object of the app, and the
   Self-check page reads it when it loads and listens for a later arrival. **[CN]** 用户后退时 `bindmessage`、web-view 所在页面的 `onUnload`
   与前一页面的 `onShow` 之间的先后顺序。示例不依赖该顺序：report 交给应用级对象，Self-check 页面在加载时读取，并监听之后才到达的情况。
8. **[EN]** `binderror` fires for a page that cannot be loaded. Which field of its `detail` names the address is not
   known here (the example takes `url`, `fullUrl` or `src`, whichever is there, else the address it was given). What counts as a failure (an HTTP error status, a domain that is not a business domain)
   is WeChat's decision. **[CN]** 页面无法加载时触发 `binderror`。其 `detail` 中哪个字段是地址，这里无从确认（示例依次取 `url`、`fullUrl`、`src` 中存在的一个，都没有时使用传入的地址）。
   哪些情况算失败（HTTP 错误状态、非业务域名）由微信决定。
9. **[EN]** The libraries' components in WeChat: `cyl-search-bar`, `cyl-tag-list`, `cyl-placeholder` and `cyl-refresh` at
   the pinned commits were not rendered here. CYLSearchViewController at its pinned commit names older commits of its two
   sub-dependencies than the ones pinned here; every component path and `require` resolves (a test), nothing more is known.
   Whether a tag keeps the green and red of the check images is not known either. CYLDeallocBlockExecutor's files at the
   pinned commit use object spread (`withLifecycle`) and `WeakRef` (`deref()`), and CollectionViewClassifyMenu's `makeTag` uses
   object spread; whether the DevTools compile and the base library in use accept them was not seen here. **[CN]** 各库的组件在微信中的表现：固定提交下的
   `cyl-search-bar`、`cyl-tag-list`、`cyl-placeholder` 与 `cyl-refresh` 未在此渲染过。CYLSearchViewController 在其固定提交中所指的两个子依赖的提交
   比这里固定的更早；全部组件路径与 `require` 均可解析（有测试），除此之外一无所知。标签是否保留检查图标的红绿颜色也未知。
   固定提交下 CYLDeallocBlockExecutor 的文件使用了对象展开（`withLifecycle`）与 `WeakRef`（`deref()`），CollectionViewClassifyMenu 的 `makeTag` 也使用对象展开；
   开发者工具的编译与所用基础库是否接受它们，这里未见到。
10. **[EN]** A Mini Program that uses only `cyl-web-view` and does not install CYLSearchViewController: whether DevTools
    accepts the package's unused `cyl-web-address-bar`, whose `usingComponents` path then does not resolve.
    **[CN]** 只使用 `cyl-web-view` 且未安装 CYLSearchViewController 的小程序：开发者工具是否接受本包中未被使用的 `cyl-web-address-bar`
    （此时其 `usingComponents` 路径无法解析）。

## Use / 使用

**[EN]** Mini Program side. **[CN]** 小程序端。

Mini Program (`package.json`: `"cyl-web-view-controller-miniprogram": "file:../path/to/wechat-miniprogram-cylwebview"`,
then DevTools "Build npm", or `example/scripts/cyl_install_components.js`):

```json
{ "usingComponents": { "cyl-web-view": "cyl-web-view-controller-miniprogram/cyl-web-view/index" } }
```

```html
<cyl-web-view id="web" src="{{url}}" modules="{{modules}}" bind:bridgeready="onBridgeReady" bind:message="onPageMessage" />
```

```js
// A module is a plain object (src/cyl-web-view/cyl_jsbridge_module.js).
const engine = this.selectComponent('#web').engine            // CYLJSBridgeEngine
engine.moduleRegister.registerModule({
  moduleName: 'demo',
  // One-way: runs when WeChat hands over the page's queue (back, share, destroy).
  methods: { track(params) { console.log('page said', params) } },
})
engine.dispatchEvent('demoEvent', { from: 'native' })          // window.CYLJSBridge.on('demoEvent', ...)
```

| `cyl-web-view` | [EN] | [CN] |
|:---|:---|:---|
| `src` | the page | 页面地址 |
| `modules` | a list of module objects (or register in code, as above) | 模块对象列表（或如上用代码注册） |
| `bind:bridgeready` | the first queue of a page's messages arrived (once per page) | 页面的第一批消息已到达（每个页面一次） |
| `bind:message` | `detail.data`: what the page posted with `wx.miniProgram.postMessage` that is not a bridge message | `detail.data`：页面用 `wx.miniProgram.postMessage` 发来的非桥消息 |
| `bind:load`, `bind:error` | those of `web-view` | `web-view` 原有事件 |
| `dispatchEvent(eventName, data)`, `engine` | sends an event; the `CYLJSBridgeEngine` | 发送事件；`CYLJSBridgeEngine` 实例 |

**[EN]** Page side: your site hosts the three files; the order matters. **[CN]** 页面端：三个文件由你的站点托管，顺序不能变。

```html
<script src="https://res.wx.qq.com/open/js/jweixin-1.6.0.js"></script>  <!-- WeChat JSSDK, 1.3.2 or later -->
<script src="CYLJSBridgeMiniProgram.js"></script>                       <!-- h5/CYLJSBridgeMiniProgram.js of this package -->
<script src="CYLJSBridge.js"></script>                                  <!-- the bridge script, see below -->
```

**[EN]** `CYLJSBridge.js` is not in this package. It is the file `scripts/sync-bridge-js.js` generates from the iOS core;
host a copy of `Example-Android/cylwebview/src/main/assets/cylwebview/CYLJSBridge.js`. In a web view that injects the
bridge itself (Android, HarmonyOS, Flutter, React Native) `CYLJSBridgeMiniProgram.js` does nothing, but do not load `CYLJSBridge.js`
from the page there. **[CN]** `CYLJSBridge.js` 不在本包内。它是 `scripts/sync-bridge-js.js` 由 iOS 核心生成的文件；请托管
`Example-Android/cylwebview/src/main/assets/cylwebview/CYLJSBridge.js` 的一份拷贝。在自行注入桥的 WebView（Android、HarmonyOS、Flutter、React Native）中，
`CYLJSBridgeMiniProgram.js` 什么都不做，但那里不要再由页面加载 `CYLJSBridge.js`。

## Address field, error page, check list / 地址栏、错误页、检查列表

**[EN]** Written on 2026-12-12, not run in WeChat (see "Status"). On Android the address field, the progress HUD, the error
page and pull to refresh sit around the web view on one screen ([docs/Lifecycle.md](../../docs/Lifecycle.md)). A `web-view`
fills its page, so on a Mini Program each part is where it can be:

**[CN]** 写于 2026-12-12，未在微信中运行（见“状态”）。在 Android 上，地址栏、进度 HUD、错误页与下拉刷新都围绕 WebView 位于同一屏
（见 docs/Lifecycle.md）。`web-view` 铺满所在页面，因此在小程序上各部分只能放在它们可以存在的位置：

| Part / 部分 | On the page of the web-view / 与 web-view 同页 | Where it is / 实际位置 |
|:---|:---|:---|
| Address field / 地址栏 | No / 不能 | A page before it: `cyl-web-address-bar` of this package, which is CYLSearchViewController's `cyl-search-bar`. / 前一个页面：本包的 `cyl-web-address-bar`，即 CYLSearchViewController 的 `cyl-search-bar`。 |
| Progress HUD / 进度 HUD | No / 不能 | Nowhere. A `web-view` reports no start and no progress, only `bindload` when the page is there; a HUD on another page would show nothing true. / 不提供。`web-view` 不报告开始与进度，只在页面就绪时触发 `bindload`；放在其他页面的 HUD 显示不了任何真实信息。 |
| Error page / 错误页 | No / 不能 | `bind:error` (`binderror`) of `cyl-web-view`: the app replaces the page (`wx.redirectTo`) with a page that holds CYLTableViewPlaceHolder's `cyl-placeholder` and its Retry button. / `cyl-web-view` 的 `bind:error`（`binderror`）：应用用 `wx.redirectTo` 把页面替换为含 CYLTableViewPlaceHolder 的 `cyl-placeholder` 及其“重试”按钮的页面。 |
| Pull to refresh / 下拉刷新 | No / 不能 | Not for the web page. The example has CYLTableViewPlaceHolder's `cyl-refresh` on the error page only: a pull retries. / 网页本身无法下拉刷新。示例只在错误页使用 CYLTableViewPlaceHolder 的 `cyl-refresh`：下拉即重试。 |
| Check list / 检查列表 | No / 不能 | The Self-check page (behind the plus button of the tab bar), after the user came back: the `report` arrives through `bindmessage` when the page of the web-view is left (see "Limits"); CollectionViewClassifyMenu's `cyl-tag-list` shows it. / 用户返回后的 Self-check 页面（TabBar 加号按钮之后）：`report` 在离开 web-view 所在页面时经 `bindmessage` 到达（见“限制”），由 CollectionViewClassifyMenu 的 `cyl-tag-list` 显示。 |
| Page lifecycle / 页面生命周期 | Yes (code only) / 可以（仅代码） | CYLDeallocBlockExecutor's `withLifecycle` around `Page({...})`: the teardown blocks a page registered run in its `onUnload`. / 用 CYLDeallocBlockExecutor 的 `withLifecycle` 包装 `Page({...})`：页面注册的销毁回调在其 `onUnload` 中执行。 |

```json
{ "usingComponents": { "cyl-web-address-bar": "cyl-web-view-controller-miniprogram/cyl-web-address-bar/index" } }
```

```html
<cyl-web-address-bar address="{{address}}" placeholder="Enter an address" bind:go="onGo" />
<!-- a first-level field (rule 4): a button whose tap opens your second-level address page -->
<cyl-web-address-bar address="{{address}}" editable="{{false}}" bind:fieldtap="onFieldTap" bind:go="onGo" />
```

```js
const { CYLWebAddressHistory, cylAddressForInput, cylAddressOfPage } = require('cyl-web-view-controller-miniprogram')
// onGo(event): event.detail.url is the text as an address; open the page of the cyl-web-view with it.
```

| | [EN] | [CN] |
|:---|:---|:---|
| `cyl-web-address-bar` | Properties `address` (the text: the address of the page that is shown), `placeholder`, `editable` (true by default; false makes the field a button). Event `go`, `detail.url`: Go (the return key) or the search button, the text as an address; nothing for an empty text. Event `fieldtap`: a tap on the field while `editable` is false. Cancel puts `address` back. The URL behaviour is CYLSearchViewController's preset (`cyl-search-bar`'s `urlFieldInput`: Go, the whole text selected on focus, Cancel while editing). | 属性 `address`（文本：当前页面的地址）、`placeholder`、`editable`（默认 true；false 时输入框成为按钮）。事件 `go`，`detail.url`：按下“前往”（回车键）或搜索按钮，文本按地址规则处理；空文本不触发。事件 `fieldtap`：`editable` 为 false 时点击输入框。点击取消恢复 `address`。URL 行为来自 CYLSearchViewController 的预设（`cyl-search-bar` 的 `urlFieldInput`：“前往”、获得焦点时全选、编辑时显示取消）。 |
| `cylAddressForInput(text)` | A text without a scheme gets one: http for `localhost`, `*.localhost` and IP literals, https otherwise; a text that has a scheme stays (the rule of `CYLSearchURLCompletion.completedURL`). | 给没有协议的文本补上协议：`localhost`、`*.localhost` 与 IP 字面量用 http，其余用 https；已带协议的文本保持不变（`CYLSearchURLCompletion.completedURL` 的规则）。 |
| `cylAddressOfPage(src)` | The address in `bind:load`'s `detail.src` without the bridge's messages. | `bind:load` 的 `detail.src` 中去掉桥消息后的地址。 |
| `CYLWebAddressHistory(cache)` | `add(text)`, `addresses()` (newest first, no duplicates), `remove(address)`, `clear()`. `cache` has the four methods of CYLSearch's `CYLSearchSuggestionCache` (for example `CYLSearchResources.suggestionCache(policy, name)`); without one the history stays in memory. | `add(text)`、`addresses()`（最新在前，不重复）、`remove(address)`、`clear()`。`cache` 具有 CYLSearch 的 `CYLSearchSuggestionCache` 的四个方法（例如 `CYLSearchResources.suggestionCache(policy, name)`）；不传则只保存在内存中。 |

**[EN]** What the field cannot do (rule 11 of [docs/instructions/examples.md](../../docs/instructions/examples.md)): a URL
keyboard (the library's preset names the keyboard `text` on this platform: `cyl-search-bar` passes no keyboard type to its
`input`); a loading state with a way to stop (the library has `isLoading` and `stopbuttonclicked` since
`4b8e0123`, but no field is on screen while a `web-view` loads, so the component does not use them); back and forward
buttons (the library has `showsBackForwardButtons`, `canGoBack`, `canGoForward`, `backbuttonclicked` and
`forwardbuttonclicked`, but a `web-view` gives the mini program no history to ask or to step in: WeChat's component page
lists `src`, `bind:message`, `bind:load` and `bind:error` and nothing else, and says the component fills the whole page
("会自动铺满整个小程序页面"), so the field is never on screen with it; buttons that could do nothing are not shown, and a
test checks that the template has none); following the page
while it is shown (the field is on another page: it shows the last address `bind:load` reported once the user is back).
Select-all on focus comes with the preset since 2026-12-13 (not seen: nothing was rendered). The list with the API behind
each item is in [docs/Lifecycle.md](../../docs/Lifecycle.md), "Mini Program".

**[CN]** 该输入框做不到的各项（docs/instructions/examples.md 规则 11）：URL 键盘（库的预设在本平台上把键盘定为 `text`：
`cyl-search-bar` 不向其 `input` 传递键盘类型）；带停止按钮的加载状态（库自 `4b8e0123` 起提供 `isLoading` 与
`stopbuttonclicked`，但 `web-view` 加载期间屏幕上没有输入框，因此本组件不使用它们）；后退与前进按钮（库有
`showsBackForwardButtons`、`canGoBack`、`canGoForward`、`backbuttonclicked` 与 `forwardbuttonclicked`，但 `web-view`
不向小程序提供历史：微信的组件文档只列出 `src`、`bind:message`、`bind:load`、`bind:error`，并说明它“会自动铺满整个小程序页面”，
地址栏不会与它同时出现在屏幕上；因此不显示无法起作用的按钮，并有测试检查模板中没有它们）；页面显示期间跟随页面
（输入框在另一个页面：用户返回后才显示 `bind:load` 最后报告的地址）。获得焦点时全选自 2026-12-13 起由预设提供（未见到：没有渲染过）。
各项对应的 API 见 docs/Lifecycle.md 的“Mini Program”一节。

### Dependencies / 依赖

**[EN]** `cyl-web-view` needs no other package. `cyl-web-address-bar` needs `cyl-search-view-controller-miniprogram`
(an optional peer dependency) with its own two sub-dependencies. None of them is on the npm registry, so they are taken
by commit, with the mechanism of CYLSearchViewController's own mini program package: the commit keys in `package.json`
and a script that makes a sparse, shallow checkout of each commit and copies the folders into `miniprogram_npm/`
(`example/scripts/cyl_install_components.js`; `example/vendor/` and `miniprogram_npm/` are git-ignored).

**[CN]** `cyl-web-view` 不需要其他包。`cyl-web-address-bar` 需要 `cyl-search-view-controller-miniprogram`（可选的 peer 依赖）及其两个子依赖。
它们都不在 npm 上，因此按提交获取，机制与 CYLSearchViewController 自己的小程序包相同：`package.json` 中的提交键，加上一个脚本，
对每个提交做稀疏、浅检出并把目录复制到 `miniprogram_npm/`（`example/scripts/cyl_install_components.js`；`example/vendor/` 与 `miniprogram_npm/` 被 git 忽略）。

| Key in `package.json` | Repository, folder | Installed as (`miniprogram_npm/`) | Used for / 用途 |
|:---|:---|:---|:---|
| `cylSearchViewControllerCommit` | CYLSearchViewController, `CrossPlatform/wechat-miniprogram-cylsearch/src` | `cyl-search-view-controller-miniprogram` | `cyl-search-bar` (the address field / 地址栏), `cyl-search` (the example's second-level address page, with its history / 示例的二级地址页面及其历史) |
| `cylTableViewPlaceHolderCommit` | CYLTableViewPlaceHolder, `CrossPlatform/wechat-miniprogram-cylplaceholder/src` | `cyl-placeholder-miniprogram` | `cyl-placeholder`, `cyl-refresh` (the error page / 错误页); `cyl-search` names this folder |
| `collectionViewClassifyMenuCommit` | CollectionViewClassifyMenu, `CrossPlatform/wechat-miniprogram/packages/cyl-tag-list-miniprogram/miniprogram_dist` | `cyl-tag-list-miniprogram` | `cyl-tag-list` (the example's lists and the check list / 示例的各列表与检查列表); `cyl-search-bar` and `cyl-search` name this folder |
| `cylDeallocBlockExecutorCommit` | CYLDeallocBlockExecutor, `MiniProgram` | `cyl-dealloc-block-executor-miniprogram` | `withLifecycle` (the example's pages / 示例页面) |
| `cylTabBarControllerCommit` | CYLTabBarController, `CrossPlatform/wechat-miniprogram-cyltabbar/src` | `cyl-tab-bar-controller-miniprogram` | `cyl-tab-bar` (the example's root tab bar, in its `custom-tab-bar` / 示例的根 TabBar，位于其 `custom-tab-bar`); the example only / 仅示例使用 |

## Example / 示例

`example/` follows the example design of every platform ([docs/Examples.md](../../docs/Examples.md)): a root tab bar,
CYLTabBarController's `cyl-tab-bar` in the Mini Program's `custom-tab-bar`, built from the shared configuration
(`Example-Shared/Configurations/cyl_tabbar_configuration.json`): four tabs and the plus button with its own page. The
shared files (that configuration, the catalog, the popular addresses) are copied into `miniprogram/shared/cyl_shared.js`
by `example/scripts/cyl_install_components.js` (git-ignored; never kept by hand). A `web-view` fills its page, tab bar
included, so no tab page holds one: the web view is always the next page.
`pages/browser` (the first page, the Browser tab): the address field as a first-level field; a tap opens
`pages/address`, the second-level address page: CYLSearchViewController's `cyl-search` with the URL field and the
library's launch view with two sections, Recent (its history, with the clear button) and Popular (the shared file); Go
or a tap on a tag opens the page of the web-view in its place. `pages/demos`: the shared catalog as a tag list; a tap opens the item's
page, a long press shows its subtitle. `pages/selfcheck` (behind the plus button): a tag that opens the shared page and,
after the return, the self-check results as tags (one tag per check, the state in its image and in its subtitle, which
a long press shows). `pages/events`: what the `cyl-web-view` reported (`bridgeready`, `load`, `message`, `error`) as
tags; the tab's badge counts the unread ones. `pages/about`: a `cyl-search-bar` that searches the catalog titles, above
a tag list. `pages/index`: the `cyl-web-view` with the address it was given (the shared demo page,
`Example-Shared/web/index.html`, by default) and the `demo` module (`echo`, `deviceInfo`, `sendEvent`, `report`).
`pages/error`: shown in its place when the page cannot be loaded, with Retry.
TODO: the catalog's icons (the shared file names images no library ships), the tab images (copied; the tab bar library
adds no extension to a name), the gradient page ([docs/Examples.md](../../docs/Examples.md), "Mini Program example design"
and section "HarmonyOS and Mini Program on CYLSearch 4b8e0123 and CVCM 029cf7fe").
It was not run: a `web-view` needs a real AppID and a business domain (see "Status"). To run it:

1. Host `Example-Shared/web/index.html` with the three script tags above added before its own script, next to the two
   script files, on an HTTPS domain; add the domain to the business domains of your Mini Program.
2. Put your AppID in `example/project.config.json` and the page's address in `CYL_DEMO_URL`
   (`example/miniprogram/utils/cyl_demo_url.js`).
3. `cd example && npm run install-components` (it fetches the five libraries from GitHub at the pinned commits), then
   import `example/` in WeChat DevTools.
4. Tap the plus button, then the tag "Run the self-check": the page of the web-view opens. Share it from the "..." menu:
   the queued calls run, and `call` and `event` should turn to PASS. `syncCall` is expected to FAIL (see Limits).
5. Go back: the `report` arrives (it is also in the console), and the Self-check page should show the check list, with a red
   tag for `syncCall`. An address that cannot be loaded should show the error page instead; Retry opens it again.

**[CN]** `example/` 遵循各平台统一的示例设计（docs/Examples.md）：根 TabBar 是 CYLTabBarController 的 `cyl-tab-bar`（位于小程序的 `custom-tab-bar`），
由共用配置（`Example-Shared/Configurations/cyl_tabbar_configuration.json`）构建：四个 Tab 与带独立页面的加号按钮。共用文件（该配置、目录、热门地址）由
`example/scripts/cyl_install_components.js` 复制到 `miniprogram/shared/cyl_shared.js`（被 git 忽略，绝不手工维护）。`web-view` 铺满所在页面（包括 TabBar），
因此任何 Tab 页面都不放置它：web view 始终在下一页。`pages/browser`（首页，Browser）：作为一级输入框的地址栏；点击打开二级地址页面 `pages/address`：CYLSearchViewController 的 `cyl-search`，带 URL 输入框与库自带的两分组 launch view，即 Recent（库的历史，带清空按钮）与 Popular（共用文件）；按“前往”或点击标签会用 web-view 所在页面替换它。
`pages/demos`：共用目录的标签列表，点击打开该项页面，长按显示副标题。`pages/selfcheck`（加号按钮之后）：一个打开共用页面的标签，以及返回后以标签显示的自检结果
（每项检查一个标签，状态体现在图标与副标题上，长按显示副标题）。`pages/events`：`cyl-web-view` 报告的事件（`bridgeready`、`load`、`message`、`error`），该 Tab 的角标显示未读数。
`pages/about`：用 `cyl-search-bar` 搜索目录标题，下方为标签列表。TODO：目录的图标（共用文件中的图片名没有任何库提供）、Tab 图片（已复制；TabBar 库不为图片名添加扩展名）、渐变页面
（见 docs/Examples.md “Mini Program example design”及「HarmonyOS and Mini Program on CYLSearch 4b8e0123 and CVCM 029cf7fe」一节）。`pages/index`：`cyl-web-view`，显示传入的地址（默认是共用演示页面），并实现 `demo` 模块。
`pages/error`：页面无法加载时取代它，带“重试”。未运行过：`web-view` 需要真实的 AppID 与业务域名（见“状态”）。运行方法：1. 把
`Example-Shared/web/index.html`（在其脚本之前加入上面三个 script 标签）与两个脚本文件一起托管在 HTTPS 域名下，并把该域名加入小程序的业务域名；
2. 在 `example/project.config.json` 中填入你的 AppID，在 `CYL_DEMO_URL` 中填入页面地址；3. `cd example && npm run install-components`（会从 GitHub 按固定提交获取五个库），
再用微信开发者工具导入 `example/`；4. 点击加号按钮，再点击标签“Run the self-check”打开 web-view 所在页面，从“...”菜单分享：排队的调用被执行，`call` 与 `event` 应变为 PASS；
`syncCall` 预期为 FAIL（见“限制”）；5. 后退：`report` 到达（console 中也有），Self-check 页应显示检查列表，其中 `syncCall` 为红色标签。
无法加载的地址应显示错误页；点击“重试”会再次打开。

## Tests / 测试

`npm test` (Node 18+, no dependencies). `test/cyl_end_to_end.test.js` reads the synced bridge script from
`Example-Android/`, so it runs inside this repository. Twelve tests of `test/cyl_example_pages.test.js` need the libraries
in `example/miniprogram/miniprogram_npm` and the copy of the shared files (`npm run install-components` in `example/`) and are skipped without them: they
check that every component path and `require` the pages and the custom tab bar reach resolves, and run the pages and the custom tab bar with `Page()`, `Component()` and `wx`
replaced by stubs and the libraries' real JavaScript. Two of them also create CYLSearchViewController's `cyl-search` and `cyl-search-bar` the way that library's own tests do
(`Component()` replaced, the attributes of the example's templates as properties). No test renders a template.

**[CN]** `npm test`（Node 18+，无依赖）。`test/cyl_end_to_end.test.js` 读取 `Example-Android/` 中同步的桥接脚本，因此需在本仓库内运行。
`test/cyl_example_pages.test.js` 中有十二个测试需要 `example/miniprogram/miniprogram_npm` 中已安装各库以及共用文件的副本（在 `example/` 中执行 `npm run install-components`），
未安装时跳过：它们检查页面与自定义 TabBar 所涉及的全部组件路径与 `require` 均可解析，并以桩替换 `Page()`、`Component()` 与 `wx`、使用各库真实的 JavaScript 运行各页面与自定义 TabBar。
其中两个测试还按 CYLSearchViewController 自身测试的方式创建其 `cyl-search` 与 `cyl-search-bar`（替换 `Component()`，以示例模板中的属性作为组件属性）。没有任何测试渲染模板。
