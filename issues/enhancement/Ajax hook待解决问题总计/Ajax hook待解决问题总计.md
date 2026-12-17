<!-- CYL-TODO-BEGIN -->
> [!done] DONE (16 of 16 steps; re-checked 2026-12-13, task 21, third pass; 2026-12-17, task 30, fourth pass) / 复核后全部完成（2026-12-17 第四轮复核，任务 30）
> 
> **Evaluation / 评估:** Re-checked in task 21. One evidence gap was found: the two cookie tests of problem 4 send GETs with a relative URL, which get no request id, so they did not pass the library's URL protocol (the app's default loader served them, with the same cookie store). A variant with absolute URLs now covers the library's path. Still open from task 18: cross-origin and sandboxed iframes, file inputs, bodies over 512 KB in a synchronous request.
> 
> Rule for a closed step / 关闭步骤的规则：a test that ran (its name and platform), or, for a pure "record" step, the document row. "Code, untested" and "document only" are TODO. / 必须有实际运行过的测试（名称与平台）；纯“记录”类步骤以文档行为准。“有代码未测试”“只有文档”一律为 TODO。

| # | Platform | Step | Evidence | Status |
|:--|:--|:--|:--|:--|
| 1 | All | List the six items of the note with their state on iOS | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 2 | iOS | Fix the disagreement about synchronous requests between `docs/Enhancements.md` (not solvable) and `docs/AjaxHook.md` case 22 (works): say exactly what works in which hook mode | 记录类步骤 / record step（无需测试，以文档行为准）: both documents now say the same: limit in the default mode, works in `.ajaxHook` mode and in the Android module （2026-12-17 复核，任务 30）：iOS 现在只有一种 hook（由原生发送请求），“默认模式 / `.ajaxHook` 模式”之分已随 #25 取消；同步请求在其中有效（`testSynchronousRequestEventsArriveOnceBeforeSendReturns` 仍在） | done |
| 3 | iOS | Bound the Ajax body cache: a body whose request never reaches `URLProtocol` is dropped after a time limit, and the cache has a maximum count | `maximumCachedBodyAge`, `maximumCachedBodyCount`, `cachedBodyCount` （2026-12-17 复核，任务 30）：已被取代：#25 移除了 NSURLProtocol 方案和 body 缓存（`maximumCachedBodyAge`、`maximumCachedBodyCount`、`cachedBodyCount` 已不存在），没有缓存可限，步骤的目的不再适用 | done |
| 4 | iOS | Test the bound: old entries are removed, new entries stay, a read removes the entry | `testBodyCacheDropsOldAndExtraBodies` passes （2026-12-17 复核，任务 30）：已被取代：`testBodyCacheDropsOldAndExtraBodies` 随 body 缓存一起移除（#25）；现有替代：`testManyRequestsAtOnceEachKeepTheirOwnBody`（并发请求各自保留 body） | done |
| 5 | iOS | Add a test for a form inside an iframe appended by script (the note marks it solved; there is no test) | `testFormInAScriptAppendedIframeKeepsItsBody` passes: the body arrives, once | done |
| 6 | Android | Record: forms and iframes do not lose bodies in Android WebView (no `URLProtocol`); with `enableAjaxHook` the native module sends XHR and fetch | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 7 | Android | Confirm 307 / 308 keep method and body and synchronous requests work in the native module | Android unit tests `aRedirect307KeepsTheMethodAndTheBody`, `aSynchronousRequestAnswersThroughItsCallback` | done |
| 8 | HarmonyOS | Record: ArkWeb sends request bodies itself; the hook is not ported, verdict in `docs/AjaxHook.md` | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 9 | Flutter | Record: `enableAjaxHook` is passed to the Android core | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 10 | React Native | Record: `CYLJSBridgeConfig(enableAjaxHook = true)` on the Android core | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 11 | Mini Program | Record: not applicable, the page inside `web-view` is not scriptable from the Mini Program | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 12 | All | Update the rows, the changelog and the README; close this note | 记录类步骤 / record step: 其余步骤均已关闭（第三轮复核，2026-12-13），本笔记关闭 | done |
| 13 | iOS | Replay every case of this note against a local server (added after the owner's review: the earlier evidence did not replay the note's own cases) | `CYLWebViewControllerAjaxNoteCaseTests`: 12 tests replay the cases; all pass after the fix of step 14; details in the section "逐项复核" at the end of this file | done |
| 14 | iOS | Synchronous request in the default hook mode: the callback (1) must run before the code after `send` (2, 3) | fixed in the core: the body goes in a header of a second synchronous request answered by `CYLJSBridgeAjaxURLProtocol`, not through `prompt` (`cacheBodyWithSyncRequest`). `testSynchronousRequestOrderInTheDefaultMode` and `testSynchronousRequestEventsArriveOnceBeforeSendReturns` pass. Bodies over 512 KB keep the late callback （2026-12-17 复核，任务 30）：`CYLJSBridgeAjaxURLProtocol` 与 `cacheBodyWithSyncRequest` 已移除，同步请求现由原生代理 XHR 直接发送；`testSynchronousRequestOrderInTheDefaultMode`、`testSynchronousRequestEventsArriveOnceBeforeSendReturns`、`testSynchronousRequestOver512KBKeepsItsOrderAndBody` 仍在测试目标中（完整 iOS CI 运行 49970704334 通过）。超过 512 KB 的“回调稍晚”限制已不适用 | done |
| 15 | iOS | 问题四（cookie 被删除 / 清空）经由内核的 URL protocol：绝对 URL 的请求带请求 id | `testCookieDeletedBySetCookieIsNotSentAgainWithAbsoluteURLs`（断言 URLProtocol 看到带 `CYLJSBridge-RequestId` 的 URL）；原有两项用相对 URL，不经过内核的 protocol （2026-12-17 复核，任务 30）：URL protocol 路径已不存在；`testCookieDeletedBySetCookieIsNotSentAgainWithAbsoluteURLs` 仍在，现在验证的是原生发送路径（App 存储为准） | done |
| 16 | iOS | 跨域 iframe 与 sandbox iframe、文件字段（`<input type=file>`）、同步请求 body 超过 512 KB 时回调顺序 | `testXHRInACrossOriginAndInASandboxedIframeKeepsItsBody`、`testAFileInFormDataReachesTheServer`、`testSynchronousRequestOver512KBKeepsItsOrderAndBody`（body 分段经载体请求传递，不再用 prompt） | done |

