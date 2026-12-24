import XCTest
@testable import CYLWebViewController

/// [EN] The probe behind the six login redirect tests that failed on iOS 27.2 with "a Secure cookie went out over http": does the
///      platform's cookie storage hand a Secure cookie out for `http://localhost`? The probe prints what `HTTPCookieStorage` answers on
///      this OS (line "PROBE secure-cookie-over-http", read it in the test log) and asserts the rule the bridge keeps on every OS:
///      `CYLWebViewCookieManager.syncRequestCookie` never writes a Secure cookie into the request of an http URL.
/// [CN] 对应在 iOS 27.2 上失败的六个登录重定向测试（"a Secure cookie went out over http"）的探针：平台的 cookie 存储是否把 Secure cookie
///      交给 `http://localhost`？探针打印本系统上 `HTTPCookieStorage` 的回答（测试日志中的 "PROBE secure-cookie-over-http" 行），
///      并断言桥在所有系统上遵守的规则：`CYLWebViewCookieManager.syncRequestCookie` 绝不把 Secure cookie 写入 http URL 的请求。
final class CYLSecureCookieOverHTTPTests: XCTestCase {
    private let hosts = ["localhost", "127.0.0.1", "cyl-secure-probe.example"]

    override func tearDown() {
        HTTPCookieStorage.shared.cookies?.filter { $0.name == "cylSecureProbe" }.forEach { HTTPCookieStorage.shared.deleteCookie($0) }
        super.tearDown()
    }

    func testASecureCookieIsNotWrittenIntoARequestOverPlainHTTP() throws {
        var report: [String] = []
        for host in hosts {
            let cookie = try XCTUnwrap(HTTPCookie(properties: [.domain: host, .path: "/", .name: "cylSecureProbe", .value: "1", .secure: "TRUE"]))
            HTTPCookieStorage.shared.setCookie(cookie)
            defer { HTTPCookieStorage.shared.deleteCookie(cookie) }
            let http = try XCTUnwrap(URL(string: "http://\(host):8080/"))
            let https = try XCTUnwrap(URL(string: "https://\(host)/"))
            let rawHTTP = (HTTPCookieStorage.shared.cookies(for: http) ?? []).contains { $0.name == "cylSecureProbe" }
            let rawHTTPS = (HTTPCookieStorage.shared.cookies(for: https) ?? []).contains { $0.name == "cylSecureProbe" }
            report.append("\(host): storage http=\(rawHTTP) https=\(rawHTTPS)")

            let overHTTP = NSMutableURLRequest(url: http)
            CYLWebViewCookieManager.syncRequestCookie(overHTTP)
            XCTAssertFalse(overHTTP.value(forHTTPHeaderField: "Cookie")?.contains("cylSecureProbe") == true,
                           "a Secure cookie went into a request over http to \(host)")
            // [EN] `fixRequest` (a target=_blank redirect) follows the same rule. [CN] `fixRequest`（target=_blank 的重定向）遵守同一规则。
            XCTAssertFalse(CYLWebViewCookieManager.fixRequest(URLRequest(url: http)).value(forHTTPHeaderField: "Cookie")?.contains("cylSecureProbe") == true,
                           "fixRequest put a Secure cookie into a request over http to \(host)")
            XCTAssertTrue(CYLWebViewCookieManager.fixRequest(URLRequest(url: https)).value(forHTTPHeaderField: "Cookie")?.contains("cylSecureProbe") == true,
                          "fixRequest sends a Secure cookie over https to \(host)")
            let overHTTPS = NSMutableURLRequest(url: https)
            CYLWebViewCookieManager.syncRequestCookie(overHTTPS)
            XCTAssertTrue(overHTTPS.value(forHTTPHeaderField: "Cookie")?.contains("cylSecureProbe") == true,
                          "a Secure cookie goes into a request over https to \(host)")
        }
        print("PROBE secure-cookie-over-http os=\(ProcessInfo.processInfo.operatingSystemVersionString): \(report.joined(separator: "; "))")
    }
}
