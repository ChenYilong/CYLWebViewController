import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] An app module with one method, and a mapping whose target module does not exist.
/// [CN] 带一个方法的 App 模块，以及一个目标模块不存在的映射。
@objc(CYLTestFailureAnswerModule)
private final class CYLTestFailureAnswerModule: NSObject, CYLJSBridgeModule {
    static func moduleName() -> String { "failans" }

    @objc static func methodInvokeMapper() -> [String: String] { ["moved": "ghostmodule.moved"] }

    @objc(ok:params:responseCallback:)
    func ok(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        responseCallback?(["fine": true])
    }
}

/// [EN] A page call that cannot be done is answered with `{"error": code, "message": text}` (docs/CrossPlatform.md, "Failures"); before, the page waited for ever.
///      A synchronous call keeps its null answer. [CN] 无法完成的页面调用以 `{"error": 代码, "message": 文本}` 应答（docs/CrossPlatform.md，"Failures"）；以前页面会一直等待。同步调用仍得到 null。
final class CYLJSBridgeFailureAnswerTests: XCTestCase {
    private let waiter = CYLNavigationWaiter()

    private func waitFor(_ script: String, in webView: WKWebView, until done: (String) -> Bool, seconds: TimeInterval = 60) -> String {
        var value = ""
        let deadline = Date(timeIntervalSinceNow: seconds)
        while !done(value), deadline.timeIntervalSinceNow > 0 {
            value = evaluate(script, in: webView) as? String ?? ""
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
        }
        return value
    }

    private func answers(_ html: String, expecting names: [String]) -> [String: Any] {
        let webView = makeWebView()
        showInWindow(webView)
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.moduleRegister.registerModuleClass(CYLTestFailureAnswerModule.self)
        loadHTML(html, baseURL: "https://example.com/", in: webView, waiter: waiter)
        let result = waitFor("JSON.stringify(window.cylR)", in: webView, until: { text in names.allSatisfy { text.contains("\"\($0)\"") } })
        // [EN] A late second answer would show up here; the count of every name is read once more after a short wait.
        // [CN] 迟到的第二次应答会出现在这里；稍等后再读一次每个名字的计数。
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.5))
        let again = evaluate("JSON.stringify(window.cylR)", in: webView) as? String ?? result
        withExtendedLifetime(engine) {}
        return (try? JSONSerialization.jsonObject(with: Data(again.utf8))) as? [String: Any] ?? [:]
    }

    private func entry(_ all: [String: Any], _ name: String) -> (count: Int, data: [String: Any]?) {
        let e = all[name] as? [String: Any]
        return (e?["n"] as? Int ?? 0, e?["d"] as? [String: Any])
    }

    private let collector = """
    window.cylR = {};
    window.cylGot = function (name) { return function (r) { var e = window.cylR[name] || { n: 0 }; e.n += 1; e.d = r; window.cylR[name] = e; }; };
    """

    func testAPageCallThatCannotBeDoneIsAnsweredWithTheErrorAndItsText() {
        let html = """
        <html><body>top<script>
        \(collector)
        window.CYLJSBridge.call('nosuchmodule', 'x', {}, window.cylGot('module'));
        window.CYLJSBridge.call('failans', 'nosuchmethod', {}, window.cylGot('method'));
        window.CYLJSBridge.call('failans', 'moved', {}, window.cylGot('mapped'));
        window.CYLJSBridge.call('failans', undefined, {}, window.cylGot('nomethod'));
        window.CYLJSBridge.call('failans', 'ok', {}, window.cylGot('fine'));
        </script></body></html>
        """
        let all = answers(html, expecting: ["module", "method", "mapped", "nomethod", "fine"])
        let module = entry(all, "module"), method = entry(all, "method"), mapped = entry(all, "mapped"), nomethod = entry(all, "nomethod"), fine = entry(all, "fine")
        XCTAssertEqual(module.data?["error"] as? String, "moduleNotFound", "\(all)")
        XCTAssertEqual(module.data?["message"] as? String, "nosuchmodule", "\(all)")
        XCTAssertEqual(method.data?["error"] as? String, "methodNotFound", "\(all)")
        XCTAssertEqual(method.data?["message"] as? String, "failans.nosuchmethod", "\(all)")
        XCTAssertEqual(mapped.data?["error"] as? String, "moduleNotFound", "the target of a mapped method does not exist: \(all)")
        XCTAssertEqual(mapped.data?["message"] as? String, "ghostmodule", "\(all)")
        XCTAssertEqual(nomethod.data?["error"] as? String, "moduleNotFound", "a message without a method: \(all)")
        XCTAssertEqual([module.count, method.count, mapped.count, nomethod.count, fine.count], [1, 1, 1, 1, 1], "every call is answered exactly once: \(all)")
        XCTAssertEqual(fine.data?["fine"] as? Bool, true, "a call that can be done is answered as before: \(all)")
    }

    func testAnIframeOfAnotherOriginGetsTheAnswerOnceAndTheMainFrameDoesNot() {
        let script = "window.CYLJSBridge.call('nosuchmodule', 'x', {}, function (r) { parent.postMessage('frame|' + JSON.stringify(r), '*'); });"
        let html = """
        <html><body>top<script>
        \(collector)
        window.addEventListener('message', function (e) { var s = String(e.data); if (s.indexOf('frame|') == 0) { window.cylGot('frame')(JSON.parse(s.slice(6))); } });
        </script>
        <iframe sandbox='allow-scripts' srcdoc="<script>\(script)</script>"></iframe>
        </body></html>
        """
        let all = answers(html, expecting: ["frame"])
        let frame = entry(all, "frame")
        XCTAssertEqual(frame.data?["error"] as? String, "moduleNotFound", "\(all)")
        XCTAssertEqual(frame.count, 1, "the frame that asked is answered once: \(all)")
    }

    func testASynchronousCallThatCannotBeDoneStillGetsNullAndACallWithoutACallbackNoAnswer() {
        let html = """
        <html><body>top<script>
        \(collector)
        var a = window.CYLJSBridge.syncCall('nosuchmodule', 'x', {});
        var b = window.CYLJSBridge.syncCall('failans', 'nosuchmethod', {});
        window.cylGot('sync')({ a: a === null, b: b === null });
        window.CYLJSBridge.call('nosuchmodule', 'x', {});
        window.setTimeout(function () { window.cylGot('later')({}); }, 1000);
        </script></body></html>
        """
        let all = answers(html, expecting: ["sync", "later"])
        let sync = entry(all, "sync")
        XCTAssertEqual(sync.data?["a"] as? Bool, true, "a synchronous call of an unknown module returns null: \(all)")
        XCTAssertEqual(sync.data?["b"] as? Bool, true, "a synchronous call of an unknown method returns null: \(all)")
        XCTAssertEqual(entry(all, "later").count, 1, "\(all)")
    }
}
