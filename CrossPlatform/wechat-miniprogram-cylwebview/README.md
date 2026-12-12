# cyl-web-view-controller-miniprogram

CYLWebViewController for WeChat Mini Program: `cyl-web-view`, a `web-view` component with a JSBridge engine, and
`h5/CYLJSBridgeMiniProgram.js`, the transport file for the page. The page uses the same `window.CYLJSBridge` (alias
`window.CYLJSBridge`) as on iOS and Android; the Mini Program side has the same modules and the same dispatcher
behaviour as the Android library. The bridge is a port of [KKJSBridge](https://github.com/karosLi/KKJSBridge)
(karosLi, MIT, see [LICENSE](LICENSE)). Decisions and the feature table: [docs/CrossPlatform.md](../../docs/CrossPlatform.md).

**[CN]** CYLWebViewController 的微信小程序包：`cyl-web-view`（带 JSBridge 引擎的 `web-view` 组件）与页面端传输文件
`h5/CYLJSBridgeMiniProgram.js`。页面使用与 iOS、Android 相同的 `window.CYLJSBridge`（别名 `window.CYLJSBridge`）；小程序端的模块与分发器行为
与 Android 库一致。桥移植自 KKJSBridge（karosLi，MIT，见 LICENSE）。决策与功能表见 docs/CrossPlatform.md。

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
  with WeChat stubbed, and the whole loop with the real bridge script in a fake page).
  **[CN]** 已运行：`npm test`（分发器、双向 hash 编解码、以桩替代微信的组件逻辑、在模拟页面中用真实桥接脚本跑通的完整回路）。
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
| Layout | A `web-view` fills its page and covers every other component. | `web-view` 铺满页面并覆盖其他所有组件。 |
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

## Example / 示例

`example/` is a Mini Program with one page that shows the shared demo page (`Example-Shared/web/index.html`) and the
`demo` module (`echo`, `deviceInfo`, `sendEvent`, `report`). It was not run. To run it:

1. Host `Example-Shared/web/index.html` with the three script tags above added before its own script, next to the two
   script files, on an HTTPS domain; add the domain to the business domains of your Mini Program.
2. Put your AppID in `example/project.config.json` and the page's address in `CYL_DEMO_URL`
   (`example/miniprogram/pages/index/index.js`).
3. `cd example && npm run install-components`, then import `example/` in WeChat DevTools.
4. Open the page, then share it from the "..." menu: the queued calls run, and `call` and `event` should turn to PASS.
   `syncCall` is expected to FAIL (see Limits). The `report` appears in the console after the next share or on leaving.

**[CN]** `example/` 是只有一个页面的小程序，展示共用演示页面并实现 `demo` 模块。未运行过。运行方法：1. 把
`Example-Shared/web/index.html`（在其脚本之前加入上面三个 script 标签）与两个脚本文件一起托管在 HTTPS 域名下，并把该域名加入小程序的业务域名；
2. 在 `example/project.config.json` 中填入你的 AppID，在 `CYL_DEMO_URL` 中填入页面地址；3. `cd example && npm run install-components`，
再用微信开发者工具导入 `example/`；4. 打开页面后从“...”菜单分享：排队的调用被执行，`call` 与 `event` 应变为 PASS；`syncCall` 预期为 FAIL（见“限制”）；
`report` 在下一次分享或离开页面后出现在 console 中。

## Tests / 测试

`npm test` (Node 18+, no dependencies). `test/cyl_end_to_end.test.js` reads the synced bridge script from
`Example-Android/`, so it runs inside this repository.

**[CN]** `npm test`（Node 18+，无依赖）。`test/cyl_end_to_end.test.js` 读取 `Example-Android/` 中同步的桥接脚本，因此需在本仓库内运行。
