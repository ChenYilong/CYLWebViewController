//
//  CYLJSBridgeOriginRulesTests.swift
//  CYLWebViewControllerTests
//

import XCTest
@testable import CYLWebViewController

final class CYLJSBridgeOriginRulesTests: XCTestCase {

    func testWildcardAllowsEverything() {
        XCTAssertTrue(CYLJSBridgeOriginRules.matches(["*"], scheme: "https", host: "evil.test", port: 0))
    }

    func testExactOriginMatchesHostAndDefaultPort() {
        let rules = ["https://example.com"]
        XCTAssertTrue(CYLJSBridgeOriginRules.matches(rules, scheme: "https", host: "example.com", port: 0))
        XCTAssertTrue(CYLJSBridgeOriginRules.matches(rules, scheme: "https", host: "EXAMPLE.com", port: 443))
        XCTAssertFalse(CYLJSBridgeOriginRules.matches(rules, scheme: "http", host: "example.com", port: 0))
        XCTAssertFalse(CYLJSBridgeOriginRules.matches(rules, scheme: "https", host: "example.com", port: 8443))
        XCTAssertFalse(CYLJSBridgeOriginRules.matches(rules, scheme: "https", host: "example.com.evil.test", port: 0))
    }

    func testSubdomainWildcardDoesNotMatchTheBareDomain() {
        let rules = ["https://*.example.com"]
        XCTAssertTrue(CYLJSBridgeOriginRules.matches(rules, scheme: "https", host: "a.example.com", port: 0))
        XCTAssertFalse(CYLJSBridgeOriginRules.matches(rules, scheme: "https", host: "example.com", port: 0))
        XCTAssertFalse(CYLJSBridgeOriginRules.matches(rules, scheme: "https", host: "badexample.com", port: 0))
    }

    func testSchemeOnlyRuleMatchesEveryHostOfThatScheme() {
        XCTAssertTrue(CYLJSBridgeOriginRules.matches(["https://"], scheme: "https", host: "any.test", port: 0))
        XCTAssertFalse(CYLJSBridgeOriginRules.matches(["https://"], scheme: "http", host: "any.test", port: 0))
    }

    func testEmptyRulesAllowNothing() {
        XCTAssertFalse(CYLJSBridgeOriginRules.matches([], scheme: "https", host: "example.com", port: 0))
    }
}

/// [EN] The origin rules of the `.ajaxHook` mode (docs/AjaxHook.md), the same as on Android.
/// [CN] `.ajaxHook` 模式的源规则（docs/AjaxHook.md），与 Android 相同。
final class CYLJSBridgeXMLHttpRequestOriginTests: XCTestCase {

    func testOriginsMakeTheDefaultPortExplicit() {
        XCTAssertEqual(CYLJSBridgeXMLHttpRequest.originOf(URL(string: "HTTPS://A.b/p")), "https://a.b:443")
        XCTAssertEqual(CYLJSBridgeXMLHttpRequest.originHeaderOf(URL(string: "https://a.b:443/p")), "https://a.b")
        XCTAssertEqual(CYLJSBridgeXMLHttpRequest.originHeaderOf(URL(string: "http://127.0.0.1:8080/p?q")), "http://127.0.0.1:8080")
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.isSameOrigin(URL(string: "http://a.b/x"), pageOrigin: "http://a.b:80"))
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.isSameOrigin(URL(string: "http://c.d/x"), pageOrigin: nil))
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.isSameOrigin(URL(string: "https://a.b/x"), pageOrigin: "http://a.b:80"))
    }

    func testCorsNeedsTheOriginAndForCredentialsMore() {
        let origin = "http://a.b:80"
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.corsAllows([:], pageOrigin: origin, withCredentials: false))
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.corsAllows(["access-control-allow-origin": "*"], pageOrigin: origin, withCredentials: false))
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.corsAllows(["Access-Control-Allow-Origin": "*"], pageOrigin: origin, withCredentials: true))
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.corsAllows(["Access-Control-Allow-Origin": "http://a.b"], pageOrigin: origin, withCredentials: true))
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.corsAllows(["Access-Control-Allow-Origin": "http://a.b", "Access-Control-Allow-Credentials": "true"], pageOrigin: origin, withCredentials: true))
    }

    func testThePreflightRulesFollowTheFetchStandard() {
        let names = CYLJSBridgeXMLHttpRequest.unsafeHeaderNames(["User-Agent": "u", "Accept": "*/*", "X-B": "1", "Authorization": "t", "Content-Type": "application/json"])
        XCTAssertEqual(names, ["authorization", "content-type", "x-b"])
        XCTAssertEqual(CYLJSBridgeXMLHttpRequest.unsafeHeaderNames(["Content-Type": "multipart/form-data; boundary=x", "Content-Length": "3"]), [])
        let star: [AnyHashable: Any] = ["Access-Control-Allow-Origin": "*", "Access-Control-Allow-Methods": "*", "Access-Control-Allow-Headers": "*"]
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.preflightAllows(star, pageOrigin: "http://a:80", withCredentials: false, method: "PATCH", unsafeHeaders: ["x-b"]))
        // [EN] `*` never covers `Authorization`. [CN] `*` 不包括 `Authorization`。
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.preflightAllows(star, pageOrigin: "http://a:80", withCredentials: false, method: "GET", unsafeHeaders: ["authorization"]))
        let listed: [AnyHashable: Any] = ["Access-Control-Allow-Origin": "*", "Access-Control-Allow-Methods": "PUT, DELETE", "Access-Control-Allow-Headers": "X-Test"]
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.preflightAllows(listed, pageOrigin: "http://a:80", withCredentials: false, method: "PUT", unsafeHeaders: ["x-test"]))
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.preflightAllows(listed, pageOrigin: "http://a:80", withCredentials: false, method: "PATCH", unsafeHeaders: []))
    }
}
