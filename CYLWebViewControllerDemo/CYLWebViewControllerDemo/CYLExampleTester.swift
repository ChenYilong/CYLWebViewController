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
    private weak var browser: CYLWebBrowserViewController?
    /// [EN] The texts of the input fields, by switch id. [CN] 各输入框的内容，按开关 id。
    var inputs: [String: String] = [:]
    private(set) var resultTitle = ""
    private(set) var results: [Line] = []
    private(set) var events: [String] = []
    var changed: () -> Void = {}

    /// [EN] The engine switches the user has set; empty: the browser's web views are as without the panel.
    /// [CN] 用户设置过的 engine 开关；为空时浏览器的 WebView 与没有面板时一致。
    private var engineSwitches: [String: Bool] = [:]
    // [EN] The library keeps no "pool on" or "show events" state. [CN] 库中没有“使用复用池”“显示事件”的状态。
    private static var usesPool = false
    private static var showsEvents = false
    private static var engineKey: UInt8 = 0
    /// [EN] One chain for every browser: a run or a demo waits until the one before it has put its settings back. [CN] 所有浏览器共用一条链：运行或示例要等前一个恢复完设置。
    private static var run: Task<Void, Never>?
    private static var runID: UUID?
    /// [EN] While true the panel takes no switch taps and no field edits, as on Android: the restore would undo them. [CN] 为 true 时面板不接受开关点击与输入修改，与 Android 一致：恢复时会撤销它们。
    var isRunning: Bool { Self.runID != nil }
    /// [EN] The mapping the demo last gave the proxy: the library has no call that reads it back. [CN] 演示应用最近一次交给代理的映射：库没有读取它的接口。
    // [EN] Set and read on the main thread only. [CN] 仅在主线程读写。
    nonisolated(unsafe) static var mapping: [String: String] = [:]
    /// [EN] On while the page of a DNS case is made: the web view gets its own data store. [CN] 创建 DNS 用例页面时开启：该 WebView 使用独立的数据存储。
    private var isolatesNextPage = false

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

    // MARK: - Scenarios / 场景

    func run(_ scenario: CYLExampleScenario) {
        start { _ = await self.perform(scenario) }
    }

    /// [EN] Cancels the earlier run and waits until it has put its settings back, so that it cannot overwrite the next one's.
    /// [CN] 取消上一次运行并等它恢复设置完毕，避免它覆盖下一次运行的设置。
    private func start(_ body: @escaping @MainActor () async -> Void) {
        let earlier = Self.run
        earlier?.cancel()
        let id = UUID()
        Self.runID = id
        watchForLeaving()
        Self.run = Task { @MainActor in
            await earlier?.value
            if !Task.isCancelled { await body() }
            if Self.runID == id { Self.runID = nil }
            changed()
        }
        changed()
    }

    /// [EN] For whoever sets a mapping or switches of its own: cancels the run and waits for its restore. [CN] 供自行设置映射或开关的一方调用：取消运行并等待其恢复完毕。
    static func stopRun() async {
        run?.cancel()
        await run?.value
    }

    /// [EN] A run of a browser that is popped or dismissed (not only covered) is cancelled. [CN] 浏览器被弹出或关闭（而非仅被遮挡）时取消它的运行。
    private func watchForLeaving() {
        guard let browser, !browser.children.contains(where: { $0 is CYLExampleLeaveWatcher }) else { return }
        let watcher = CYLExampleLeaveWatcher()
        watcher.left = { Self.run?.cancel() }
        browser.addChild(watcher)
        watcher.view.frame = .zero
        watcher.view.isUserInteractionEnabled = false
        browser.view.addSubview(watcher.view)
        watcher.didMove(toParent: browser)
    }

    /// [EN] A page whose first load failed has no URL to reload: `retry()`. [CN] 首次加载失败的页面没有可重载的 URL：用 `retry()`。
    static func reload(_ browser: CYLWebBrowserViewController) {
        if browser.pageLoadState.showsFailure { browser.retry() } else { _ = browser.currentWebView?.reload() }
    }

    /// [EN] A page of a DNS case has its own data store: it must follow the proxy, or it keeps a stopped one and loads nothing. [CN] DNS 用例的页面使用独立的数据存储：必须跟随代理，否则会一直指向已停止的代理而无法加载任何页面。
    static func applyProxy(to browser: CYLWebBrowserViewController) {
        for webView in browser.webViews where !webView.configuration.websiteDataStore.isPersistent {
            if CYLWebHostMapping.isActive {
                CYLWebHostMapping.apply(to: webView.configuration.websiteDataStore)
            } else {
                CYLLocalProxy.shared.remove(from: webView.configuration.websiteDataStore)
            }
        }
    }

    /// [EN] Runs scenarios or whole groups one after the other; a group ends with one line per case and its count.
    /// [CN] 依次运行场景或整个分组；分组结束时每个用例一行，并给出计数。
    private func runScripted(_ names: [String]) {
        start { [self] in
            let groups = ["localServerScenarios": data.localServerScenarios, "dnsPollutionCases": data.dnsPollutionCases]
            let all = data.scenarios + data.localServerScenarios + data.dnsPollutionCases
            for name in names {
                if let group = groups[name] {
                    var lines: [Line] = []
                    for scenario in group where scenario.isAutomated {
                        let ok = await perform(scenario)
                        if Task.isCancelled { return }
                        lines.append(Line(title: "\(scenario.id): \(ok ? "PASS" : "FAIL")", detail: resultTitle, passed: ok))
                    }
                    report("\(name): \(lines.filter { $0.passed == true }.count)/\(lines.count) passed, \(group.count - lines.count) not run", lines)
                } else if let scenario = all.first(where: { $0.id == name }) {
                    _ = await perform(scenario)
                }
                if Task.isCancelled { return }
            }
        }
    }

    private func report(_ title: String, _ lines: [Line]) {
        resultTitle = title
        results = lines
        for line in lines { NSLog("CYLWebViewDemo test %@ | %@ | %@", title, line.title, line.detail) }
        changed()
    }

    /// [EN] Returns whether every check passed. [CN] 返回是否每项检查都通过。
    @MainActor
    private func perform(_ scenario: CYLExampleScenario) async -> Bool {
        // [EN] A case's mapping, field text and system-DNS setting hold for this run only; also when it is cancelled.
        // [CN] 用例的映射、输入框内容与系统 DNS 设置只在本次运行有效；运行被取消时也一样。
        let typed = inputs["hostMapping"]
        let fallback = CYLLocalProxy.shared.fallbackToSystemDNS
        let before = CYLWebHostMapping.isActive ? Self.mapping : nil
        let included = CYLJSBridgeConfig.ajaxHookIncludedPageRules
        let excluded = CYLJSBridgeConfig.ajaxHookExcludedPageRules
        let cookieExcluded = CYLJSBridgeConfig.cookieHookExcludedPageRules
        let pool = Self.usesPool
        let passed = await runCase(scenario)
        if Task.isCancelled { report("\(scenario.title): cancelled", []) }
        CYLJSBridgeConfig.ajaxHookIncludedPageRules = included
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = excluded
        CYLJSBridgeConfig.cookieHookExcludedPageRules = cookieExcluded
        Self.usesPool = pool
        inputs["hostMapping"] = typed
        CYLLocalProxy.shared.fallbackToSystemDNS = fallback
        await Self.restoreMapping(before)
        if let browser { Self.applyProxy(to: browser) }
        changed()
        return passed
    }

    /// [EN] The proxy as before a case: stopped, or running with `before`; a new one when the mapping changed, because an open
    ///      tunnel keeps its old address. Returns when it runs. [CN] 代理恢复为用例前的状态：停止，或带 `before` 运行；映射变化时使用新代理，
    ///      因为已打开的隧道保持旧地址。代理运行起来后返回。
    @MainActor
    static func restoreMapping(_ before: [String: String]?) async {
        if CYLWebHostMapping.isActive, before != mapping { CYLWebHostMapping.stop() }
        guard let before else {
            if CYLWebHostMapping.isActive { CYLWebHostMapping.stop() }
            return
        }
        mapping = before
        _ = await withCheckedContinuation { continuation in
            CYLWebHostMapping.setHostMappings(before) { continuation.resume(returning: $0) }
        }
    }

    @MainActor
    private func runCase(_ scenario: CYLExampleScenario) async -> Bool {
        report("\(scenario.title): running", [])
        var notes: [Line] = []
        let local = !scenario.url.contains("://")
        let grouped = data.localServerScenarios.contains { $0.id == scenario.id } || data.dnsPollutionCases.contains { $0.id == scenario.id }
        // [EN] The self-check page needs both cookie hooks on iOS (21 of 23 pass without them). [CN] iOS 上自检页需要两个 cookie hook（不开时 23 项只过 21 项）。
        let runWith = local ? scenario.runWith + ["cookieSetHook", "cookieGetHook"] : scenario.runWith
        let typed = inputs["hostMapping"]
        var address = scenario.url
        if grouped {
            let ip = (typed ?? "").trimmingCharacters(in: .whitespaces)
            var mapping = scenario.mapping
            if scenario.needsRealIP {
                let inAddress = address.contains(CYLExampleScenario.realIP)
                guard let real = CYLExampleScenarios.realMapping(scenario.mapping, typed: ip), !inAddress || CYLExampleScenarios.isIPLiteral(ip) else {
                    return fail(scenario, "not run", "type the real IP in the host mapping field first")
                }
                mapping = real
                if inAddress { address = address.replacingOccurrences(of: CYLExampleScenario.realIP, with: ip.contains(":") ? "[\(ip)]" : ip) }
            }
            if let text = CYLExampleScenarios.caseFieldText(mapping) { inputs["hostMapping"] = text }
            CYLLocalProxy.shared.fallbackToSystemDNS = scenario.fallbackToSystemDNS ?? true
        }
        // [EN] Refused before any switch changes. [CN] 在改动任何开关之前拒绝。
        if runWith.contains("hostMapping"), CYLExampleScenarios.mappingChoice(inputs["hostMapping"]) == .malformed {
            return fail(scenario, "not run", "type host=ip pairs, separated by commas")
        }
        for toggle in data.toggles where toggle.unavailable == nil {
            var on = runWith.contains(toggle.id)
            // [EN] Nothing to map: the case runs with the mapping off and its result says so, as on Android. [CN] 没有可映射的内容：用例在映射关闭状态下运行，结果中注明，与 Android 一致。
            if on, toggle.id == "hostMapping" {
                switch CYLExampleScenarios.mappingChoice(inputs[toggle.id]) {
                case .apply: break
                case .leaveOff:
                    on = false
                    notes.append(Line(title: "hostMapping not applied", detail: "type host=ip pairs, separated by commas", passed: nil))
                case .malformed: break
                }
            }
            // [EN] The engine switches are set even when they read as wanted: the new page must be bridged the same way.
            // [CN] engine 开关即使读数已符合也要设置：新页面须以同样方式桥接。
            if let error = await set(toggle.id, on) { notes.append(Line(title: "\(toggle.id) not applied", detail: error, passed: nil)) }
        }
        if address.contains("{port}") {
            do { try CYLExampleLocalServer.shared.start() } catch { return fail(scenario, "server: FAIL", "\(error)") }
            address = CYLExampleLocalServer.shared.resolve(address)
        }
        if local {
            // [EN] The checks page needs the app's own server (`/echo`, `/setc` …). [CN] 检查页需要 App 内的服务（`/echo`、`/setc` 等）。
            _ = DemoChecks.checksURL()
            address = "http://127.0.0.1:\(DemoCheckServer.shared.port)/?compact&autorun"
        }
        for host in Set(scenario.probes.compactMap(\.host)) { await Self.removeCookies(of: host) }
        guard !Task.isCancelled, let browser, let url = URL(string: address) else { return false }
        isolatesNextPage = data.dnsPollutionCases.contains { $0.id == scenario.id }
        let webView = browser.openPage(url)
        isolatesNextPage = false
        // [EN] Loaded: not loading for a second (scripts that build the page after the load event). [CN] 加载完成：持续一秒不在加载（给 load 事件之后才构建页面的脚本留时间）。
        var quiet = 0
        for _ in 0..<60 where quiet < 2 {
            try? await Task.sleep(for: .milliseconds(500))
            if Task.isCancelled { return false }
            quiet = webView.isLoading ? 0 : quiet + 1
        }
        let loaded = quiet >= 2 && browser.pageLoadState.phase != .failed
        // [EN] A load that must fail: a time out is not the expected failure. [CN] 预期加载失败的用例：超时不算预期的失败。
        if scenario.expectLoadFail {
            let ok = quiet >= 2 && !loaded
            let detail = ok ? "the page did not load, as expected" : quiet >= 2 ? "the page loaded" : "still loading after 30 s"
            report("\(scenario.title): \(ok ? 1 : 0)/1 passed", [Line(title: "load fails: \(ok ? "PASS" : "FAIL")", detail: detail, passed: ok)] + notes)
            return ok
        }
        guard loaded else { return fail(scenario, "load: FAIL", "\(address) did not load in 30 s", notes) }
        var lines: [Line] = []
        if local {
            lines = await selfCheckLines(webView)
            // [EN] Cancelled: an empty list is not a pass. [CN] 已取消：空列表不等于通过。
            if Task.isCancelled { return false }
        } else {
            // [EN] A page can fill its result after the load (a hidden frame, a request still running): a failed check is asked again for
            //      up to 10 s in all. A result that never comes, or is wrong, still fails.
            // [CN] 页面可能在加载完成后才写出结果（隐藏框架、尚未结束的请求）：失败的检查项会重新查询，总计最多 10 秒。一直没有结果或结果错误仍判失败。
            let deadline = Date().addingTimeInterval(10)
            for probe in scenario.probes {
                var result = await line(of: probe, in: webView)
                while result.passed != true, Date() < deadline {
                    try? await Task.sleep(for: .milliseconds(500))
                    if Task.isCancelled { return false }
                    result = await line(of: probe, in: webView)
                }
                lines.append(result)
            }
        }
        // [EN] A case without probes checks the load itself. [CN] 没有检查项的用例，检查的就是加载本身。
        if lines.isEmpty { lines = [Line(title: "load: PASS", detail: "the page loaded", passed: true)] }
        let passed = lines.filter { $0.passed == true }.count
        report("\(scenario.title): \(passed)/\(lines.count) passed", lines + notes)
        return passed == lines.count
    }

    private func fail(_ scenario: CYLExampleScenario, _ title: String, _ detail: String, _ notes: [Line] = []) -> Bool {
        report("\(scenario.title): failed", notes + [Line(title: title, detail: detail, passed: false)])
        return false
    }

    @MainActor
    private func line(of probe: CYLExampleProbe, in webView: CYLWebView) async -> Line {
        var actual: String?
        if probe.place == "native", let host = probe.host {
            // [EN] The app's store is `HTTPCookieStorage`; the library copies the web view's cookies into it.
            // [CN] App 的存储是 `HTTPCookieStorage`；由库把 WebView 的 cookie 复制进去。
            await withCheckedContinuation { continuation in
                CYLWebViewCookieManager.copyWKHTTPCookieStoreToNSHTTPCookieStorage(forWebViewOniOS11: webView) { continuation.resume() }
            }
            let names = URL(string: "https://\(host)").flatMap { HTTPCookieStorage.shared.cookies(for: $0) }?.map(\.name) ?? []
            actual = (try? JSONSerialization.data(withJSONObject: names)).map { String(decoding: $0, as: UTF8.self) }
        } else if let js = probe.js {
            actual = await Self.evaluate("JSON.stringify((\(js)))", in: webView)
        }
        let ok = CYLExampleScenarios.passes(op: probe.op, expected: probe.expected, actualJSON: actual)
        return Line(title: "\(probe.id): \(ok ? "PASS" : "FAIL")",
                    detail: "\(probe.op) \((probe.expected as? [Any])?.map(CYLExampleScenarios.text).joined(separator: ", ") ?? CYLExampleScenarios.text(probe.expected)), got \(actual ?? "nothing")", passed: ok)
    }

    /// [EN] The cases of `web/checks.html`, read from `window.cylChecks`. [CN] `web/checks.html` 的用例，读取自 `window.cylChecks`。
    @MainActor
    private func selfCheckLines(_ webView: CYLWebView) async -> [Line] {
        var state: [String: Any] = [:]
        for _ in 0..<180 {
            if let text = await Self.evaluate("JSON.stringify(window.cylChecks || null)", in: webView),
               let object = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any] {
                state = object
                if state["done"] as? Bool == true { break }
            }
            try? await Task.sleep(for: .milliseconds(500))
            if Task.isCancelled { return [] }
        }
        var lines = (state["results"] as? [[String: Any]] ?? []).map { item in
            let status = item["status"] as? String ?? ""
            return Line(title: "\(item["id"] as? String ?? ""): \(status)", detail: item["detail"] as? String ?? "", passed: status == "PASS")
        }
        if state["done"] as? Bool != true {
            lines.append(Line(title: "checks: FAIL", detail: "not finished in 90 s", passed: false))
        }
        return lines
    }

    @MainActor
    private static func evaluate(_ script: String, in webView: WKWebView) async -> String? {
        await withCheckedContinuation { continuation in
            webView.evaluateJavaScript(script) { value, _ in continuation.resume(returning: value as? String) }
        }
    }

    /// [EN] So that a native probe does not pass on the cookies of an earlier run. [CN] 避免原生检查因上一次运行留下的 cookie 而通过。
    @MainActor
    private static func removeCookies(of host: String) async {
        func belongs(_ cookie: HTTPCookie) -> Bool {
            cookie.domain == host || cookie.domain == ".\(host)" || cookie.domain.hasSuffix(".\(host)")
        }
        let store = WKWebsiteDataStore.default().httpCookieStore
        for cookie in await store.allCookies() where belongs(cookie) { await store.deleteCookie(cookie) }
        HTTPCookieStorage.shared.cookies?.filter(belongs).forEach(HTTPCookieStorage.shared.deleteCookie)
    }
}

/// [EN] An empty child of the browser that says when the screen is left for good. [CN] 浏览器的空子控制器，在页面彻底离开时通知。
private final class CYLExampleLeaveWatcher: UIViewController {
    var left: () -> Void = {}

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        var controller: UIViewController? = parent
        while let current = controller {
            if current.isMovingFromParent || current.isBeingDismissed { return left() }
            controller = current.parent
        }
    }
}
