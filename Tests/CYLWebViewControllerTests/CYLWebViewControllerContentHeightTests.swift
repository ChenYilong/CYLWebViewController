import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] Receives the height a page reports through the bridge. [CN] 接收页面通过 bridge 上报的高度。
@objc(CYLTestPageHeightModule)
private final class CYLTestPageHeightModule: NSObject, CYLJSBridgeModule {
    static var heights: [Double] = []

    static func moduleName() -> String { "page" }

    @objc(height:params:responseCallback:)
    func height(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        if let height = (params?["height"] as? NSNumber)?.doubleValue {
            CYLTestPageHeightModule.heights.append(height)
        }
    }
}

/// [EN] The outer navigation delegate of a `CYLWebView`: records what every navigation action says about its frames.
/// [CN] `CYLWebView` 的外部 navigation delegate：记录每个导航动作的 frame 信息。
private final class CYLFrameRecorder: NSObject, WKNavigationDelegate {
    var expectation: XCTestExpectation?
    // [EN] path -> "target is main frame:source is main frame". [CN] 路径 -> "目标是否主 frame:来源是否主 frame"。
    var actions: [String: String] = [:]

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        let target = navigationAction.targetFrame.map { "\($0.isMainFrame)" } ?? "none"
        actions[navigationAction.request.url?.path ?? ""] = "\(target):\(navigationAction.sourceFrame.isMainFrame)"
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        expectation?.fulfill()
        expectation = nil
    }
}

