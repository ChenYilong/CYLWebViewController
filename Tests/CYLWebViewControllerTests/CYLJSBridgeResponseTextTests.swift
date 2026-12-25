import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] The text of a hooked answer whose bytes are not valid in UTF-8: the page still gets a text (U+FFFD for the bad bytes, no BOM), and a declared charset keeps working.
/// [CN] 字节在 UTF-8 中不合法的被 hook 应答的文本：页面仍得到文本（坏字节显示为 U+FFFD，没有 BOM），声明了 charset 时照旧。
final class CYLJSBridgeResponseTextTests: XCTestCase {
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

    func testTheTextOfAnAnswerWithBytesThatAreNotUTF8() {
        let webView = makeWebView()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window?.addSubview(webView)
        window?.isHidden = false
        engine = CYLJSBridgeEngine.injectAjaxHook(into: webView)
        let waiter = CYLNavigationWaiter()
        webView.navigationDelegate = waiter
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page")!, in: webView, waiter: waiter)
        func text(_ path: String) -> [Any] {
            evaluate("window.cylText = null; var x = new XMLHttpRequest(); x.open('GET', '\(path)', true); x.onloadend = function () { window.cylText = JSON.stringify([x.status, x.responseText]); }; x.send(null); 1", in: webView)
            let deadline = Date(timeIntervalSinceNow: 60)
            while deadline.timeIntervalSinceNow > 0 {
                if let value = evaluate("window.cylText || ''", in: webView) as? String, !value.isEmpty {
                    return (try? JSONSerialization.jsonObject(with: Data(value.utf8))) as? [Any] ?? []
                }
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
            }
            return []
        }
        let bad = text("/badutf8")
        XCTAssertEqual(bad.first as? Int, 200)
        XCTAssertEqual(bad.last as? String, "ab\u{FFFD}cd", "one bad byte: the text is there, the byte is U+FFFD")
        let bom = text("/bombad")
        XCTAssertEqual(bom.last as? String, "ab\u{FFFD}cd", "a BOM and a bad byte: no BOM in the text")
        let gbk = text("/gbk")
        XCTAssertEqual(gbk.first as? Int, 200)
        XCTAssertTrue((gbk.last as? String)?.contains("\u{FFFD}") == true, "a GBK page that never said so: a text, not nothing: \(gbk)")
        let declared = text("/gbkdeclared")
        XCTAssertEqual(declared.last as? String, "你好", "a declared charset is still decoded with it")
    }
}
