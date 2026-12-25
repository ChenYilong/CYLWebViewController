//
//  DemoChecks.swift
//  CYLWebViewControllerDemo
//
//  [EN] The two test rows for a real device: the iOS 17 checks page (body, redirect, cookie, events, served by the
//       app itself) and an offline package (`CYLOfflinePackage`, scheme `cyl-offline://`).
//  [CN] 真机测试的两个条目：iOS 17 检查页（body、重定向、cookie、事件，由 App 自己提供服务）与离线包
//       （`CYLOfflinePackage`，scheme 为 `cyl-offline://`）。
//

import CYLWebViewController
import Foundation

enum DemoChecks {
    /// [EN] Starts the server, sets one cookie only the app knows, and returns the page URL. [CN] 启动服务，设置一个只有 App 知道的 cookie，返回页面 URL。
    static func checksURL() -> String {
        let server = DemoCheckServer.shared
        server.startIfNeeded()
        // [EN] What the native Ajax hook reports goes to the page's `/events` (check D1). [CN] 原生 Ajax hook 的上报写入页面的 `/events`（检查 D1）。
        CYLJSBridgeConfig.ajaxHookEventHandler = { event, info in
            let name = event == .requestFailed ? "requestFailed" : (event == .pageSwitchedHook ? "pageSwitchedHook" : "event\(event.rawValue)")
            server.recordEvent("\(name) \(info["url"] ?? "")")
        }
        // [EN] This row tests the library's own session, not the demo's network code. [CN] 本条目测试库自带的 session，而不是示例的网络代码。
        CYLJSBridgeConfig.ajaxDelegateManager = nil
        for host in ["127.0.0.1", mappedHost] {
            if let cookie = HTTPCookie(properties: [.name: "cylNative", .value: "1", .domain: host, .path: "/"]) {
                HTTPCookieStorage.shared.setCookie(cookie)
            }
        }
        return "http://127.0.0.1:\(server.port)/\(autorun)"
    }

    /// [EN] The shared files of `Example-Shared` (a folder reference of the app target, never a copy): the page and the JSON
    ///      that controls it. [CN] `Example-Shared` 中的共享文件（App target 的文件夹引用，不是副本）：页面与控制它的 JSON。
    static func sharedFile(_ name: String, _ ext: String, _ folder: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Example-Shared/\(folder)")
    }

    static func checksJSON() -> String? {
        sharedFile("cyl_webview_checks", "json", "catalog").flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }

    /// [EN] The shared page with the JSON put into `#cyl-checks`. [CN] 共享页面，JSON 放入 `#cyl-checks`。
    static func pageHTML() -> String? {
        guard let url = sharedFile("checks", "html", "web"), let html = try? String(contentsOf: url, encoding: .utf8),
              let json = checksJSON() else { return nil }
        let safe = json.replacingOccurrences(of: "</", with: "<\\/")
        return html.replacingOccurrences(of: "<script id=\"cyl-checks\" type=\"application/json\"></script>",
                                         with: "<script id=\"cyl-checks\" type=\"application/json\">\(safe)</script>")
    }

    /// [EN] `-CYLDemoAutoRun YES` runs the checks when the page loads. [CN] `-CYLDemoAutoRun YES` 在页面加载时自动运行检查。
    ///      The page is asked for `compact`: the list is the native tag list, the page shows one status line.
    private static var autorun: String { UserDefaults.standard.bool(forKey: "CYLDemoAutoRun") ? "?compact&autorun" : "?compact" }

    static let mappedHost = "cyl-check.invalid"

    /// [EN] The same page, but its host does not exist: `CYLWebHostMapping` maps it to 127.0.0.1, so the page and every
    ///      request of the bridge only work through the iOS 17 proxy. [CN] 同一个页面，但域名并不存在：由
    ///      `CYLWebHostMapping` 映射到 127.0.0.1，页面与桥接的每个请求只有经过 iOS 17 代理才能工作。
    static func mappedChecksURL(completion: @escaping (String) -> Void) {
        _ = checksURL()
        Task { @MainActor in
            await CYLExampleTester.stopRun()
            CYLExampleTester.mapping = [mappedHost: "127.0.0.1"]
            CYLWebHostMapping.setHostMappings([mappedHost: "127.0.0.1"]) { _ in
                completion("http://\(mappedHost):\(DemoCheckServer.shared.port)/\(autorun)")
            }
        }
    }

    /// [EN] Writes the package (`shop.example.com`) and registers it; call before the first web view is made.
    /// [CN] 写出离线包（`shop.example.com`）并注册；需在创建第一个 WebView 之前调用。
    static func registerOfflinePackage() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-demo-package")
        let site = root.appendingPathComponent("shop.example.com")
        try? FileManager.default.createDirectory(at: site, withIntermediateDirectories: true)
        let index = """
        <!DOCTYPE html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
        <title>Offline package</title><style>body{font:15px -apple-system;margin:14px}.PASS{color:#0a7d2c}.FAIL{color:#c00}</style></head>
        <body><h2>Offline package</h2>
        <p>Origin: <b id="o"></b>. This page and its files come from the app (no network).</p><div id="out"></div>
        <script>
        document.getElementById('o').textContent = location.origin;
        function line(t, ok) { var d = document.createElement('div'); d.className = ok ? 'PASS' : 'FAIL'; d.textContent = (ok ? 'PASS ' : 'FAIL ') + t; document.getElementById('out').appendChild(d); }
        line('page itself loaded from the package', true);
        fetch('/data.json').then(function (r) { return r.text(); }).then(function (t) { line('fetch /data.json = ' + t, t.indexOf('package') > 0); });
        var x = new XMLHttpRequest(); x.open('GET', '/data.json'); x.onloadend = function () { line('XHR /data.json status ' + x.status + ' type ' + x.getResponseHeader('Content-Type'), x.status === 200); }; x.send();
        fetch('/missing.json').then(function (r) { line('a file not in the package: status ' + r.status + ' (404 expected, no network fallback in this demo)', r.status === 404); });
        </script></body></html>
        """
        try? index.write(to: site.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        try? "{\"from\":\"package\"}".write(to: site.appendingPathComponent("data.json"), atomically: true, encoding: .utf8)
        let package = CYLOfflinePackage(scheme: "cyl-offline", directory: root)
        package.fallsBackToNetwork = false
        CYLOfflinePackage.registered = [package]
    }
}