/// [EN] The content height of a page (the note "height by key-value observing or by script"): observing
///      `scrollView.contentSize`, reading the height by script, reporting it through the bridge, recognising an iframe
///      navigation, and the height after going back.
/// [CN] 页面内容高度（笔记“高度判断 KVO 法与 JS 脚本法对比”）：观察 `scrollView.contentSize`、用脚本读取高度、
///      通过 bridge 上报高度、识别 iframe 导航，以及返回上一页之后的高度。
final class CYLWebViewControllerContentHeightTests: XCTestCase {
    private let waiter = CYLNavigationWaiter()
    private var server = CYLLocalHTTPServer()
    private var window: UIWindow?

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
    }

    override func tearDown() {
        window?.isHidden = true
        window = nil
        server.stop()
        super.tearDown()
    }

    private func url(_ path: String) -> URL {
        URL(string: "http://127.0.0.1:\(server.port)\(path)") ?? URL(fileURLWithPath: "/")
    }

    /// [EN] A web view in a window: the scroll view only gets its content size when the page is laid out for display.
    /// [CN] 放在 window 中的 WebView：只有页面为显示而布局后，scroll view 才有内容尺寸。
    private func makeShownWebView() -> CYLWebView {
        let webView = makeWebView()
        webView.navigationDelegate = waiter
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        self.window = window
        return webView
    }

    private func wait(upTo seconds: TimeInterval, until condition: () -> Bool) {
        let deadline = Date(timeIntervalSinceNow: seconds)
        while deadline.timeIntervalSinceNow > 0, !condition() {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
    }

    private func scriptHeight(_ webView: WKWebView) -> CGFloat {
        CGFloat((evaluate("document.documentElement.scrollHeight", in: webView) as? NSNumber)?.doubleValue ?? 0)
    }

    // MARK: - Observed height against a height read once by script

    /// [EN] A height read by script when the page finished is stale after the page grows; the observed content size
    ///      follows, and agrees with the script when the script is asked again.
    /// [CN] 页面加载完成时用脚本读取的高度，在页面变高后就过期了；观察到的内容尺寸会跟随变化，并且与再次执行脚本得到的值一致。
    func testHeightReadOnceGoesStaleAndTheObservedHeightFollows() {
        let webView = makeShownWebView()
        loadPage(url("/tall"), in: webView, waiter: waiter)
        wait(upTo: 20) { webView.scrollView.contentSize.height >= 3000 }
        let readOnce = scriptHeight(webView)
        XCTAssertEqual(readOnce, 3000, accuracy: 1)
        XCTAssertEqual(webView.scrollView.contentSize.height, 3000, accuracy: 1)

        var observed: [CGFloat] = []
        let observation = webView.scrollView.observe(\.contentSize, options: [.new]) { _, change in
            if let height = change.newValue?.height { observed.append(height) }
        }
        evaluate("var d = document.createElement('div'); d.style.height = '2000px'; document.body.appendChild(d); 1", in: webView)
        wait(upTo: 20) { (observed.last ?? 0) >= 5000 }
        observation.invalidate()
        XCTAssertEqual(observed.last ?? 0, 5000, accuracy: 1, "the observer was told about the new height")
        XCTAssertEqual(scriptHeight(webView), 5000, accuracy: 1, "the script agrees when it is asked again")
        XCTAssertLessThan(readOnce, observed.last ?? 0, "the value read once is stale")
    }

    // MARK: - A page with an iframe

    /// [EN] `didFinish` comes for a page with an iframe, and the height of the iframe's own document is not part of
    ///      the page's height: neither the script nor the observer sees the iframe's content grow.
    /// [CN] 含 iframe 的页面会收到 `didFinish`；iframe 自身文档的高度不计入页面高度：iframe 内容变高时，脚本与观察者都看不到。
    func testAPageWithAnIframeFinishesAndTheIframeContentIsNotInThePageHeight() {
        let webView = makeShownWebView()
        let html = "<html><head><meta name='viewport' content='width=device-width'></head><body style='margin:0'>"
            + "<iframe id='f' src='/page' style='display:block;border:0;width:300px;height:200px'></iframe></body></html>"
        // [EN] `loadHTML` returns when `didFinish` was called. [CN] `loadHTML` 在 `didFinish` 被调用后返回。
        loadHTML(html, baseURL: url("/").absoluteString, in: webView, waiter: waiter)
        wait(upTo: 20) { webView.scrollView.contentSize.height >= 200 }
        let before = webView.scrollView.contentSize.height
        evaluate("""
        var doc = document.getElementById('f').contentDocument;
        var d = doc.createElement('div'); d.style.height = '4000px'; doc.body.appendChild(d); 1
        """, in: webView)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertEqual(webView.scrollView.contentSize.height, before, accuracy: 1)
        XCTAssertEqual(scriptHeight(webView), before, accuracy: 1)
        let inner = (evaluate("document.getElementById('f').contentDocument.documentElement.scrollHeight", in: webView) as? NSNumber)?.doubleValue ?? 0
        XCTAssertGreaterThanOrEqual(inner, 4000, "the iframe's own document did grow")
    }

    /// [EN] The check of the note: a navigation inside an iframe has a target frame that is not the main frame and a
    ///      source frame that is. `CYLWebView` hands the action to the outer delegate unchanged.
    /// [CN] 笔记中的判断：iframe 内的导航，其目标 frame 不是主 frame，来源 frame 是主 frame。`CYLWebView` 把该动作原样交给外部 delegate。
    func testAnIframeNavigationIsRecognised() {
        let webView = makeShownWebView()
        let recorder = CYLFrameRecorder()
        webView.navigationDelegate = recorder
        recorder.expectation = expectation(description: "page")
        webView.load(URLRequest(url: url("/page")))
        waitForExpectations(timeout: 60)
        evaluate("var f = document.createElement('iframe'); f.src = '/landing'; document.body.appendChild(f); 1", in: webView)
        wait(upTo: 20) { recorder.actions["/landing"] != nil }
        // [EN] The page the app loaded itself: the target is the main frame. Its source frame is the main frame on iOS 26.5 and not on iOS 17.5 (measured: "true:false"; no other version measured), so it is asserted from iOS 18 on. The iframe's source frame is the page, on both.
        // [CN] App 自己加载的页面：目标是主 frame。其来源 frame 在 iOS 26.5 上是主 frame，在 iOS 17.5 上不是（实测 "true:false"；未测其他版本），因此从 iOS 18 起断言。iframe 的来源 frame 是页面，两个版本都一样。
        if #available(iOS 18, *) {
            XCTAssertEqual(recorder.actions["/page"], "true:true", "the page itself: the main frame")
        } else {
            XCTAssertEqual(recorder.actions["/page"]?.hasPrefix("true:"), true, "the page itself: the target is the main frame (\(recorder.actions["/page"] ?? "nil"))")
        }
        XCTAssertEqual(recorder.actions["/landing"], "false:true", "the iframe: target not the main frame, source the main frame")
    }

    // MARK: - After going back

    /// [EN] The note moves the content offset by one point after going back so the height is right again. On the
    ///      systems this package supports the content size is right without it.
    /// [CN] 笔记在返回上一页后把内容偏移移动 1 pt，以便高度恢复正确。在本库支持的系统上，不这样做内容尺寸也是正确的。
    func testContentSizeIsRightAfterGoingBackWithoutMovingTheOffset() {
        let webView = makeShownWebView()
        loadPage(url("/tall"), in: webView, waiter: waiter)
        wait(upTo: 20) { webView.scrollView.contentSize.height >= 3000 }
        loadPage(url("/page"), in: webView, waiter: waiter)
        wait(upTo: 20) { webView.scrollView.contentSize.height < 3000 }
        XCTAssertLessThan(webView.scrollView.contentSize.height, 3000)
        XCTAssertTrue(webView.canGoBack)
        webView.goBack()
        wait(upTo: 20) { webView.scrollView.contentSize.height >= 3000 }
        XCTAssertEqual(webView.scrollView.contentSize.height, 3000, accuracy: 1)
        XCTAssertEqual(webView.url?.path, "/tall")
    }

    // MARK: - The same recipe on every platform: the page reports its height through the bridge

    /// [EN] A `ResizeObserver` in the page calls a module with the new height; no polling, and no native observer.
    /// [CN] 页面中的 `ResizeObserver` 把新高度交给一个模块；不需要轮询，也不需要原生观察者。
    func testThePageReportsItsHeightThroughTheBridge() {
        CYLTestPageHeightModule.heights = []
        let webView = makeShownWebView()
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.moduleRegister.registerModuleClass(CYLTestPageHeightModule.self)
        loadPage(url("/tall"), in: webView, waiter: waiter)
        evaluate("""
        new ResizeObserver(function () {
          window.CYLJSBridge.call('page', 'height', { height: document.documentElement.scrollHeight });
        }).observe(document.documentElement); 1
        """, in: webView)
        wait(upTo: 20) { (CYLTestPageHeightModule.heights.last ?? 0) >= 3000 }
        XCTAssertEqual(CYLTestPageHeightModule.heights.last ?? 0, 3000, accuracy: 1)
        evaluate("var d = document.createElement('div'); d.style.height = '2000px'; document.body.appendChild(d); 1", in: webView)
        wait(upTo: 20) { (CYLTestPageHeightModule.heights.last ?? 0) >= 5000 }
        XCTAssertEqual(CYLTestPageHeightModule.heights.last ?? 0, 5000, accuracy: 1)
    }
}
