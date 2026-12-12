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
