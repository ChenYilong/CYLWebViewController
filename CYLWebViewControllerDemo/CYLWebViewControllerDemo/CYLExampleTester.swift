//
//  CYLExampleTester.swift
//  CYLWebViewControllerDemo
//
//  [EN] Behind the Test button at the top right of the browser page (docs/Example-Test-Panel.md): turns the switches of the shared
//       data file into calls of the library's public API, and runs a scenario in the browser page: exactly its `runWith` switches
//       on, its URL in a new page, then every probe. The state of a switch is read back from the library where the library has one.
//  [CN] 浏览器页面右上角“Test”按钮背后的逻辑（docs/Example-Test-Panel.md）：把共用数据文件中的开关变为对库公开 API 的调用，并在浏览器
//       页面中运行场景：恰好开启其 `runWith` 开关，在新页面加载其 URL，然后执行各项检查。库中有状态可读的开关从库中读回。
//

import CYLLocalProxy
import CYLWebViewController
import CYLWebViewControllerCronet
import UIKit
import WebKit

@MainActor
final class CYLExampleTester {
    struct Line {
        let title: String
        let detail: String
        /// [EN] nil: not a pass or a fail (running, note). [CN] nil：既非通过也非失败（运行中、说明）。
        let passed: Bool?
    }

    let data: CYLExampleScenarios
    /// [EN] The demo sites of the Showcase (docs/Example-Showcase.md). [CN] 展示示例。
    private(set) var demos: [CYLShowcaseDemo] = []
    weak var browser: CYLWebBrowserViewController?
    /// [EN] The texts of the input fields, by switch id. [CN] 各输入框的内容，按开关 id。
    var inputs: [String: String] = [:]
    var resultTitle = ""
    var results: [Line] = []
    private(set) var events: [String] = []
    var changed: () -> Void = {}

    /// [EN] The engine switches the user has set; empty: the browser's web views are as without the panel.
    /// [CN] 用户设置过的 engine 开关；为空时浏览器的 WebView 与没有面板时一致。
    private var engineSwitches: [String: Bool] = [:]
    // [EN] The library keeps no "pool on" or "show events" state. [CN] 库中没有“使用复用池”“显示事件”的状态。
    static var usesPool = false
    private static var showsEvents = false
    private static var engineKey: UInt8 = 0
    /// [EN] One chain for every browser: a run or a demo waits until the one before it has put its settings back. [CN] 所有浏览器共用一条链：运行或示例要等前一个恢复完设置。
    static var run: Task<Void, Never>?
    static var runID: UUID?
    /// [EN] While true the panel takes no switch taps and no field edits, as on Android: the restore would undo them. [CN] 为 true 时面板不接受开关点击与输入修改，与 Android 一致：恢复时会撤销它们。
    var isRunning: Bool { Self.runID != nil }
    // [EN] Set and read on the main thread only. [CN] 仅在主线程读写。
    /// [EN] The mapping the demo last gave the proxy: the library has no call that reads it back. [CN] 演示应用最近一次交给代理的映射：库没有读取它的接口。
    nonisolated(unsafe) static var mapping: [String: String] = [:]
    /// [EN] On while the page of a DNS case is made: the web view gets its own data store. [CN] 创建 DNS 用例页面时开启：该 WebView 使用独立的数据存储。
    var isolatesNextPage = false

