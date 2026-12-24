import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] FIX: [162] An answer for a frame without an origin IS delivered while the frame shows a document of the same scheme and host, however its address is written
///      (`{ [ |` raw in `location.href`, a changed query, a `data:` or `javascript:` frame). The opposite case (a frame that moved on) is in `CYLJSBridgeJSExecutorThreadTests`.
/// [CN] FIX: [162] 只要 frame 显示的文档与调用时 scheme、host 相同，给没有源的 frame 的应答就会送达，无论地址怎么写（`location.href` 中原样保留的 `{ [ |`、改变的查询串、
///      `data:` 或 `javascript:` frame）。相反的情形（已跳转的 frame）见 `CYLJSBridgeJSExecutorThreadTests`。
final class CYLJSBridgeNullOriginAnswerTests: XCTestCase {
    private let waiter = CYLNavigationWaiter()
    private var server = CYLLocalHTTPServer()
    private var directory: URL?

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
    }

    override func tearDown() {
        server.stop()
        if let directory { try? FileManager.default.removeItem(at: directory) }
        super.tearDown()
    }

    private func makeView(_ catcher: CYLFrameCatcher) -> WKWebView {
        let configuration = cylTestConfiguration()
        configuration.userContentController.add(catcher, name: "catch")
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: configuration)
        showInWindow(webView)
        return webView
    }

    private func waitForFrame(_ catcher: CYLFrameCatcher) throws -> WKFrameInfo {
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in catcher.frame != nil }, object: nil)], timeout: 60)
        return try XCTUnwrap(catcher.frame, "the page's frame posted its message")
    }

    private func run(in webView: WKWebView, frame: WKFrameInfo) -> Any? {
        let done = expectation(description: "evaluated")
        var result: Any?
        CYLJSBridgeJSExecutor.evaluateJavaScript("1", in: webView, frame: frame, origin: "null") { value, _ in result = value; done.fulfill() }
        wait(for: [done], timeout: 30)
        return result
    }

    private func loadFile(_ html: String, in webView: WKWebView) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-null-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        directory = folder
        let file = folder.appendingPathComponent("page.html")
        try html.write(to: file, atomically: true, encoding: .utf8)
        waiter.expectation = expectation(description: "file loaded")
        webView.navigationDelegate = waiter
        webView.loadFileURL(file, allowingReadAccessTo: folder)
        waitForExpectations(timeout: 120)
    }

    func testAFilePageWhoseQueryHoldsRawBracesGetsItsAnswer() throws {
        let catcher = CYLFrameCatcher()
        let webView = makeView(catcher)
        // [EN] WebKit keeps `{ [ |` raw in `location.href`; `absoluteString` of the frame address would encode them. [CN] WebKit 在 `location.href` 中保留 `{ [ |` 原样，frame 地址的 `absoluteString` 会编码它们。
        try loadFile("<html><body><script>history.replaceState(null, '', '?p={\"id\":1}&ids[]=1&a=1|2'); window.webkit.messageHandlers.catch.postMessage(1)</script></body></html>", in: webView)
        let frame = try waitForFrame(catcher)
        XCTAssertEqual(evaluate("location.search", in: webView) as? String, "?p={%22id%22:1}&ids[]=1&a=1|2", "the raw characters are in the address the page sees")
        XCTAssertEqual(run(in: webView, frame: frame) as? Int, 1)
    }

    func testAnAnswerIsDeliveredAfterThePageChangedItsQueryWhileTheRequestRan() throws {
        let catcher = CYLFrameCatcher()
        let webView = makeView(catcher)
        try loadFile("<html><body><script>window.webkit.messageHandlers.catch.postMessage(1)</script></body></html>", in: webView)
        let frame = try waitForFrame(catcher)
        XCTAssertEqual(run(in: webView, frame: frame) as? Int, 1)
        _ = evaluate("history.replaceState(null, '', '?moved=1&x=a|b'); 1", in: webView)
        XCTAssertEqual(run(in: webView, frame: frame) as? Int, 1, "same document, new query")
    }

    func testAPlainDataIframeGetsItsAnswer() throws {
        let catcher = CYLFrameCatcher()
        let webView = makeView(catcher)
        // [EN] The raw HTML in the address, not base64: the frame's address is the one WebKit encodes (spaces, quotes, angle brackets). [CN] 地址中是原始 HTML，不是 base64：frame 的地址是 WebKit 编码过的（空格、引号、尖括号）。
        loadHTML("<html><body><iframe src=\"data:text/html,<html><body><script>window.webkit.messageHandlers.catch.postMessage(1)</script><b>x y</b></body></html>\"></iframe></body></html>", baseURL: "http://cyl-null.test/", in: webView, waiter: waiter)
        let frame = try waitForFrame(catcher)
        XCTAssertEqual(run(in: webView, frame: frame) as? Int, 1)
    }

    func testASandboxedHTTPIframeWithAPipeInItsQueryGetsItsAnswer() throws {
        let catcher = CYLFrameCatcher()
        let webView = makeView(catcher)
        loadHTML("<html><body><iframe sandbox='allow-scripts' src='http://127.0.0.1:\(server.port)/catchframe?a=1|2'></iframe></body></html>", baseURL: "http://cyl-null.test/", in: webView, waiter: waiter)
        let frame = try waitForFrame(catcher)
        XCTAssertEqual(run(in: webView, frame: frame) as? Int, 1)
    }

    func testAJavaScriptIframeGetsItsAnswer() throws {
        let catcher = CYLFrameCatcher()
        let webView = makeView(catcher)
        try loadFile("<html><body><iframe src=\"javascript:'<script>window.webkit.messageHandlers.catch.postMessage(1)</script>'\"></iframe></body></html>", in: webView)
        let frame = try waitForFrame(catcher)
        XCTAssertEqual(run(in: webView, frame: frame) as? Int, 1, "an empty address (not nil) is an about: document")
    }

    // [EN] The condition itself: nothing in it calls a method of the page's objects, and the host is written as `location.host` shows it. [CN] 条件本身：不调用页面对象的任何方法，host 写成 `location.host` 显示的样子。
    func testTheConditionUsesNoMethodCallAndTheHostAsTheBrowserWritesIt() {
        let ipv6 = CYLJSBridgeJSExecutor.nullOriginCondition(for: URL(string: "http://[::1]:8080/a?b=1|2#f"))
        XCTAssertEqual(ipv6, "(location.protocol === 'http:' && location.host === '[::1]:8080')")
        XCTAssertEqual(CYLJSBridgeJSExecutor.nullOriginCondition(for: URL(string: "https://Example.COM:443/p")), "(location.protocol === 'https:' && location.host === 'example.com')")
        XCTAssertEqual(CYLJSBridgeJSExecutor.nullOriginCondition(for: URL(string: "data:text/html,x")), "(location.protocol === 'data:' && location.host === '')")
        XCTAssertFalse(CYLJSBridgeJSExecutor.nullOriginCondition(for: URL(string: "http://a.test/x#y")).contains("("+"location.href"), "no whole-address comparison")
        XCTAssertFalse(CYLJSBridgeJSExecutor.nullOriginCondition(for: URL(string: "http://a.test/x")).contains("split"))
        XCTAssertFalse(CYLJSBridgeJSExecutor.nullOriginCondition(for: URL(string: "about:srcdoc")).contains("data:"), "srcdoc never becomes a data: document")
        // [EN] Named limit: an `about:blank` frame that a `data:` page wrote into (`document.open()`) gets no answer: its condition has `about:` and `file:` only. [CN] 已知限制：被 `data:` 页面写入内容（`document.open()`）的 `about:blank` frame 得不到应答：它的条件只有 `about:` 与 `file:`。
        XCTAssertFalse(CYLJSBridgeJSExecutor.nullOriginCondition(for: URL(string: "about:blank")).contains("data:"))
        XCTAssertTrue(CYLJSBridgeJSExecutor.nullOriginCondition(for: URL(string: "about:blank")).contains("file:"))
        // [EN] A custom scheme keeps the case of its host (`location.host` of `myapp://Host/inner`); the schemes WebKit knows are lowercased. [CN] 自定义 scheme 保持 host 的大小写；WebKit 已知的 scheme 转为小写。
        XCTAssertEqual(CYLJSBridgeJSExecutor.nullOriginCondition(for: URL(string: "myapp://Host/inner")), "(location.protocol === 'myapp:' && location.host === 'Host')")
        XCTAssertTrue(CYLJSBridgeJSExecutor.nullOriginCondition(for: URL(string: "")).contains("about:"), "an empty URL (a javascript: frame) takes the about: branch")
    }
}
