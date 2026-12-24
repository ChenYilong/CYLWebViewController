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
        super.tearDown()
    }

    func testEveryCaseOfTheSharedTableGivesTheSameAnswerAsTheOtherPlatforms() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let table = root.appendingPathComponent("CrossPlatform/bridge-js/test/cyl_ajax_page_rules_cases.json")
        let cases = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: table)) as? [[String: Any]])
        XCTAssertEqual(cases.count, 23, "the table has 23 cases")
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
            config.applyPageRules(forPageURL: address == "null" ? nil : URL(string: address))
            let expected = item["hooked"] as? Bool ?? false
            if config.isAjaxHookActive != expected {
                wrong.append("\(name): rules \(item["included"] ?? []) / \(item["excluded"] ?? []) on \(address): the table says hooked=\(expected), iOS says \(config.isAjaxHookActive)")
            }
        }
        XCTAssertEqual(wrong, [], "cases that differ from the shared table")
        withExtendedLifetime(engine) {}
    }
}
