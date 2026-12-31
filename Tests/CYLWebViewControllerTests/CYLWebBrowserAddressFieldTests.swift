import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] The address field of `CYLWebBrowserViewController` keeps what the user types while pages load and fail, and shows the page's address again when editing ends without a submit.
///      Also: the action policy of a `CYLWebView` subclass that overrides the plain method is still called (WebKit calls the variant with preferences).
/// [CN] `CYLWebBrowserViewController` 的地址栏在页面加载与失败期间保留用户正在输入的内容，编辑结束而没有提交时重新显示页面的地址。
///      另外：重写了普通变体的 `CYLWebView` 子类的导航策略方法仍会被调用（WebKit 调用带 preferences 的变体）。
final class CYLWebBrowserAddressFieldTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var browser = CYLWebBrowserViewController()
    private var window: UIWindow?
    private lazy var web = CYLWebView(frame: .zero)

    override func setUpWithError() throws {
        try super.setUpWithError()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        browser = CYLWebBrowserViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = UINavigationController(rootViewController: browser)
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        self.window = window
        browser.loadViewIfNeeded()
        web = try XCTUnwrap(browser.currentWebView)
    }

    override func tearDown() {
        window?.isHidden = true
        window = nil
        server.releaseGate(4)
        server.stop()
        super.tearDown()
    }

    private func url(_ path: String) -> URL { cylTestURL("http://127.0.0.1:\(server.port)\(path)") }

    private func waitFor(_ timeout: TimeInterval = 40, _ condition: @escaping () -> Bool) {
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)], timeout: timeout)
    }

    private func beginTyping(_ text: String) {
        let field = browser.addressBar.textField
        XCTAssertTrue(field.becomeFirstResponder(), "the field is being edited")
        field.text = text
    }

    // [EN] A page loads to its end while the user types: the typed text stays; when editing ends without a submit, the page's address is back.
    // [CN] 用户输入期间页面加载完成：输入的文字保留；编辑结束而没有提交时，页面的地址回来。
    func testWhatTheUserTypesStaysWhileAPageLoadsAndTheAddressIsBackAfterEditing() {
        server.flakyStatus = 200
        _ = web.load(URLRequest(url: url("/flakyimg")))
        waitFor { self.web.url?.path == "/flakyimg" }
        beginTyping("typed text")
        server.releaseGate(4)
        waitFor { !self.web.isLoading }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertEqual(browser.addressBar.textField.text, "typed text", "the text stays while the page finished loading")
        browser.addressBar.textField.resignFirstResponder()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        XCTAssertEqual(browser.addressBar.text, web.url?.absoluteString, "after editing the field shows the page's address again")
    }

    // [EN] A failure that appears while the user types does not replace the text either.
    // [CN] 用户输入期间出现的失败同样不会替换文字。
    func testAFailureWhileTypingKeepsTheTypedText() {
        _ = web.load(URLRequest(url: url("/page")))
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading }
        beginTyping("typed text")
        browser.navigationFailed(of: web, error: NSError(domain: NSURLErrorDomain, code: NSURLErrorCannotConnectToHost, userInfo: [NSURLErrorFailingURLErrorKey: url("/failing")]))
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))
        XCTAssertTrue(browser.pageLoadState.showsFailure)
        XCTAssertEqual(browser.addressBar.textField.text, "typed text")
        browser.addressBar.textField.resignFirstResponder()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        XCTAssertEqual(browser.addressBar.text, url("/failing").absoluteString, "after editing the field names the address that failed")
    }

    // MARK: - A subclass that overrides the plain action policy / 重写了普通导航策略的子类

    private final class OverridingWebView: CYLWebView {
        var calls = 0
        var answer: WKNavigationActionPolicy = .allow
        override func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            calls += 1
            let answer = self.answer
            super.webView(webView, decidePolicyFor: navigationAction) { _ in decisionHandler(answer) }
        }
    }

    func testASubclassThatOverridesThePlainPolicyGetsOneCallAndItsCancelIsRespected() {
        let sub = OverridingWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: cylTestConfiguration())
        window?.rootViewController?.view.addSubview(sub)
        _ = sub.load(URLRequest(url: url("/page")))
        waitFor { sub.url?.path == "/page" && !sub.isLoading }
        XCTAssertEqual(sub.calls, 1, "the overriding method is called once")
        sub.answer = .cancel
        _ = sub.load(URLRequest(url: url("/other")))
        waitFor { sub.calls == 2 }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertEqual(sub.calls, 2)
        XCTAssertEqual(sub.url?.path, "/page", "its .cancel was respected")
    }
}
