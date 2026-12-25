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

/// [EN] A module whose `initWithEngine:context:` returns nil: its instance cannot be made (the answer is the code `failed`). [CN] `initWithEngine:context:` 返回 nil 的模块：无法创建其实例（应答的代码为 `failed`）。
@objc(CYLTestFailureInitModule)
private final class CYLTestFailureInitModule: NSObject, CYLJSBridgeModule {
    static func moduleName() -> String { "failinit" }

    @objc(initWithEngine:context:)
    init?(engine: CYLJSBridgeEngine?, context: AnyObject?) { return nil }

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

    /// [EN] The page wraps `_handleMessageFromNative` in every frame and records each raw message that reaches it: the callbacks of the page count answers once a callback is used up, a second
    ///      (late) answer is only seen here. [CN] 页面在每个 frame 中包装 `_handleMessageFromNative` 并记录到达它的每条原始消息：回调用掉之后，页面的回调不再计数，第二次（迟到的）应答只能在这里看到。
    private let wrapper = """
    window.cylRaw = [];
    (function () {
        var bridge = window.CYLJSBridge, original = bridge._handleMessageFromNative;
        bridge._handleMessageFromNative = function (message) { window.cylRaw.push(String(message)); return original.apply(this, arguments); };
    })();
    """

    private func answers(_ html: String, expecting names: [String]) -> (all: [String: Any], raw: [[String: Any]]) {
        let webView = makeWebView()
        showInWindow(webView)
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.moduleRegister.registerModuleClass(CYLTestFailureAnswerModule.self)
        engine.moduleRegister.registerModuleClass(CYLTestFailureInitModule.self)
        loadHTML(html, baseURL: "https://example.com/", in: webView, waiter: waiter)
        let result = waitFor("JSON.stringify(window.cylR)", in: webView, until: { text in names.allSatisfy { text.contains("\"\($0)\"") } })
        // [EN] A late second answer would show up here; the count of every name is read once more after a short wait (the iframe reports its own count after about a second). [CN] 迟到的第二次应答会出现在这里；稍等后再读一次每个名字的计数（iframe 约一秒后报告它自己的计数）。
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 2.0))
        let again = evaluate("JSON.stringify(window.cylR)", in: webView) as? String ?? result
        let rawText = evaluate("JSON.stringify(window.cylRaw || [])", in: webView) as? String ?? "[]"
        withExtendedLifetime(engine) {}
        return (rawObject(again), rawStrings(rawText))
    }

    private func rawObject(_ text: String) -> [String: Any] { (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any] ?? [:] }

    /// [EN] The raw messages as objects (`callbackId`, `frameOrigin`, `data`). [CN] 原始消息转成对象（`callbackId`、`frameOrigin`、`data`）。
    private func rawStrings(_ text: String) -> [[String: Any]] {
        ((try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String])?.compactMap { rawObject($0) } ?? []
    }

    private func perCallbackId(_ raw: [[String: Any]]) -> [String: Int] {
        raw.reduce(into: [:]) { counts, message in counts[message["callbackId"] as? String ?? "?", default: 0] += 1 }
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
        \(wrapper)
        window.CYLJSBridge.call('nosuchmodule', 'x', {}, window.cylGot('module'));
        window.CYLJSBridge.call('failans', 'nosuchmethod', {}, window.cylGot('method'));
        window.CYLJSBridge.call('failans', 'moved', {}, window.cylGot('mapped'));
        window.CYLJSBridge.call('failans', undefined, {}, window.cylGot('nomethod'));
        window.CYLJSBridge.call('failans', '', {}, window.cylGot('emptymethod'));
        window.CYLJSBridge.call('', 'ok', {}, window.cylGot('emptymodule'));
        window.CYLJSBridge.call('failinit', 'ok', {}, window.cylGot('failedinit'));
        window.CYLJSBridge.call('failans', 'ok', {}, window.cylGot('fine'));
        </script></body></html>
        """
        let names = ["module", "method", "mapped", "nomethod", "emptymethod", "emptymodule", "failedinit", "fine"]
        let (all, raw) = answers(html, expecting: names)
        let module = entry(all, "module"), method = entry(all, "method"), mapped = entry(all, "mapped"), nomethod = entry(all, "nomethod"), fine = entry(all, "fine")
        XCTAssertEqual(module.data?["error"] as? String, "moduleNotFound", "\(all)")
        XCTAssertEqual(module.data?["message"] as? String, "nosuchmodule", "\(all)")
        XCTAssertEqual(method.data?["error"] as? String, "methodNotFound", "\(all)")
        XCTAssertEqual(method.data?["message"] as? String, "failans.nosuchmethod", "\(all)")
        XCTAssertEqual(mapped.data?["error"] as? String, "moduleNotFound", "the target of a mapped method does not exist: \(all)")
        XCTAssertEqual(mapped.data?["message"] as? String, "ghostmodule", "\(all)")
        XCTAssertEqual(nomethod.data?["error"] as? String, "moduleNotFound", "a message without a method: \(all)")
        XCTAssertEqual(entry(all, "emptymethod").data?["error"] as? String, "moduleNotFound", "an empty method counts as a missing one: \(all)")
        XCTAssertEqual(entry(all, "emptymodule").data?["error"] as? String, "moduleNotFound", "an empty module counts as a missing one: \(all)")
        XCTAssertEqual(entry(all, "failedinit").data?["error"] as? String, "failed", "a module whose instance cannot be made: \(all)")
        XCTAssertEqual(fine.data?["fine"] as? Bool, true, "a call that can be done is answered as before: \(all)")
        XCTAssertEqual(names.map { entry(all, $0).count }, Array(repeating: 1, count: names.count), "every call reaches its callback once: \(all)")
        // [EN] The raw messages that reached the frame: exactly one for each callbackId (a second answer finds its callback used up, so only the record sees it), all for the page's origin. [CN] 到达该 frame 的原始消息：每个 callbackId 恰好一条（第二次应答时回调已用完，只有这份记录能看到），且都发往页面的源。
        let counts = perCallbackId(raw)
        XCTAssertEqual(counts.count, names.count, "\(raw)")
        XCTAssertTrue(counts.values.allSatisfy { $0 == 1 }, "one message per callbackId: \(counts)")
        XCTAssertTrue(raw.allSatisfy { $0["frameOrigin"] as? String == "https://example.com" }, "\(raw)")
    }

    func testAnIframeOfAnotherOriginGetsTheAnswerOnceAndTheMainFrameDoesNot() {
        let script = "\(wrapper) window.CYLJSBridge.call('nosuchmodule', 'x', {}, function (r) { parent.postMessage('frame|' + JSON.stringify(r), '*'); }); window.setTimeout(function () { parent.postMessage('raw|' + JSON.stringify(window.cylRaw), '*'); }, 1000);"
        let html = """
        <html><body>top<script>
        \(collector)
        \(wrapper)
        window.addEventListener('message', function (e) {
            var s = String(e.data);
            if (s.indexOf('frame|') == 0) { window.cylGot('frame')(JSON.parse(s.slice(6))); }
            if (s.indexOf('raw|') == 0) { window.cylGot('frameraw')({ list: JSON.parse(s.slice(4)) }); }
        });
        </script>
        <iframe sandbox='allow-scripts' srcdoc="<script>\(script.replacingOccurrences(of: "\"", with: "&quot;"))</script>"></iframe>
        </body></html>
        """
        let (all, raw) = answers(html, expecting: ["frame", "frameraw"])
        let frame = entry(all, "frame")
        XCTAssertEqual(frame.data?["error"] as? String, "moduleNotFound", "\(all)")
        XCTAssertEqual(frame.count, 1, "the frame that asked is answered once: \(all)")
        XCTAssertEqual(raw.count, 0, "the main frame gets no message at all: \(raw)")
        let frameRaw = (entry(all, "frameraw").data?["list"] as? [String])?.compactMap { rawObject($0) } ?? []
        XCTAssertEqual(frameRaw.count, 1, "the iframe's own record: one message \(frameRaw)")
        XCTAssertEqual(frameRaw.first?["frameOrigin"] as? String, "null", "the sandboxed frame's origin is the string null: \(frameRaw)")
    }

    func testASynchronousCallThatCannotBeDoneStillGetsNullAndACallWithoutACallbackNoAnswer() {
        let html = """
        <html><body>top<script>
        \(collector)
        \(wrapper)
        var a = window.CYLJSBridge.syncCall('nosuchmodule', 'x', {});
        var b = window.CYLJSBridge.syncCall('failans', 'nosuchmethod', {});
        var c = window.CYLJSBridge.syncCall('failans', 'ok');
        window.cylGot('sync')({ a: a === null, b: b === null, c: !!c && c.fine === true });
        window.CYLJSBridge.call('nosuchmodule', 'x', {});
        window.setTimeout(function () { window.cylGot('later')({}); }, 1000);
        </script></body></html>
        """
        let (all, raw) = answers(html, expecting: ["sync", "later"])
        let sync = entry(all, "sync")
        XCTAssertEqual(sync.data?["a"] as? Bool, true, "a synchronous call of an unknown module returns null: \(all)")
        XCTAssertEqual(sync.data?["b"] as? Bool, true, "a synchronous call of an unknown method returns null: \(all)")
        XCTAssertEqual(sync.data?["c"] as? Bool, true, "a synchronous call that can be done returns its answer: \(all)")
        XCTAssertEqual(entry(all, "later").count, 1, "\(all)")
        XCTAssertEqual(raw.count, 0, "a call without a callback gets no message: \(raw)")
    }
}
