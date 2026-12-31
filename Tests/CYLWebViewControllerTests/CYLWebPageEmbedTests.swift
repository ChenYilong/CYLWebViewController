import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] The browser as one embedded page (no tab bar) and the events it reports, in order.
/// [CN] 作为单个嵌入页面的浏览器（无 TabBar）及其按顺序报告的事件。
final class CYLWebPageEmbedTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var browser = CYLWebBrowserViewController()
    private var window: UIWindow?
    private var events: [CYLWebPageEvent] = []
    private var web = CYLWebView(frame: .zero)

    override func setUpWithError() throws {
        try super.setUpWithError()
        CYLWebKitWarmUp.runOnce()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        browser = CYLWebBrowserViewController(navigationStyle: .tabBar)
        browser.showsTabBar = false
        browser.showsSuggestions = false
        browser.searchesTypedText = false
        browser.makeWebView = { CYLWebView(frame: .zero, configuration: cylTestConfiguration()) }
        browser.pageEventHandler = { [weak self] in self?.events.append($0) }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = browser
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        self.window = window
        web = try XCTUnwrap(browser.currentWebView)
        spin(0.3)
        events = []
    }

    override func tearDown() {
        window?.isHidden = true
        window = nil
        server.stop()
        super.tearDown()
    }

    private func spin(_ seconds: TimeInterval) { RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds)) }

    private func waitFor(_ timeout: TimeInterval = 40, _ condition: @escaping () -> Bool) {
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)], timeout: timeout)
    }

    private func url(_ path: String) -> URL { cylTestURL("http://127.0.0.1:\(server.port)\(path)") }

    private var kinds: [CYLWebPageEventKind] { events.map(\.kind) }

    private func count(_ kind: CYLWebPageEventKind) -> Int { kinds.filter { $0 == kind }.count }

    private func loadAndWait(_ address: URL) {
        let before = count(.finished)
        browser.loadPage(address)
        waitFor { self.count(.finished) > before && !self.web.isLoading }
        spin(0.3)
    }

    func testTheEmbeddedPageHasNoTabBarAndFillsTheView() {
        XCTAssertTrue(browser.tabBar.isHidden)
        XCTAssertEqual(web.convert(web.bounds, to: browser.view).maxY, browser.view.bounds.maxY, accuracy: 1)
        browser.showsAddressBar = false
        window?.layoutIfNeeded()
        XCTAssertTrue(browser.addressBar.isHidden)
        XCTAssertEqual(web.convert(web.bounds, to: browser.view).minY, browser.view.safeAreaInsets.top, accuracy: 1)
    }

    func testALoadReportsAddressThenStartedThenOneFinished() throws {
        loadAndWait(url("/page"))
        let address = try XCTUnwrap(kinds.firstIndex(of: .addressChanged))
        let started = try XCTUnwrap(kinds.firstIndex(of: .started))
        let committed = try XCTUnwrap(kinds.firstIndex(of: .pageStarted))
        let finished = try XCTUnwrap(kinds.firstIndex(of: .finished))
        XCTAssertLessThan(address, started)
        XCTAssertLessThan(started, committed)
        XCTAssertLessThan(committed, finished)
        XCTAssertEqual(count(.started), 1)
        XCTAssertEqual(count(.finished), 1)
        XCTAssertEqual(count(.failed), 0)
    }

    func testARefusedConnectionReportsFailedThenExactlyOneFinishedAndBackUncovers() throws {
        loadAndWait(url("/page"))
        let other = CYLLocalHTTPServer()
        XCTAssertTrue(other.start())
        let closed = cylTestURL("http://127.0.0.1:\(other.port)/closed")
        other.stop()
        events = []
        browser.loadPage(closed)
        waitFor { self.count(.failed) == 1 && !self.web.isLoading }
        spin(0.5)
        XCTAssertEqual(count(.finished), 1)
        XCTAssertLessThan(try XCTUnwrap(kinds.firstIndex(of: .failed)), try XCTUnwrap(kinds.firstIndex(of: .finished)))
        XCTAssertEqual(events.first { $0.kind == .failed }?.url, closed.absoluteString)
        events = []
        XCTAssertTrue(browser.goBackInPage())
        spin(0.3)
        XCTAssertEqual(count(.finished), 1)
        XCTAssertEqual(count(.started), 0)
        XCTAssertEqual(events.last { $0.kind == .addressChanged }?.url, url("/page").absoluteString)
        XCTAssertFalse(browser.goBackInPage(), "nothing before the first page")
    }

    func testAStatus503IsAFailedLoadWithOneFinished() {
        server.flakyStatus = 503
        browser.loadPage(url("/flaky"))
        waitFor { self.count(.failed) == 1 && !self.web.isLoading }
        spin(0.5)
        XCTAssertEqual(count(.finished), 1)
        XCTAssertEqual(events.first { $0.kind == .failed }?.failureDescription, "HTTP 503")
        XCTAssertTrue(browser.reloadPage())
    }

    func testStopLoadingReportsOneFinishedAndNoFailure() {
        XCTAssertFalse(browser.stopLoadingPage())
        browser.loadPage(url("/gate"))
        waitFor { self.web.isLoading && self.count(.started) == 1 }
        XCTAssertTrue(browser.stopLoadingPage())
        waitFor { self.count(.finished) == 1 }
        spin(0.5)
        XCTAssertEqual(count(.finished), 1)
        XCTAssertEqual(count(.failed), 0)
        server.releaseGate()
    }

    func testAFragmentChangeReportsTheAddressAndNoNewLoad() {
        loadAndWait(url("/page"))
        events = []
        web.evaluateJavaScript("location.hash = 'two'")
        waitFor { self.events.contains { $0.kind == .addressChanged && $0.url?.hasSuffix("#two") == true } }
        XCTAssertEqual(count(.started), 0)
        XCTAssertEqual(count(.pageStarted), 0)
    }

    func testEveryPageBecomesReadyOnceAlsoAfterBack() throws {
        let engine = try XCTUnwrap(web.cylEngine ?? Optional(CYLJSBridgeEngine.bridge(for: web)))
        var ready = 0
        var firstReady = 0
        engine.pageBridgeReadyCallback = { _ in ready += 1 }
        engine.bridgeReadyCallback = { _ in firstReady += 1 }
        loadAndWait(url("/page"))
        waitFor { ready == 1 }
        loadAndWait(url("/dir/page"))
        waitFor { ready == 2 }
        XCTAssertTrue(browser.goBackInPage())
        waitFor { ready == 3 && !self.web.isLoading }
        spin(1)
        XCTAssertEqual(ready, 3)
        XCTAssertEqual(firstReady, 1, "bridgeReadyCallback stays once per engine")
    }
}

