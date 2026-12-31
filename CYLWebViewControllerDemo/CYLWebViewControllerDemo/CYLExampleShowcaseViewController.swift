//
//  CYLExampleShowcaseViewController.swift
//  CYLWebViewControllerDemo
//
//  [EN] The Showcase of the Test panel (docs/Example-Showcase.md): the card of one demo, and the demo itself with the
//       "What to look at" banner above the page. A `sideBySide` demo shows two web views at once, hook ON and hook OFF.
//  [CN] 测试面板中的展示（docs/Example-Showcase.md）：单个示例的卡片，以及页面上方带“看什么”横幅的示例本身。
//       `sideBySide` 示例同时显示两个 WebView：hook 开启与关闭。
//

import CollectionViewClassifyMenu
import CYLWebViewController
import UIKit
import WebKit

private var cylShowcaseChinese: Bool { Locale.preferredLanguages.first?.hasPrefix("zh") ?? false }

private func cylShowcaseLabel(_ text: String, style: UIFont.TextStyle, color: UIColor = .label) -> UILabel {
    let label = UILabel()
    label.text = text
    label.font = .preferredFont(forTextStyle: style)
    label.adjustsFontForContentSizeCategory = true
    label.textColor = color
    label.numberOfLines = 0
    return label
}

/// [EN] A tag list that only shows: its height is its content's. [CN] 只用于显示的标签列表：高度即内容高度。
private final class CYLExampleReadOnlyTags: UIView, CYLMenuDataSource {
    private let tagList = CYLTagListView()
    private let title: String
    private let tags: [(name: String, on: Bool)]

    init(title: String, tags: [(name: String, on: Bool)]) {
        self.title = title
        self.tags = tags
        super.init(frame: .zero)
        let style = tagList.style
        style.backgroundStyle = .liquidGlass
        tagList.style = style
        tagList.isScrollEnabled = false
        tagList.menuDataSource = self
        tagList.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tagList)
        NSLayoutConstraint.activate([
            tagList.topAnchor.constraint(equalTo: topAnchor),
            tagList.leadingAnchor.constraint(equalTo: leadingAnchor),
            tagList.trailingAnchor.constraint(equalTo: trailingAnchor),
            tagList.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        tagList.reloadMenuData()
        tagList.setExpanded(true, forSection: 0, animated: false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func numberOfSectionsInMenu() -> Int { 1 }

    func menuNumberOfItems(inSection section: Int) -> Int { tags.count }

    func menuTitle(forSection section: Int) -> String { title }

    @objc(menuTitleForItemAtIndexPath:)
    func menuTitleForItem(at indexPath: IndexPath) -> String { tags[indexPath.item].name }

    @objc(menuImageForItemAtIndexPath:)
    func menuImageForItem(at indexPath: IndexPath) -> UIImage? {
        let on = tags[indexPath.item].on
        return UIImage(systemName: on ? "checkmark.circle.fill" : "circle")?.withTintColor(on ? .systemGreen : .systemGray, renderingMode: .alwaysOriginal)
    }

    @objc(menuItemIsSelectableAtIndexPath:)
    func menuItemIsSelectable(at indexPath: IndexPath) -> Bool { false }
}

private func cylShowcaseScroll(_ stack: UIStackView) -> UIScrollView {
    let scroll = UIScrollView()
    stack.translatesAutoresizingMaskIntoConstraints = false
    scroll.addSubview(stack)
    NSLayoutConstraint.activate([
        stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 12),
        stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -12),
        stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 16),
        stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -16),
    ])
    return scroll
}

/// [EN] The card of one demo. [CN] 单个示例的卡片。
final class CYLExampleShowcaseCardViewController: UIViewController {
    private let demo: CYLShowcaseDemo
    private let tester: CYLExampleTester

    init(demo: CYLShowcaseDemo, tester: CYLExampleTester) {
        self.demo = demo
        self.tester = tester
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let chinese = cylShowcaseChinese
        view.backgroundColor = .systemGroupedBackground

        let open = UIButton(configuration: .filled(), primaryAction: UIAction(title: CYLShowcase.openLabel(chinese: chinese)) { [weak self] _ in
            guard let self else { return }
            self.tester.openShowcase(self.demo)
        })
        var views: [UIView] = [
            cylShowcaseLabel(demo.title.pick(chinese), style: .title2),
            cylShowcaseLabel(CYLShowcase.placeLine(demo, chinese: chinese), style: .subheadline, color: .secondaryLabel),
            cylShowcaseLabel(demo.promise.pick(chinese), style: .body),
        ]
        if !demo.switches.isEmpty {
            let tags = demo.switches.keys.sorted().map { (name: tester.title(ofSwitch: $0), on: demo.switches[$0] == true) }
            views.append(CYLExampleReadOnlyTags(title: chinese ? "用到的开关" : "Switches used", tags: tags))
        }
        views.append(cylShowcaseLabel(CYLShowcase.compareLine(demo, chinese: chinese), style: .footnote, color: .secondaryLabel))
        views.append(open)
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .vertical
        stack.spacing = 10
        let scroll = cylShowcaseScroll(stack)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
        ])
    }
}

