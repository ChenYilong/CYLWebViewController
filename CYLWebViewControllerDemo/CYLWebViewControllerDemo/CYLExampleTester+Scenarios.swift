//
//  CYLExampleTester+Scenarios.swift
//  CYLWebViewControllerDemo
//
//  [EN] Runs the scenarios of `CYLExampleTester` (docs/Example-Test-Panel.md). [CN] 运行 `CYLExampleTester` 的场景。
//

import CYLLocalProxy
import CYLWebViewController
import UIKit
import WebKit

extension CYLExampleTester {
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
    func runScripted(_ names: [String]) {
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

    func report(_ title: String, _ lines: [Line]) {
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
        let local = !scenario.url.contains("://")
        // [EN] The self-check page needs both cookie hooks on iOS (21 of 23 pass without them). [CN] iOS 上自检页需要两个 cookie hook（不开时 23 项只过 21 项）。
        let runWith = local ? scenario.runWith + ["cookieSetHook", "cookieGetHook"] : scenario.runWith
        var address = scenario.url
        let grouped = data.localServerScenarios.contains { $0.id == scenario.id } || data.dnsPollutionCases.contains { $0.id == scenario.id }
        if grouped, let problem = prepareGroupedCase(scenario, address: &address) { return fail(scenario, "not run", problem) }
        // [EN] Refused before any switch changes. [CN] 在改动任何开关之前拒绝。
        if runWith.contains("hostMapping"), CYLExampleScenarios.mappingChoice(inputs["hostMapping"]) == .malformed {
            return fail(scenario, "not run", "type host=ip pairs, separated by commas")
        }
        let notes = await applySwitches(runWith)
        do { address = try servedAddress(address, local: local) } catch { return fail(scenario, "server: FAIL", "\(error)") }
        for host in Set(scenario.probes.compactMap(\.host)) { await Self.removeCookies(of: host) }
        guard !Task.isCancelled, let browser, let url = URL(string: address) else { return false }
        isolatesNextPage = data.dnsPollutionCases.contains { $0.id == scenario.id }
        let webView = browser.openPage(url)
        isolatesNextPage = false
        guard let quiet = await quietPolls(webView) else { return false }
        let loaded = quiet >= 2 && browser.pageLoadState.phase != .failed
        if scenario.expectLoadFail { return reportExpectedFailure(scenario, quiet: quiet, loaded: loaded, notes) }
        guard loaded else { return fail(scenario, "load: FAIL", "\(address) did not load in 30 s", notes) }
        guard let lines = await resultLines(scenario, in: webView, local: local) else { return false }
        let passed = lines.filter { $0.passed == true }.count
        report("\(scenario.title): \(passed)/\(lines.count) passed", lines + notes)
        return passed == lines.count
    }

    /// [EN] The mapping, field text and system-DNS setting of a case of a group; returns why the case cannot run, or nil. [CN] 分组用例的映射、输入框内容与系统 DNS 设置；无法运行时返回原因，否则返回 nil。
    private func prepareGroupedCase(_ scenario: CYLExampleScenario, address: inout String) -> String? {
        let ip = (inputs["hostMapping"] ?? "").trimmingCharacters(in: .whitespaces)
        var mapping = scenario.mapping
        if scenario.needsRealIP {
            let inAddress = address.contains(CYLExampleScenario.realIP)
            guard let real = CYLExampleScenarios.realMapping(scenario.mapping, typed: ip), !inAddress || CYLExampleScenarios.isIPLiteral(ip) else {
                return "type the real IP in the host mapping field first"
            }
            mapping = real
            if inAddress { address = address.replacingOccurrences(of: CYLExampleScenario.realIP, with: ip.contains(":") ? "[\(ip)]" : ip) }
        }
        if let text = CYLExampleScenarios.caseFieldText(mapping) { inputs["hostMapping"] = text }
        CYLLocalProxy.shared.fallbackToSystemDNS = scenario.fallbackToSystemDNS ?? true
        return nil
    }

    /// [EN] Sets every live switch for a case; returns the notes of the result. [CN] 为用例设置所有可用开关；返回结果中的说明。
    private func applySwitches(_ runWith: [String]) async -> [Line] {
        var notes: [Line] = []
        for toggle in data.toggles where toggle.unavailable == nil {
            var on = runWith.contains(toggle.id)
            // [EN] Nothing to map: the case runs with the mapping off and its result says so, as on Android. [CN] 没有可映射的内容：用例在映射关闭状态下运行，结果中注明，与 Android 一致。
            if on, toggle.id == "hostMapping", CYLExampleScenarios.mappingChoice(inputs[toggle.id]) == .leaveOff {
                on = false
                notes.append(Line(title: "hostMapping not applied", detail: "type host=ip pairs, separated by commas", passed: nil))
            }
            // [EN] The engine switches are set even when they read as wanted: the new page must be bridged the same way.
            // [CN] engine 开关即使读数已符合也要设置：新页面须以同样方式桥接。
            if let error = await apply(toggle.id, on: on) { notes.append(Line(title: "\(toggle.id) not applied", detail: error, passed: nil)) }
        }
        return notes
    }

    /// [EN] The address to open: the local server's port filled in, or the app's checks page. [CN] 要打开的地址：填入本地服务端口，或使用 App 的检查页。
    private func servedAddress(_ address: String, local: Bool) throws -> String {
        var address = address
        if address.contains("{port}") {
            try CYLExampleLocalServer.shared.start()
            address = CYLExampleLocalServer.shared.resolve(address)
        }
        if local {
            // [EN] The checks page needs the app's own server (`/echo`, `/setc` …). [CN] 检查页需要 App 内的服务（`/echo`、`/setc` 等）。
            _ = DemoChecks.checksURL()
            address = "http://127.0.0.1:\(DemoCheckServer.shared.port)/?compact&autorun"
        }
        return address
    }

    /// [EN] Loaded: not loading for a second (scripts that build the page after the load event). Returns how many polls in a row were quiet, nil when cancelled.
    /// [CN] 加载完成：持续一秒不在加载（给 load 事件之后才构建页面的脚本留时间）。返回连续静默的轮询次数，取消时返回 nil。
    private func quietPolls(_ webView: CYLWebView) async -> Int? {
        var quiet = 0
        for _ in 0..<60 where quiet < 2 {
            try? await Task.sleep(for: .milliseconds(500))
            if Task.isCancelled { return nil }
            quiet = webView.isLoading ? 0 : quiet + 1
        }
        return quiet
    }

    /// [EN] A load that must fail: a time out is not the expected failure. [CN] 预期加载失败的用例：超时不算预期的失败。
    private func reportExpectedFailure(_ scenario: CYLExampleScenario, quiet: Int, loaded: Bool, _ notes: [Line]) -> Bool {
        let ok = quiet >= 2 && !loaded
        let detail = ok ? "the page did not load, as expected" : quiet >= 2 ? "the page loaded" : "still loading after 30 s"
        report("\(scenario.title): \(ok ? 1 : 0)/1 passed", [Line(title: "load fails: \(ok ? "PASS" : "FAIL")", detail: detail, passed: ok)] + notes)
        return ok
    }

    /// [EN] The checks of a loaded page; nil when cancelled. [CN] 已加载页面的检查结果；取消时返回 nil。
    private func resultLines(_ scenario: CYLExampleScenario, in webView: CYLWebView, local: Bool) async -> [Line]? {
        var lines: [Line] = []
        if local {
            lines = await selfCheckLines(webView)
            // [EN] Cancelled: an empty list is not a pass. [CN] 已取消：空列表不等于通过。
            if Task.isCancelled { return nil }
        } else {
            // [EN] A page can fill its result after the load (a hidden frame, a request still running): a failed check is asked again for
            //      up to 10 s in all. A result that never comes, or is wrong, still fails.
            // [CN] 页面可能在加载完成后才写出结果（隐藏框架、尚未结束的请求）：失败的检查项会重新查询，总计最多 10 秒。一直没有结果或结果错误仍判失败。
            let deadline = Date().addingTimeInterval(10)
            for probe in scenario.probes {
                var result = await line(of: probe, in: webView)
                while result.passed != true, Date() < deadline {
                    try? await Task.sleep(for: .milliseconds(500))
                    if Task.isCancelled { return nil }
                    result = await line(of: probe, in: webView)
                }
                lines.append(result)
            }
        }
        // [EN] A case without probes checks the load itself. [CN] 没有检查项的用例，检查的就是加载本身。
        if lines.isEmpty { lines = [Line(title: "load: PASS", detail: "the page loaded", passed: true)] }
        return lines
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
            actual = (try? JSONSerialization.data(withJSONObject: names)).flatMap { String(bytes: $0, encoding: .utf8) }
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
