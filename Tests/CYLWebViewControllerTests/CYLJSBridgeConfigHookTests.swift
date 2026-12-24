import XCTest
import WebKit
@testable import CYLWebViewController

// [EN] The cookie hook switches of the app and the page rules: tested on the objects, no page is loaded.
// [CN] App 的 cookie hook 开关与页面规则：直接在对象上测试，不加载页面。
final class CYLJSBridgeConfigHookTests: XCTestCase {
    private var webView: WKWebView?
    private var engine: CYLJSBridgeEngine?

    override func setUp() {
        super.setUp()
        let view = WKWebView(frame: .zero)
        webView = view
        engine = CYLJSBridgeEngine.bridge(for: view)
    }

    override func tearDown() {
        CYLJSBridgeConfig.cookieHookExcludedPageRules = []
        engine = nil
        webView = nil
        super.tearDown()
    }

    /// [EN] The last script the config left for `name` (the hook state the next page starts with). [CN] config 为 `name` 留下的最后一个脚本（下一个页面起始的 hook 状态）。
    private func lastScript(containing name: String) -> String? {
        return webView?.configuration.userContentController.userScripts.map(\.source).last { $0.contains("\(name)(") }
    }

    // [EN] FIX: [140] The app turns a cookie hook switch on while the shown page is on `cookieHookExcludedPageRules`: the hook stays off
    //      there, and comes on when the next page is not excluded.
    // [CN] FIX: [140] 当前页面在 `cookieHookExcludedPageRules` 中时，App 打开 cookie hook 开关：该页面保持关闭，下一个不被排除的页面再打开。
    func testAnAppSwitchDoesNotTurnTheCookieHooksOnForAnExcludedPage() {
        guard let config = engine?.config else { return XCTFail("no config") }
        CYLJSBridgeConfig.cookieHookExcludedPageRules = ["https://excluded.test"]
        config.applyPageRules(forPageURL: URL(string: "https://excluded.test/page"))
        XCTAssertEqual(lastScript(containing: "enableCookieSetHook"), "window.CYLJSBridgeConfig.enableCookieSetHook(0)")

        config.enableCookieSetHook = false
        config.enableCookieGetHook = false
        config.enableCookieSetHook = true
        // [EN] Before the get setter runs (it writes both scripts): the set setter alone must keep the hook off. [CN] 在 get setter 之前检查（它会写两个脚本）：单独的 set setter 必须保持 hook 关闭。
        XCTAssertEqual(lastScript(containing: "enableCookieSetHook"), "window.CYLJSBridgeConfig.enableCookieSetHook(0)", "the set setter alone keeps the hook off")
        config.enableCookieGetHook = true
        XCTAssertEqual(lastScript(containing: "enableCookieSetHook"), "window.CYLJSBridgeConfig.enableCookieSetHook(0)", "the set hook stays off on the excluded page")
        XCTAssertEqual(lastScript(containing: "enableCookieGetHook"), "window.CYLJSBridgeConfig.enableCookieGetHook(0)", "the get hook stays off on the excluded page")
        XCTAssertTrue(config.enableCookieSetHook && config.enableCookieGetHook, "the app's own values are kept")

        config.applyPageRules(forPageURL: URL(string: "https://other.test/page"))
        XCTAssertEqual(lastScript(containing: "enableCookieSetHook"), "window.CYLJSBridgeConfig.enableCookieSetHook(1)")
        XCTAssertEqual(lastScript(containing: "enableCookieGetHook"), "window.CYLJSBridgeConfig.enableCookieGetHook(1)")

        // [EN] On a page that is not excluded the switches work as before. [CN] 不被排除的页面上开关与之前一致。
        config.enableCookieSetHook = false
        XCTAssertEqual(lastScript(containing: "enableCookieSetHook"), "window.CYLJSBridgeConfig.enableCookieSetHook(0)")
        config.enableCookieSetHook = true
        XCTAssertEqual(lastScript(containing: "enableCookieSetHook"), "window.CYLJSBridgeConfig.enableCookieSetHook(1)")
    }
}
