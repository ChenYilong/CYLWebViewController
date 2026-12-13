# ES6 Proxy Ajax hook (ajax-proxy): can it join this project? / 基于 ES6 Proxy 的 Ajax hook（ajax-proxy）：能否集成到本项目

Research only: no code of the library changed. Related: [AjaxHook.md](AjaxHook.md) (the engine this project uses).
仅为调研，未修改库代码。相关文档：[AjaxHook.md](AjaxHook.md)（本项目使用的引擎）。

## Task / 任务

- Owner prompt (verbatim, 2026-12-12): "新建docs文档调研 下面的ajax hook 基于es6 的proxy方案，集成到本项目后的可行性，以及以什么形式集成，是以不同的hook方式，还是新增hook方式，还是说我们现在的方式与该方案有重叠相似的地方，看看能不能借鉴https://juejin.cn/post/6844903984327557134?from=search-suggest https://github.com/LazyDuke/ajax-proxy"
- **[EN]** Create a docs document researching the ES6 Proxy based Ajax hook below: whether it can be integrated into
  this project, and in what form (as a different hook mode, as an added hook mode, or whether our current approach
  overlaps with it), and what we can borrow from it.
- **[CN]** 见上方原文。

Rubric (100; never stop below 60) / 评分（100 分；低于 60 不停止）:

| Item | Points | Got | Evidence |
|:---|---:|---:|:---|
| Sources read: the library's code and README, the article | 20 | 20 | Code and README read (npm `@lazyduke/ajax-proxy` 1.0.2 and `src/index.ts` on GitHub). The juejin article was read from the owner's PDF print of it (this session's network does not resolve `juejin.cn`): [The article](#the-article--文章). |
| Our engine and both hook modes compared, line by line | 20 | 20 | [Overlap](#overlap--重叠) |
| Claims checked by running code, not only by reading | 20 | 15 | Both libraries run in Node against one fake XHR ([Probe](#probe--实测)). Not run in WKWebView or Android WebView (-5). |
| Feasibility and form decided, with reasons | 25 | 25 | [Verdict](#verdict--结论) |
| What to borrow, as concrete next steps | 15 | 10 | [Borrow](#what-to-borrow--可借鉴之处). The `Proxy` experiment inside the engine is not written (-5). |
| **Total** | **100** | **90** | |

## The library / 该库

- **[EN]** `ajax-proxy` (LazyDuke, MIT, npm `@lazyduke/ajax-proxy`; 1.0.0 on 2019-10-29, last release 1.0.2 on
  2019-11-26; no release since). About 100 lines of TypeScript. Two functions: `proxyAjax(proxyMap)` and `unProxyAjax()`.
  `window.XMLHttpRequest` becomes `new Proxy(RealXHR, { construct })`; each `new` returns `new Proxy(realXhr, { get, set })`:
  - `get` of a property: the value (or the cached override `_name`) through `proxyMap[name].getter`;
  - `get` of a method: a new arrow function that calls `proxyMap[name](args, xhr)`; a return of `true` stops the call,
    another truthy value (or function result) replaces the arguments;
  - `set` of `onload` and the other `on…` properties: the native handler becomes `() => hook.call(xhr, proxy) || handler.call(proxy)`;
  - `set` of a read-only property (`response`, `status`) with `setter: true`: the value is kept as `_name` and returned by `get`.
  It hooks `XMLHttpRequest` only: no `fetch`, no request body capture, no way to answer a request without the network.
  Its README credits [Ajax-hook](https://github.com/wendux/Ajax-hook) as the idea it rewrote with `Proxy`.
- **[CN]** `ajax-proxy`（LazyDuke，MIT，npm `@lazyduke/ajax-proxy`；1.0.0 发布于 2019-10-29，最后版本 1.0.2 发布于
  2019-11-26，之后未更新）。约 100 行 TypeScript，两个函数：`proxyAjax(proxyMap)` 与 `unProxyAjax()`。
  `window.XMLHttpRequest` 被替换为 `new Proxy(RealXHR, { construct })`，每次 `new` 返回 `new Proxy(realXhr, { get, set })`：
  读属性时经过 `proxyMap[name].getter`（或读取缓存的覆盖值 `_name`）；读方法时返回一个新的箭头函数，调用
  `proxyMap[name](args, xhr)`，返回 `true` 终止调用，返回其他真值（或函数结果）替换参数；设置 `on…` 回调时把原生回调换成
  `() => hook.call(xhr, proxy) || handler.call(proxy)`；对只读属性（`response`、`status`）配置 `setter: true` 时，值保存为
  `_name` 并由 `get` 返回。只 hook `XMLHttpRequest`：不处理 `fetch`，不缓存请求体，也不能在不走网络的情况下应答请求。
  其 README 说明它是受 [Ajax-hook](https://github.com/wendux/Ajax-hook) 启发、用 `Proxy` 重写的。

## The article / 文章

- **[EN]** "基于 ES6 的 Proxy，100 行代码实现一个 XMLHttpRequest 的拦截核心 ajax-proxy" ("An XMLHttpRequest interception
  core in 100 lines with ES6 Proxy"), by 懒成铁 (the library's author), juejin, 2019-10-31; read from the owner's PDF
  print. What it adds to the code:
  - The author met Ajax-hook while **adapting WKWebView** in a project, where a shared team used it, and rewrote its
    idea with `Proxy` after reading wendux's "Ajax-hook 原理解析". The same setting as this project.
  - `Proxy` has no IE support and needs Safari 10 or later (WKWebView on iOS 10 or later).
  - Its table of XHR property descriptors: `readyState`, `response`, `responseText`, `responseURL`, `responseXML`,
    `status`, `statusText` and `upload` have a getter and no setter. That is why a read-only override is cached as `_name`.
  - "Like Ajax-hook, a proxy pattern": `construct` makes the real XHR and wraps it in a second `Proxy`; `get`
    handles plain properties and methods; `set` handles event properties and plain properties. The code shown is the
    code of `src/index.ts`, line for line.
  - The repository has test pages for plain XHR, jQuery's Ajax and axios.
  It does not discuss concurrent requests, the event object, `addEventListener`, `fetch`, or answering a request
  without the network: the points where the [Probe](#probe--实测) and the [Overlap](#overlap--重叠) table find it short.
- **[CN]** 《基于 ES6 的 Proxy，100 行代码实现一个 XMLHttpRequest 的拦截核心 ajax-proxy》，作者懒成铁（即库作者），掘金，
  2019-10-31；根据负责人打印的 PDF 阅读。相对代码补充的内容：作者是在项目**适配 WKWebView** 时接触到公共能力组使用的 Ajax-hook，
  读了 wendux 的《Ajax-hook 原理解析》后用 `Proxy` 重写，与本项目的场景相同；`Proxy` 不支持 IE，Safari 10 起才支持；文中的
  XHR 属性描述符表说明 `readyState`、`response`、`responseText`、`responseURL`、`responseXML`、`status`、`statusText`、
  `upload` 只有 getter 没有 setter，这就是只读覆盖值缓存为 `_name` 的原因；"和 Ajax-hook 一样，采用代理模式"：`construct` 创建
  真实 XHR 并再包一层 `Proxy`，`get` 处理普通属性与方法，`set` 处理事件属性与普通属性，文中代码与 `src/index.ts` 逐行一致；仓库带有
  原生 XHR、jQuery Ajax 与 axios 的测试页。文章没有讨论并发请求、事件对象、`addEventListener`、`fetch`，也没有讨论不经网络应答请求，
  而[实测](#probe--实测)与[重叠](#overlap--重叠)表正是在这些地方发现它的不足。

## Overlap / 重叠

| | ajax-proxy 1.0.2 | Our engine, `hook()` (ajax-hook 3.1.0 + fixes, `cyl-ajax-hook`) | Our engine, `proxy()` (what `.ajaxHook` mode uses) | Protocol hook mode (default) |
|:---|:---|:---|:---|:---|
| How the XHR is wrapped | ES6 `Proxy` on the class and on each instance | a class `HookXMLHttpRequest`; `Object.defineProperty` getter / setter per attribute, methods on its own prototype | built on `hook()` | no wrapper: `XMLHttpRequest.prototype.open` / `send` patched |
| Hook map shape | `{ attr: { getter, setter }, onload(xhr), open(args, xhr) }` | the same shape: `{ attr: { getter, setter }, onload(xhr, e), open(args, xhr) }` | `{ onRequest, onResponse, onError }` with a `handler` | none |
| Stop a method / replace its args | return `true` / new args | return a truthy value: it is returned instead of the call; change the `args` array in place to replace the arguments | `handler.resolve(response)` answers without the network | not needed |
| Override a read-only value | `setter: true`, kept as `_name` **on the library object** | kept as `name_` **on each request** | the response state is set by `handler.resolve` | not needed |
| Events given to the page's handler | the handler is called **without the event** | a copy of the event whose target is the proxy xhr | `load`, `loadend`, `error`, `timeout`, `abort`, `readystatechange` made by the engine, also through `addEventListener` | the browser's own |
| `instanceof XMLHttpRequest` | true (the `Proxy` forwards `prototype`) | true (`Symbol.hasInstance`) | true | true |
| `fetch` | no | no; `fetch` is replaced by the XHR based polyfill `TS/src/lib/fetch.js`, so it reaches the XHR hook | same | same polyfill |
| Tests | its own test server, no unit tests in the package | `cyl-ajax-hook/test/unit.js`, 18 tests run on the merged file | `TS/test/ajax-hook-bridge.test.js`, 22 tests; iOS `CYLWebViewControllerAjaxHookModeTests` | iOS tests |

- **[EN]** So ajax-proxy is not a third approach: it is the low level `hook()` layer that our engine already contains,
  written with `Proxy` instead of `Object.defineProperty`. What `.ajaxHook` mode needs is the layer above it, `proxy()`:
  the request never reaches the browser's network, native code answers, and the engine must make every state change
  and event a real XHR would make. ajax-proxy has no such layer: returning `true` from `send` stops the request, but then
  nothing ever sets `readyState`, `status` or fires `load`.
- **[CN]** 因此 ajax-proxy 不是第三种方案：它相当于我们引擎中已有的底层 `hook()`，只是用 `Proxy` 代替了
  `Object.defineProperty`。`.ajaxHook` 模式需要的是其上一层 `proxy()`：请求不经过浏览器网络，由原生应答，引擎必须像真实 XHR
  一样完成每个状态变化与事件。ajax-proxy 没有这一层：`send` 返回 `true` 可以终止请求，但之后没有任何代码设置
  `readyState`、`status` 或触发 `load`。

## Probe / 实测

- **[EN]** One fake XHR (read-only `status` and `response`, an async `load` with an event object, prototype methods
  enumerable as in browsers), two requests `/a` and `/b`, the same hooks for both libraries: an `onload` hook that
  overrides `response` of `/a` only, and a `status` getter that returns `0` for `200`. Node 22, 2026-12-12; ajax-proxy
  from `npm pack @lazyduke/ajax-proxy@1.0.2`, our engine from `TS/test/ajax-hook-source.js` (the merged file).
- **[CN]** 同一个模拟 XHR（只读的 `status` 与 `response`，异步触发带事件对象的 `load`，原型方法与浏览器一样可枚举），两个请求
  `/a` 与 `/b`，两个库使用相同的 hook：只覆盖 `/a` 的 `response` 的 `onload` hook，以及把 `200` 改为 `0` 的 `status` getter。
  Node 22，2026-12-12；ajax-proxy 取自 `npm pack @lazyduke/ajax-proxy@1.0.2`，我们的引擎取自 `TS/test/ajax-hook-source.js`（合并后的文件）。

| Check | ajax-proxy 1.0.2 | Our `hook()` | Meaning |
|:---|:---|:---|:---|
| `/a` response after the hook | `patched-a` | `patched-a` | both can override a read-only value |
| `/b` response (never overridden) | **`patched-a`** | `raw:/b` | ajax-proxy keeps the override on its single library object: it leaks into every later request, for ever. With concurrent requests (the normal case for a bridge) answers get mixed up. |
| argument of the page's `onload` | **`undefined`** | an event object | ajax-proxy drops the event: `e.target`, `e.type` break in page code |
| `xhr.open === xhr.open` | **false** | true | ajax-proxy makes a new function on every read |
| `instanceof` | true | true | |
| `status` getter returning `0` | 200 | 200 | the same limit in both: `getter(v) \|\| v` cannot return a falsy value |

## Verdict / 结论

- **[EN]** Feasible in the narrow sense: WKWebView (iOS 10+) and Android System WebView have `Proxy`. But **do not
  integrate it, neither as a replacement nor as a new hook mode**:
  1. It duplicates the `hook()` layer we already have, and has none of the `proxy()` layer that `.ajaxHook` mode is built on.
  2. Measured defects that our engine does not have (cross-request leak, missing event, unstable methods), plus
     everything fixed in `cyl-ajax-hook/change-list.md` (#29 … #137), which ajax-proxy never got. Unmaintained since 2019.
  3. The default protocol hook mode does not wrap the XHR at all (two prototype methods), so it gains nothing from `Proxy`.
  4. A third mode would add a third bundle, a third test suite and a third behavior table for each platform
     ([CrossPlatform.md](CrossPlatform.md)) with no case it handles better.
- **[CN]** 从技术上讲可行：WKWebView（iOS 10+）与 Android System WebView 都支持 `Proxy`。但**不建议集成，既不替换现有方式，
  也不新增 hook 模式**：（1）它重复了我们已有的 `hook()` 层，却没有 `.ajaxHook` 模式所依赖的 `proxy()` 层；（2）实测有我们的引擎
  没有的缺陷（跨请求泄漏、丢失事件对象、方法每次读取都不同），也没有 `cyl-ajax-hook/change-list.md` 中的修复（#29 … #137），
  且自 2019 年起无人维护；（3）默认的 protocol hook 模式根本不包装 XHR（只改两个原型方法），用不到 `Proxy`；（4）新增第三种模式
  意味着每个平台多一个脚本包、一套测试与一张行为表（[CrossPlatform.md](CrossPlatform.md)），却没有任何场景处理得更好。

## What to borrow / 可借鉴之处

- **[EN]** One idea is worth a measured experiment, inside the engine rather than beside it: build the instance wrapper of
  `hook()` with a `Proxy` instead of `defineProperty` per attribute. What it would remove: the `standardAttrs` list and the
  attribute walk (attributes a browser adds later are forwarded by themselves), part of the `Symbol.hasInstance` and
  prototype work. What it must keep, where ajax-proxy fails: per-request override storage, the event passed on, one stable
  function per method, `this` bound to the native object (native methods throw "Illegal invocation" otherwise).
  Where: in the folder `cyl-ajax-hook` first (its `src`), since `AjaxHook.md` keeps the engine part of
  `CYLJSBridgeAjaxHook.ts` identical to that folder; accepted only if `node TS/test/ajax-hook-engine.test.js` (18),
  `TS/test/ajax-hook-bridge.test.js` (22) and the iOS `CYLWebViewControllerAjaxHookModeTests` stay green and the probe
  above shows no change. Nothing else in ajax-proxy is new to us: per-request context through `xhr` is `config.xhr` /
  `cylRequest`, stop-a-method is `hookFunction`'s truthy return, replacing arguments is changing its `args` array in place (it then
  calls `xhr[fun].apply(xhr, args)`), `unProxyAjax` is `unHook`.
- **[CN]** 只有一个思路值得做实验，而且应放在引擎内部而不是另起一套：`hook()` 的实例包装改用 `Proxy`，代替逐个属性的
  `defineProperty`。好处：去掉 `standardAttrs` 列表与属性遍历（浏览器以后新增的属性会自动转发），减少 `Symbol.hasInstance`
  与原型相关代码。必须保留（ajax-proxy 在这些地方出错）：每个请求单独保存覆盖值、把事件对象传下去、每个方法只有一个稳定的函数、
  `this` 绑定到原生对象（否则原生方法抛出 "Illegal invocation"）。位置：先改 `cyl-ajax-hook` 文件夹的 `src`，因为 `AjaxHook.md`
  规定 `CYLJSBridgeAjaxHook.ts` 的引擎部分与该文件夹保持一致；只有 `node TS/test/ajax-hook-engine.test.js`（18 个）、
  `TS/test/ajax-hook-bridge.test.js`（22 个）与 iOS `CYLWebViewControllerAjaxHookModeTests` 全部通过，且上面的实测结果不变，才采用。
  ajax-proxy 的其他部分对我们并不新：通过 `xhr` 保存请求上下文即 `config.xhr` / `cylRequest`，终止方法即 `hookFunction` 的
  真值返回，替换参数即原地修改其 `args` 数组（之后调用 `xhr[fun].apply(xhr, args)`），`unProxyAjax` 即 `unHook`。

## TODO

- [x] **[EN]** The juejin article, read from the owner's PDF on 2026-12-12 ([The article](#the-article--文章)); the PDF is
  not committed. **[CN]** 掘金文章已根据负责人提供的 PDF 阅读（2026-12-12，见[文章](#the-article--文章)），PDF 未提交。
- [ ] **[EN]** The `Proxy` wrapper experiment in `cyl-ajax-hook` (above), only if the owner wants it. **[CN]** 在
  `cyl-ajax-hook` 中做 `Proxy` 包装实验（见上），需负责人决定。
- [ ] **[EN]** The probe ran in Node with a fake XHR, not in WKWebView or Android WebView. **[CN]** 实测在 Node 中用模拟
  XHR 运行，未在 WKWebView 或 Android WebView 中运行。
