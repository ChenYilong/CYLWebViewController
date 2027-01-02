import WebKit
import XCTest
@testable import CYLWebViewController

@MainActor
final class CYLWebViewPreloaderEmbedTests: XCTestCase {
    private let url = URL(string: "about:blank#cyl-preloader-embed")!

    override func tearDown() {
        CYLWebViewPreloader.shared.discardPrerenderedPages()
        CYLWebViewPool.sharedInstance().clearAllReusableWebViews()
        super.tearDown()
    }

    private func prerender() -> Bool {
        CYLWebViewPreloader.shared.prerender(URLRequest(url: url), webViewClass: CYLWebView.self, configure: nil)
    }

    private func pump(_ done: () -> Bool) {
        let deadline = Date(timeIntervalSinceNow: 10)
        while !done() && deadline.timeIntervalSinceNow > 0 { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05)) }
    }

    func testPrerenderAnswersWhetherItStartedAndDiscardDropsThePage() {
        XCTAssertTrue(prerender())
        XCTAssertFalse(prerender(), "one page per URL")
        CYLWebViewPreloader.shared.discardPrerenderedPages()
        XCTAssertNil(CYLWebViewPreloader.shared.takePrerenderedWebView(for: url, holder: self))
        XCTAssertTrue(prerender(), "the URL is free again")
    }

    func testATakenWebViewKeepsItsDelegateAndIsNotHeldByTheExpiryTimer() {
        weak var released: WKWebView?
        autoreleasepool {
            XCTAssertTrue(prerender())
            let webView = CYLWebViewPreloader.shared.takePrerenderedWebView(for: url, holder: self)
            XCTAssertTrue(webView?.navigationDelegate === webView, "CYLWebView stays its own delegate")
            released = webView
            webView.map { CYLWebViewPool.sharedInstance().removeReusableWebView($0) }
        }
        pump { released == nil }
        XCTAssertNil(released, "released long before prerenderLifetime (60 s)")
    }

    func testShowLoadedPageReplacesThePageAndReportsIt() {
        let browser = CYLWebBrowserViewController()
        browser.showsTabBar = false
        var events: [CYLWebPageEventKind] = []
        browser.loadViewIfNeeded()
        let first = browser.currentWebView
        browser.pageEventHandler = { events.append($0.kind) }
        let webView = CYLWebView(frame: .zero, configuration: WKWebViewConfiguration())
        webView.loadHTMLString("<p>ready</p>", baseURL: URL(string: "https://example.invalid/"))
        pump { !webView.isLoading }
        browser.showLoadedPage(webView)
        XCTAssertTrue(browser.currentWebView === webView)
        XCTAssertFalse(browser.webViews.contains { $0 === first })
        XCTAssertTrue(events.contains(.addressChanged))
        XCTAssertEqual(events.filter { $0 == .started || $0 == .finished }, [.started, .finished])
    }
}