/// [EN] Modules made from closures, next to class modules.
/// [CN] 由闭包构成的模块，以及与类模块的并存。
final class CYLJSBridgeClosureModuleTests: XCTestCase {
    private func engine() -> CYLJSBridgeEngine { CYLJSBridgeEngine.bridge(for: makeWebView()) }

    private func answer(_ engine: CYLJSBridgeEngine, _ module: String, _ method: String, data: [String: Any]? = nil) -> [String: Any]? {
        let done = expectation(description: "\(module).\(method)")
        var result: [String: Any]?
        engine.dispatchCall(module, method: method, data: data) {
            result = $0
            done.fulfill()
        }
        wait(for: [done], timeout: 20)
        return result
    }

    func testAClosureModuleAnswersAMappedAndAnUnknownMethodAnswersNil() {
        let engine = engine()
        engine.moduleRegister.registerModule(name: "script", methods: ["echo"], mapper: ["old": "script.echo"]) { method, params, isSync, callback in
            XCTAssertTrue(isSync)
            callback?(["method": method, "value": params?["value"] ?? ""])
        }
        XCTAssertEqual(answer(engine, "script", "echo", data: ["value": "a"])?["value"] as? String, "a")
        XCTAssertEqual(answer(engine, "script", "old", data: ["value": "b"])?["method"] as? String, "echo")
        XCTAssertNil(answer(engine, "script", "missing"))
    }

    func testBuiltInModulesAreRefusedAndAModuleCanBeRemoved() {
        let engine = engine()
        for name in ["ajax", "cookie", ""] {
            XCTAssertFalse(engine.moduleRegister.registerModule(name: name, methods: ["x"], mapper: nil) { _, _, _, _ in })
        }
        engine.moduleRegister.registerModule(name: "gone", methods: ["x"], mapper: nil) { _, _, _, callback in callback?(["ok": true]) }
        XCTAssertNotNil(answer(engine, "gone", "x"))
        engine.moduleRegister.unregisterClosureModule(name: "gone")
        XCTAssertNil(answer(engine, "gone", "x"))
    }

    func testAClassModuleKeepsItsMethodsAndTheClosureModuleAddsTheRest() {
        let engine = engine()
        engine.moduleRegister.registerModuleClass(CYLNativeHostModule.self)
        engine.moduleRegister.registerModule(name: "host", methods: ["name", "extra"], mapper: nil) { method, _, _, callback in
            callback?(["from": "closure", "method": method])
        }
        XCTAssertEqual(answer(engine, "host", "name")?["from"] as? String, "class")
        XCTAssertEqual(answer(engine, "host", "extra")?["from"] as? String, "closure")
    }
}

private final class CYLNativeHostModule: NSObject, CYLJSBridgeModule {
    static func moduleName() -> String { "host" }

    @objc(name:params:responseCallback:)
    func name(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        responseCallback?(["from": "class"])
    }
}
