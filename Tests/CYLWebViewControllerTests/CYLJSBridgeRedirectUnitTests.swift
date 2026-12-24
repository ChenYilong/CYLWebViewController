import XCTest
import WebKit
@testable import CYLWebViewController

// [EN] The redirect, CORS, cookie and header rules of the Ajax hook, tested on the objects directly: no page is loaded and no network is used,
//      so these tests do not depend on the load of the machine.
// [CN] Ajax hook 的重定向、CORS、cookie 与请求头规则，直接在对象上测试：不加载页面、不使用网络，因此不受机器负载影响。
final class CYLJSBridgeRedirectUnitTests: XCTestCase {
    private var engine: CYLJSBridgeEngine?
    private var webView: WKWebView?

    override func setUp() {
        super.setUp()
        let view = WKWebView(frame: .zero)
        webView = view
        engine = CYLJSBridgeEngine.bridge(for: view)
    }

    override func tearDown() {
        CYLJSBridgeConfig.ajaxDelegateManager = nil
        CYLJSBridgeConfig.ajaxSameSiteHosts = []
        engine = nil
        webView = nil
        super.tearDown()
    }

    private func makeXHR(_ method: String, url: String, page: String, body: Data? = nil, headers: [String: String] = [:]) -> CYLJSBridgeXMLHttpRequest {
        let xhr = CYLJSBridgeXMLHttpRequest(objectId: 1, engine: engine!)
        xhr.open(method, url: url, userAgent: "test", referer: nil, async: true, pageUrl: page, withCredentials: false)
        xhr.request?.httpBody = body
        for (name, value) in headers { xhr.request?.setValue(value, forHTTPHeaderField: name) }
        xhr.pageRequestHeaders = headers
        xhr.refererFrame = page
        return xhr
    }

    /// [EN] What the session would hand over for `status` and `location`, run through the redirect method; the completion handler's answer is returned. [CN] 会话在 `status` 与 `location` 下会交出的请求，经过重定向方法；返回 completion handler 的答案。
    @discardableResult
    private func redirect(_ xhr: CYLJSBridgeXMLHttpRequest, from: String, to: String, status: Int, newMethod: String, extraHeaders: [String: String] = [:]) -> (called: Bool, answer: URLRequest?, task: URLSessionDataTask) {
        var headers = ["Location": to]
        for (name, value) in extraHeaders { headers[name] = value }
        let response = HTTPURLResponse(url: URL(string: from)!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
        var next = URLRequest(url: URL(string: to)!)
        next.httpMethod = newMethod
        // [EN] URLSession hands the new request over with the headers of the old one: so does the test. [CN] URLSession 交出的新请求带有旧请求的请求头：测试也这样做。
        for (name, value) in xhr.request?.allHTTPHeaderFields ?? [:] { next.setValue(value, forHTTPHeaderField: name) }
        let task = URLSession.shared.dataTask(with: URL(string: from)!)
        var called = false
        var answer: URLRequest?
        xhr.urlSession(URLSession.shared, task: task, willPerformHTTPRedirection: response, newRequest: next) { called = true; answer = $0 }
        return (called, answer, task)
    }

    private func readAll(_ stream: InputStream) -> Data {
        var result = Data()
        stream.open()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            result.append(buffer, count: count)
        }
        stream.close()
        return result
    }

    // MARK: - 307 / 308 keep the body

    func testA307KeepsTheStringBody() {
        let xhr = makeXHR("POST", url: "http://a.test/go", page: "http://a.test/page", body: Data("a=1".utf8))
        let result = redirect(xhr, from: "http://a.test/go", to: "http://a.test/echo", status: 307, newMethod: "POST")
        XCTAssertTrue(result.called)
        XCTAssertEqual(xhr.pendingHop?.httpMethod, "POST")
        XCTAssertEqual(xhr.pendingHop?.httpBody, Data("a=1".utf8), "the next hop sends the page's body again, not an empty one")
    }

    func testA307KeepsAFormDataBodyAndASecond307AsWell() throws {
        let xhr = makeXHR("POST", url: "http://a.test/go", page: "http://a.test/page")
        let form: [String: Any] = ["bodyType": "FormData", "formEnctype": "multipart/form-data",
                                   "value": ["fileKeys": ["f"], "formData": [["a", "1"], ["f", ["name": "x.txt", "type": "text/plain", "size": 3, "data": "YWJj"]]]]]
        CYLJSBridgeAjaxBodyHelper.setBodyRequest(form, to: xhr.request!)
        XCTAssertNotNil(xhr.request?.httpBodyStream, "a FormData body is a stream")
        redirect(xhr, from: "http://a.test/go", to: "http://a.test/hop2", status: 307, newMethod: "POST")
        let first = try XCTUnwrap(xhr.pendingHop?.httpBodyStream, "the stream is copied for the hop")
        xhr.request = xhr.pendingHop
        xhr.pendingHop = nil
        redirect(xhr, from: "http://a.test/hop2", to: "http://a.test/hop3", status: 308, newMethod: "POST")
        let second = try XCTUnwrap(xhr.pendingHop?.httpBodyStream, "and again for the second redirect")
        let bytes = readAll(first)
        XCTAssertTrue(String(decoding: bytes, as: UTF8.self).contains("name=\"a\""), "the copy holds the fields")
        XCTAssertEqual(readAll(second), bytes, "both copies hold the same bytes")
    }

