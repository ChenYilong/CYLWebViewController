import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] A module of an app that reports what it got: whether the parameters are nil, their keys, and the frame address key.
/// [CN] App 的模块，报告它收到的内容：参数是否为 nil、其键，以及 frame 地址键。
@objc(CYLTestFrameEchoModule)
private final class CYLTestFrameEchoModule: NSObject, CYLJSBridgeModule {
    static func moduleName() -> String { "frameecho" }

    @objc(dump:params:responseCallback:)
    func dump(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        responseCallback?([
            "isNil": params == nil,
            "keys": (params ?? [:]).keys.sorted(),
            "frameURL": (params?[CYLJSBridgeEngine.frameURLKey] as? String) ?? "<absent>",
        ])
    }
}

/// [EN] The address of the calling frame for an app's module (`frameURLKey`), and the origin of the frames of a `file:` page.
/// [CN] App 模块得到的调用方 frame 地址（`frameURLKey`），以及 `file:` 页面中 frame 的源。
final class CYLJSBridgeFrameKeyTests: XCTestCase {
    private let waiter = CYLNavigationWaiter()
    private var server = CYLLocalHTTPServer()
    private var folder: URL?

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        server.answersCORSForEveryRoute = false
        XCTAssertTrue(server.start())
    }

    override func tearDown() {
        server.stop()
        if let folder { try? FileManager.default.removeItem(at: folder) }
        super.tearDown()
    }

    private func waitFor(_ script: String, in webView: WKWebView, until done: (String) -> Bool, seconds: TimeInterval = 60) -> String {
        var value = ""
        let deadline = Date(timeIntervalSinceNow: seconds)
        while !done(value), deadline.timeIntervalSinceNow > 0 {
            value = evaluate(script, in: webView) as? String ?? ""
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
        }
        return value
    }

    // MARK: - ios-1: frames inside a file: page

    /// [EN] A `file:` page with a `srcdoc` and an `about:blank` iframe: both get an answer from a server without CORS headers (as on master);
    ///      a sandboxed `srcdoc` iframe of the same page does not.
    /// [CN] `file:` 页面中带 `srcdoc` 与 `about:blank` iframe：二者都能从不带 CORS 头的服务器得到应答（与 master 一致）；
    ///      同一页面中 sandbox 的 `srcdoc` iframe 则不能。
    func testFramesOfAFilePageAreSameOriginExceptASandboxedOne() throws {
        let probe = "var x = new XMLHttpRequest(); x.open('GET', 'http://127.0.0.1:\(server.port)/page'); x.onloadend = function () { parent.postMessage('NAME|' + x.status, '*'); }; x.send();"
        let html = """
        <html><body>file<script>
        window.cylR = {};
        window.addEventListener('message', function (e) { var p = String(e.data).split('|'); window.cylR[p[0]] = p[1]; });
        </script>
        <iframe id='a' srcdoc="<script>\(probe.replacingOccurrences(of: "NAME", with: "srcdoc"))</script>"></iframe>
        <iframe id='b'></iframe>
        <iframe id='c' sandbox='allow-scripts' srcdoc="<script>\(probe.replacingOccurrences(of: "NAME", with: "sandbox"))</script>"></iframe>
        <script>
        var d = document.getElementById('b').contentWindow.document;
        d.open(); d.write("<script>\(probe.replacingOccurrences(of: "NAME", with: "blank"))<\\/script>"); d.close();
        </script></body></html>
        """
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-frames-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        folder = directory
        let file = directory.appendingPathComponent("index.html")
        try html.write(to: file, atomically: true, encoding: .utf8)

        let webView = makeWebView()
        showInWindow(webView)
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        defer { engine.config.enableAjaxHook = false; withExtendedLifetime(engine) {} }
        webView.navigationDelegate = waiter
        waiter.expectation = expectation(description: "file page")
        webView.loadFileURL(file, allowingReadAccessTo: directory)
        waitForExpectations(timeout: 120)

        let result = waitFor("JSON.stringify(window.cylR)", in: webView) { text in
            text.contains("srcdoc") && text.contains("blank") && text.contains("sandbox")
        }
        let answers = (try? JSONSerialization.jsonObject(with: Data(result.utf8))) as? [String: String] ?? [:]
        XCTAssertEqual(answers["srcdoc"], "200", "a srcdoc frame of a file page is same-origin: \(result)")
        XCTAssertEqual(answers["blank"], "200", "an about:blank frame of a file page is same-origin: \(result)")
        XCTAssertEqual(answers["sandbox"], "0", "a sandboxed frame needs CORS: \(result)")
    }

    // MARK: - ios-3: frameURLKey for an app's module

    func testAnAppModuleGetsTheCallingFramesAddressOnlyForIframes() throws {
        let site = "https://example.com/"
        func frame(_ name: String, _ how: String, _ data: String, sandbox: Bool = false) -> String {
            let script = """
            var done = function (r) { parent.postMessage('\(name)|' + JSON.stringify(r), '*'); };
            var data = \(data);
            if ('\(how)' == 'sync') { done(window.CYLJSBridge.syncCall('frameecho', 'dump', data)); } else { window.CYLJSBridge.call('frameecho', 'dump', data, done); }
            """
            return "<iframe \(sandbox ? "sandbox='allow-scripts'" : "") srcdoc=\"<script>\(script)</script>\"></iframe>"
        }
        let html = """
        <html><body>top<script>
        window.cylR = {};
        window.addEventListener('message', function (e) { var i = String(e.data).indexOf('|'); window.cylR[String(e.data).slice(0, i)] = String(e.data).slice(i + 1); });
        window.CYLJSBridge.call('frameecho', 'dump', {}, function (r) { window.cylR.mainEmpty = JSON.stringify(r); });
        window.CYLJSBridge.call('frameecho', 'dump', undefined, function (r) { window.cylR.mainNone = JSON.stringify(r); });
        window.CYLJSBridge.call('frameecho', 'dump', { cylFrameURL: 'https://evil.example/' }, function (r) { window.cylR.mainForged = JSON.stringify(r); });
        </script>
        \(frame("iframeData", "call", "{ a: 1 }"))
        \(frame("iframeNone", "call", "undefined"))
        \(frame("iframeSync", "sync", "{ a: 1 }"))
        \(frame("iframeSyncNone", "sync", "undefined"))
        \(frame("sandbox", "call", "{ a: 1 }", sandbox: true))
        \(frame("forged", "call", "{ cylFrameURL: 'https://evil.example/' }"))
        </body></html>
        """
        let webView = makeWebView()
        showInWindow(webView)
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.moduleRegister.registerModuleClass(CYLTestFrameEchoModule.self)
        defer { withExtendedLifetime(engine) {} }
        loadHTML(html, baseURL: site, in: webView, waiter: waiter)
        let names = ["mainEmpty", "mainNone", "mainForged", "iframeData", "iframeNone", "iframeSync", "iframeSyncNone", "sandbox", "forged"]
        let result = waitFor("JSON.stringify(window.cylR)", in: webView, until: { text in names.allSatisfy { text.contains("\"\($0)\"") } })
        let answers = (try? JSONSerialization.jsonObject(with: Data(result.utf8))) as? [String: String] ?? [:]
        func answer(_ name: String) -> [String: Any] {
            (try? JSONSerialization.jsonObject(with: Data((answers[name] ?? "{}").utf8))) as? [String: Any] ?? [:]
        }
        // [EN] Main frame: exactly what the page sent; a forged value never gets through. [CN] 主 frame：页面发送的原样内容；伪造的值不会通过。
        XCTAssertEqual(answer("mainEmpty")["isNil"] as? Bool, false, result)
        XCTAssertEqual(answer("mainEmpty")["keys"] as? [String], [], result)
        XCTAssertEqual(answer("mainNone")["isNil"] as? Bool, true, result)
        XCTAssertEqual(answer("mainNone")["frameURL"] as? String, "<absent>", result)
        XCTAssertEqual(answer("mainForged")["frameURL"] as? String, "<absent>", result)
        // [EN] Any other frame: always present, WebKit's address, "null" when unknown. [CN] 其他 frame：总是有该项，为 WebKit 的地址，未知时为 "null"。
        for name in ["iframeData", "iframeNone", "iframeSync", "iframeSyncNone"] {
            XCTAssertEqual(answer(name)["frameURL"] as? String, site, "\(name): \(result)")
            XCTAssertEqual(answer(name)["isNil"] as? Bool, false, "\(name): \(result)")
        }
        XCTAssertEqual(answer("iframeData")["keys"] as? [String], ["a", "cylFrameURL"], result)
        XCTAssertEqual(answer("iframeNone")["keys"] as? [String], ["cylFrameURL"], result)
        // [EN] The page is https: the key `sealed` adds for mixed content (`cylPageIsHTTPS`) never reaches an app's module, and data that was nil stays nil. [CN] 页面是 https：`sealed` 为混合内容添加的键（`cylPageIsHTTPS`）绝不会到达 App 的模块，原本为 nil 的数据仍是 nil。
        for name in ["mainEmpty", "mainNone", "iframeData", "iframeNone", "iframeSync", "iframeSyncNone", "sandbox", "forged"] {
            XCTAssertFalse((answer(name)["keys"] as? [String] ?? []).contains(CYLJSBridgeEngine.pageIsHTTPSKey), "\(name): \(result)")
        }
        XCTAssertEqual(answer("sandbox")["frameURL"] as? String, "null", result)
        XCTAssertEqual(answer("forged")["frameURL"] as? String, site, "a forged value is replaced: \(result)")
    }
}