/// [EN] An open demo: the banner above, below it the browser page or the two halves of a side by side demo.
/// [CN] 打开的示例：上方是横幅，下方是浏览器页面，或并排示例的两半。
final class CYLExampleShowcaseViewController: UIViewController {
    private let demo: CYLShowcaseDemo
    private let tester: CYLExampleTester
    private let browser: CYLWebBrowserViewController
    private let address: URL
    private let banner = UIStackView()
    private var stateLabel: UILabel?
    private var flipButton: UIButton?
    private let halves = UIStackView()
    /// [EN] A web view holds its engine weakly. [CN] WebView 只弱引用 engine。
    private var engines: [CYLJSBridgeEngine] = []
    // [EN] The app-wide delegate manager before the halves took it away; `close()` puts it back. [CN] 两个半屏取走它之前的全局 delegate manager；`close()` 把它放回去。
    private var managerBeforeHalves: CYLJSBridgeAjaxDelegateManager?
    private var tookTheManager = false
    /// [EN] The mapping the user had before this demo; close() gives it back. [CN] 打开示例前用户的映射；close() 时还原。
    private var mappingBefore: [String: String]?
    private weak var opener: CYLWebBrowserViewController?

    /// [EN] Sets the demo's switches on a new browser, then presents it over `presenter`; returns why it could not, or nil.
    /// [CN] 在新的浏览器上设置示例的开关，然后在 `presenter` 上展示；做不到时返回原因。
    static func open(_ demo: CYLShowcaseDemo, from presenter: UIViewController) async -> String? {
        let browser = CYLWebBrowserViewController()
        guard let tester = CYLExampleTester.install(in: browser, scripted: false) else { return "the shared data file cannot be read" }
        // [EN] The `demo` module of the shared pages, on every web view of this browser. [CN] 共享页面用到的 `demo` 模块，装到本浏览器的每个 WebView 上。
        let make = browser.makeWebView
        browser.makeWebView = {
            let web = make()
            CYLJSBridgeEngine.bridge(for: web).moduleRegister.registerModuleClass(ModuleDemo.self)
            return web
        }
        if demo.isLocal {
            do { try CYLExampleLocalServer.shared.start() } catch { return "\(error)" }
        }
        let text = CYLShowcase.address(of: demo, port: CYLExampleLocalServer.shared.port, token: CYLExampleLocalServer.shared.token)
        guard let address = URL(string: text) else { return "not an address: \(text)" }
        await CYLExampleTester.stopRun()
        let before = CYLWebHostMapping.isActive ? CYLExampleTester.mapping : nil
        if let problem = await tester.prepare(demo) { return problem }
        let controller = CYLExampleShowcaseViewController(demo: demo, tester: tester, browser: browser, address: address)
        controller.mappingBefore = before
        controller.opener = presenter as? CYLWebBrowserViewController
        let navigation = UINavigationController(rootViewController: controller)
        navigation.modalPresentationStyle = .fullScreen
        presenter.present(navigation, animated: true)
        return nil
    }

