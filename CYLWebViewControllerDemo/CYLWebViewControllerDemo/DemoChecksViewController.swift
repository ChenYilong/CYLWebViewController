//
//  DemoChecksViewController.swift
//  CYLWebViewControllerDemo
//
//  [EN] The iOS 17 checks as a CollectionViewClassifyMenu tag list (rules 14 and 18 of docs/instructions/examples.md): one tag
//       per case of `Example-Shared/catalog/cyl_webview_checks.json`, its state in the icon (a check or a cross, shapes
//       differ), the why and the detail in the long press callout. The cases run in the shared page
//       (`Example-Shared/web/checks.html`), which stays on screen in a one-line strip (`?compact`) below the list (a web view that is not on
//       screen runs its timers slowly). The list reads the page's `window.cylChecks`; it knows no case by name.
//  [CN] iOS 17 检查以 CollectionViewClassifyMenu 标签列表展示（docs/instructions/examples.md 规则 14、18）：
//       `Example-Shared/catalog/cyl_webview_checks.json` 的每个用例一个标签，状态用图标（对勾与叉号，形状不同），
//       原因与详情在长按气泡里。用例在共享页面（`Example-Shared/web/checks.html`）中运行，页面留在列表下方的窄条里
//       （不在屏幕上的 WebView 定时器会变慢）。列表读取页面的 `window.cylChecks`，不认识任何具体用例。
//

import CollectionViewClassifyMenu
import UIKit
import WebKit

final class DemoChecksViewController: UIViewController, CYLMenuDataSource {
    private struct CheckCase {
        let id: String
        let title: String
        let why: String
    }

    private struct CheckResult {
        let status: String
        let detail: String
    }

    private let web: WebViewController
    let tagList = CYLTagListView()
    private var groups: [(title: String, cases: [CheckCase])] = []
    /// [EN] Rows shown before the tail control: `foldRows` of the JSON, CVCM's tail control folds the rest. [CN] 尾部控件之前显示的行数：JSON 的 `foldRows`，其余由 CVCM 的尾部控件折叠。
    private var foldRows = 3
    private var results: [String: CheckResult] = [:]
    private var timer: Timer?

    init(url: String) {
        web = WebViewController(url: url)
        super.init(nibName: nil, bundle: nil)
        groups = Self.readGroups()
        foldRows = DemoChecks.checksJSON().flatMap { $0.data(using: .utf8) }.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }.flatMap { $0["foldRows"] as? Int } ?? 3
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    deinit {
        timer?.invalidate()
    }