    func testABodyThatCannotBeSentAgainEndsTheRequestWithAnError() {
        let xhr = makeXHR("POST", url: "http://a.test/go", page: "http://a.test/page")
        xhr.request?.httpBodyStream = InputStream(data: Data("x".utf8))
        let result = redirect(xhr, from: "http://a.test/go", to: "http://a.test/echo", status: 307, newMethod: "POST")
        XCTAssertTrue(result.called)
        XCTAssertNil(result.answer)
        XCTAssertNil(xhr.pendingHop, "no hop with an empty body")
        XCTAssertTrue(xhr.blockedByCors, "the request ended")
    }

    func testAHeadRequestAnswered303StaysHead() {
        let xhr = makeXHR("HEAD", url: "http://a.test/go", page: "http://a.test/page")
        redirect(xhr, from: "http://a.test/go", to: "http://a.test/x", status: 303, newMethod: "GET")
        XCTAssertEqual(xhr.pendingHop?.httpMethod, "HEAD")
    }

    // MARK: - headers the hop no longer sends are not asked for in the preflight

    func testAPostAnswered302LosesItsBodyHeadersAlsoInThePreflightList() {
        let xhr = makeXHR("POST", url: "http://a.test/go", page: "http://a.test/page", body: Data("{}".utf8),
                          headers: ["Content-Type": "application/json", "X-Keep": "1"])
        redirect(xhr, from: "http://a.test/go", to: "http://a.test/x", status: 302, newMethod: "GET")
        XCTAssertNil(xhr.pageRequestHeaders["Content-Type"])
        XCTAssertEqual(CYLJSBridgeXMLHttpRequest.unsafeHeaderNames(xhr.pageRequestHeaders), ["x-keep"])
    }

