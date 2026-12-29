import XCTest
@testable import CYLWebViewController

/// [EN] The page rules of the Ajax hook (`ajaxHookIncludedPageRules`, `ajaxHookExcludedPageRules`) run against the case table that every platform runs
///      (`CrossPlatform/bridge-js/test/cyl_ajax_page_rules_cases.json`): the same included and excluded rules and address give the same answer on iOS, Android and the others.
/// [CN] Ajax hook 的页面规则（`ajaxHookIncludedPageRules`、`ajaxHookExcludedPageRules`）对照各平台共用的用例表运行
///      （`CrossPlatform/bridge-js/test/cyl_ajax_page_rules_cases.json`）：相同的包含与排除规则及地址，在 iOS、Android 及其他平台上得到相同结果。
final class CYLJSBridgePageRulesTableTests: XCTestCase {
    override func tearDown() {
        CYLJSBridgeConfig.ajaxHookIncludedPageRules = ["*"]
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = []
        CYLJSBridgeConfig.cookieHookExcludedPageRules = []
        super.tearDown()
    }

    func testEveryCaseOfTheSharedTableGivesTheSameAnswerAsTheOtherPlatforms() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let table = root.appendingPathComponent("CrossPlatform/bridge-js/test/cyl_ajax_page_rules_cases.json")
        let cases = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: table)) as? [[String: Any]])
        XCTAssertEqual(cases.count, 25, "the table has 25 cases")
        let view = makeWebView()
        let engine = CYLJSBridgeEngine.bridge(for: view)
        let config = engine.config
        config.enableAjaxHook = true
        var wrong: [String] = []
        for item in cases {
            let name = item["name"] as? String ?? "?"
            CYLJSBridgeConfig.ajaxHookIncludedPageRules = item["included"] as? [String] ?? []
            CYLJSBridgeConfig.ajaxHookExcludedPageRules = item["excluded"] as? [String] ?? []
            let address = item["address"] as? String ?? ""
            // [EN] The table writes an opaque origin as "null": no address. [CN] 用例表把不透明的源写成 "null"：没有地址。
            // [EN] The switches follow the committed address (`pageCommitted`); `applyPageRules` alone only prepares the next document. [CN] 开关跟随已提交的地址（`pageCommitted`）；单独的 `applyPageRules` 只为下一个文档做准备。
            config.pageCommitted(forPageURL: address == "null" ? nil : URL(string: address))
            let expected = item["hooked"] as? Bool ?? false
            if config.isAjaxHookActive != expected {
                wrong.append("\(name): rules \(item["included"] ?? []) / \(item["excluded"] ?? []) on \(address): the table says hooked=\(expected), iOS says \(config.isAjaxHookActive)")
            }
        }
        XCTAssertEqual(wrong, [], "cases that differ from the shared table")
        withExtendedLifetime(engine) {}
    }
    // [EN] A `blob:` address is judged by the address inside it. The shared table has two such cases; this test checks more of them.
    // [CN] `blob:` 地址按其中的地址判断。共用的用例表有两个此类用例；本测试检查得更多。
    func testABlobAddressIsJudgedByTheAddressInsideIt() {
        let engine = CYLJSBridgeEngine.bridge(for: makeWebView())
        let config = engine.config
        config.enableAjaxHook = true
        let blob = URL(string: "blob:https://a.example/6a3c1f0e-1b52-4d7c-9c77-0a3a3f4c6d11")
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = ["https://a.example"]
        config.pageCommitted(forPageURL: blob)
        XCTAssertFalse(config.isAjaxHookActive, "excluded: the blob page belongs to https://a.example")
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = ["https://b.example"]
        config.pageCommitted(forPageURL: blob)
        XCTAssertTrue(config.isAjaxHookActive, "another site is excluded, not this one")
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = []
        CYLJSBridgeConfig.ajaxHookIncludedPageRules = ["https://a.example"]
        config.pageCommitted(forPageURL: blob)
        XCTAssertTrue(config.isAjaxHookActive, "included: the blob page belongs to https://a.example")
        CYLJSBridgeConfig.ajaxHookIncludedPageRules = ["https://b.example"]
        config.pageCommitted(forPageURL: blob)
        XCTAssertFalse(config.isAjaxHookActive, "not included")
        withExtendedLifetime(engine) {}
    }

    // [EN] The cookie rules (`cookieHookExcludedPageRules`) use the same matching: a `file://` rule for a file page, an IPv6 host with its brackets and port.
    // [CN] cookie 规则（`cookieHookExcludedPageRules`）使用相同的匹配：`file://` 规则匹配文件页面，IPv6 主机带方括号与端口。
    func testTheCookieRulesMatchAFilePageAndAnIPv6Host() {
        let engine = CYLJSBridgeEngine.bridge(for: makeWebView())
        let config = engine.config
        config.enableCookieSetHook = true
        CYLJSBridgeConfig.cookieHookExcludedPageRules = ["file://"]
        config.pageCommitted(forPageURL: URL(string: "file:///a.html"))
        XCTAssertFalse(config.isCookieHookActiveForThePage, "a file page is excluded by the rule file://")
        config.pageCommitted(forPageURL: URL(string: "https://a.example/"))
        XCTAssertTrue(config.isCookieHookActiveForThePage, "another page is not")
        CYLJSBridgeConfig.cookieHookExcludedPageRules = ["http://[::1]:8080"]
        config.pageCommitted(forPageURL: URL(string: "http://[::1]:8080/x"))
        XCTAssertFalse(config.isCookieHookActiveForThePage, "an IPv6 host is written with its brackets in the rule")
        config.pageCommitted(forPageURL: URL(string: "http://[::1]:9090/x"))
        XCTAssertTrue(config.isCookieHookActiveForThePage, "another port is not excluded")
        withExtendedLifetime(engine) {}
    }
}
