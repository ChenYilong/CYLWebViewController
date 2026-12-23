import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] `cookie.setCookie` follows the browser's domain rule: a page sets cookies for its own host or a parent domain, never for another site.
/// [CN] `cookie.setCookie` 遵循浏览器的 domain 规则：页面只能为自己的主机或父域设置 cookie，不能为其他站点设置。
final class CYLJSBridgeModuleCookieDomainTests: XCTestCase {
    private let waiter = CYLNavigationWaiter()

    override func tearDown() {
        HTTPCookieStorage.shared.cookies?.filter { $0.name.hasPrefix("cylDom") }.forEach { HTTPCookieStorage.shared.deleteCookie($0) }
        super.tearDown()
    }

    private func setCookie(_ cookie: String, fromPage base: String) {
        let webView = makeWebView()
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        defer { withExtendedLifetime(engine) {} }
        loadHTML("<html><body>d</body></html>", baseURL: base, in: webView, waiter: waiter)
        _ = evaluate("String(window.CYLJSBridge.syncCall('cookie', 'setCookie', { cookie: '\(cookie)' }))", in: webView)
        // [EN] The module stores the cookie on the main queue. [CN] 模块在主队列保存 cookie。
        let settled = expectation(description: "main queue")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { settled.fulfill() }
        wait(for: [settled], timeout: 10)
    }

    private func stored(_ name: String) -> [HTTPCookie] {
        (HTTPCookieStorage.shared.cookies ?? []).filter { $0.name == name }
    }

    func testAPageCannotSetACookieForAnotherSite() {
        setCookie("cylDomForeign=attacker; domain=bank.example; path=/", fromPage: "https://a.example/")
        XCTAssertTrue(stored("cylDomForeign").isEmpty, "a cookie for another site is dropped: \(stored("cylDomForeign"))")
    }

    func testAPageSetsCookiesForItsOwnHostAndItsParentDomain() {
        setCookie("cylDomOwn=1; domain=a.example; path=/", fromPage: "https://a.example/")
        XCTAssertEqual(stored("cylDomOwn").count, 1, "own host: \(stored("cylDomOwn"))")
        setCookie("cylDomParent=1; domain=.a.example; path=/", fromPage: "https://www.a.example/")
        XCTAssertEqual(stored("cylDomParent").count, 1, "parent domain (leading dot): \(stored("cylDomParent"))")
        setCookie("cylDomChild=1; domain=www.a.example; path=/", fromPage: "https://a.example/")
        XCTAssertTrue(stored("cylDomChild").isEmpty, "a child domain is not the page's: \(stored("cylDomChild"))")
    }
}
