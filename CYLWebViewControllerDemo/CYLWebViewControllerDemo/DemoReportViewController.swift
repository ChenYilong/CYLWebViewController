//
//  DemoReportViewController.swift
//  CYLWebViewControllerDemo
//
//  [EN] The shared self-check page (`Example-Shared/web/index.html`) with its results as a CollectionViewClassifyMenu tag
//       list above it (rules 14 and 18 of docs/instructions/examples.md): one tag per check of the page's `report` data, the
//       state in the icon (a check or a cross, shapes differ) and in the long press callout. The page is not changed for it.
//  [CN] 共享自检页面（`Example-Shared/web/index.html`），结果以 CollectionViewClassifyMenu 标签列表显示在其上方
//       （docs/instructions/examples.md 规则 14、18）：页面 `report` 数据中的每项检查一个标签，状态用图标（对勾与叉号，
//       形状不同）与长按气泡表示。页面无需为此修改。
//

import CollectionViewClassifyMenu
import UIKit

final class DemoReportViewController: UIViewController, CYLMenuDataSource {
    private let web: WebViewController
    private let tagList = CYLTagListView()
    private var checks: [(name: String, passed: Bool)] = []
    private var observer: NSObjectProtocol?

    init(url: String) {
        web = WebViewController(url: url)
        super.init(nibName: nil, bundle: nil)
        // [EN] Here and not in viewDidLoad: the page is already loading. Only this page's web view counts.
        // [CN] 在此而非 viewDidLoad 中监听：页面已开始加载。只接收本页面 WebView 的结果。
        observer = NotificationCenter.default.addObserver(forName: .demoSelfCheckReport, object: web.checksWebView, queue: .main) { [weak self] note in
            guard let self, let results = note.userInfo?["results"] as? [String: Bool] else { return }
            checks = results.sorted { $0.key < $1.key }.map { (name: $0.key, passed: $0.value) }
            if isViewLoaded {
                tagList.reloadMenuData()
            }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    deinit {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Web self-check"
        view.backgroundColor = .systemGroupedBackground

        // [EN] CVCM's default style with its Liquid Glass background (rule 18). [CN] CVCM 默认样式与液态玻璃背景（规则 18）。
        var style = tagList.style
        style.backgroundStyle = .liquidGlass
        tagList.style = style
        tagList.longPressAction = CYLTagLongPressActions.callout
        tagList.menuDataSource = self
        tagList.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tagList)

        addChild(web)
        web.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web.view)
        web.didMove(toParent: self)
        NSLayoutConstraint.activate([
            tagList.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            tagList.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            tagList.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            tagList.heightAnchor.constraint(equalToConstant: 180),
            web.view.topAnchor.constraint(equalTo: tagList.bottomAnchor),
            web.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    // MARK: - CYLMenuDataSource

    func numberOfSectionsInMenu() -> Int {
        1
    }

    func menuNumberOfItems(inSection section: Int) -> Int {
        checks.count
    }

    func menuTitle(forSection section: Int) -> String {
        checks.isEmpty ? "Waiting for the page's report" : "\(checks.filter(\.passed).count) of \(checks.count) checks pass"
    }

    @objc(menuTitleForItemAtIndexPath:)
    func menuTitleForItem(at indexPath: IndexPath) -> String {
        checks[indexPath.item].name
    }

    @objc(menuImageForItemAtIndexPath:)
    func menuImageForItem(at indexPath: IndexPath) -> UIImage? {
        // [EN] alwaysOriginal keeps the colour (CVCM tints a template image with the label colour). [CN] alwaysOriginal 保留颜色（CVCM 会用文字颜色给模板图着色）。
        checks[indexPath.item].passed
            ? UIImage(systemName: "checkmark.circle.fill")?.withTintColor(.systemGreen, renderingMode: .alwaysOriginal)
            : UIImage(systemName: "xmark.circle.fill")?.withTintColor(.systemRed, renderingMode: .alwaysOriginal)
    }

    @objc(menuSubtitleForItemAtIndexPath:)
    func menuSubtitle(forItemAt indexPath: IndexPath) -> String? {
        checks[indexPath.item].passed ? "PASS" : "FAIL: the page's log says why"
    }

    @objc(menuItemIsSelectableAtIndexPath:)
    func menuItemIsSelectable(at indexPath: IndexPath) -> Bool {
        false
    }
}
