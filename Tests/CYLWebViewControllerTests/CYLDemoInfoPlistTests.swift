import XCTest

/// [EN] The demo's ATS keys. `NSAllowsLocalNetworking` next to `NSAllowsArbitraryLoads` makes ATS refuse plain http to hosts that are
///      not local (-1022), so every host the demo maps through the HTTPDNS proxy failed to open (found on a simulator, 2026-12-23).
///      No web view is needed: the rule is in the plist. [CN] 演示应用的 ATS 键。`NSAllowsLocalNetworking` 与
///      `NSAllowsArbitraryLoads` 同时存在会让 ATS 拒绝对非本地主机的明文 http（-1022），演示应用经 HTTPDNS 代理映射的域名全部打不开
///      （2026-12-23 在模拟器上发现）。不需要 web view：规则在 plist 里。
final class CYLDemoInfoPlistTests: XCTestCase {
    private func demoPlist() throws -> [String: Any] {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("CYLWebViewControllerDemo/Info.plist")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: url.path), "the demo's Info.plist is not next to the package")
        let data = try Data(contentsOf: url)
        return try XCTUnwrap(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    func testTheDemoDoesNotCombineArbitraryLoadsWithLocalNetworking() throws {
        let ats = try XCTUnwrap(demoPlist()["NSAppTransportSecurity"] as? [String: Any])
        let arbitrary = ats["NSAllowsArbitraryLoads"] as? Bool ?? false
        let local = ats["NSAllowsLocalNetworking"] != nil
        XCTAssertFalse(arbitrary && local, "with both keys ATS refuses http to a mapped, non-local host (-1022)")
    }

    func testTheDemoUsesTheSceneLifecycle() throws {
        let manifest = try XCTUnwrap(demoPlist()["UIApplicationSceneManifest"] as? [String: Any], "iOS 27 does not start an app without it")
        let configurations = try XCTUnwrap(manifest["UISceneConfigurations"] as? [String: Any])
        let roles = try XCTUnwrap(configurations["UIWindowSceneSessionRoleApplication"] as? [[String: Any]])
        XCTAssertEqual(roles.first?["UISceneDelegateClassName"] as? String, "$(PRODUCT_MODULE_NAME).SceneDelegate")
    }
}