<!-- CYL-TODO-END -->
## form表单+input提交, 如果没有通过ajax发送请求那么会导致body丢失
  
307status- Demo 如下:
```
./
├── app
│   ├── app.js
│   ├── bin
│   ├── node_modules
│   ├── package-lock.json
│   ├── package.json
│   ├── public
│   ├── routes
│   └── views
├── icbc.html
└── redirect.html
```
![formdata_case.zip](assets/formdata_case.zip)
demo测试方法
```
bc % cd app
chenyilong@chenyilong app % s
zsh: command not found: s
chenyilong@chenyilong app % ls
app.js			package-lock.json	public			views
bin			package.json		routes
chenyilong@chenyilong app % pwd
/Users/chenyilong/Desktop/icbc/app
chenyilong@chenyilong app % ls
app.js			package-lock.json	public			views
bin			package.json		routes
chenyilong@chenyilong app % npm i
added 100 packages from 139 contributors and audited 101 packages in 16.428s
found 4 vulnerabilities (3 low, 1 critical)
  run `npm audit fix` to fix them, or `npm audit` for details
chenyilong@chenyilong app % npm start

> mockserver@0.0.0 start /Users/chenyilong/Desktop/icbc/app
> node ./bin/www
```
![Untitled.png](assets/Untitled.png)
步骤如下:
  
