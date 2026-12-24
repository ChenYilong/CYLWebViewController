import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] Frames without an origin (sandboxed `srcdoc`) share the origin part of the dispatcher's request key; only the random start of each document's id
///      keeps their requests apart. With the real hook script: each frame gets its own answer, and an abort in one frame does not end the request of another.
/// [CN] 没有源的 frame（sandbox 的 `srcdoc`）共用 dispatcher 请求键中的源部分；只有每个文档 id 的随机起点把它们的请求分开。
///      用真实的 hook 脚本：每个 frame 得到自己的应答，一个 frame 的 abort 不会结束另一个 frame 的请求。
final class CYLJSBridgeFrameRequestKeyTests: XCTestCase {
    private let waiter = CYLNavigationWaiter()
    private var server = CYLLocalHTTPServer()
    private var window: UIWindow?
    private var engine: CYLJSBridgeEngine?

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
    }

    override func tearDown() {
        engine?.config.enableAjaxHook = false
        engine = nil
        window?.isHidden = true
        window = nil
        server.stop()
        super.tearDown()
    }

    func testRequestsOfTwoSandboxedFramesStayApart() {
        let webView = makeWebView()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window?.addSubview(webView)
        window?.isHidden = false
        engine = CYLJSBridgeEngine.injectAjaxHook(into: webView)
        // [EN] Frame A and C wait for their answers (the server answers /slow after 3 s); frame B sends the same request and aborts it after 300 ms.
        // [CN] frame A 与 C 等待各自的应答（服务器 3 秒后应答 /slow）；frame B 发出同样的请求并在 300 毫秒后中止。
        func frame(_ name: String, path: String, abort: Bool) -> String {
            let script = """
            var x = new XMLHttpRequest(); x.open('GET', 'http://127.0.0.1:\(server.port)\(path)'); \
            x.onloadend = function () { parent.postMessage('\(name)|' + x.status + '|' + x.responseText, '*'); }; \
            x.send(); \(abort ? "setTimeout(function () { x.abort(); }, 300);" : "")
            """
            return "<iframe sandbox='allow-scripts' srcdoc=\"<script>\(script)</script>\"></iframe>"
        }
        let html = """
        <html><body><script>window.cylMsgs = []; window.addEventListener('message', function (e) { window.cylMsgs.push(e.data); });</script>
        \(frame("A", path: "/slow", abort: false))\(frame("B", path: "/slow", abort: true))\(frame("C", path: "/landing", abort: false))
        </body></html>
        """
        loadHTML(html, baseURL: "http://127.0.0.1:\(server.port)/", in: webView, waiter: waiter)
        var messages = [String]()
        let deadline = Date(timeIntervalSinceNow: 60)
        while deadline.timeIntervalSinceNow > 0 {
            messages = (evaluate("window.cylMsgs.join('~')", in: webView) as? String ?? "").components(separatedBy: "~").filter { !$0.isEmpty }
            if messages.count >= 3 { break }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
        }
        XCTAssertTrue(messages.contains("A|200|slow"), "frame A gets its own answer: \(messages)")
        XCTAssertTrue(messages.contains("C|200|landing:GET:"), "frame C gets its own answer: \(messages)")
        XCTAssertTrue(messages.contains { $0.hasPrefix("B|0|") }, "frame B's request ended by its own abort: \(messages)")
    }
}