    func testAuthorizationIsNotAskedForAfterARedirectToAnotherOrigin() {
        let xhr = makeXHR("GET", url: "http://a.test/go", page: "http://a.test/page", headers: ["Authorization": "Bearer t"])
        redirect(xhr, from: "http://a.test/go", to: "http://b.test/x", status: 302, newMethod: "GET", extraHeaders: ["Access-Control-Allow-Origin": "*"])
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.unsafeHeaderNames(xhr.pageRequestHeaders).isEmpty, "\(xhr.pageRequestHeaders)")
    }

    // MARK: - [168] the headers of an answer that needed CORS

    private func pageHeaderNames(page: String, url: String, answer: [String: String]) -> Set<String> {
        let xhr = makeXHR("GET", url: url, page: page)
        xhr.jsBridgeAjax(xhr, didReceive: HTTPURLResponse(url: URL(string: url)!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: answer))
        let headers = xhr.headerProperties?["headers"] as? [AnyHashable: Any] ?? [:]
        return Set(headers.keys.compactMap { ($0 as? String)?.lowercased() })
    }

    func testTheHeadersOfAnotherOriginAreOnlyTheSafeAndTheExposedOnes() {
        let answer = ["Content-Type": "text/plain", "Cache-Control": "no-store", "X-Shown": "1", "X-Hidden": "2",
                      "Access-Control-Allow-Origin": "http://a.test", "Access-Control-Expose-Headers": " x-SHOWN , set-cookie"]
        let names = pageHeaderNames(page: "http://a.test/page", url: "http://b.test/x", answer: answer)
        XCTAssertTrue(names.contains("x-shown") && names.contains("content-type") && names.contains("cache-control"), "\(names)")
        XCTAssertFalse(names.contains("x-hidden"), "a header the server does not expose stays hidden: \(names)")
        XCTAssertFalse(names.contains("access-control-allow-origin"), "\(names)")

        var noExpose = answer
        noExpose["Access-Control-Expose-Headers"] = nil
        XCTAssertEqual(pageHeaderNames(page: "http://a.test/page", url: "http://b.test/x", answer: noExpose), ["content-type", "cache-control"])

        var star = answer
        star["Access-Control-Expose-Headers"] = "*"
        let all = pageHeaderNames(page: "http://a.test/page", url: "http://b.test/x", answer: star)
        XCTAssertTrue(all.contains("x-shown") && all.contains("x-hidden"), "\(all)")
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.isExposedHeader("X-Hidden", in: star, withCredentials: true), "`*` does not count with credentials")
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.isExposedHeader("X-Shown", in: answer, withCredentials: true), "a named header counts with credentials")

        // [EN] The page's own origin sees every header. [CN] 页面自己的源看得到全部响应头。
        let own = pageHeaderNames(page: "http://a.test/page", url: "http://a.test/x", answer: ["X-Hidden": "2"])
        XCTAssertTrue(own.contains("x-hidden"), "\(own)")
    }

    // MARK: - [164] a cross-origin redirect to an address with credentials

    func testACrossOriginRedirectToAnAddressWithCredentialsEndsInANetworkError() {
        let xhr = makeXHR("GET", url: "http://a.test/go", page: "http://a.test/page")
        let result = redirect(xhr, from: "http://a.test/go", to: "http://user:secret@b.test/x", status: 302, newMethod: "GET", extraHeaders: ["Access-Control-Allow-Origin": "*"])
        XCTAssertTrue(result.called)
        XCTAssertNil(result.answer)
        XCTAssertNil(xhr.pendingHop, "the hop is not made")
        XCTAssertTrue(xhr.blockedByCors, "the request ended with a network error")

        let onlyName = makeXHR("GET", url: "http://a.test/go", page: "http://a.test/page")
        redirect(onlyName, from: "http://a.test/go", to: "http://user@b.test/x", status: 302, newMethod: "GET", extraHeaders: ["Access-Control-Allow-Origin": "*"])
        XCTAssertNil(onlyName.pendingHop)
        XCTAssertTrue(onlyName.blockedByCors)

        // [EN] The chain decides, not only the previous hop: b -> user@b is another origin than the page's. [CN] 由整条链决定，而不只是上一跳：b -> user@b 与页面不同源。
        let sameForeign = makeXHR("GET", url: "http://b.test/go", page: "http://a.test/page")
        redirect(sameForeign, from: "http://b.test/go", to: "http://user:secret@b.test/x", status: 302, newMethod: "GET", extraHeaders: ["Access-Control-Allow-Origin": "*"])
        XCTAssertNil(sameForeign.pendingHop)
        XCTAssertTrue(sameForeign.blockedByCors)

        let backHome = makeXHR("GET", url: "http://b.test/go", page: "http://a.test/page")
        redirect(backHome, from: "http://b.test/go", to: "http://a.test/x", status: 302, newMethod: "GET", extraHeaders: ["Access-Control-Allow-Origin": "*"])
        XCTAssertNotNil(backHome.pendingHop, "a plain hop back to the page's site is followed")
        backHome.request = backHome.pendingHop
        backHome.pendingHop = nil
        redirect(backHome, from: "http://a.test/x", to: "http://user:secret@a.test/y", status: 302, newMethod: "GET", extraHeaders: ["Access-Control-Allow-Origin": "null"])
        XCTAssertNil(backHome.pendingHop, "the chain left the page's origin: user info is refused also on the page's own site")
        XCTAssertTrue(backHome.blockedByCors)

        // [EN] No page origin (a `file:` page, the five-argument open): everything is same-origin, the hop is followed as before. [CN] 没有页面源（`file:` 页面、五参数 open）：全部同源，与之前一样跟随。
        let file = makeXHR("GET", url: "http://a.test/go", page: "file:///x/index.html")
        redirect(file, from: "http://a.test/go", to: "http://user:secret@b.test/x", status: 302, newMethod: "GET")
        XCTAssertNotNil(file.pendingHop)
        XCTAssertFalse(file.blockedByCors)

        // [EN] Same origin, or no credentials: followed as before. [CN] 同源，或不含凭据：与之前一样被跟随。
        let same = makeXHR("GET", url: "http://a.test/go", page: "http://a.test/page")
        redirect(same, from: "http://a.test/go", to: "http://user:secret@a.test/x", status: 302, newMethod: "GET")
        XCTAssertNotNil(same.pendingHop)
        XCTAssertFalse(same.blockedByCors)
        let plain = makeXHR("GET", url: "http://a.test/go", page: "http://a.test/page")
        redirect(plain, from: "http://a.test/go", to: "http://b.test/x", status: 302, newMethod: "GET", extraHeaders: ["Access-Control-Allow-Origin": "*"])
        XCTAssertNotNil(plain.pendingHop)
        XCTAssertFalse(plain.blockedByCors)
    }

    // MARK: - [14] a request that left the page's origin stays cross-origin until it ends

    // [EN] A foreign server redirects back to the page's own site: that hop must still be handled as cross-origin (no cookie without
    //      `withCredentials`, an `Origin` header), and the answer of the page's own site needs CORS too.
    // [CN] 其他源的服务器把请求重定向回页面自己的站点：该跳仍按跨源处理（没有 `withCredentials` 不带 Cookie，带 `Origin` 请求头），
    //      页面自己站点的应答同样需要 CORS。
    func testARedirectBackToThePagesOwnSiteStaysCrossOrigin() throws {
        let cookie = HTTPCookie(properties: [.domain: "cyl-left.test", .path: "/", .name: "ckLeft", .value: "1"])!
        HTTPCookieStorage.shared.setCookie(cookie)
        defer { HTTPCookieStorage.shared.deleteCookie(cookie) }

        let left = makeXHR("GET", url: "http://other.test/go", page: "http://cyl-left.test/page")
        redirect(left, from: "http://other.test/go", to: "http://cyl-left.test/x", status: 302, newMethod: "GET", extraHeaders: ["Access-Control-Allow-Origin": "*"])
        let hop = try XCTUnwrap(left.pendingHop, "the hop was made")
        XCTAssertNil(hop.value(forHTTPHeaderField: "Cookie"), "no cookie: the chain left the page's origin and there is no withCredentials")
        XCTAssertEqual(hop.value(forHTTPHeaderField: "Origin"), "null", "a foreign origin redirected to another one: the origin is null from here on")
        left.pendingHop = nil
        left.jsBridgeAjax(left, didReceive: HTTPURLResponse(url: URL(string: "http://cyl-left.test/x")!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [:]))
        XCTAssertTrue(left.blockedByCors, "the answer of the page's own site passes the CORS check after the chain left")

        let allowed = makeXHR("GET", url: "http://other.test/go", page: "http://cyl-left.test/page")
        redirect(allowed, from: "http://other.test/go", to: "http://cyl-left.test/x", status: 302, newMethod: "GET", extraHeaders: ["Access-Control-Allow-Origin": "*"])
        allowed.pendingHop = nil
        allowed.jsBridgeAjax(allowed, didReceive: HTTPURLResponse(url: URL(string: "http://cyl-left.test/x")!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Access-Control-Allow-Origin": "null"]))
        XCTAssertFalse(allowed.blockedByCors, "an answer that allows null goes through")

        let pageOnly = makeXHR("GET", url: "http://other.test/go", page: "http://cyl-left.test/page")
        redirect(pageOnly, from: "http://other.test/go", to: "http://cyl-left.test/x", status: 302, newMethod: "GET", extraHeaders: ["Access-Control-Allow-Origin": "*"])
        pageOnly.pendingHop = nil
        pageOnly.jsBridgeAjax(pageOnly, didReceive: HTTPURLResponse(url: URL(string: "http://cyl-left.test/x")!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Access-Control-Allow-Origin": "http://cyl-left.test"]))
        XCTAssertTrue(pageOnly.blockedByCors, "the origin is null now: an answer that allows only the page's origin is refused")

        // [EN] Control: a chain that never left the page's origin keeps its cookies and sends no Origin. [CN] 对照：从未离开页面源的链条保持带 Cookie、不发 Origin。
        let same = makeXHR("GET", url: "http://cyl-left.test/go", page: "http://cyl-left.test/page")
        redirect(same, from: "http://cyl-left.test/go", to: "http://cyl-left.test/x", status: 302, newMethod: "GET")
        let sameHop = try XCTUnwrap(same.pendingHop)
        XCTAssertEqual(sameHop.value(forHTTPHeaderField: "Cookie"), "ckLeft=1")
        XCTAssertNil(sameHop.value(forHTTPHeaderField: "Origin"))
        same.pendingHop = nil
        same.jsBridgeAjax(same, didReceive: HTTPURLResponse(url: URL(string: "http://cyl-left.test/x")!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [:]))
        XCTAssertFalse(same.blockedByCors)
    }

    // [EN] FIX: [14] Page origin, foreign origin, page origin: the first hop is still the page's own origin (`Origin` as before); the hop back
    //      from the foreign origin sends `Origin: null`, and the answer must allow "null".
    // [CN] FIX: [14] 页面源、其他源、页面源：第一跳仍是页面自己的源（`Origin` 与之前一致）；从其他源回来的那一跳发送 `Origin: null`，应答必须允许 "null"。
    func testPageOriginForeignOriginPageOriginSendsNullAndChecksTheAnswerAgainstNull() throws {
        let xhr = makeXHR("GET", url: "http://cyl-left.test/go", page: "http://cyl-left.test/page")
        redirect(xhr, from: "http://cyl-left.test/go", to: "http://other.test/x", status: 302, newMethod: "GET")
        let toForeign = try XCTUnwrap(xhr.pendingHop)
        XCTAssertEqual(toForeign.value(forHTTPHeaderField: "Origin"), "http://cyl-left.test", "the page's origin redirected: not opaque yet")
        xhr.request = xhr.pendingHop
        xhr.pendingHop = nil
        redirect(xhr, from: "http://other.test/x", to: "http://cyl-left.test/y", status: 302, newMethod: "GET", extraHeaders: ["Access-Control-Allow-Origin": "http://cyl-left.test"])
        let back = try XCTUnwrap(xhr.pendingHop, "the foreign 3xx allows the page's origin, so the hop is made")
        XCTAssertEqual(back.value(forHTTPHeaderField: "Origin"), "null")
        XCTAssertNil(back.value(forHTTPHeaderField: "Cookie"))
        xhr.pendingHop = nil
        xhr.jsBridgeAjax(xhr, didReceive: HTTPURLResponse(url: URL(string: "http://cyl-left.test/y")!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Access-Control-Allow-Origin": "http://cyl-left.test"]))
        XCTAssertTrue(xhr.blockedByCors, "the answer must allow null")

        let ok = makeXHR("GET", url: "http://cyl-left.test/go", page: "http://cyl-left.test/page")
        redirect(ok, from: "http://cyl-left.test/go", to: "http://other.test/x", status: 302, newMethod: "GET")
        ok.request = ok.pendingHop
        ok.pendingHop = nil
        redirect(ok, from: "http://other.test/x", to: "http://cyl-left.test/y", status: 302, newMethod: "GET", extraHeaders: ["Access-Control-Allow-Origin": "http://cyl-left.test"])
        ok.pendingHop = nil
        ok.jsBridgeAjax(ok, didReceive: HTTPURLResponse(url: URL(string: "http://cyl-left.test/y")!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Access-Control-Allow-Origin": "null"]))
        XCTAssertFalse(ok.blockedByCors)
    }

    func testTheFirstUrlOfAnotherOriginAlsoTaintsTheChain() {
        let xhr = makeXHR("GET", url: "http://other.test/go", page: "http://cyl-left.test/page")
        XCTAssertTrue(xhr.isCrossOrigin(xhr.request?.url))
        XCTAssertTrue(xhr.isCrossOrigin(URL(string: "http://cyl-left.test/x")), "back on the page's origin, still cross-origin")
        let plain = makeXHR("GET", url: "http://cyl-left.test/go", page: "http://cyl-left.test/page")
        XCTAssertFalse(plain.isCrossOrigin(plain.request?.url))
        XCTAssertFalse(plain.isCrossOrigin(URL(string: "http://cyl-left.test/x")))
    }

    // MARK: - the Referer is decided again at every hop

    func testTheRefererIsCutAtTheHopToAnotherSiteAndHasNoFragment() throws {
        let xhr = makeXHR("GET", url: "http://a.test/go", page: "http://u:p@a.test/reset?token=T#frag")
        // [EN] The first request already carries the page's full Referer; the hop to another site must not keep it. [CN] 第一个请求已带有页面的完整 Referer；到另一站点的跳不能保留它。
        xhr.request?.setValue("http://a.test/reset?token=T", forHTTPHeaderField: "Referer")
        redirect(xhr, from: "http://a.test/go", to: "http://b.test/cb", status: 302, newMethod: "GET")
        XCTAssertEqual(try XCTUnwrap(xhr.pendingHop?.value(forHTTPHeaderField: "Referer"), "the hop has a Referer"), "http://a.test/")
        XCTAssertEqual(CYLJSBridgeModuleXMLHttpRequestDispatcher.referer(claimed: nil, frameURL: "http://u:p@a.test/reset?token=T#frag", target: "http://b.test/cb"), "http://a.test/")
        XCTAssertEqual(CYLJSBridgeModuleXMLHttpRequestDispatcher.referer(claimed: nil, frameURL: "http://u:p@a.test/reset?token=T#frag", target: "http://a.test/x"), "http://a.test/reset?token=T")
    }

    // [EN] The page script sends "" when its referrer policy forbids a Referer: none at all, also after a hop. No claim (nil) keeps the old rule;
    //      a claim of another origin never counts. [CN] 页面的 referrer 策略禁止 Referer 时脚本发送 ""：完全不带，重定向之后也不带。没有声明（nil）沿用旧规则；其他源的声明永远无效。
    func testAnEmptyRefererClaimSendsNoRefererAlsoAfterAHop() throws {
        let frame = "http://a.test/reset?token=T#frag"
        XCTAssertNil(CYLJSBridgeModuleXMLHttpRequestDispatcher.referer(claimed: "", frameURL: frame, target: "http://a.test/x"))
        XCTAssertNil(CYLJSBridgeModuleXMLHttpRequestDispatcher.referer(claimed: "", frameURL: frame, target: "http://b.test/x"))
        XCTAssertEqual(CYLJSBridgeModuleXMLHttpRequestDispatcher.referer(claimed: nil, frameURL: frame, target: "http://a.test/x"), "http://a.test/reset?token=T", "no claim: the old rule")
        XCTAssertEqual(CYLJSBridgeModuleXMLHttpRequestDispatcher.referer(claimed: "http://evil.test/p", frameURL: frame, target: "http://a.test/x"), "http://a.test/reset?token=T", "a claim of another origin never counts")
        let xhr = makeXHR("GET", url: "http://a.test/go", page: "http://a.test/page?x=1")
        xhr.refererClaim = ""
        redirect(xhr, from: "http://a.test/go", to: "http://a.test/x", status: 302, newMethod: "GET")
        let hop = try XCTUnwrap(xhr.pendingHop)
        XCTAssertNil(hop.value(forHTTPHeaderField: "Referer"), "no Referer on the hop either")
        let other = makeXHR("GET", url: "http://a.test/go", page: "http://a.test/page?x=1")
        other.refererClaim = nil
        redirect(other, from: "http://a.test/go", to: "http://a.test/x", status: 302, newMethod: "GET")
        XCTAssertEqual(try XCTUnwrap(other.pendingHop).value(forHTTPHeaderField: "Referer"), "http://a.test/page?x=1", "without a claim the hop keeps the page address")
    }

    // [EN] https page, hop down to http (no Referer at all), hop back up to https (the Referer is computed again, not carried over).
    // [CN] https 页面，降到 http 的一跳（完全没有 Referer），再回到 https 的一跳（重新计算 Referer，而不是沿用）。
    func testTheRefererGoesAwayOnADowngradeHopAndComesBackOnTheNext() throws {
        let xhr = makeXHR("GET", url: "https://a.test/go", page: "https://a.test/page?x=1#f")
        xhr.request?.setValue("https://a.test/page?x=1", forHTTPHeaderField: "Referer")
        // [EN] The hop down goes to an http loopback address: an https page gets no other http address (CYLJSBridgeMixedContentTests), the Referer rule is the same. [CN] 降级的一跳指向 http 回环地址：https 页面得不到其他 http 地址（见 CYLJSBridgeMixedContentTests），Referer 规则相同。
        redirect(xhr, from: "https://a.test/go", to: "http://127.0.0.1/m", status: 302, newMethod: "GET")
        let down = try XCTUnwrap(xhr.pendingHop)
        XCTAssertNil(down.value(forHTTPHeaderField: "Referer"), "no Referer on the way down to http")
        xhr.request = down
        xhr.pendingHop = nil
        redirect(xhr, from: "http://127.0.0.1/m", to: "https://a.test/z", status: 302, newMethod: "GET", extraHeaders: ["Access-Control-Allow-Origin": "https://a.test"])
        let up = try XCTUnwrap(xhr.pendingHop, "the second hop was made")
        XCTAssertEqual(up.value(forHTTPHeaderField: "Referer"), "https://a.test/page?x=1", "and the Referer is back on the way up to https")
    }

    // MARK: - the old task and the preflight text

    func testTheOldTaskIsCancelledAfterAHop() {
        let xhr = makeXHR("GET", url: "http://a.test/go", page: "http://a.test/page")
        let result = redirect(xhr, from: "http://a.test/go", to: "http://a.test/x", status: 302, newMethod: "GET")
        XCTAssertTrue(result.task.state == .canceling || result.task.state == .completed, "the task that got the 3xx is cancelled: \(result.task.state.rawValue)")
    }

    // [EN] A refused preflight ends the request with a text that names the reason and never an address (a redirect target can hold a one-time code).
    // [CN] 被拒绝的预检以只说明原因、不含地址的文字结束请求（重定向目标可能带有一次性 code）。
    func testARefusedPreflightEndsWithATextWithoutAnAddress() {
        let server = CYLLocalHTTPServer()
        server.answersCORSForEveryRoute = false
        XCTAssertTrue(server.start())
        defer { server.stop() }
        let xhr = CYLJSBridgeXMLHttpRequest(objectId: 9, engine: engine!)
        xhr.open("DELETE", url: "http://127.0.0.1:\(server.port)/pfno", userAgent: "t", referer: nil, async: false, pageUrl: "http://a.test/page", withCredentials: false)
        var properties: [String: Any]?
        let ended = expectation(description: "the request ended with an error")
        xhr.send(["bodyType": "String"]) {
            if $0?["errorType"] != nil, properties == nil { properties = $0; ended.fulfill() }
        }
        wait(for: [ended], timeout: 30)
        XCTAssertEqual(properties?["statusText"] as? String, "blocked by CORS preflight", "\(String(describing: properties))")
        XCTAssertEqual(properties?["status"] as? Int, 0)
        XCTAssertFalse((properties?["statusText"] as? String ?? "").contains("127.0.0.1"), "no address in the text")
    }

    // MARK: - refusals

    func testARedirectToAFileIsRefusedWithoutANetwork() {
        let xhr = makeXHR("GET", url: "http://a.test/go", page: "http://a.test/page")
        let result = redirect(xhr, from: "http://a.test/go", to: "file:///etc/hosts", status: 302, newMethod: "GET")
        XCTAssertTrue(result.called)
        XCTAssertNil(result.answer)
        XCTAssertNil(xhr.pendingHop)
        XCTAssertTrue(xhr.blockedByCors)
    }

    // MARK: - CORS

    func testAnOpaquePageIsAllowedByTheTextNull() {
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.corsAllows(["Access-Control-Allow-Origin": "null"], pageOrigin: "null", withCredentials: false))
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.corsAllows(["Access-Control-Allow-Origin": "http://a.test"], pageOrigin: "null", withCredentials: false))
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.corsAllows(["Access-Control-Allow-Origin": "null"], pageOrigin: "http://a.test", withCredentials: false))
    }

    func testAMissingResponseIsAcceptedOnlyForTheSameOrigin() {
        let same = makeXHR("GET", url: "http://a.test/x", page: "http://a.test/page")
        same.jsBridgeAjax(same, didReceive: nil)
        XCTAssertFalse(same.blockedByCors)
        let cross = makeXHR("GET", url: "http://b.test/x", page: "http://a.test/page")
        cross.jsBridgeAjax(cross, didReceive: nil)
        XCTAssertTrue(cross.blockedByCors, "no headers to check: refused")
    }

    // MARK: - cookies and the app's own network library

    private final class RecordingManager: NSObject, CYLJSBridgeAjaxDelegateManager {
        var request: URLRequest?
        var task: URLSessionDataTask?
        var duringCreation: (() -> Void)?
        func dataTask(with request: URLRequest, callbackDelegate: NSObject & CYLJSBridgeAjaxDelegate) -> URLSessionDataTask {
            self.request = request
            duringCreation?()
            let task = URLSession.shared.dataTask(with: request)
            self.task = task
            return task
        }
    }

    // [EN] A held-back (Strict) cookie must not come back through URLSession: the flag is off then, and stays on for the same origin.
    // [CN] 被扣留的（Strict）cookie 不能经 URLSession 回来：此时该标志关闭，同源时保持开启。
    func testAManagerRequestKeepsTheCookieFlagOnlyWhenNoCookieWasHeldBack() {
        let strict = HTTPCookie(properties: [.domain: "b.test", .path: "/", .name: "cylMgrStrict", .value: "1", .sameSitePolicy: HTTPCookieStringPolicy.sameSiteStrict])!
        let own = HTTPCookie(properties: [.domain: "a.test", .path: "/", .name: "cylMgrOwn", .value: "1"])!
        HTTPCookieStorage.shared.setCookie(strict)
        HTTPCookieStorage.shared.setCookie(own)
        defer { HTTPCookieStorage.shared.deleteCookie(strict); HTTPCookieStorage.shared.deleteCookie(own) }
        let manager = RecordingManager()
        CYLJSBridgeConfig.ajaxDelegateManager = manager

        let cross = CYLJSBridgeXMLHttpRequest(objectId: 3, engine: engine!)
        cross.open("POST", url: "http://b.test/x", userAgent: "t", referer: nil, async: true, pageUrl: "http://a.test/page", withCredentials: true)
        cross.send(["bodyType": "String", "value": "a=1"], responseCallback: nil)
        XCTAssertNil(manager.request?.value(forHTTPHeaderField: "Cookie"), "the Strict cookie is held back")
        XCTAssertEqual(manager.request?.httpShouldHandleCookies, false, "so URLSession must not add it")
        cross.abort()

        let opaque = CYLJSBridgeXMLHttpRequest(objectId: 4, engine: engine!)
        opaque.open("POST", url: "http://b.test/x", userAgent: "t", referer: nil, async: true, pageUrl: "null:", withCredentials: true)
        opaque.send(["bodyType": "String", "value": "a=1"], responseCallback: nil)
        XCTAssertEqual(manager.request?.httpShouldHandleCookies, false, "an opaque caller as well")
        opaque.abort()

        let same = CYLJSBridgeXMLHttpRequest(objectId: 5, engine: engine!)
        same.open("GET", url: "http://a.test/x", userAgent: "t", referer: nil, async: true, pageUrl: "http://a.test/page", withCredentials: false)
        same.send(["bodyType": "String"], responseCallback: nil)
        XCTAssertEqual(manager.request?.httpShouldHandleCookies, true, "nothing held back: the library keeps the cookie handling")
        same.abort()
    }

    // [EN] An abort() that comes while the manager creates the task: the task is cancelled, not left running.
    // [CN] 管理器创建任务期间到来的 abort()：任务被取消，不会继续运行。
    func testAnAbortDuringTheCreationOfTheTaskStopsTheTask() {
        let manager = RecordingManager()
        CYLJSBridgeConfig.ajaxDelegateManager = manager
        let xhr = CYLJSBridgeXMLHttpRequest(objectId: 6, engine: engine!)
        manager.duringCreation = { xhr.abort() }
        xhr.open("GET", url: "http://a.test/x", userAgent: "t", referer: nil, async: true, pageUrl: "http://a.test/page", withCredentials: false)
        xhr.send(["bodyType": "String"], responseCallback: nil)
        XCTAssertNotEqual(manager.task?.state, .running)
    }

    // MARK: - what an app module receives

    @objc(CYLTestAppEchoModule)
    private final class AppEchoModule: NSObject, CYLJSBridgeModule {
        static func moduleName() -> String { "appecho" }
        @objc(echo:params:responseCallback:)
        func echo(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
            responseCallback?(["isNil": params == nil, "valid": JSONSerialization.isValidJSONObject(params ?? [:]), "keys": (params ?? [:]).keys.sorted()])
        }
    }

    private func syncCall(_ dataJSON: String?) -> [String: Any] {
        engine!.moduleRegister.registerModuleClass(AppEchoModule.self)
        let text = "{\"module\":\"appecho\",\"method\":\"echo\"" + (dataJSON.map { ",\"data\":" + $0 } ?? "") + "}"
        let done = expectation(description: "answer")
        var answer: String?
        let handled = webView!.cylHandleSyncCall(withPrompt: "CYLJSBridge", defaultText: text, initiatedBy: nil) { answer = $0; done.fulfill() }
        XCTAssertTrue(handled)
        wait(for: [done], timeout: 20)
        return (answer?.data(using: .utf8)).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any] ?? [:]
    }

    func testAnAppModuleGetsExactlyThePagesDataOnTheSynchronousRoad() {
        let empty = syncCall("{}")
        XCTAssertEqual(empty["isNil"] as? Bool, false, "{} stays {}")
        XCTAssertEqual(empty["keys"] as? [String], [])
        XCTAssertEqual(empty["valid"] as? Bool, true)
        let none = syncCall(nil)
        XCTAssertEqual(none["isNil"] as? Bool, true, "no data stays nil")
        let some = syncCall("{\"a\":1}")
        XCTAssertEqual(some["keys"] as? [String], ["a"])
        XCTAssertEqual(some["valid"] as? Bool, true, "no WKFrameInfo in the parameters")
    }

    func testAnAppLibraryKeepsTheCookieHandlingOfURLSessionBuiltInPathDoesNot() {
        let manager = RecordingManager()
        CYLJSBridgeConfig.ajaxDelegateManager = manager
        let xhr = CYLJSBridgeXMLHttpRequest(objectId: 2, engine: engine!)
        xhr.open("GET", url: "http://a.test/x", userAgent: "t", referer: nil, async: true, pageUrl: "http://a.test/page", withCredentials: false)
        xhr.send(["bodyType": "String"], responseCallback: nil)
        XCTAssertEqual(manager.request?.httpShouldHandleCookies, true, "the library follows redirects itself and needs the cookie handling")
        xhr.abort()
    }

    func testACookieValueWithACommaAndASpaceIsKeptWhole() {
        let frame = "http://127.0.0.1:1/dir/page"
        let module = CYLJSBridgeModuleCookie(engine: engine!, context: nil)
        defer { HTTPCookieStorage.shared.cookies?.filter { $0.name.hasPrefix("cylCm") }.forEach { HTTPCookieStorage.shared.deleteCookie($0) } }
        module.setCookie(engine!, params: ["cookie": "cylCmDate=Wed, 23 Dec 2026 10:00:00 GMT; path=/", CYLJSBridgeEngine.frameURLKey: frame], responseCallback: nil)
        module.setCookie(engine!, params: ["cookie": "cylCmJson={\"city\":\"Paris, France\"}; path=/; max-age=3600", CYLJSBridgeEngine.frameURLKey: frame], responseCallback: nil)
        let settled = expectation(description: "main queue")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { settled.fulfill() }
        wait(for: [settled], timeout: 20)
        let stored = HTTPCookieStorage.shared.cookies ?? []
        XCTAssertEqual(stored.first { $0.name == "cylCmDate" }?.value, "Wed, 23 Dec 2026 10:00:00 GMT")
        let json = stored.first { $0.name == "cylCmJson" }
        XCTAssertEqual(json?.value, "{\"city\":\"Paris, France\"}")
        XCTAssertEqual(json?.path, "/")
        XCTAssertNotNil(json?.expiresDate, "the attributes after the value are kept")
        module.setCookie(engine!, params: ["cookie": "cylCmJson=x; path=/; max-age=0", CYLJSBridgeEngine.frameURLKey: frame], responseCallback: nil)
        let deleted = expectation(description: "deleted")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { deleted.fulfill() }
        wait(for: [deleted], timeout: 20)
        XCTAssertNil(HTTPCookieStorage.shared.cookies?.first { $0.name == "cylCmJson" }, "max-age=0 deletes it")
    }

    func testANativeCallUsesTheWebViewAddressAndAFramelessPromptCallHasNone() {
        XCTAssertNil(CYLJSBridgeModuleCookie.callerURL(["cookie": "a=1"], engine: engine!), "no web view address yet")
        XCTAssertNil(CYLJSBridgeModuleCookie.callerURL([CYLJSBridgeEngine.frameOriginKey: "null"], engine: engine!), "the deprecated overload: unknown caller")
        XCTAssertEqual(CYLJSBridgeModuleCookie.callerURL([CYLJSBridgeEngine.frameURLKey: "http://a.test/p"], engine: engine!)?.absoluteString, "http://a.test/p")
        let sealed = CYLJSBridgeEngine.sealed(nil, frame: nil)
        XCTAssertEqual(sealed?[CYLJSBridgeEngine.frameOriginKey] as? String, "null")
    }

    // MARK: - header rule for native callers

    func testANativeSetRequestHeaderWithNilRemovesTheHeader() {
        let xhr = makeXHR("GET", url: "http://a.test/x", page: "http://a.test/page")
        xhr.setRequestHeader("X-A", headerValue: "1")
        XCTAssertEqual(xhr.request?.value(forHTTPHeaderField: "X-A"), "1")
        xhr.setRequestHeader("X-A", headerValue: nil)
        XCTAssertNil(xhr.request?.value(forHTTPHeaderField: "X-A"))
    }

    // MARK: - SameSite

    func testAnOpaqueCallerGetsNoStrictOrLaxCookieButAnUnmarkedOne() {
        let lax = HTTPCookie(properties: [.domain: "other.test", .path: "/", .name: "a", .value: "1", .sameSitePolicy: HTTPCookieStringPolicy.sameSiteLax])!
        let plain = HTTPCookie(properties: [.domain: "other.test", .path: "/", .name: "b", .value: "1"])!
        XCTAssertFalse(CYLWebViewCookieManager.sameSiteAllows(lax, targetHost: "api.other.test.", callerHost: "", sameSiteHosts: []))
        XCTAssertFalse(CYLWebViewCookieManager.sameSiteAllows(lax, targetHost: "api.other.test", callerHost: "", sameSiteHosts: []))
        XCTAssertTrue(CYLWebViewCookieManager.sameSiteAllows(plain, targetHost: "api.other.test.", callerHost: "", sameSiteHosts: []))
    }

    func testTheCookieScriptKeepsTheSameSiteMark() {
        let cookie = HTTPCookie(properties: [.domain: "cylss-script.test", .path: "/", .name: "cylSsScript", .value: "1", .sameSitePolicy: HTTPCookieStringPolicy.sameSiteStrict])!
        HTTPCookieStorage.shared.setCookie(cookie)
        defer { HTTPCookieStorage.shared.deleteCookie(cookie) }
        let script = CYLWebViewCookieManager.ajaxCookieScripts()
        XCTAssertTrue(script.contains("cylSsScript=1;domain=") && script.replacingOccurrences(of: "\\/", with: "/").contains("cylss-script.test;path=/;SameSite=Strict;"), "the mark and domain= are both written: \(script.suffix(300))")
    }
}