    /// [EN] Puts the Test button at the top right of `browser`; call before its first page is opened. [CN] 在 `browser` 右上角放置 Test 按钮；需在打开第一个页面之前调用。
    /// [EN] `scripted` false: the launch arguments are not read (the browser of a Showcase demo). [CN] `scripted` 为 false：不读启动参数（展示示例的浏览器）。
    @discardableResult
    static func install(in browser: CYLWebBrowserViewController, scripted: Bool = true) -> CYLExampleTester? {
        guard let json = DemoChecks.sharedFile("cyl_webview_scenarios", "json", "catalog").flatMap({ try? Data(contentsOf: $0) }),
              let data = CYLExampleScenarios(json: json) else { return nil }
        let tester = CYLExampleTester(data: data, browser: browser)
        tester.demos = CYLShowcase.demos(json: json)
        let makeDefault = browser.makeWebView
        browser.makeWebView = { [weak browser] in
            let pooled = usesPool && !tester.isolatesNextPage ? CYLWebViewPool.sharedInstance().dequeueWebView(with: CYLWebView.self, webViewHolder: browser) as? CYLWebView : nil
            let webView = pooled ?? (tester.isolatesNextPage ? Self.isolatedWebView() : makeDefault())
            tester.applyEngineSwitches(to: webView)
            return webView
        }
        // [EN] The button's action keeps the tester alive as long as the browser. [CN] 按钮的 action 让 tester 与浏览器同生命周期。
        let button = UIBarButtonItem(title: data.buttonTitle, image: UIImage(systemName: data.buttonIcon),
                                     primaryAction: UIAction { _ in tester.showPanel() })
        button.accessibilityLabel = data.buttonTitle
        browser.navigationItem.rightBarButtonItem = button
        guard scripted else { return tester }
        // [EN] Scripted runs (screenshots): `-CYLDemoTestPanel YES`, `-CYLDemoRunScenario <id>`, `-CYLDemoHostMapping host=ip`.
        // [CN] 脚本运行（截图）：`-CYLDemoTestPanel YES`、`-CYLDemoRunScenario <id>`、`-CYLDemoHostMapping host=ip`。
        let defaults = UserDefaults.standard
        // [EN] `-CYLDemoShowcase <id>` opens that demo. [CN] `-CYLDemoShowcase <id>` 打开该示例。
        if let id = defaults.string(forKey: "CYLDemoShowcase"), let demo = tester.demos.first(where: { $0.id == id }) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { tester.openShowcase(demo) }
        }
        tester.inputs["hostMapping"] = defaults.string(forKey: "CYLDemoHostMapping")
        // [EN] `-CYLDemoRunScenario` also takes a group name, and a comma separated list runs in order. [CN] `-CYLDemoRunScenario` 也接受分组名，逗号分隔的列表按顺序运行。
        let wanted = CYLExampleScenarios.list(defaults.string(forKey: "CYLDemoRunScenario"))
        if defaults.bool(forKey: "CYLDemoTestPanel") || !wanted.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                tester.showPanel()
                if !wanted.isEmpty { tester.runScripted(wanted) }
            }
        }
        return tester
    }

    // MARK: - Showcase / 展示

    func title(ofSwitch id: String) -> String { data.toggles.first { $0.id == id }?.title ?? id }

    /// [EN] Sets one switch for the banner button; returns why it could not, or nil. [CN] 供横幅按钮设置一个开关；做不到时返回原因。
    func apply(_ id: String, on: Bool) async -> String? { await set(id, on) }

    /// [EN] The demo's switches, every other live switch off, so that the state is known. [CN] 设置示例的开关，其余可用开关全部关闭，使状态已知。
    func prepare(_ demo: CYLShowcaseDemo) async -> String? {
        await Self.stopRun()
        inputs["hostMapping"] = demo.mappingText
        for toggle in data.toggles where toggle.unavailable == nil {
            if let error = await set(toggle.id, demo.switches[toggle.id] == true) { return "\(toggle.title): \(error)" }
        }
        return nil
    }

    /// [EN] Leaves the panel and opens the demo over the browser. [CN] 关闭面板并在浏览器上打开示例。
    func openShowcase(_ demo: CYLShowcaseDemo) {
        guard let browser else { return }
        let open = { [weak self, weak browser] in
            guard let browser else { return }
            Task { @MainActor in
                await Self.stopRun()
                guard let problem = await CYLExampleShowcaseViewController.open(demo, from: browser) else { return }
                guard let self else { return }
                self.report("Showcase", [Line(title: "\(demo.id) did not open", detail: problem, passed: false)])
                self.showPanel()
            }
        }
        Self.run?.cancel()
        if browser.presentedViewController == nil { open() } else { browser.dismiss(animated: true, completion: open) }
    }

    /// [EN] A web view on a new non-persistent data store. WebKit goes on using a connection it already has, so after the baseline case
    ///      github.com loaded without the proxy being asked and the next cases tested nothing.
    /// [CN] 使用全新非持久化数据存储的 WebView。WebKit 会继续使用已有连接，因此基线用例之后 github.com 不经代理就能加载，后面的用例等于没测。
    private static func isolatedWebView() -> CYLWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        CYLOfflinePackage.installRegistered(in: configuration)
        // [EN] `setHostMappings` puts the proxy on the default store only. [CN] `setHostMappings` 只把代理设置到默认数据存储。
        if CYLWebHostMapping.isActive { CYLWebHostMapping.apply(to: configuration.websiteDataStore) }
        return CYLWebView(frame: .zero, configuration: configuration)
    }

    private init(data: CYLExampleScenarios, browser: CYLWebBrowserViewController) {
        self.data = data
        self.browser = browser
    }

    func showPanel() {
        guard let browser, browser.presentedViewController == nil else { return }
        let panel = UINavigationController(rootViewController: CYLExampleTestPanelViewController(tester: self))
        panel.sheetPresentationController?.detents = [.medium(), .large()]
        panel.sheetPresentationController?.selectedDetentIdentifier = .large
        browser.present(panel, animated: true)
    }

    // MARK: - Switches / 开关

    private var engine: CYLJSBridgeEngine? { browser?.currentWebView?.cylEngine }

    func isOn(_ id: String) -> Bool {
        switch id {
        case "ajaxHook": return engine?.config.enableAjaxHook ?? false
        case "cookieSetHook": return engine?.config.enableCookieSetHook ?? false
        case "cookieGetHook": return engine?.config.enableCookieGetHook ?? false
        case "hookIncludedPages": return CYLJSBridgeConfig.ajaxHookIncludedPageRules != ["*"]
        case "hookExcludedPages": return !CYLJSBridgeConfig.ajaxHookExcludedPageRules.isEmpty
        case "cookieHookExcludedPages": return !CYLJSBridgeConfig.cookieHookExcludedPageRules.isEmpty
        case "removeCookiesMissingInWebView": return CYLWebViewCookieManager.removesCookiesMissingInWebView
        case "hostMapping": return CYLWebHostMapping.isActive
        case "cronetTransport": return CYLJSBridgeConfig.ajaxTransport != nil
        case "offlinePackage": return !CYLOfflinePackage.registered.isEmpty
        case "webViewPool": return Self.usesPool
        case "eventLog": return Self.showsEvents
        default: return false
        }
    }

    /// [EN] Sets one switch; returns why it could not, or nil. [CN] 设置一个开关；做不到时返回原因，否则返回 nil。
    private func set(_ id: String, _ on: Bool) async -> String? {
        let rules = CYLExampleScenarios.list(inputs[id])
        switch id {
        case "ajaxHook", "cookieSetHook", "cookieGetHook":
            engineSwitches[id] = on
            if let webView = browser?.currentWebView { applyEngineSwitches(to: webView) }
        case "hookIncludedPages":
            if on && rules.isEmpty { return "type an origin rule, for example https://github.com" }
            CYLJSBridgeConfig.ajaxHookIncludedPageRules = on ? rules : ["*"]
        case "hookExcludedPages":
            if on && rules.isEmpty { return "type an origin rule, for example https://github.com" }
            CYLJSBridgeConfig.ajaxHookExcludedPageRules = on ? rules : []
        case "cookieHookExcludedPages":
            if on && rules.isEmpty { return "type an origin rule, for example https://github.com" }
            CYLJSBridgeConfig.cookieHookExcludedPageRules = on ? rules : []
        case "removeCookiesMissingInWebView":
            CYLWebViewCookieManager.removesCookiesMissingInWebView = on
        case "hostMapping":
            guard on else {
                if CYLWebHostMapping.isActive { CYLWebHostMapping.stop() }
                if let browser { Self.applyProxy(to: browser) }
                return nil
            }
            guard let mappings = CYLExampleScenarios.hostMappings(inputs[id]), !mappings.isEmpty else { return "type host=ip pairs, separated by commas" }
            let started = await withCheckedContinuation { continuation in
                CYLWebHostMapping.setHostMappings(mappings) { continuation.resume(returning: $0) }
            }
            if !started { return "the local proxy did not start" }
            Self.mapping = mappings
            if let browser { Self.applyProxy(to: browser) }
        case "cronetTransport":
            if on { CYLJSBridgeCronet.install() } else { CYLJSBridgeCronet.uninstall() }
        case "offlinePackage":
            if on { DemoChecks.registerOfflinePackage() } else { CYLOfflinePackage.registered = [] }
        case "webViewPool":
            Self.usesPool = on
        case "eventLog":
            Self.showsEvents = on
            if on { installEventHandler() }
        default:
            return "no switch for \(id)"
        }
        return nil
    }

    private func applyEngineSwitches(to webView: CYLWebView) {
        guard !engineSwitches.isEmpty else { return }
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        // [EN] The web view holds its engine weakly: without an owner the bridge is gone at once. It lives as long as the web view.
        // [CN] WebView 只弱引用 engine：没有持有者时 bridge 立即失效。这里让它与 WebView 同生命周期。
        objc_setAssociatedObject(webView, &Self.engineKey, engine, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        if let on = engineSwitches["ajaxHook"] {
            // [EN] The demo's own delegate (its network code) would replace the library's session, which is what is tested here.
            // [CN] 示例自己的 delegate（其网络代码）会替换库的 session，而这里测试的正是后者。
            if on { CYLJSBridgeConfig.ajaxDelegateManager = nil }
            engine.config.enableAjaxHook = on
        }
        if let on = engineSwitches["cookieSetHook"] { engine.config.enableCookieSetHook = on }
        if let on = engineSwitches["cookieGetHook"] { engine.config.enableCookieGetHook = on }
    }

    private func installEventHandler() {
        // [EN] Called on any thread, hence `@Sendable`. [CN] 任意线程回调，因此标注 `@Sendable`。
        CYLJSBridgeConfig.ajaxHookEventHandler = { @Sendable [weak self] event, info in
            let name = event == .requestFailed ? "requestFailed" : (event == .pageSwitchedHook ? "pageSwitchedHook" : "requestFinished")
            let line = "\(name) \(info["url"] ?? "")"
            // [EN] The checks page reads it back (check D1). [CN] 检查页读回它（检查 D1）。
            DemoCheckServer.shared.recordEvent(line)
            Task { @MainActor in
                guard let self, Self.showsEvents else { return }
                self.events.append(line)
                self.changed()
            }
        }
    }

    /// [EN] A tap on a switch tag: sets it and reloads the page when the data says so. [CN] 点击开关标签：设置开关，数据要求时重新加载页面。
    func toggle(_ toggle: CYLExampleToggle, on: Bool) {
        guard !isRunning else { return changed() }
        Task { @MainActor in
            let error = await set(toggle.id, on)
            resultTitle = "Switch"
            let later = toggle.id == "webViewPool" || toggle.id == "offlinePackage"
            results = [Line(title: "\(toggle.title): \(error ?? (on ? "on" : "off"))",
                            detail: error ?? (later ? "holds for the next page made" : "holds from the next load"),
                            passed: error == nil ? nil : false)]
            if error == nil, !later, let browser { Self.reload(browser) }
            changed()
        }
    }

    /// [EN] Return was pressed in a field: applies the new text to a switch that is on. [CN] 输入框按下回车：把新内容应用到已开启的开关。
    func inputSubmitted(_ id: String) {
        if !isRunning, isOn(id), let item = data.toggles.first(where: { $0.id == id }) { toggle(item, on: true) }
    }
}