    /// [EN] The groups and cases of the shared JSON. [CN] 共享 JSON 的分组与用例。
    private static func readGroups() -> [(title: String, cases: [CheckCase])] {
        guard let json = DemoChecks.checksJSON(), let data = json.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let groups = root["groups"] as? [[String: Any]] else { return [] }
        return groups.map { group in
            let items = (group["items"] as? [[String: Any]] ?? []).map {
                CheckCase(id: $0["id"] as? String ?? "", title: $0["title"] as? String ?? "", why: $0["why"] as? String ?? "")
            }
            return (group["title"] as? String ?? "", items)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "iOS 17 checks"
        view.backgroundColor = .systemGroupedBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Run all", style: .plain, target: self, action: #selector(runAll))

        // [EN] CVCM's default style; the only choice is the Liquid Glass background (rule 18). The callout shows the subtitle.
        // [CN] CVCM 的默认样式，唯一的选择是液态玻璃背景（规则 18）；气泡显示副标题。
        var style = tagList.style
        style.backgroundStyle = .liquidGlass
        tagList.style = style
        // [EN] The tail control among the tags folds each group to `foldRows` rows (as the catalog list does). [CN] 标签末尾的尾部控件把每组折叠到 `foldRows` 行（与目录列表一致）。
        tagList.foldControl = CYLMenuFoldControl(position: .tail, content: .icon)
        tagList.defaultVisibleRows = foldRows
        tagList.longPressAction = CYLTagLongPressActions.callout
        tagList.menuDataSource = self
        tagList.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tagList)

        addChild(web)
        web.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web.view)
        web.didMove(toParent: self)
        NSLayoutConstraint.activate([
            web.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            web.view.heightAnchor.constraint(equalToConstant: 56),
            tagList.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            tagList.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            tagList.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            tagList.bottomAnchor.constraint(equalTo: web.view.topAnchor),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.poll() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        timer?.invalidate()
        timer = nil
    }

    @objc private func runAll() {
        results = [:]
        tagList.reloadMenuData()
        web.checksWebView?.evaluateJavaScript("window.cylChecks && window.cylChecks.run()")
    }

    /// [EN] Reads `window.cylChecks` from the page and refreshes the tags when something changed. [CN] 读取页面的 `window.cylChecks`，有变化时刷新标签。
    private func poll() {
        web.checksWebView?.evaluateJavaScript("JSON.stringify(window.cylChecks || null)") { [weak self] value, _ in
            guard let self, let text = value as? String, let data = text.data(using: .utf8),
                  let state = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let list = state["results"] as? [[String: Any]] else { return }
            var fresh: [String: CheckResult] = [:]
            for item in list {
                if let id = item["id"] as? String {
                    fresh[id] = CheckResult(status: item["status"] as? String ?? "", detail: item["detail"] as? String ?? "")
                }
            }
            // [EN] The summary is the navigation title ("23 PASS, 0 FAIL of 23"). [CN] 汇总放在导航标题（“23 PASS, 0 FAIL of 23”）。
            if let summary = state["summary"] as? String {
                title = summary
            }
            for (id, result) in fresh where result.status == "FAIL" && results[id]?.status != "FAIL" {
                NSLog("CYLWebViewDemo check %@ FAIL: %@", id, result.detail)
            }
            if fresh.count != results.count || fresh.mapValues(\.status) != results.mapValues(\.status) {
                results = fresh
                tagList.reloadMenuData()
            }
        }
    }

    private func checkCase(at indexPath: IndexPath) -> CheckCase {
        groups[indexPath.section].cases[indexPath.item]
    }

    // MARK: - CYLMenuDataSource

    func numberOfSectionsInMenu() -> Int {
        groups.count
    }

    func menuNumberOfItems(inSection section: Int) -> Int {
        groups[section].cases.count
    }

    func menuTitle(forSection section: Int) -> String {
        groups[section].title
    }

    @objc(menuTitleForItemAtIndexPath:)
    func menuTitleForItem(at indexPath: IndexPath) -> String {
        let item = checkCase(at: indexPath)
        return "\(item.id) \(item.title)"
    }

    @objc(menuImageForItemAtIndexPath:)
    func menuImageForItem(at indexPath: IndexPath) -> UIImage? {
        // alwaysOriginal keeps the colour: CVCM would otherwise tint the template image with the label colour.
        func icon(_ name: String, _ color: UIColor) -> UIImage? {
            UIImage(systemName: name)?.withTintColor(color, renderingMode: .alwaysOriginal)
        }
        switch results[checkCase(at: indexPath).id]?.status {
        case "PASS": return icon("checkmark.circle.fill", .systemGreen)
        case "FAIL": return icon("xmark.circle.fill", .systemRed)
        default: return icon("circle.dotted", .systemGray)
        }
    }

    @objc(menuSubtitleForItemAtIndexPath:)
    func menuSubtitle(forItemAt indexPath: IndexPath) -> String? {
        let item = checkCase(at: indexPath)
        guard let result = results[item.id] else { return "why: \(item.why)" }
        // [EN] The compared values first: the callout cuts the end, and a failure needs the received value. [CN] 先放比较的值：气泡会截断末尾，失败时需要看到实际收到的值。
        return "\(result.status): \(result.detail)\nwhy: \(item.why)"
    }

    @objc(menuItemIsSelectableAtIndexPath:)
    func menuItemIsSelectable(at indexPath: IndexPath) -> Bool {
        false
    }
}