    private init(demo: CYLShowcaseDemo, tester: CYLExampleTester, browser: CYLWebBrowserViewController, address: URL) {
        self.demo = demo
        self.tester = tester
        self.browser = browser
        self.address = address
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let chinese = cylShowcaseChinese
        title = demo.title.pick(chinese)
        view.backgroundColor = .systemBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in
            self?.close()
        })
        makeBanner(chinese)
        let bannerScroll = cylShowcaseScroll(banner)
        bannerScroll.backgroundColor = .secondarySystemBackground
        let content = demo.compare == .sideBySide ? makeHalves() : makeBrowser()
        // [EN] The switch of an engine is read from the web view, which exists only now. [CN] engine 的开关从 WebView 读取，此时它才存在。
        if demo.compare == .sequential, let id = demo.compareSwitch { showState(id) }
        let column = UIStackView(arrangedSubviews: [bannerScroll, content])
        column.axis = .vertical
        column.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(column)
        // [EN] As tall as its text, at most a third of the screen: it scrolls then (large text, landscape). [CN] 与文字等高，最多屏幕的三分之一，超出则滚动（大字体、横屏）。
        let fit = bannerScroll.heightAnchor.constraint(equalTo: banner.heightAnchor, constant: 24)
        // [EN] Below the labels' compression resistance: at the limit the text scrolls instead of being cut. [CN] 低于文字的抗压缩优先级：到达上限时滚动而不是截断文字。
        fit.priority = UILayoutPriority(500)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            column.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            column.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            column.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            fit,
            bannerScroll.heightAnchor.constraint(lessThanOrEqualTo: view.heightAnchor, multiplier: 0.33),
        ])
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        halves.axis = view.bounds.width > view.bounds.height ? .horizontal : .vertical
    }

    private func makeBanner(_ chinese: Bool) {
        banner.axis = .vertical
        banner.spacing = 6
        banner.addArrangedSubview(cylShowcaseLabel(CYLShowcase.bannerTitle(chinese: chinese), style: .headline))
        banner.addArrangedSubview(cylShowcaseLabel(demo.caption.pick(chinese), style: .footnote))
        let buttons = UIStackView()
        buttons.spacing = 12
        // [EN] Large accessibility sizes: one button per line. [CN] 辅助功能的超大字体：每个按钮单独一行。
        if traitCollection.preferredContentSizeCategory.isAccessibilityCategory {
            buttons.axis = .vertical
            buttons.alignment = .leading
        }
        if demo.compare == .sequential, let id = demo.compareSwitch {
            let state = cylShowcaseLabel("", style: .subheadline)
            banner.addArrangedSubview(state)
            stateLabel = state
            let flip = UIButton(configuration: .tinted(), primaryAction: UIAction { [weak self] _ in self?.flip(id) })
            buttons.addArrangedSubview(flip)
            flipButton = flip
            showState(id)
        }
        buttons.addArrangedSubview(UIButton(configuration: .plain(), primaryAction: UIAction(title: CYLShowcase.hideLabel(chinese: chinese)) { [weak self] _ in
            self?.banner.superview?.isHidden = true
        }))
        buttons.addArrangedSubview(UIView())
        banner.addArrangedSubview(buttons)
    }

    private func showState(_ id: String, problem: String? = nil) {
        let chinese = cylShowcaseChinese
        let on = tester.isOn(id)
        stateLabel?.text = problem ?? CYLShowcase.stateLine(tester.title(ofSwitch: id), on: on, chinese: chinese)
        flipButton?.configuration?.title = CYLShowcase.flipLabel(on: on, chinese: chinese)
    }

    private func flip(_ id: String) {
        flipButton?.isEnabled = false
        Task { @MainActor in
            let problem = await tester.apply(id, on: !tester.isOn(id))
            showState(id, problem: problem)
            flipButton?.isEnabled = true
            if problem == nil { CYLExampleTester.reload(browser) }
        }
    }

    private func makeBrowser() -> UIView {
        addChild(browser)
        browser.openPage(address)
        browser.didMove(toParent: self)
        return browser.view
    }

    private func makeHalves() -> UIView {
        halves.distribution = .fillEqually
        halves.spacing = 4
        let id = demo.compareSwitch ?? ""
        let names = CYLShowcase.halfTitles(tester.title(ofSwitch: id))
        // [EN] The demo's own delegate (its network code) would replace the library's session. [CN] 示例自己的 delegate 会替换库的 session。
        if !tookTheManager {
            tookTheManager = true
            managerBeforeHalves = CYLJSBridgeConfig.ajaxDelegateManager
        }
        CYLJSBridgeConfig.ajaxDelegateManager = nil
        for on in [true, false] {
            let web = CYLWebView(frame: .zero, configuration: WKWebViewConfiguration())
            let engine = CYLJSBridgeEngine.bridge(for: web)
            engine.config.enableAjaxHook = on
            engines.append(engine)
            let half = UIStackView(arrangedSubviews: [CYLExampleReadOnlyTags(title: "", tags: [(name: on ? names.on : names.off, on: on)]), web])
            half.axis = .vertical
            halves.addArrangedSubview(half)
            let url = URL(string: CYLShowcase.halfAddress(address.absoluteString)) ?? address
            _ = web.load(URLRequest(url: url))
        }
        return halves
    }

    private func close() {
        // [EN] The delegate manager is process wide too: the one that was set before the halves is back. [CN] delegate manager 同样对整个进程生效：恢复半屏之前设置的那个。
        if tookTheManager {
            tookTheManager = false
            CYLJSBridgeConfig.ajaxDelegateManager = managerBeforeHalves
            managerBeforeHalves = nil
        }
        // [EN] The host mapping is process wide: it goes with the demo that set it. [CN] 主机映射对整个进程生效：随设置它的示例一起关闭。
        // [EN] stop() also while a start is in flight: it answers it. [CN] 启动尚未完成时也调用 stop()：它会应答该启动。
        if !demo.mapping.isEmpty { CYLWebHostMapping.stop() }
        let before = mappingBefore
        Task { @MainActor [opener] in
            await CYLExampleTester.restoreMapping(before)
            if let opener { CYLExampleTester.applyProxy(to: opener) }
        }
        dismiss(animated: true)
    }
}