手机访问 [a.xxx.com](http://a.kuaishou.com/)
  
[example.com](http://example.com/) 的post请求应该带上body, 同时能够正确弹框展示
[example.com](http://example.com/)
  
如下的写法是可以的正常执行, 符合预期:
```
 <form enctype="multipart/form-data" method="post" id="myForm1">
          <label>File:</label>
          <input type="file" name="file" required /><br />
          <input type="submit" value="submit事件上传文件到七牛" />
        </form>

--------

document.addEventListener('submit', function(ev) {
        var formData = new FormData(ev.target);
        formData.append('key', 'bbbb-' + (new Date()).getTime());
        formData.append('token', token);
        var xhr = new XMLHttpRequest();
        xhr.open('POST', 'http://upload.qiniup.com/', true);
        xhr.onreadystatechange = () => {
            if (xhr.status === 200 && xhr.readyState === 4) {
              console.log(xhr.responseText);
            }
        };
        xhr.onerror = function (e) {
            console.log(e);
        };
        xhr.send(formData);
        ev.preventDefault();
    }, false);
```
但是一旦form表单+input提交, 如果遇到 Web 页面也监听了 submit 那么会导致body丢失.
比如:
  
![Untitled 1.png](<assets/Untitled 1.png>)
  
错误原因: ~~多次监听 addEventListener submit, 无法保证顺序.~~
表单提交, 并没有触发 ajax 相关请求, 而是浏览器直接进行 submit 提交, 所以body丢失无法通过ajax hook解决.
  
问题解决思路:
脚本内部自动将如下类型:
```html
<form enctype="multipart/form-data" method="post" id="myForm1">
          <label>File:</label>
          <input type="file" name="file" required /><br />
          <input type="submit" value="submit事件上传文件到七牛" />
        </form>
-----------
document.addEventListener('submit', function(ev) {
        var formData = new FormData(ev.target);
        formData.append('key', 'bbbb-' + (new Date()).getTime());
        formData.append('token', token);
        var xhr = new XMLHttpRequest();
        xhr.open('POST', '<http://upload.qiniup.com/>', true);
        xhr.onreadystatechange = () => {
            if (xhr.status === 200 && xhr.readyState === 4) {
              console.log(xhr.responseText);
            }
        };
        xhr.onerror = function (e) {
            console.log(e);
        };
        xhr.send(formData);
        ev.preventDefault();
    }, false);
```
  
转换为如下类型:
  
```html
<form action="http://upload.qiniup.com/" enctype="multipart/form-data" method="post" id="myForm2">
          <label>File:</label>
          <!-- <input type="text" name="test" value="https://baidu.com?a=a1&b=b1" hidden required /> -->
          <input type="text" name="key" value="cccc2" hidden required />
          <input type="text" name="token" value="RSxpQIxNIS2vo0vuQR3HX701ddS9fdlUnQ5jV8u1:KLNftMf4SpVnLT70Q0aWV0O9kDE=:eyJzY29wZSI6Imthcm9zcGljcyIsImRlYWRsaW5lIjoyMjIzMTgzMDA3fQ==" hidden required />
          <input type="file" name="file" required /><br />
        </form>
        <button onclick="formDataSubmit()">submit方法上传文件到七牛</button>

---------
    function formDataSubmit() {
        var form = document.getElementById('myForm2');
        // functionA();
        form.submit();
    }
```
  
不支持使用 type 为 submit 的方式进行表单提交（目前的 hook 方式拦截不到此种行为）
参考:[https://www.jianshu.com/p/8c947e7fee00](https://www.jianshu.com/p/8c947e7fee00) submit提交部分 ,、
代码演示:
```
<form action="xxx">
	<input type="submit" value="登录"/>
</form>
```
  
因为这个是浏览器行为, 会进行页面跳转, 即使是我们监听submit 时间, 进行ajax 提交, 也无法模拟跳转逻辑.
  
初步思路:监听遇到 input + formdata + addEventListener 类型的表单提交类型, 那么
取消web页面原有的submit 监听执行, 获取到submit监听内容, 转换为 `form.submit()` , 内部执行原有submit函数.
  
  
难度: 如何区分哪些是 表单的 submit 监听事件, 如果取消监听事件.
如果构造表单提交转换为 `form.submit()`
  
附件:
最终修改
  
```
/**
		 * hook form submit 方法
		 */
		let originSubmit = HTMLFormElement.prototype.submit;
		let submitAction = function(args){
			let form: HTMLFormElement = this;
			form.requestId = _KMYWKJSBridgeXHR.generateXHRRequestId();
			form.requestUrl = form.action;
			form.requestHref = document.location.href;
			let request: KMYWK.AJAXBodyCacheRequest = {
				requestId: form.requestId,
				requestHref: form.requestHref,
				requestUrl: form.requestUrl,
				bodyType: "FormData",
				formEnctype: form.enctype,
				value: null
			};
			if (!window.KMYWKJSBridgeConfig.ajaxHook) {// 如果没有开启 ajax hook，则调用原始 submit
				return originSubmit.apply(form, args);
			}
			if (!_KMYWKJSBridgeXHR.isBodyAvailableHttpRequest(form.method)) {// 不允许携带 body 的请求，调用原始 submit
				return originSubmit.apply(form, args);
			}
			let action: string = form.action;
			if (!action) {// 如果 action 本身是空，则调用原始 submit
				return originSubmit.apply(form, args);
			}
			
			let formData: any = new FormData(form);
			KMYWKJSBridgeUtil.convertFormDataToJson(formData, (json: any) => {
				request.value = json;
				_KMYWKJSBridgeXHR.sendBodyToNativeForCache("FORM", form, originSubmit, args, request);
			});
		}
		//页面加载时，监听dom加载事件，第一时间挂载body 的 submit事件，拦截 submit 的冒泡事件，用以保证事件执行时序
		window.addEventListener("DOMContentLoaded", function () {  //添加DOMContentLoaded事件
			document.body.addEventListener('submit', function (e) {
				if (e.defaultPrevented) { return; }
				e.preventDefault();
				submitAction.apply(e.target)
			}, false)
		}, false)
		HTMLFormElement.prototype.submit = function () {
			let args: any = [].slice.call(arguments);
			submitAction.apply(this, args)
		};
```
307修改如下:
```
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest * _Nullable))completionHandler {
    if (!response || ![response isKindOfClass:[NSHTTPURLResponse class]]) {
        completionHandler([KMYWKWebViewCookieManager fixRequest:request]);
        return;
    }
    NSArray *cookies = [NSHTTPCookie cookiesWithResponseHeaderFields:[response allHeaderFields] forURL:response.URL];
    for (NSHTTPCookie *cookie in cookies) {
        [[NSHTTPCookieStorage sharedHTTPCookieStorage] setCookie:cookie];
    }
    NSMutableURLRequest *newRequest = [request mutableCopy];
    NSHTTPURLResponse *newResponse = response;
    //TODO:
    // && response.statusCode != 307
    if (response.statusCode >= 300 && response.statusCode < 400) {
//        newRequest = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:redirectString]];
        NSString *redirectString = response.allHeaderFields[@"Location"];
        NSLog(@"🔴类名与方法名：%@（在第%@行）, 描述：statusCode%@==%@==%@===%@===%@", @(__PRETTY_FUNCTION__), @(__LINE__), newRequest.HTTPMethod, @(response.statusCode), newRequest.URL.host, newResponse, self.requestHTTPMethod);
        if (response.statusCode == 307) {
            NSDictionary *bodyReqeust = [KMYWKJSBridgeXMLBodyCacheRequest getRequestBody:self.requestId];
            if (!KSMW_IS_DICT_NIL(bodyReqeust)) {
                // 从把缓存的 body 设置给 request
                NSArray<NSString *> *methods = @[@"POST", @"PUT", @"DELETE", @"PATCH", @"LOCK", @"PROPFIND", @"PROPPATCH", @"SEARCH"];
                if (!KMY_IS_STR_NIL(newRequest.HTTPMethod) && ([methods containsObject:newRequest.HTTPMethod] || [methods containsObject:[newRequest.HTTPMethod uppercaseString]])) {
        //       NSMutableURLRequest *resendRequest = [NSMutableURLRequest requestWithURL:newRequest.URL];
        //            newRequest.HTTPMethod = request.HTTPMethod;
                    NSString *newRequestId = [NSString stringWithFormat:@"307%@", self.requestId];
                    [KMYWKJSBridgeXMLBodyCacheRequest setRequestBody:bodyReqeust requestId:newRequestId];
                    newRequest.URL = [NSURL URLWithString:[NSString stringWithFormat:@"%@%@%@=%@", newRequest.URL.absoluteString, newRequest.URL.query ? @"&" : @"?", kKMYWKJSBridgeRequestId,                                  newRequestId]];
                    [[self class] removePropertyForKey:kKMYWKJSBridgeNSURLProtocolKey inRequest:newRequest];
        //            [[self class] removePropertyForKey:kKMYWKJSBridgeNSURLProtocolKey inRequest:self.request];
                    // newRequest.HTTPBody = self.request.HTTPBody;
//                    [KMYWKJSBridgeAjaxBodyHelper setBodyRequest:bodyReqeust toRequest:newRequest];
                    NSLog(@"🔴类名与方法名：%@（在第%@行）, 描述：statusCode%@==%@==%@===%@===%@", @(__PRETTY_FUNCTION__), @(__LINE__), self.request.HTTPBody, newRequest.URL, newRequest.HTTPBody, newResponse, self.requestHTTPMethod);
                    NSLog(@"🔴类名与方法名：%@（在第%@行）, 描述：%@==%@", @(__PRETTY_FUNCTION__), @(__LINE__), newRequest.URL, bodyReqeust);
                }
            }
//            [newRequest setValue:@"text/html" forHTTPHeaderField:@"Content-Type"];
            // newResponse = [[NSHTTPURLResponse alloc] initWithURL:newRequest.URL statusCode:307 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type" : @"text/html"}];
        }
        if (!KSMW_IS_ARRAY_NIL(cookies)) {
            newRequest = [KMYWKWebViewCookieManager fixRequest:newRequest];
        }

//                if (response.statusCode == 307) { //get
////                    [self _loadRequestWithHttpRequest:newRequest];
////                    NSURLSession *session = [NSURLSession sessionWithConfiguration:[NSURLSessionConfiguration defaultSessionConfiguration] delegate:self delegateQueue:nil];
////
////                    id<KMYWKJSBridgeAjaxDataTasDelegate> customTask = (id<KMYWKJSBridgeAjaxDataTasDelegate>)[session dataTaskWithRequest:newRequest completionHandler:^(NSData * _Nullable data, NSURLResponse * _Nullable response, NSError * _Nullable error) {
//////                        [ws handleSessionRequest:request
//////                                       taskError:error
//////                                            data:data
//////                                     urlResponse:response
//////                                 completionBlock:completion];
//
//                    [self.client URLProtocol:self wasRedirectedToRequest:newRequest redirectResponse:response];//决定web加载, 决定 referer 正确 //会触发第二次请求(body空)
//                    completionHandler(nil);//决定API带body参数
//
////                    }];
//
////                    [customTask resume];
//
//
////                    [[self client] URLProtocol:self didFailWithError:[NSError errorWithDomain:NSCocoaErrorDomain code:NSUserCancelledError userInfo:nil]];
//
//
//                    return;
//                }
        [self.client URLProtocol:self wasRedirectedToRequest:newRequest redirectResponse:newResponse];
        newRequest = nil;
//        [self stopLoading];
//        [[self client] URLProtocol:self didFailWithError:[NSError errorWithDomain:NSCocoaErrorDomain code:NSUserCancelledError userInfo:nil]];
    }
    if (newRequest && !KSMW_IS_STR_NIL(newRequest.URL.absoluteString) && !KSMW_IS_ARRAY_NIL(cookies)) {
        newRequest = [KMYWKWebViewCookieManager fixRequest:newRequest];
    }
    completionHandler(newRequest);
//    self.isRedirecting = NO;
}
```
## ~~如果Web页面通过js动态追加一个iframe标签, 那么iframe标签内的post请求将丢失body(已解决)~~
已解决
测试页面 :
[https://live.v.wo.cn/platform/ytpxz/kwai/8/order.html?cid=app](https://live.v.wo.cn/platform/ytpxz/kwai/8/order.html?cid=app)
复现步骤, 在开启ajax hook的情况下, 不停点击下一步, 其中 iframe 标签无法弹出. 关闭ajax hook就可以正常打开.
推测原因:
iframe弹出时, 脚本已经注入, 导致新创建的iframe无法被注入脚本. body丢失问题无法解决.
问题解决思路:
遇到该类型iframe , 就重新将脚本再注入一遍.
难度:
如何知道需要重新需要注入一遍?
拦截 document.appendChild 函数, 触发iOS端,
iOS端iframe请求都会有回调, 在回调中重新注入一遍. (试了试不可行)
  
  
## 同步请求并非严格意义上的同步
  
问题表述:
  
类似于 let a = func(); 这类的参数返回值会进行阻塞返回, 符合预期.
测试链接: [https://dub.meimuoni.cn/lj/yell/lxly63.html](https://dub.meimuoni.cn/lj/yell/lxly63.html)
  
```
<script type="text/javascript">
var option = { resGetPath: "/static/locales/zh_CN.json?v=f20f04c79ea45f29a3db6e9c99b937d4", lng:'en',getAsync: false };
i18n.init(option, function(t) {
init_check_dict();
init_errmsg_dict();
});
</script>
```
  
但是如下则不符合预期:
```
function sync_ajax_post_with_cookie() {
var xhr = new XMLHttpRequest(),
method = "POST",
url = "testAjaxPost";
xhr.open(method, url, false);
xhr.onreadystatechange = function () {
if(xhr.readyState === 4 && xhr.status === 200) {
console.log(xhr.responseText);
}
console.log('接口返回1');
};
xhr.send("bodyData");
console.log("send 之后2 " + xhr.responseText);
console.log("验证同步请求3");
}
```
  
预期结果：
打印顺序应该是1，2，3
实际结果：
打印顺序应该是2，3，1
文档参考：
[https://cloud.tencent.com/developer/article/1487376](https://cloud.tencent.com/developer/article/1487376)
  
原因推测:
  
可能是 prompt 的阻塞并不是真正意义的web页面卡死.
  
WebKit和主app是两个进程, 如果是一个进程的话, 就好办了.  
  
跨进程操作, 没有行数的概念, 只有任务的概念. 任务包括, 网络请求和cookie操作.  
  
在两个进程中,
  
CYLWebView 组件中的Web网络请求, 会被顺序添加到一个队列里,  
  
在队列里, 同步与异步方法才有意义.  
  
同步方法, 会在主进程网络请求结束后, 才进行下一个任务.  
  
异步方法, 不会等待网络请求结束, 就会执行下一个任务.
  
CYLWebView 组件只拦截网络请求和cookie相关的操作.  
只有网络请求和cookie操作在队列里.
  
  
问题解决思路: 无解.
[sso问题](sso问题)
  
## Set-Cookie 无法获取
  
[http://54.190.50.173/changeset/230365/webkit](http://54.190.50.173/changeset/230365/webkit)
  
![Untitled 2.png](<assets/Untitled 2.png>)
  
如果 Set-Cookie 是用来删除cookie, 那么将WK进程的cookie同步到主进程时, 就会因为key不存在, 而无法删除本地的cookie, 导致本地的cookie无法得到更新.
  
![Untitled 3.png](<assets/Untitled 3.png>)
cookie 在主进程一份, WK 一份,
假设WK存在的cookie, 那么在主进程一定存在.
可以推导出: WK不存在的cookie, 那么主进程也不应该存在.
  
```
/**
 如果 Set-Cookie 是用来删除cookie, 那么将WK进程的cookie同步到主进程时, 就会因为key不存在, 而无法删除本地的cookie, 导致本地的cookie无法得到更新.
 假设WK存在的cookie, 那么在主进程一定存在.
 可以推导出: WK不存在的cookie, 那么主进程也不应该存在.
 */
+ (void)copyWKHTTPCookieStoreToNSHTTPCookieStorageForWebViewOniOS11:(WKWebView *)webView withCompletion:(nullable void (^)(void))completion {
    if (@available(iOS 11.0, *)) {
        NSArray<NSHTTPCookie *> *availableCookie = [[NSHTTPCookieStorage sharedHTTPCookieStorage] cookiesForURL:webView.URL];
        if (!KSMW_IS_ARRAY_NIL(availableCookie)) {
            [availableCookie enumerateObjectsUsingBlock:^(NSHTTPCookie *  _Nonnull obj, NSUInteger idx, BOOL * _Nonnull stop) {
                [[NSHTTPCookieStorage sharedHTTPCookieStorage] deleteCookie:obj];
            }];
        }
        WKHTTPCookieStore *cookieStroe = webView.configuration.websiteDataStore.httpCookieStore;
        [cookieStroe getAllCookies:^(NSArray<NSHTTPCookie *> * _Nonnull cookies) {
            if (cookies.count == 0) {
                completion ? completion() : nil;
                return;
            }
            for (NSHTTPCookie *cookie in cookies) {
                [[NSHTTPCookieStorage sharedHTTPCookieStorage] setCookie:cookie];
                if ([[cookies lastObject] isEqual:cookie]) {
                    completion ? completion() : nil;
                    return;
                }
            }
        }];
    }
}
```
  
  
Cookie header 和 set-cookie 同时携带相同的name, 那么cookie header的优先级更高.
  
如果当 set-cookie 作用是删除/更新 主进程的cookie,
  
但主进程的cookie总是会被携带到header中, 那么set-cookie内的值会被覆盖掉,
  
因此 set-cookie 并不能起到作用: 删除/更新 主进程的cookie;
  
  
  
  
```
REQUEST /ajaxHookTest {
  host: '172.18.148.84:50000',
  cookie: 'test_token2=2; test_token3=3',
  'upgrade-insecure-requests': '1',
  accept: 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
  'user-agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 14_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 test_UA_key1/test_UA_value1 test_UA_key2/test_UA_value2 CYLWebView 组件/2.3.9-rc2 StatusHT/44 NetType/WIFI TitleHT/44 WebViewType/WK',
  referer: '<http://172.18.148.84:50000/ajaxIndex>',
  'accept-language': 'en-us',
  'accept-encoding': 'gzip, deflate',
  connection: 'keep-alive'
}
--------------------------------------------
RESPONSE /ajaxHookTest [Object: null prototype] {
  status: '200 OK',
  'set-cookie': [
    'test_token1=;',
    'test_token2=;domain=172.18.148.84;path=/;expires=Mon, 01 Aug 2050 06:44:35 GMT;',
    'test_token3=;domain=172.18.148.84;path=/;expires=Mon, 01 Aug 2050 06:44:35 GMT;HTTPOnly;'
  ],
  connection: 'close',
  'cache-control': 'private'
}
============================================
```
  
附件:
  
demo:
启动流程:
1. npm i
2. npm start
3. 访问 your ip:3001/html/index.html
![jsonpCase.zip](assets/jsonpCase.zip)

<!-- CYL-ANSWER-BEGIN -->
## 逐项复核：如何解决、验收标准、代码解释 (2026-12-13)

> [!warning] 结论：此前“全部整合完毕”的说法不属实
> 此前本笔记 12 个步骤全部标为 done，但其中 6 个只是“记录结论”（Record），其余证据也没有重放本笔记自己的用例（例如表单测试只断言了 `defaultPrevented`，没有验证 body 到达服务端；同步请求只在 `.ajaxHook` 模式下测试，且没有检查顺序）。
> 本次把笔记中的每个用例都对本地 HTTP 服务重放了一遍（测试类 `CYLWebViewControllerAjaxNoteCaseTests`，12 个测试，默认 hook 模式，iOS 26.5 模拟器）。
> 首次重放的结果：表单、307、iframe、cookie 的用例通过；**同步请求顺序的用例不通过**（即笔记中标为“无解”的问题，此前被我标成了 done）。
> 随后定位了原因并在核心代码中修复，现在 12 个测试全部通过。仍未覆盖的情况列在每一节的“未覆盖”和文末“仍未验证”中。

代码仓库：`ChenYilong/CYLWebViewController`，分支 `feat/enhancement-notes`。测试文件：`Tests/CYLWebViewControllerTests/CYLWebViewControllerAjaxNoteCaseTests.swift`。

### 状态总表

| # | 笔记中的问题 | 状态 | 验收测试 | 结果 |
|:--|:--|:--|:--|:--|
| 1 | `<input type="submit">` 表单提交丢 body | 已解决（默认开启） | `testSubmitButtonFormBodyReachesTheServer`、`testMultipartSubmitButtonFormBodyReachesTheServer`、`testPageSubmitListenerThatSendsByXHRMakesOneRequest` | 通过 |
| 1b | 表单经过 307 后丢 body；307 的 `Set-Cookie` 要保存 | 已解决（默认开启） | `testSubmitButtonFormThrough307KeepsItsBody`、`testCookieSetByA307ResponseIsSaved` | 通过 |
| 2 | js 动态追加的 iframe 内 POST 丢 body | 已解决（同源 iframe） | `testXHRInAScriptAppendedIframeKeepsItsBody`、`testFormInAScriptAppendedIframeKeepsItsBody` | 通过 |
| 3 | 同步请求并非严格同步（期望 1、2、3） | 已解决（2026-12-13 修复，默认开启；编码后超过 512 KB 的 body 除外） | `testSynchronousRequestOrderInTheDefaultMode`、`testSynchronousRequestEventsArriveOnceBeforeSendReturns`、`testSynchronousRequestWithALargeBodyKeepsItsBody`、`testAjaxHookSynchronousRequestOrder`、`testSynchronousRequestOrderInAPlainWebView`（对照） | 修复前：2、3、1；修复后：1、2、3 |
| 4 | 删除/清空 cookie 的 `Set-Cookie` 不生效 | 被拦截的请求：已解决；WK 进程内删除的 cookie 同步到 App：仅开关（默认关闭），HttpOnly 不覆盖 | `testCookieDeletedBySetCookieIsNotSentAgain`、`testCookieEmptiedBySetCookieIsSentEmpty`、`testCookiesMissingInWebViewAreRemovedWhenEnabled` | 通过 |

### 问题 1：form 表单 + input 提交丢 body

- **原因**：`<input type="submit">`、回车、`requestSubmit()` 都不会调用 `form.submit()`，原 hook 只替换了 `HTMLFormElement.prototype.submit`，所以拦截不到，请求进入 `URLProtocol` 时 body 已丢失。
- **如何解决**（`TS/src/hook/CYLJSBridgeAjaxProtocolHook.ts`）：
  1. 第 316 行：`HTMLFormElement.prototype.submit` 被替换为 `submitAction`，先把表单内容交给原生缓存，再调用原始 submit。
  2. 第 334 行：在 `window` 上监听 `submit` 事件（冒泡的最后一站，页面自己的监听先执行）。页面没有 `preventDefault` 时，hook 调用 `preventDefault` 接管提交，走第 1 步的 `submitAction`。
  3. 被点击按钮的 `name`/`value` 通过 `e.submitter` 补进 `FormData`（原生提交会带上它，`new FormData(form)` 不会）。
  4. GET 表单、带 `formaction`/`formmethod`/`formenctype`/`formtarget` 的按钮、读取 body 失败的表单，都交回浏览器原生提交。
- **与笔记中“最终修改”的差别**：笔记把监听挂在 `document.body` 的 `DOMContentLoaded` 之后；现在挂在 `window`，不依赖 DOM 加载时机，页面在 `document`/`form` 上的监听一定先执行，所以笔记里“页面自己监听 submit 并用 XHR 发送”的写法不会被重复提交。
- **验收标准**：
  1. 点击提交按钮，服务端收到 `POST /echo`，body 为 `a=formBody&go=yes`，且只收到 1 次。
  2. `multipart/form-data` 表单：服务端收到的 multipart 中含字段 `a` 与按钮字段 `go`，只 1 次。
  3. 页面监听 `submit`、追加字段后用 XHR 发送并 `preventDefault`（笔记第一段代码）：服务端只收到 1 个 POST，含表单字段与追加字段。
- **已知限制**：页面在 hook 脚本之后才添加到 `window` 上的 `submit` 监听排在 hook 之后，它的 `preventDefault` 来不及阻止接管（写在代码注释第 329–332 行）。文件字段（`<input type="file">`）没有测试覆盖，因为测试里无法选择文件。

### 问题 1b：307

- **如何解决**（`Sources/CYLWebViewController/Modules/Ajax/AjaxProtocolHook/CYLJSBridgeAjaxURLProtocol.swift` 第 224 行）：307/308 直接 `completionHandler(request)`，由 `URLSession` 带着原 method 与 body 跟随重定向；301/302/303 交还给 WebView 处理（通知 client 重定向并取消当前任务），并在第 237 行保存响应里的 cookie。
- **与笔记代码的差别**：笔记给重定向后的 URL 再拼一个 `307<requestId>` 并重新缓存 body；现在不再需要二次缓存，body 由同一个 session 任务保留。
- **验收标准**：表单 POST 到 `/r307`，服务端先后收到 `POST /r307|a=formBody&go=yes` 与 `POST /echo|a=formBody&go=yes`；307 响应的 `Set-Cookie: cyl307=1` 出现在 `HTTPCookieStorage` 中。
- **说明**：307 分支在保存 cookie 的代码之前就返回了，我原以为这里会漏存，测试结果是不会漏（`URLSession` 自己把它存进了共享存储）。

### 问题 2：js 动态追加的 iframe

- **如何解决**：bridge 脚本与 hook 脚本都以 `forMainFrameOnly: false`、`atDocumentStart` 注入（`CYLJSBridgeEngine.swift` 第 224 行、`CYLJSBridgeConfig.swift` 第 201 行），WebKit 会在每个新建的 frame（包括脚本追加的 iframe）里执行，不需要笔记里设想的“拦截 appendChild 后重新注入”。iframe 内的调用通过 `postMessage` 经父页面转发给原生（`TS/src/util/CYLJSBridgeUtil.ts` 第 134–200 行）。
- **验收标准**：页面用脚本追加同源 iframe，iframe 内的 XHR POST 与提交按钮表单，服务端都收到完整 body，表单只 1 次。
- **未覆盖**：跨域 iframe、带 `sandbox` 属性的 iframe 没有测试；笔记里的线上页面已无法访问，未重放。

### 问题 3：同步请求并非严格同步 —— 笔记结论“无解”，现已修复

- **重放结果（修复前）**：笔记中的代码在原生 WKWebView 中得到 1、2、3；在默认 hook 模式下得到 2、3、1（与笔记一致）。`send` 返回时 `responseText` 已就绪，迟到的是 `readystatechange(4)`、`load`、`loadend` 三个事件。
- **原因（用探针测试逐项排除得到，不是推测）**：

  | 探针 | 顺序 |
  |:--|:--|
  | POST 带 body，JS hook 关闭 | 1、2 |
  | GET，hook 开启 | 1、2 |
  | POST 带 body，hook 开启 | **2、1** |
  | 先 `prompt`，再创建并发送请求 | 1、2 |
  | `open` 之后、`send` 之前调用 `prompt` | **2、1** |
  | `open` 之后、`send` 之前发送另一个同步 XHR | 1、2 |

  结论：只要 XHR 对象存在期间弹出过 `window.prompt`，WebKit 就会推迟这个 XHR 的事件。而默认模式正是在 `send` 里用 `prompt`（`syncCall`）把 body 交给原生缓存的。笔记里“可能是 prompt 的阻塞”的方向是对的，但问题不在阻塞本身，而在 prompt 之后事件被推迟。
- **如何解决**：同步请求的 body 不再走 `prompt`，改为放在“第二个同步 XHR”的请求头里交给原生（上表最后一行说明另一个同步 XHR 不会推迟事件）。
  1. JS（`TS/src/hook/CYLJSBridgeAjaxProtocolHook.ts` 的 `cacheBodyWithSyncRequest`）：用原生的 `open`/`send` 向当前页面源发一个同步 GET，路径 `/CYLJSBridgeBodyCache`，请求头 `CYLJSBridge-Body` 的值是 `encodeURIComponent(JSON.stringify(request))`（内容与原来交给 `cacheAJAXBody` 的参数相同）。收到 200 且正文为 `CYLJSBridgeBodyCached` 才算成功。
  2. 原生（`CYLJSBridgeAjaxURLProtocol.swift` 的 `isBodyCarrier`、`answerBodyCarrier`）：`canInit` 认出这个请求，`startLoading` 里解码请求头、调用 `CYLJSBridgeXMLBodyCacheRequest.storeRequestBody` 存入 body 缓存，然后直接应答，请求不会到达服务器。
  3. 之后照旧调用原始 `send`，`URLProtocol` 按 requestId 取出 body 发出真正的请求。
  4. 失败时回退到原来的 `prompt`：页面不是 http/https、编码后 body 超过 512 KB（`maximumSyncBodyHeaderLength`）、请求抛异常或应答不符。回退时 body 仍然到达，但回调仍会迟到。
- **验收标准**：
  1. 笔记代码在默认模式下输出 `1,2:echo:POST:bodyData,3`。
  2. `readystatechange(4)`、`load`、`loadend` 各只触发一次，且都在 `send` 返回之前；0.5 秒后没有多出的事件。
  3. 服务端只收到 1 个 `POST /echo|bodyData`，收不到 `/CYLJSBridgeBodyCache`。
  4. 600 KB 的 body（超过上限，走回退）仍完整到达。
- **未覆盖**：iframe 内的同步请求、页面 CSP 限制 `connect-src` 的情况（会走回退）没有测试；超过 512 KB 的同步 body 回调仍迟到。
- **状态**：已解决，本笔记顶部表格第 14 步已关闭。

### 问题 4：Set-Cookie 无法删除/更新

- **笔记中的两个现象**：
  1. WK 进程里被 `Set-Cookie` 删除的 cookie，同步到主进程时因为“key 不存在”而删不掉。
  2. 请求总是带上主进程的旧 cookie，覆盖了 `Set-Cookie` 的新值。
- **如何解决**：
  - 现象 2：开启 hook 后请求由 App 进程的 `URLSession` 发出，`HTTPCookieStorage` 是唯一的读写来源（`CYLJSBridgeAjaxURLProtocol.swift` 第 98–114 行的说明）。响应里的删除/清空直接作用在这个存储上，下一个请求读到的就是新状态。
  - 现象 1：`CYLWebViewCookieManager.removesCookiesMissingInWebView`（`CYLWebViewCookieManager.swift` 第 156 行，**默认 false**）。打开后，把 WK 的 cookie 复制到 `HTTPCookieStorage` 的同时，删除该页面 URL 下 WK 已不存在的 cookie。实现思路与笔记代码相同（“WK 不存在的 cookie，主进程也不应存在”），但只删当前页面 URL 下的、非 HttpOnly 的 cookie，而不是先清空再复制。
- **为什么默认关闭**：开启 Ajax hook 时，被拦截的响应设置的 cookie 只存在于 `HTTPCookieStorage`，WK 里没有，打开开关会把它们一并删掉。
- **验收标准**：
  1. `/setc` 设置 cookie 后，下一个请求带 `cylDel=1`；`/delc`（`Max-Age=0`）之后，下一个请求不再带 `cylDel`，`HTTPCookieStorage` 中也没有它。
  2. `/emptyc`（`Set-Cookie: cylDel=;`，即笔记日志中的写法）之后，下一个请求不再带旧值 `cylDel=1`。
  3. 开关打开时，WK 中不存在的 cookie 从 `HTTPCookieStorage` 删除；关闭时保留。
- **未覆盖**：HttpOnly cookie（笔记日志中的 `test_token3`）不会被开关删除；未开启 hook 时由 WebKit 自己发出的请求没有重放。

### 其他平台

- Android：没有 `URLProtocol`，表单与 iframe 不丢 body；`enableAjaxHook` 打开后 XHR/fetch 由原生模块发送。JVM 单元测试覆盖 307 保留 method 与 body、同步请求、302 的 cookie（`aRedirect307KeepsTheMethodAndTheBody`、`aSynchronousRequestAnswersThroughItsCallback`、`aRedirect302TurnsAPostIntoAGetAndKeepsItsCookie`）。**本笔记的用例没有在 Android 真实 WebView 上重放。**
- HarmonyOS、Flutter、React Native、小程序：只有文档结论（见 `docs/Enhancements.md` 的 “All platforms” 表），没有代码，也没有测试。

### 仍未验证

- 这个修复改了核心的 JS 与 Swift 两端，目前只有本机模拟器的结果，GitHub 的 macOS CI 还没有跑过这个分支。
- 整套 iOS 测试在本机当前负载下（10 核，load average 200 以上）不稳定：`.ajaxHook` 模式的 `abort`、`timeout` 等计时类测试时过时不过，在我的分支之前的提交上同样如此。GitHub 的 macOS CI 仍在排队，没有结果。
- 上面的测试只在 iOS 26.5 模拟器上运行过，没有真机结果。
<!-- CYL-ANSWER-END -->

<!-- CYL-REVIEW-BEGIN -->
## 第三轮复核（2026-12-13，任务 21）

> 第三轮补齐了第二轮列出的实现与测试。本笔记开头的步骤表已按第三轮重新标记；下方“复核”一节是第二轮的记录，其中被第三轮改变的条目列在下面的“第三轮条目表”。
> 运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过；HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）。

本笔记 16 步全部完成。

## 复核（2026-12-13，任务 21）

> 复核方法：重读原文与全部图片，把每个条目对到代码（文件）与**实际运行过**的测试；没有运行证据的一律重新标为 TODO。运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过。HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）；Flutter / React Native 的 Android 侧示例已在模拟器上运行（第三轮）；它们的 iOS 侧尚未编写。

### 结论

本笔记在任务 18 中已逐项复核（见上方“逐项复核”一节）。本轮发现**一处证据缺口**并补上：问题四（cookie 被删除 / 清空）的两项测试使用相对 URL 的 GET，这类请求不带请求 id，并不经过内核的 URL protocol（由 App 进程的默认加载器处理，读取同一个 cookie 存储），因此原先“已由内核路径验证”的说法不准确。新增 `testCookieDeletedBySetCookieIsNotSentAgainWithAbsoluteURLs`，断言请求确实经过内核的 protocol。

仍未完成：跨域 iframe 与 sandbox iframe、文件字段、同步请求 body 超过 512 KB 时的回调顺序；其他端的设备运行。
<!-- CYL-REVIEW-END -->
