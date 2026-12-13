//
//  CYLWebViewControllerIssueTests.swift
//  CYLWebViewControllerTests
//
//  [EN] Regression tests for the upstream KKJSBridge issues fixed in this repository (docs/Issues.md).
//  [CN] 本仓库修复的上游 KKJSBridge issue 的回归测试（docs/Issues.md）。
//

import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] A holder that is always "being pushed" (issue #64). [CN] 始终处于 push 过程中的持有者（issue #64）。
private final class CYLMovingViewController: UIViewController {
    override var isMovingToParent: Bool { true }
}

/// [EN] A module written in Swift, as an app would write it. [CN] 用 Swift 编写的模块，与 App 中的写法一致。
@objc(CYLTestCounterModule)
private final class CYLTestCounterModule: NSObject, CYLJSBridgeModule {
    static func moduleName() -> String { "counter" }

    @objc(addOne:params:responseCallback:)
    func addOne(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        responseCallback?(["value": ((params?["value"] as? NSNumber)?.intValue ?? 0) + 1])
    }
}

final class CYLWebViewControllerIssueTests: XCTestCase {
    private let waiter = CYLNavigationWaiter()

    private func body(of request: NSMutableURLRequest) -> String {
        String(decoding: request.httpBody ?? Data(), as: UTF8.self)
    }

    private func makeRequest() -> NSMutableURLRequest {
        NSMutableURLRequest(url: URL(string: "https://example.com") ?? URL(fileURLWithPath: "/"))
    }

    // MARK: - Swift port: JavaScript finds a Swift module method by its selector

    func testSwiftModuleIsCalledFromJavaScript() {
        let webView = makeWebView()
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.moduleRegister.registerModuleClass(CYLTestCounterModule.self)
        loadHTML("<html><body>module</body></html>", baseURL: "https://example.com/", in: webView, waiter: waiter)
        evaluate("window.cylCounter = null; window.CYLJSBridge.call('counter', 'addOne', { value: 41 }, function (r) { window.cylCounter = r; }); 1", in: webView)
        var answer: [String: Any]?
        let deadline = Date(timeIntervalSinceNow: 20)
        while answer == nil, deadline.timeIntervalSinceNow > 0 {
            answer = evaluate("window.cylCounter", in: webView) as? [String: Any]
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
        }
        XCTAssertEqual(answer?["value"] as? Int, 42)
    }

    // MARK: - Swift port: a message sent after the weak proxy's target is released is swallowed

    func testWeakProxySwallowsMessagesAfterItsTargetIsReleased() {
        let selector = NSSelectorFromString("removeAllObjects")
        var proxy = CYLJSBridgeWeakProxy(target: nil)
        autoreleasepool {
            let target = NSMutableArray()
            proxy = CYLJSBridgeWeakProxy(target: target)
            XCTAssertTrue(proxy.responds(to: selector))
            _ = proxy.perform(selector)
        }
        XCTAssertNil(proxy.target)
        XCTAssertFalse(proxy.responds(to: selector))
        // [EN] URLSession asks `responds(to:)` once and may call later: neither call may raise.
        // [CN] URLSession 只询问一次 `responds(to:)`，之后仍可能调用：两次调用都不能抛出异常。
        XCTAssertNil(proxy.perform(selector))
        XCTAssertNil(proxy.perform(NSSelectorFromString("URLSession:task:didCompleteWithError:"), with: nil, with: nil))
    }

    // MARK: - Issue #81: -[__NSArrayM bytes] crash

    func testIssue81ArrayBodyIsSerializedAsJSON() {
        let request = makeRequest()
        CYLJSBridgeAjaxBodyHelper.setBodyRequest(["bodyType": "String", "value": [1, "a"] as [Any]], to: request)
        XCTAssertEqual(body(of: request), "[1,\"a\"]")
    }

    func testIssue81NumberBodyIsSentAsText() {
        let request = makeRequest()
        CYLJSBridgeAjaxBodyHelper.setBodyRequest(["bodyType": "String", "value": 42], to: request)
        XCTAssertEqual(body(of: request), "42")
    }

    func testUnpaddedBase64BlobIsDecoded() {
        // "abcde" is "YWJjZGU=" in base64; JS may drop the padding.
        let request = makeRequest()
        CYLJSBridgeAjaxBodyHelper.setBodyRequest(["bodyType": "Blob", "value": "data:text/plain;base64,YWJjZGU"], to: request)
        XCTAssertEqual(body(of: request), "abcde")
    }

    // MARK: - Issue #75: cookiesForURL: crash

    func testIssue75CookieModuleSurvivesBadURLs() {
        let webView = makeWebView()
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        let module = CYLJSBridgeModuleCookie(engine: engine, context: nil)
        let urls: [Any] = ["https://example.com/?city=北 京", NSNull(), "", 123]
        for url in urls {
            // [EN] The module answers on the main queue (since 746a4b3 it reads the page URL there), so wait for it.
            // [CN] 模块在主队列应答（自 746a4b3 起它在主队列读取页面 URL），因此需要等待。
            var response: [String: Any]?
            let answered = expectation(description: "cookie for \(url)")
            module.cookie(engine, params: ["url": url]) {
                response = $0
                answered.fulfill()
            }
            wait(for: [answered], timeout: 5)
            XCTAssertNotNil(response?["cookie"], "url \(url)")
        }
    }

    // MARK: - Issue #87: browsingContextController is nil on iOS 18

    func testIssue87SchemeRegistrationClassIsFound() {
        let cls: AnyClass? = cylJSBridgeWKWebViewContextControllerClass()
        XCTAssertNotNil(cls)
        XCTAssertTrue((cls as AnyObject?)?.responds(to: NSSelectorFromString("registerSchemeForCustomProtocol:")) ?? false)
    }

    // MARK: - Issue #65: Chinese query parameters

    func testIssue65RequestIdIsAddedOnceToChineseQuery() {
        let webView = makeWebView()
        _ = CYLJSBridgeEngine.bridge(for: webView)
        loadHTML("<html><body>65</body></html>", baseURL: "https://example.com/", in: webView, waiter: waiter)
        let url = evaluate("window._CYLJSBridgeXHR.generateNewUrlWithRequestId('https://aa.com/p?city=北京#top', '123')", in: webView) as? String
        XCTAssertEqual(url, "https://aa.com/p?city=%E5%8C%97%E4%BA%AC&CYLJSBridge-RequestId=123#top")
        let again = evaluate("window._CYLJSBridgeXHR.generateNewUrlWithRequestId('\(url ?? "")', '456')", in: webView) as? String
        XCTAssertEqual(again, "https://aa.com/p?city=%E5%8C%97%E4%BA%AC&CYLJSBridge-RequestId=456#top")
        let plain = evaluate("window._CYLJSBridgeXHR.generateNewUrlWithRequestId('/api', '7')", in: webView) as? String
        XCTAssertEqual(plain, "https://example.com/api?CYLJSBridge-RequestId=7")
    }

    // MARK: - Rename: the page API is window.CYLJSBridge only; the upstream name window.KKJSBridge is gone

    // [EN] The owner removed the legacy alias (2026-12-12): one name, `CYLJSBridge`. [CN] 负责人删除了旧别名（2026-12-12）：只保留 `CYLJSBridge` 一个名称。
    func testLegacyKKJSBridgeAliasIsGone() {
        let webView = makeWebView()
        _ = CYLJSBridgeEngine.bridge(for: webView)
        loadHTML("<html><body>alias</body></html>", baseURL: "https://example.com/", in: webView, waiter: waiter)
        let only = evaluate("typeof window.CYLJSBridge.call === 'function' && typeof window.KKJSBridge === 'undefined'", in: webView) as? Bool
        XCTAssertEqual(only, true)
    }

    // MARK: - Upstream PR #72: sendBeacon hook

    func testSendBeaconIsHooked() {
        let webView = makeWebView()
        _ = CYLJSBridgeEngine.bridge(for: webView)
        loadHTML("<html><body>72</body></html>", baseURL: "https://example.com/", in: webView, waiter: waiter)
        let source = evaluate("String(navigator.sendBeacon).indexOf('[native code]') === -1 ? 'hooked' : 'native'", in: webView) as? String
        XCTAssertEqual(source, "hooked")
    }

    // MARK: - Issue #64: sync call returns null while the holder is pushed

    func testIssue64SyncCallWorksDuringPush() {
        let webView = makeWebView()
        // [EN] The web view holds its engine weakly: the test keeps it alive. [CN] WebView 弱引用引擎：测试需要持有它。
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        defer { withExtendedLifetime(engine) {} }
        loadHTML("<html><body>64</body></html>", baseURL: "https://example.com/", in: webView, waiter: waiter)
        // [EN] While the holder is being pushed no panel may be shown; the sync call (a `window.prompt`) must still
        //      be answered, through the real WKUIDelegate method of CYLWebView.
        // [CN] 持有者处于 push 过程中时不能弹出面板；同步调用（`window.prompt`）仍必须得到回答，走 CYLWebView 真实的
        //      WKUIDelegate 方法。
        let holder = CYLMovingViewController()
        webView.cylHolderObject = holder
        let answer = evaluate("JSON.stringify(window.CYLJSBridge.syncCall('cookie', 'cookie', { url: 'https://example.com/' }))", in: webView) as? String
        XCTAssertTrue(answer?.contains("cookie") ?? false, "\(String(describing: answer))")
        // [EN] A plain prompt is refused in the same state. [CN] 相同状态下普通的 prompt 被拒绝。
        let plain = evaluate("String(window.prompt('question', 'default'))", in: webView) as? String
        XCTAssertEqual(plain, "null")
        withExtendedLifetime(holder) {}
    }

    // MARK: - Review of PR 1: a sync call that cannot be done is answered (WebKit raises on a dropped handler)

    func testSyncCallThatCannotBeDoneAnswersNull() {
        let webView = makeWebView()
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        defer { withExtendedLifetime(engine) {} }
        loadHTML("<html><body>sync</body></html>", baseURL: "https://example.com/", in: webView, waiter: waiter)
        // [EN] An unknown module, and a method that never answers (`cookie.setCookie`): both must get null, and the app
        //      must not raise "Completion handler … was not called".
        // [CN] 未知模块，以及从不应答的方法（`cookie.setCookie`）：都必须得到 null，App 不能抛出
        //      "Completion handler … was not called"。
        let unknown = evaluate("String(window.CYLJSBridge.syncCall('nope', 'x', {}))", in: webView) as? String
        XCTAssertEqual(unknown, "null")
        let silent = evaluate("String(window.CYLJSBridge.syncCall('cookie', 'setCookie', { cookie: 'cylSync=1; max-age=0' }))", in: webView) as? String
        XCTAssertEqual(silent, "null")
    }

    // MARK: - Issue #78: reused web view goes back to a blank page

    func testIssue78ReusedWebViewHasNoPlaceholderInBackList() {
        // [EN] The back list can only be emptied with WebKit's private API, which is behind a switch (off by default).
        // [CN] 返回列表只能用 WebKit 的私有 API 清空，该 API 受开关控制（默认关闭）。
        WKWebView.cylAllowsPrivateWebKitAPI = true
        defer { WKWebView.cylAllowsPrivateWebKitAPI = false }
        let webView = makeWebView()
        loadHTML("<html><body>placeholder</body></html>", baseURL: "https://example.com/blank", in: webView, waiter: waiter)
        webView.componentViewWillLeavePool()
        // [EN] CYLWebView handles the commit itself and then calls the real delegate.
        // [CN] CYLWebView 自己处理 commit，然后调用真实的 delegate。
        loadHTML("<html><body>page</body></html>", baseURL: "https://example.com/page", in: webView, waiter: waiter)
        XCTAssertFalse(webView.canGoBack)
        XCTAssertFalse(webView.cylNeedsClearBackForwardListOnCommit)
    }

    // MARK: - Enhancement: <input type="submit"> forms keep their body

    func testSubmitButtonFormIsTakenOverByTheHook() {
        let webView = makeWebView()
        _ = CYLJSBridgeEngine.bridge(for: webView)
        let html = """
        <html><body>
        <form id='post' method='post' action='https://example.invalid/post'><input name='a' value='1'><input id='postButton' type='submit' name='go' value='yes'></form>
        <form id='get' method='get' action='https://example.invalid/get'><input name='a' value='1'><input id='getButton' type='submit'></form>
        <script>window.cylSeen = {};
        window.addEventListener('submit', function (e) { window.cylSeen[e.target.id] = e.defaultPrevented; if (e.target.id === 'get') { e.preventDefault(); } });
        </script></body></html>
        """
        loadHTML(html, baseURL: "https://example.com/", in: webView, waiter: waiter)
        // [EN] Only the JS switch: the native scheme registration is process-wide and is not needed here.
        // [CN] 只打开 JS 开关：原生的 scheme 注册是进程级的，这里不需要。
        evaluate("window.CYLJSBridgeConfig.enableAjaxHook(true, 1); document.getElementById('getButton').click(); document.getElementById('postButton').click(); 1", in: webView)
        let seen = evaluate("window.cylSeen", in: webView) as? [String: Any]
        XCTAssertEqual(seen?["post"] as? Bool, true, "the POST form is taken over by the hook")
        XCTAssertEqual(seen?["get"] as? Bool, false, "a GET form has no body and is left to the browser")
    }

    // MARK: - Enhancement: a cookie deleted in the web view is deleted in the app (opt-in)

    func testCookiesMissingInWebViewAreRemovedWhenEnabled() throws {
        let webView = makeWebView()
        loadHTML("<html><body>cookie</body></html>", baseURL: "https://cyl-cookie-test.example.com/", in: webView, waiter: waiter)
        let storage = HTTPCookieStorage.shared
        let cookie = try XCTUnwrap(HTTPCookie(properties: [.name: "cylGone", .value: "1", .domain: "cyl-cookie-test.example.com", .path: "/"]))
        let pageURL = try XCTUnwrap(webView.url)
        for enabled in [false, true] {
            storage.setCookie(cookie)
            CYLWebViewCookieManager.removesCookiesMissingInWebView = enabled
            let copied = expectation(description: "copy")
            CYLWebViewCookieManager.copyWKHTTPCookieStoreToNSHTTPCookieStorage(forWebViewOniOS11: webView) {
                copied.fulfill()
            }
            wait(for: [copied], timeout: 20)
            let stillThere = (storage.cookies(for: pageURL) ?? []).contains { $0.name == "cylGone" }
            XCTAssertEqual(stillThere, !enabled)
        }
        CYLWebViewCookieManager.removesCookiesMissingInWebView = false
        storage.deleteCookie(cookie)
    }

    // MARK: - Cookie script is not added again on every load

    func testCookieScriptIsNotDuplicated() throws {
        let webView = makeWebView()
        let cookie = try XCTUnwrap(HTTPCookie(properties: [.name: "cylTest", .value: "1", .domain: "example.com", .path: "/"]))
        HTTPCookieStorage.shared.setCookie(cookie)
        let blank = try XCTUnwrap(URL(string: "about:blank"))
        for _ in 0..<3 {
            webView.load(URLRequest(url: blank))
        }
        let count = webView.configuration.userContentController.userScripts.filter { $0.source.contains("cylTest") }.count
        XCTAssertEqual(count, 1)
        HTTPCookieStorage.shared.deleteCookie(cookie)
    }
}
