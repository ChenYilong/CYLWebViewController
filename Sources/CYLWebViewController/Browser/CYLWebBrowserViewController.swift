//
//  CYLWebBrowserViewController.swift
//  CYLWebViewController
//

import CYLSearchViewController
import CYLTabBarController
import UIKit
import WebKit

/**
 [EN] Where the back and forward buttons are: on the flat tab bar (items 1 and 2) or on the search bar. Never both. The tab
      bar is the default: the navigation bar has no room for more buttons, so the bottom tab bar holds the actions.
      `searchBar` puts them into the navigation bar only when the app asks for it.
 [CN] 前进后退按钮的位置：扁平 TabBar（第 1、2 项）或搜索栏两侧，不会同时出现。默认使用 TabBar：导航栏空间太窄，放不下更多按钮，
      因此由底部 TabBar 承载操作。只有 App 显式选择 `searchBar` 时才放进导航栏。
 */
@objc(CYLWebNavigationStyle)
public enum CYLWebNavigationStyle: Int {
    case tabBar
    case searchBar
}

/**
 [EN] A browser page stack in the Chrome layout: an address field, the shown `CYLWebView`, and CYLTabBarController's flat
      tab bar with back, forward, new page, the page count and the app's own items.
 [CN] Chrome 布局的浏览器页面栈：地址栏、当前 `CYLWebView`，以及 CYLTabBarController 的扁平 TabBar（后退、前进、新建页面、页面数量与 App 自定义项）。
 */
@objc(CYLWebBrowserViewController)
open class CYLWebBrowserViewController: UIViewController, CYLSearchBarViewDelegate, CYLSearchViewDelegate, CYLFlatDesignTabBarDelegate {

    @objc public let navigationStyle: CYLWebNavigationStyle

    @objc public let addressBar = CYLSearchBarView(frame: .zero)
    @objc public let tabBar = CYLFlatDesignTabBar(frame: .zero)

    /**
     [EN] The suggestions shown while typing: CYLSearch's history (submitted addresses) and its copied-text tag, as
          CollectionViewClassifyMenu's Liquid Glass tags. Its own bar stays hidden behind `addressBar`.
     [CN] 输入时的备选框：CYLSearch 的历史记录（提交过的地址）与剪切板标签，使用 CollectionViewClassifyMenu 液态玻璃标签。自带搜索栏隐藏在 `addressBar` 之后。
     */
    @objc public let suggestionView = CYLSearchView(frame: .zero)

    // MARK: - [EN] One embedded page [CN] 单页嵌入

    /**
     [EN] Whether the tab bar is shown. Set before the view loads. False: the page fills the view down to its edge, and
          no plus button is registered. For one page inside another app's screen (the Flutter and React Native views).
     [CN] 是否显示 TabBar。需在视图加载前设置。false：页面铺满到视图底部，且不注册 PlusButton。用于嵌在其他界面中的单个页面
          （Flutter 与 React Native 视图）。
     */
    @objc public var showsTabBar = true
    /// [EN] Whether the address field is shown. Default true. [CN] 是否显示地址栏。默认 true。
    @objc public var showsAddressBar = true { didSet { applyAddressBarVisibility() } }
    /// [EN] Whether typing lists suggestions and submitted addresses are stored. Default true. [CN] 输入时是否列出备选并保存提交过的地址。默认 true。
    @objc public var showsSuggestions = true
    /// [EN] Whether a pull reloads the page. Default true. [CN] 下拉是否重新加载页面。默认 true。
    @objc public var allowsPullToRefresh = true { didSet { webViews.forEach(applyRefreshHandler) } }
    /// [EN] Whether typed text that is not an address goes to the search engine. False: it is completed as an address. [CN] 输入的非地址文本是否交给搜索引擎。false：按网址补全。
    @objc public var searchesTypedText = true
    /// [EN] Set: a tap on the address field does not edit it but calls this. [CN] 设置后点击地址栏不进入编辑，而是调用它。
    @objc public var addressBarTapHandler: (() -> Void)?
    /// [EN] Reports what happens to the page on screen, on the main thread, in order. [CN] 在主线程按顺序报告当前页面发生的事件。
    @objc public var pageEventHandler: ((CYLWebPageEvent) -> Void)?

    private var addressBarHeight: NSLayoutConstraint?

    private func applyAddressBarVisibility() {
        addressBar.isHidden = !showsAddressBar
        addressBarHeight?.constant = showsAddressBar ? 52 : 0
    }

    // [EN] The last address and history reported, so each is sent only when it changes. [CN] 上次报告的地址与历史，仅在变化时发送。
    private var reportedAddress: String??
    private var reportedHistory: [Bool]?
    private var reportedProgress = -1
    private var isReportingLoad = false

    private func report(_ event: CYLWebPageEvent) { pageEventHandler?(event) }

    private func reportAddressAndHistory() {
        guard pageEventHandler != nil else { return }
        let address = (pageLoadState.showsFailure && statusFailureURL == nil ? failedURL?.absoluteString ?? pageLoadState.url : nil)
            ?? currentWebView?.url?.absoluteString
        if reportedAddress != .some(address) {
            reportedAddress = .some(address)
            report(CYLWebPageEvent(kind: .addressChanged, url: address))
        }
        let history = [(currentWebView?.canGoBack ?? false) || errorPageCoversTheCurrentPage, currentWebView?.canGoForward ?? false]
        if reportedHistory != history {
            reportedHistory = history
            report(CYLWebPageEvent(kind: .historyChanged, canGoBack: history[0], canGoForward: history[1]))
        }
    }

    private func reportStarted(_ url: String?) {
        guard !isReportingLoad else { return }
        isReportingLoad = true
        reportedProgress = -1
        reportAddressAndHistory()
        report(CYLWebPageEvent(kind: .started, url: url))
    }

    private func reportFinished() {
        guard isReportingLoad else { return }
        isReportingLoad = false
        reportAddressAndHistory()
        report(CYLWebPageEvent(kind: .finished, url: currentWebView?.url?.absoluteString))
    }

    private func reportFailed(_ url: String?, description: String) {
        isReportingLoad = false
        reportAddressAndHistory()
        report(CYLWebPageEvent(kind: .failed, url: url, failureDescription: description))
        report(CYLWebPageEvent(kind: .finished, url: url))
    }

    // [EN] The end of a load waits one turn of the main queue: WebKit can end `isLoading` before it calls the failure, and `finished` must not come before `failed`.
    // [CN] 加载结束等一个主队列周期：WebKit 可能先结束 `isLoading` 再回调失败，而 `finished` 不能早于 `failed`。
    private func reportFinishedSoon() {
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.pageLoadState.isLoading else { return }
            self.reportFinished()
        }
    }

    /**
     [EN] Loads `url` in the page on screen. A `file:` address may read its own folder.
     [CN] 在当前页面加载 `url`。`file:` 地址可读取其所在目录。
     */
    @objc public func loadPage(_ url: URL) {
        loadViewIfNeeded()
        if url.isFileURL {
            _ = currentWebView?.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            _ = currentWebView?.load(URLRequest(url: url))
        }
    }

    /**
     [EN] Goes to what was typed: completed as an address, or searched when `searchesTypedText`.
     [CN] 前往输入的内容：按网址补全，`searchesTypedText` 时可能走搜索引擎。
     */
    @objc public func submitAddress(_ text: String) {
        loadViewIfNeeded()
        addressBar.text = text
        let address = searchesTypedText ? addressBar.submittedAddress : CYLSearchURLCompletion.completedURL(text)
        guard !address.isEmpty, let url = URL(string: address) else { return }
        if showsSuggestions { suggestionView.suggestionCache?.addQuery(text) }
        _ = addressBar.resignFirstResponder()
        loadPage(url)
    }

    /// [EN] Back, also off the error page. False when there is nothing to go back to. [CN] 后退（也可退出错误页）。无可后退时返回 false。
    @objc @discardableResult public func goBackInPage() -> Bool {
        guard errorPageCoversTheCurrentPage || currentWebView?.canGoBack == true else { return false }
        goBack()
        return true
    }

    /// [EN] Loads the page again, or the failed address. False when no address is known. [CN] 重新加载页面或失败的地址。没有地址时返回 false。
    @objc @discardableResult public func reloadPage() -> Bool {
        guard let webView = currentWebView, failedURL != nil || reloadableURL(of: webView) != nil else { return false }
        if pageLoadState.showsFailure { pageLoadState.retryStarted() }
        reload(webView)
        return true
    }

    /// [EN] Stops the load. False when nothing was loading. [CN] 停止加载。未在加载时返回 false。
    @objc @discardableResult public func stopLoadingPage() -> Bool {
        guard let webView = currentWebView, webView.isLoading else { return false }
        webView.stopLoading()
        return true
    }

    @objc public private(set) var webViews: [CYLWebView] = []
    @objc public private(set) var currentWebView: CYLWebView?

    /**
     [EN] Whether a swipe from the left or right edge goes back or forward in the page, on every page. Default true; set
          false to turn the gestures off. While the page can go back, the navigation controller's swipe to pop is off, so the
          swipe goes back in the page; on the first page it pops as usual.
     [CN] 从左右边缘滑动是否在页面中后退、前进（作用于所有页面）。默认开启；设为 false 关闭手势。网页可后退时暂停导航控制器的滑动返回，
          使滑动作用于网页；在第一个页面上照常返回上一级。
     */
    @objc public var allowsBackForwardNavigationGestures = true {
        didSet {
            webViews.forEach { $0.allowsBackForwardNavigationGestures = allowsBackForwardNavigationGestures }
            updatePopGestures()
        }
    }

    /**
     [EN] The app's items, after the reserved ones; a tap calls `customItemHandler`.
     [CN] App 自定义项，排在保留项之后；点击时调用 `customItemHandler`。
     */
    @objc public var customItems: [CYLFlatDesignTabBarItem] = [] { didSet { reloadItems() } }
    @objc public var customItemHandler: ((CYLFlatDesignTabBarItem) -> Void)?

    /**
     [EN] Whether the item with the page count (it opens the page list) is shown. Default true.
     [CN] 是否显示页面数量项（点击打开页面列表）。默认显示。
     */
    @objc public var showsPageCountItem = true { didSet { reloadItems() } }

    /**
     [EN] Makes the web view of a new page; replace it to use a configuration or a pool of the app.
     [CN] 创建新页面的 WebView；需要自定义配置或复用池时替换。
     */
    @objc public var makeWebView: () -> CYLWebView = {
        let configuration = WKWebViewConfiguration()
        CYLOfflinePackage.installRegistered(in: configuration)
        return CYLWebView(frame: .zero, configuration: configuration)
    }

    public private(set) lazy var backItem = Self.item(systemName: "chevron.backward", label: "Back")
    public private(set) lazy var forwardItem = Self.item(systemName: "chevron.forward", label: "Forward")
    public private(set) lazy var newPageItem = Self.item(systemName: "plus.circle.fill", label: "New page")
    public private(set) lazy var pageCountItem = Self.item(systemName: "square", label: "Pages")

    private let pageContainer = UIView()
    private var observations: [NSKeyValueObservation] = []
    private var loadEndObserver: NSObject?

    /// [EN] The load of the page on screen. Its `progress` (0 to 1) is the one value the loading UI is bound to.
    /// [CN] 当前页面的加载状态。`progress`（0 到 1）是加载 UI 绑定的唯一数值。
    @objc public let pageLoadState = CYLSearchPageLoadState()
    private var progressHUD: CYLSearchLoadProgressHUD?
    /// [EN] The error page of a failed load (CYLSearch's): the scenario is chosen per failure, see `pageLoadFailed`. [CN] 加载失败的错误页（CYLSearch 的）：场景按每次失败选择，见 `pageLoadFailed`。
    private(set) var loadErrorPage: CYLSearchLoadErrorPage?

    // [EN] One button per context, registered once. [CN] 每个 context 一个按钮，只注册一次。
    private static let registerPlusButtons: Void = {
        CYLWebPlusButton.register()
        CYLWebSearchBarPlusButton.register()
    }()
    private var isOpeningPage = false
    private var isOnScreen = false
    private var pausedPopGestures: [UIGestureRecognizer] = []

    /**
     [EN] The default browser: back and forward on the tab bar (`CYLWebNavigationStyle.tabBar`).
     [CN] 默认浏览器：后退、前进位于底部 TabBar（`CYLWebNavigationStyle.tabBar`）。
     */
    @objc public convenience init() {
        self.init(navigationStyle: .tabBar)
    }

    @objc public init(navigationStyle: CYLWebNavigationStyle) {
        self.navigationStyle = navigationStyle
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    open override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        addressBar.delegate = self
        // [EN] As in Chrome: while typing, a cross in a grey circle closes the keyboard. [CN] 与 Chrome 一致：输入时显示灰色圆形的关闭按钮。
        addressBar.cancelButtonStyle = .icon
        // [EN] A web address is typed here: no capital first letter, no correction. [CN] 这里输入网址：首字母不大写、不自动纠错。
        addressBar.autocapitalizationType = .none
        addressBar.autocorrectionType = .no
        addressBar.showsCancelButtonWhenEditing = true
        addressBar.showsBackForwardButtons = navigationStyle == .searchBar
        suggestionView.delegate = self
        suggestionView.searchBarView.isHidden = true
        suggestionView.dividerView.isHidden = true
        suggestionView.suggestionCacheName = "CYLWebBrowser"
        suggestionView.closesOnSubmit = false
        suggestionView.showsEmptySuggestionsPlaceholder = false
        suggestionView.showsCopiedTextTag = true
        suggestionView.addGestureRecognizer(CYLBesideTagsTapRecognizer { [weak self] in
            self?.addressBar.hideKeyboard()
        })
        CYLSearchTagListStyle.applyDefaultStyle(to: suggestionView.suggestionsTagView)
        CYLSearchTagListStyle.applyBackgroundStyle(named: "liquidGlass", to: suggestionView.suggestionsTagView)
        tabBar.delegate = self
        tabBar.standardAppearance = Self.tabBarAppearance()
        for subview in [pageContainer, suggestionView, addressBar, tabBar] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        let safeArea = view.safeAreaLayoutGuide
        let addressBarHeight = addressBar.heightAnchor.constraint(equalToConstant: 52)
        self.addressBarHeight = addressBarHeight
        tabBar.isHidden = !showsTabBar
        let pageBottom = showsTabBar ? tabBar.topAnchor : view.bottomAnchor
        NSLayoutConstraint.activate([
            addressBar.topAnchor.constraint(equalTo: safeArea.topAnchor),
            addressBar.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor),
            addressBar.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor),
            addressBarHeight,
            pageContainer.topAnchor.constraint(equalTo: addressBar.bottomAnchor),
            pageContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pageContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pageContainer.bottomAnchor.constraint(equalTo: pageBottom),
            suggestionView.topAnchor.constraint(equalTo: addressBar.bottomAnchor),
            suggestionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            suggestionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            suggestionView.bottomAnchor.constraint(equalTo: pageBottom),
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabBar.topAnchor.constraint(equalTo: safeArea.bottomAnchor, constant: -49),
            tabBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        applyAddressBarVisibility()
        // [EN] Not while `openPage` is loading the view: it adds its own page. [CN] `openPage` 触发加载视图时不补空白页。
        if webViews.isEmpty && !isOpeningPage {
            openPage(nil)
        }
        let plusButton = navigationStyle == .tabBar ? CYLWebPlusButton.self : CYLWebSearchBarPlusButton.self
        // [EN] The search icon and the top HUD bar follow the page's load progress. [CN] 搜索图标与顶部进度条跟随页面加载进度。
        // [EN] A new bar has no icon and then nothing animates; beside the default search button the leading one stays
        //      hidden and the button's magnifier takes the frames.
        // [CN] 新建搜索栏没有图标时不播放动画；有默认搜索按钮时左侧图标保持隐藏，由按钮上的放大镜播放。
        addressBar.searchIcon = CYLSearchBarView.defaultSearchIcon
        addressBar.bindLoadState(pageLoadState)
        // [EN] The HUD bar and the error page of CYLSearch, made here instead of by `bindLoadState(_:hudContainer:)` so that the controller can choose the error page's scenario
        //      (the bar's own page always shows "The network is slow"). The Retry button ends the failure state (`retryStarted()`), then calls `retryHandler`.
        // [CN] CYLSearch 的进度条与错误页在这里创建，而不是由 `bindLoadState(_:hudContainer:)` 创建，这样控制器可以选择错误页的场景
        //      （搜索栏自己的错误页总显示"网络较慢"）。"重试"按钮先结束失败状态（`retryStarted()`），再调用 `retryHandler`。
        progressHUD = CYLSearchLoadProgressHUD(state: pageLoadState, container: pageContainer)
        let errorPage = CYLSearchLoadErrorPage(state: pageLoadState, container: pageContainer)
        // [EN] The search bar's Retry hook stays the one place an app sets (`addressBar.loadRetryHandler`); the error page of this controller calls it. [CN] 搜索栏的重试回调仍是 App 设置的唯一位置（`addressBar.loadRetryHandler`），本控制器的错误页调用它。
        // [EN] Only when the app has not set one before the view loaded. [CN] 仅当 App 在视图加载之前没有设置时。
        if addressBar.loadRetryHandler == nil { addressBar.loadRetryHandler = { [weak self] in self?.reloadFailedPage() } }
        errorPage.retryHandler = { [weak self] in self?.addressBar.loadRetryHandler?() }
        loadErrorPage = errorPage
        // [EN] The pull to refresh ends where the load ends: finished, failed or left. [CN] 加载结束（完成、失败、离开）时结束下拉刷新。
        loadEndObserver = pageLoadState.addChangeObserver { [weak self] state in
            if let self, self.pageEventHandler != nil {
                if state.phase == .loading {
                    self.reportStarted(self.currentWebView?.url?.absoluteString)
                    let percent = Int((state.progress * 100).rounded())
                    if percent != self.reportedProgress {
                        self.reportedProgress = percent
                        self.report(CYLWebPageEvent(kind: .progress, url: self.currentWebView?.url?.absoluteString, progress: percent))
                    }
                } else if !state.showsFailure {
                    self.reportFinishedSoon()
                }
            }
            // [EN] The address field names the failed address while the error page shows: only when the failure appears or leaves (CYLSearch notifies on every progress step too). [CN] 错误页显示期间地址栏显示失败的地址：只在失败出现或退出时更新（CYLSearch 每个进度步也会通知）。
            if let self, self.fieldShowsFailure != state.showsFailure {
                self.fieldShowsFailure = state.showsFailure
                self.updateState()
            }
            guard let self, state.phase != .loading, let scrollView = self.currentWebView?.scrollView,
                  CYLSearchView.isRefreshing(in: scrollView) else { return }
            CYLSearchView.endRefreshing(in: scrollView)
        }
        if showsTabBar {
            _ = Self.registerPlusButtons
            tabBar.context = plusButton.tabBarContext()
        }
        reloadItems()
    }

    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // [EN] Another browser may have taken the shared plus button: lay the bar out again to take it back.
        // [CN] 共用的 PlusButton 可能被另一个浏览器取走：重新布局以取回。
        tabBar.setNeedsLayout()
        // [EN] Level 1 (the root of its stack) has no back item, so nothing is drawn; level 2 and deeper keep it.
        // [CN] 一级页面（栈的根）不显示返回；二级及以上保留返回。
        if navigationStyle == .searchBar, !isFirstLevel {
            showCloseGlyphOnTheBackButton()
        }
    }

    // [EN] True when the browser is the first page of its navigation stack (or has none): no back button then.
    // [CN] 浏览器是导航栈的第一页（或没有导航栈）时为 true，此时不显示返回按钮。
    public var isFirstLevel: Bool {
        guard let navigationController else { return true }
        return navigationController.viewControllers.first === self
    }

    // [EN] In the search bar style the field has its own back chevron (back in the page), so the navigation bar's back
    //      button, which leaves the browser, shows a cross. The button itself stays the system's, with its swipe.
    // [CN] 搜索栏样式中地址框自带后退箭头（网页后退），因此离开浏览器的导航栏返回按钮显示 ✕；仍是系统按钮，滑动返回不变。
    private func showCloseGlyphOnTheBackButton() {
        guard let bar = navigationController?.navigationBar, let cross = UIImage(systemName: "xmark") else { return }
        // [EN] Each appearance keeps its own look; only the back indicator changes. [CN] 各外观保持原样，只换返回图标。
        func withCross(_ source: UINavigationBarAppearance) -> UINavigationBarAppearance {
            let appearance = source.copy()
            appearance.setBackIndicatorImage(cross, transitionMaskImage: cross)
            return appearance
        }
        navigationItem.standardAppearance = withCross(bar.standardAppearance)
        // [EN] With none set, the system's scroll edge look is transparent: keep that. [CN] 未设置时系统为透明，保持一致。
        let scrollEdge = bar.scrollEdgeAppearance ?? {
            let transparent = bar.standardAppearance.copy()
            transparent.configureWithTransparentBackground()
            return transparent
        }()
        navigationItem.scrollEdgeAppearance = withCross(scrollEdge)
        navigationItem.compactAppearance = bar.compactAppearance.map(withCross)
    }

    open override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        isOnScreen = true
        updatePopGestures()
    }

    open override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        isOnScreen = false
        updatePopGestures()
    }

    // [EN] The navigation controller's swipe to pop starts where the page's swipe back does and wins, so it is paused while
    //      the page can go back. Only gestures that were on are turned back on. [CN] 导航控制器的滑动返回与网页后退手势起点相同且优先，
    //      因此网页可后退时暂停它；只恢复原本开启的手势。
    private func updatePopGestures() {
        pausedPopGestures.forEach { $0.isEnabled = true }
        pausedPopGestures = []
        guard isOnScreen, allowsBackForwardNavigationGestures, currentWebView?.canGoBack == true || errorPageCoversTheCurrentPage,
              let navigationController else { return }
        var popGestures = [navigationController.interactivePopGestureRecognizer]
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            popGestures.append(navigationController.interactiveContentPopGestureRecognizer)
        }
        #endif
        pausedPopGestures = popGestures.compactMap { $0 }.filter(\.isEnabled)
        pausedPopGestures.forEach { $0.isEnabled = false }
    }

    // MARK: - Pages / 页面

    /**
     [EN] Adds a page, shows it and loads `url` when there is one.
     [CN] 新增页面并显示；有 `url` 时加载。
     */
    @discardableResult
    @objc public func openPage(_ url: URL?) -> CYLWebView {
        isOpeningPage = true
        loadViewIfNeeded()
        isOpeningPage = false
        let webView = makeWebView()
        addPage(webView)
        if let url {
            _ = webView.load(URLRequest(url: url))
        }
        return webView
    }

    /**
     [EN] Puts a web view that has loaded, or is loading, its page (for example from `CYLWebViewPreloader`) in place of the page on screen. Nothing is requested again.
     [CN] 用一个已加载或正在加载页面的 WebView（例如来自 `CYLWebViewPreloader`）替换当前页面。不会重新请求。
     */
    @objc public func showLoadedPage(_ webView: CYLWebView) {
        loadViewIfNeeded()
        let replaced = currentWebView
        addPage(webView)
        if let replaced, replaced !== webView { webViews.removeAll { $0 === replaced } }
        updateState()
        if !webView.isLoading {
            reportStarted(webView.url?.absoluteString)
            reportFinished()
        }
    }

    private func addPage(_ webView: CYLWebView) {
        webView.allowsBackForwardNavigationGestures = allowsBackForwardNavigationGestures
        webViews.append(webView)
        // [EN] The browser hears the failures of the page through the web view's failure handler, so the app's own
        //      navigation delegate (set in `makeWebView`) keeps its calls; the pull to refresh is CYLSearch's.
        // [CN] 浏览器通过 WebView 的失败回调接收页面加载失败，App 在 `makeWebView` 中设置的 navigation delegate 照常收到回调；
        //      下拉刷新由 CYLSearch 提供。
        webView.navigationFailureHandler = { [weak self] web, error in self?.navigationFailed(of: web, error: error) }
        webView.navigationResponseHandler = { [weak self] web, response in self?.responseReceived(of: web, response) }
        webView.navigationRefusedHandler = { [weak self] web, address in self?.navigationRefused(of: web, address: address) }
        webView.navigationActionHandler = { [weak self] web, action in self?.navigationStarted(of: web, action) }
        webView.navigationCommittedHandler = { [weak self] web in self?.navigationCommitted(of: web) }
        applyRefreshHandler(webView)
        // [EN] The page's teardown goes through CYLSearch (CYLDeallocBlockExecutor): when the web view deallocates, its refresh
        //      handler is removed. The closure holds the scroll view, never the web view.
        // [CN] 页面的清理经 CYLSearch（CYLDeallocBlockExecutor）：WebView 释放时移除它的刷新回调。闭包只持有滚动视图，不持有 WebView。
        let scrollView = webView.scrollView
        CYLSearchPageLifecycle.onPageDealloc(webView) {
            CYLSearchView.setRefreshHandler(nil, for: scrollView)
            CYLWebBrowserViewController.pageTeardownCount += 1
        }
        showPage(at: webViews.count - 1)
    }

    private func applyRefreshHandler(_ webView: CYLWebView) {
        guard allowsPullToRefresh else {
            CYLSearchView.setRefreshHandler(nil, for: webView.scrollView)
            return
        }
        CYLSearchView.setRefreshHandler({ [weak self, weak webView] in
            guard let self, let webView else { return }
            self.refresh(webView)
        }, for: webView.scrollView)
    }

    @objc public func showPage(at index: Int) {
        guard webViews.indices.contains(index) else { return }
        let webView = webViews[index]
        currentWebView?.removeFromSuperview()
        currentWebView = webView
        webView.frame = pageContainer.bounds
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        // [EN] Under the progress HUD, which lives in the same container. [CN] 放在进度条 HUD 之下。
        pageContainer.insertSubview(webView, at: 0)
        observations = [
            webView.observe(\.canGoBack) { [weak self] _, _ in self?.scheduleStateUpdate() },
            webView.observe(\.canGoForward) { [weak self] _, _ in self?.scheduleStateUpdate() },
            webView.observe(\.url) { [weak self] _, _ in self?.scheduleStateUpdate() },
            webView.observe(\.isLoading) { [weak self] web, _ in self?.loadChanged(of: web) },
            webView.observe(\.estimatedProgress) { [weak self] web, _ in self?.loadChanged(of: web) },
        ]
        // [EN] The state follows the page on screen. [CN] 状态跟随当前页面。
        pageLoadState.pageLeft()
        failedURL = nil
        loadChanged(of: webView)
        updateState()
    }

    private nonisolated func scheduleStateUpdate() {
        DispatchQueue.main.async { [weak self] in self?.updateState() }
    }

    // [EN] KVO of a web view arrives on the main thread. [CN] web view 的 KVO 在主线程回调。
    private nonisolated func loadChanged(of webView: WKWebView) {
        MainActor.assumeIsolated {
            loadChanged(isLoading: webView.isLoading, progress: Float(webView.estimatedProgress),
                        url: webView.url?.absoluteString)
        }
    }

    func loadChanged(isLoading: Bool, progress: Float, url: String?) {
        if isLoading {
            // [EN] The load of the page behind an error page for its status goes on (progress and address changes report "loading" again, also when the page changes
            //      its own address with `history.replaceState`): that is no new page. A new navigation ends it (`navigationStarted`).
            // [CN] 状态码错误页之后的那个页面仍在加载（进度与地址变化会再次报告"加载中"，页面用 `history.replaceState` 改自己的地址时也一样）：这不是新页面。
            //      新的导航会结束这种状态（`navigationStarted`）。
            if pageLoadState.showsFailure, ignoresLoadEvents {
                return
            }
            if !pageLoadState.isLoading {
                pageLoadState.pageStarted(url)
                // [EN] A new page starts loading: the failed address of an earlier one is not a refresh target any more. Not while the error page stays (the
                //      user entered the failed address again): Retry must still load it. [CN] 新页面开始加载：更早失败的地址不再是刷新目标。错误页仍在时（用户再次输入失败的地址）不清除：重试仍须加载它。
                if !pageLoadState.showsFailure { failedURL = nil }
            }
            pageLoadState.progressChanged(progress)
        } else {
            // [EN] The page behind the error page is committed and has loaded: nothing of its address is "failed" any more, and Retry reloads it as it is. [CN] 错误页后面的页面已提交并加载完成：其地址不再是"失败的地址"，重试直接重新加载它。
            if statusFailureURL != nil { failedURL = nil }
            statusFailureURL = nil
            ignoresLoadEvents = false
            if pageLoadState.isLoading {
                pageLoadState.pageFinished(url)
                if !pageLoadState.showsFailure { failedURL = nil }
            }
        }
    }

    // MARK: - Failed load and refresh / 加载失败与刷新

    /**
     [EN] Loads the failed page again: the error state leaves at once (`retryStarted()`) and the page reloads. Does nothing
          while no page address is known.
     [CN] 重新加载失败的页面：错误状态立即退出（`retryStarted()`）并重新加载。尚无页面地址时不做任何事。
     */
    @objc public func retry() {
        guard let webView = currentWebView, reloadableURL(of: webView) != nil else { return }
        pageLoadState.retryStarted()
        reloadFailedPage()
    }

    // [EN] The reload that the error page's Retry button asks for (CYLSearch has already called `retryStarted()`).
    // [CN] 错误页"重试"按钮要求的重新加载（CYLSearch 已调用 `retryStarted()`）。
    private func reloadFailedPage() {
        guard let webView = currentWebView, reloadableURL(of: webView) != nil else { return }
        reload(webView)
    }

    /// [EN] How many page teardowns ran (test evidence). [CN] 已执行的页面清理次数（测试用）。
    nonisolated(unsafe) static var pageTeardownCount = 0

    // [EN] The address that a reload loads: the shown page, or the one that failed before it was shown. [CN] 重新加载使用的地址：当前页面或尚未显示便失败的页面。
    private func reloadableURL(of webView: WKWebView) -> URL? {
        webView.url ?? (webView === currentWebView ? pageLoadState.url.flatMap { URL(string: $0) } : nil)
    }

    // [EN] FIX: [137] The address of the main frame navigation that failed last. A failed navigation from page A to page B leaves the web view
    //      on A, so a reload would load A: Retry and refresh load this address instead, once. Cleared when a page finishes loading or a new one starts
    //      (while no error page shows), when the page on screen changes, and when it is used.
    // [CN] FIX: [137] 最近一次失败的主框架导航的地址。从页面 A 到页面 B 的导航失败后，web view 仍停留在 A，直接重新加载会加载 A：
    //      重试与刷新改为加载这个地址（一次）。页面加载完成或新页面开始加载（且没有显示错误页）、当前页面切换、以及被使用时清除。
    private(set) var failedURL: URL?

    private func reload(_ webView: WKWebView) {
        // [EN] The failing page is the one that is committed (its image still loads): it is the page to reload, not an address to go to (a history entry that is current is not loaded again, a stored error answer would be shown). [CN] 出错的页面已提交（其图片仍在加载）：它就是要重新加载的页面，而不是要前往的地址（当前的历史条目不会再次加载，会再次显示保存的错误应答）。
        if statusFailureURL != nil, failedURL != nil, failedURL == webView.backForwardList.currentItem?.url { failedURL = nil }
        if let failed = failedURL, webView === currentWebView {
            failedURL = nil
            // [EN] A failed Back or Forward: the history entry is gone to again, so the entries after it stay. [CN] 失败的后退或前进：回到该历史条目，其后的条目得以保留。
            let list = webView.backForwardList
            if let item = [list.currentItem, list.backItem, list.forwardItem].compactMap({ $0 }).first(where: { $0.url == failed }) {
                _ = webView.go(to: item)
            } else {
                _ = webView.load(URLRequest(url: failed))
            }
        } else if let url = webView.url, retryLoadsWithGET {
            // [EN] The flag stays until a new navigation, another page or an answer that is not a status error resets it: a Retry that fails in the network must not make the next one send the form. [CN] 该标记保持到新的导航、另一个页面或非状态码错误的应答将其重置：在网络中失败的重试不能让下一次重试发送表单。
            // [EN] The page behind the error page answered a form POST: Retry loads the address with GET, it never sends the form again unasked (as on HarmonyOS). [CN] 错误页后面的页面是表单 POST 的应答：重试以 GET 加载该地址，不会未经询问再次发送表单（与 HarmonyOS 一致）。
            _ = webView.load(URLRequest(url: url))
        } else if webView.url != nil {
            _ = webView.reload()
        } else if let url = reloadableURL(of: webView) {
            _ = webView.load(URLRequest(url: url))
        }
    }

    // [EN] The refresh handler of a page's scroll view. The load's end ends the refresh (`loadEndObserver`).
    // [CN] 页面滚动视图的刷新回调；加载结束时结束刷新（`loadEndObserver`）。
    func refresh(_ webView: WKWebView) {
        guard webView === currentWebView, reloadableURL(of: webView) != nil else {
            CYLSearchView.endRefreshing(in: webView.scrollView)
            return
        }
        pageLoadState.refreshStarted()
        reload(webView)
    }

    // [EN] A main frame failure of the page on screen. -999 (cancelled: a new navigation replaced the load) and WebKit's
    //      "frame load interrupted" (102: the response became a download) are not failures of the page.
    // [CN] 当前页面主框架的加载失败。-999（被新导航取代而取消）与 WebKit 的 102（响应转为下载）不是页面失败。
    func navigationFailed(of webView: WKWebView, error: Error) {
        let nsError = error as NSError
        let interrupted = nsError.domain == "WebKitErrorDomain" && nsError.code == 102
        let cancelled = nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
        guard webView === currentWebView, !cancelled, !interrupted else { return }
        // [EN] The address that failed: WebKit gives it as a URL (`NSURLErrorFailingURLErrorKey`) or as text; only without it the web view's own address (the previous page) is used.
        // [CN] 失败的地址：WebKit 以 URL（`NSURLErrorFailingURLErrorKey`）或文本给出；都没有时才用 web view 自己的地址（上一个页面）。
        let failing = (nsError.userInfo[NSURLErrorFailingURLErrorKey] as? URL)
            ?? (nsError.userInfo[NSURLErrorFailingURLStringErrorKey] as? String).flatMap { URL(string: $0) }
        // [EN] Not remembered: an address no web view can load (an app link such as `weixin://`: Retry would fail every time and page A would not come back), the
        //      address of the shown page (a failed refresh: Retry must be a reload with the page's own headers and body), and an unknown address.
        // [CN] 不记录：没有 web view 能加载的地址（`weixin://` 这类 App 链接：重试每次都会失败，页面 A 回不来）、当前显示页面自己的地址（刷新失败：
        //      重试必须是 reload，保留页面自己的请求头与请求体）、未知地址。
        // [EN] The entry that WebKit kept for a refused address (iOS 26.5: `about:blank`, its `initialURL` the address) fails again (Retry): the error page names that address and the load events that follow are not ignored (no
        //      `about:blank` commit comes after a failure). [CN] WebKit 为被拒绝地址保留的条目（iOS 26.5：`about:blank`，其 `initialURL` 是该地址）再次失败（重试）：错误页显示该地址，之后的加载事件不再被忽略
        //      （失败之后没有 `about:blank` 的提交）。
        // [EN] Only when the failing address is that entry's (or none is given): a different address that fails under it is a failure of its own and names itself. [CN] 只有失败的地址就是该条目的地址（或没有给出地址）时才如此：在它之下失败的另一个地址是它自己的失败，显示它自己。
        if webView.url?.absoluteString == "about:blank", let entry = webView.backForwardList.currentItem?.initialURL, entry.scheme?.lowercased() != "about",
           failing == nil || failing == entry {
            navigationRefused(of: webView, address: entry)
            ignoresLoadEvents = false
            return
        }
        let neverLoads = nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorUnsupportedURL
        failedURL = (neverLoads || failing == nil || failing == webView.url) ? nil : failing
        statusFailureURL = nil
        errorCoversShownPage = (webView as? CYLWebView)?.provisionalFailureCoveredShownPage ?? false
        loadErrorPage?.scenario = .retryButton
        pageLoadFailed(url: failing?.absoluteString ?? webView.url?.absoluteString, description: nsError.localizedDescription)
        updateState()
    }

    /// [EN] The main frame of the page on screen could not be loaded, or the server answered it with a status of 400 or more: shows the error page of CYLSearch. `url` and
    ///      `description` ("HTTP 503" for a status) go to `pageLoadState` (`failureDescription`); CYLSearch's error page has no text for them yet, so it shows its own message:
    ///      "The network is slow" for a load that failed, "The server is taking a break" for a status of 500 or more, "Something went wrong" for 400 to 499 (see `responseReceived`).
    ///      Override it to keep the server's page on screen (as the Android `onPageLoadFailed`).
    /// [CN] 当前页面的主框架无法加载，或服务器以不小于 400 的状态码应答：显示 CYLSearch 的错误页。`url` 与 `description`（状态码时为 "HTTP 503"）交给
    ///      `pageLoadState`（`failureDescription`）；CYLSearch 的错误页目前没有显示它们的文字位置，所以显示它自己的文案：加载失败为"网络较慢"，状态码不小于 500 为
    ///      "服务器正在休息"，400 至 499 为"出了点问题"（见 `responseReceived`）。重写它可让服务器的页面继续显示（与 Android 的 `onPageLoadFailed` 相同）。
    open func pageLoadFailed(url: String?, description: String) {
        pageLoadState.pageFailed(url, description: description)
        reportFailed(url, description: description)
    }

    // [EN] FIX: An answer of the main frame with a status of 400 or more is a failed load, as on Android (`onReceivedHttpError`) and HarmonyOS: the error page covers the page,
    //      which stays behind it and in the history (no cancel: that would cut the history and end in error 102). Retry and refresh reload it (`failedURL` is nil once the
    //      failing page is the one shown; before that it holds the failing address). Not for a frame, an image, a download or an answer the web view does not show (`canShowMIMEType`).
    // [CN] FIX: 主框架的应答状态码不小于 400 即加载失败，与 Android（`onReceivedHttpError`）和 HarmonyOS 一致：错误页盖在页面上，页面留在其后和历史中
    //      （不取消：取消会截断历史并以错误 102 结束）。重试与刷新会重新加载它（出错的页面成为当前页面之后 `failedURL` 为 nil；在此之前它保存出错的地址）。
    //      子 frame、图片、下载以及 web view 不显示的应答不受影响（`canShowMIMEType`）。
    func responseReceived(of webView: WKWebView, _ response: WKNavigationResponse) {
        guard response.isForMainFrame, response.canShowMIMEType else { return }
        // [EN] The load-with-GET rule belongs to the page (the web view), so it is written for a web view in a background tab too, before the check of the tab on screen. A page without an HTTP answer
        //      (`file:`) and an answer below 400 are no page of a form POST. [CN] "以 GET 加载"的规则属于页面（web view），所以后台标签页的 web view 也写入，先于对屏幕上标签页的判断。没有 HTTP 应答的页面（`file:`）与
        //      小于 400 的应答不是表单 POST 的页面。
        let http = response.response as? HTTPURLResponse
        (webView as? CYLWebView)?.retryLoadsWithGET = (http?.statusCode ?? 0) >= 400 && (webView as? CYLWebView)?.lastMainFrameMethod != "GET"
        // [EN] `keepsServerErrorPage`: the page the server sent for 401, 403 or 404 stays, as a page that loaded (not for an answer without a body: there is no page to keep). The web view remembers it as a
        //      page without a status error, so a Back to it later shows it too, whatever the switch says by then. [CN] `keepsServerErrorPage`：服务器为 401、403、404 发来的页面保留，按已加载的页面处理
        //      （没有正文的应答除外：没有页面可保留）。web view 把它记为没有状态码错误的页面，所以之后后退到它时同样显示，不论那时开关怎么设。
        // [EN] Written before the check of the tab on screen: a kept page that commits in a background tab is stored as a page without a status error too. [CN] 先于对屏幕上标签页的判断写入：在后台标签页提交的保留页面同样记为没有状态码错误的页面。
        let keepsPage = http.map { keepsServerErrorPage && [401, 403, 404].contains($0.statusCode) && $0.expectedContentLength != 0 } ?? false
        if keepsPage { (webView as? CYLWebView)?.pendingEntryStatus = 0 }
        guard webView === currentWebView, let http else { return }
        guard http.statusCode >= 400, !keepsPage else {
            // [EN] The same address answered well this time (it was entered again): the old error page leaves. [CN] 同一地址这次应答正常（再次输入了它）：旧的错误页退出。
            if statusFailureURL != nil, pageLoadState.showsFailure { pageLoadState.retryStarted() }
            statusFailureURL = nil
            errorCoversShownPage = false
            return
        }
        // [EN] Until the failing page commits (its first body bytes) the web view still shows the page before it: a Retry then loads the failing address, not that page. [CN] 出错的页面提交（收到第一批正文字节）之前，web view 仍显示它之前的页面：此时重试加载出错的地址，而不是那个页面。
        failedURL = (http.url != nil && http.url != webView.backForwardList.currentItem?.url) ? http.url : nil
        statusFailureURL = http.url?.absoluteString
        // [EN] Until its page commits, the error page covers the page before it (a step of its own, not of the history); the commit ends that (`navigationCommitted`). [CN] 出错的页面提交之前，错误页盖在它之前的页面上（这是它自己的一步，不是历史中的一步）；提交时结束（`navigationCommitted`）。
        errorCoversShownPage = failedURL != nil
        ignoresLoadEvents = true
        loadErrorPage?.scenario = http.statusCode >= 500 ? .serverError : .retryOutlinedButton
        pageLoadFailed(url: http.url?.absoluteString, description: "HTTP \(http.statusCode)")
        updateState()
    }

    // [EN] WebKit refused to open `address` and shows `about:blank` (no failure call arrives, see `CYLWebView.navigationRefusedHandler`): the error page shows with the address that was
    //      typed, Retry loads that address again, and the page before it stays in the history (Back reaches it).
    // [CN] WebKit 拒绝打开 `address` 并显示 `about:blank`（没有失败回调，见 `CYLWebView.navigationRefusedHandler`）：错误页显示用户输入的地址，重试再次加载该地址，
    //      之前的页面留在历史中（后退可以回到它）。
    // [EN] Measured on iOS 26.5: Back or Forward to the entry that WebKit kept for it shows `about:blank` too (its `initialURL` is the address): the error page shows again, and Back goes on from there.
    // [CN] iOS 26.5 实测：后退或前进到 WebKit 为它保留的条目同样显示 `about:blank`（其 `initialURL` 是该地址）：再次显示错误页，后退可以继续。
    func navigationRefused(of webView: WKWebView, address: URL) {
        guard webView === currentWebView else { return }
        failedURL = address
        statusFailureURL = nil
        ignoresLoadEvents = true
        errorCoversShownPage = false
        loadErrorPage?.scenario = .retryButton
        pageLoadFailed(url: address.absoluteString, description: "WebKit does not open this address")
        updateState()
    }

    // [EN] True from the answer with a status of 400 or more until a new navigation starts or the load ends: the load events of the page behind the error page are not a new page.
    // [CN] 从状态码不小于 400 的应答起，到新导航开始或加载结束为止为 true：错误页后面的页面的加载事件不算新页面。
    private var ignoresLoadEvents = false

    // [EN] The page behind the status error page answered a request that was not a GET (a form POST): Retry loads its address with GET once, it never sends the form again unasked. The flag is kept
    //      by the web view (`CYLWebView.retryLoadsWithGET`), so it follows the page into another tab and back; it is cleared when a Back or Forward commits, and by a new answer of the web view. Known cost:
    //      after POST 500, Back, Forward, a refresh sends the POST again (as before).
    // [CN] 状态码错误页后面的页面应答的是非 GET 请求（表单 POST）：重试以 GET 加载其地址一次，不会未经询问再次发送表单。该标记由 web view 保存（`CYLWebView.retryLoadsWithGET`），
    //      因此随页面切换到其他标签页再回来仍在；后退或前进提交时、以及 web view 有新应答时清除。已知代价：POST 500 之后后退、前进再刷新，会再次发送该 POST（与之前相同）。
    var retryLoadsWithGET: Bool {
        get { (currentWebView as? CYLWebView)?.retryLoadsWithGET ?? false }
        set { (currentWebView as? CYLWebView)?.retryLoadsWithGET = newValue }
    }

    // [EN] A new main frame navigation (not a `#fragment` change of the page on screen) starts: the page behind a status error page is no longer the one that loads.
    // [CN] 新的主框架导航开始（不是当前页面的 `#fragment` 变化）：状态码错误页后面的页面不再是正在加载的页面。
    func navigationStarted(of webView: WKWebView, _ action: WKNavigationAction) {
        guard webView === currentWebView else { return }
        // [EN] A `#fragment` change keeps the document and has the address of the history entry on screen without its fragment. Not Back or Forward (they load a page), and not a reload. `webView.url`
        //      is not used: WebKit moves it to the asked address when a navigation starts, and a new address that it shows is a new page. [CN] `#fragment` 变化保持文档，其地址与屏幕上历史条目的地址
        //      （不含 fragment）相同。后退与前进（它们会加载页面）、重新加载不算。不使用 `webView.url`：导航开始时 WebKit 就把它改为所请求的地址，而它显示的新地址是一个新页面。
        let movesInHistory = action.navigationType == .backForward
        if !movesInHistory, let target = action.request.url, let current = webView.backForwardList.currentItem?.url, target.fragment != nil, action.navigationType != .reload,
           target.absoluteString.components(separatedBy: "#")[0] == current.absoluteString.components(separatedBy: "#")[0] {
            return
        }
        ignoresLoadEvents = false
        // [EN] The page behind an earlier status error page is no longer the one that loads: its address must not clear the `failedURL` of the next failure. [CN] 之前状态码错误页后面的页面不再是正在加载的页面：它的地址不能清除下一次失败的 `failedURL`。
        statusFailureURL = nil
    }

    // [EN] The address whose status of 400 or more put the error page on screen, while its page still loads. [CN] 因状态码不小于 400 而显示错误页的地址（其页面仍在加载期间）。
    private var statusFailureURL: String?

    private var fieldShowsFailure = false

    // [EN] The error page of a load that never committed (a refused connection, a certificate error, an unknown host) is on top of the page that the web view still shows: that page is the current history
    //      item, and the failed address has no entry. Back takes the error page away and shows that page (it is not a step in the history, so with the page first in the history `canGoBack` is false, and with
    //      an older page behind it `goBack()` would skip it). An error page for a status (400 or more) is of a committed page: Back is the history's Back. WebKit's own entry for a refused address
    //      (iOS 26.5: `about:blank`, its `initialURL` is the address) is a history entry too.
    // [CN] 从未提交的加载（连接被拒绝、证书错误、未知主机）的错误页盖在 web view 仍显示的页面上：该页面是当前历史条目，失败的地址没有条目。后退撤掉错误页并显示该页面（这不是历史中的一步：
    //      该页面是历史中的第一页时 `canGoBack` 为 false，它之前还有更早的页面时 `goBack()` 会跳过它）。状态码（不小于 400）的错误页属于已提交的页面：后退就是历史的后退。
    //      WebKit 为被拒绝地址保留的条目（iOS 26.5：`about:blank`，其 `initialURL` 是该地址）同样是历史条目。
    var errorPageCoversTheCurrentPage: Bool {
        // [EN] No page address: nothing is behind the error page. `about:blank` with a history entry is an entry of its own (WebKit's entry for a refused address): Back is the history's. A page from
        //      `loadHTMLString` has no history entry and is covered like any other. [CN] 没有页面地址：错误页之后什么也没有。带历史条目的 `about:blank` 是它自己的条目（WebKit 为被拒绝地址保留的条目）：后退就是历史的后退。
        //      来自 `loadHTMLString` 的页面没有历史条目，与其他页面一样被盖住。
        guard pageLoadState.showsFailure, errorCoversShownPage, let webView = currentWebView, let url = webView.url else { return false }
        return !(url.absoluteString == "about:blank" && webView.backForwardList.currentItem != nil)
    }

    // [EN] The error page lies over the page that was on screen when a load never committed (also while a status error page waits for its own page to commit). Set by the failure and the status answer, cleared when
    //      the error page leaves and when a page commits. [CN] 错误页盖在加载从未提交时屏幕上的页面上（状态码错误页等待其自己的页面提交期间也是）。由失败与状态码应答设置，错误页退出与页面提交时清除。
    private var errorCoversShownPage = false

    // [EN] A page of the main frame committed: a status error page now lies over its own page (a step in the history). A Back or Forward to a page that was answered with 400 or more shows its error page again
    //      (the answer is not sent again); the next Back is the history's. [CN] 主框架的页面提交：状态码错误页此时盖在它自己的页面上（历史中的一步）。后退或前进到曾以不小于 400 的状态码应答的页面时，再次显示其错误页
    //      （应答不会再次发送）；再下一次后退是历史的后退。
    func navigationCommitted(of webView: WKWebView) {
        guard webView === currentWebView else { return }
        errorCoversShownPage = false
        report(CYLWebPageEvent(kind: .pageStarted, url: webView.url?.absoluteString))
        let status = (webView as? CYLWebView)?.currentEntryStatus ?? 0
        guard status >= 400, !pageLoadState.showsFailure else {
            updateState()
            return
        }
        failedURL = nil
        statusFailureURL = webView.url?.absoluteString
        ignoresLoadEvents = true
        loadErrorPage?.scenario = status >= 500 ? .serverError : .retryOutlinedButton
        pageLoadFailed(url: webView.url?.absoluteString, description: "HTTP \(status)")
        updateState()
    }

    private func goBack() {
        guard errorPageCoversTheCurrentPage, let webView = currentWebView else {
            _ = currentWebView?.goBack()
            return
        }
        // [EN] Only a load that still runs is stopped (it ends the requests the shown page made since); no load starts. [CN] 只停止仍在进行的加载（它会结束屏幕上页面此后发出的请求）；不会开始任何加载。
        if webView.isLoading { webView.stopLoading() }
        failedURL = nil
        statusFailureURL = nil
        ignoresLoadEvents = false
        errorCoversShownPage = false
        // [EN] The page that was on screen before the failed load is shown again, as loaded. [CN] 失败的加载之前屏幕上的页面再次显示，状态为已加载。
        let address = webView.url?.absoluteString
        isReportingLoad = false
        pageLoadState.pageLeft()
        pageLoadState.pageFinished(address)
        report(CYLWebPageEvent(kind: .finished, url: address))
        updateState()
    }

    /**
     [EN] Whether an answer of 401, 403 or 404 keeps the page the server sent: it counts as loaded (finished, no error page, the address field shows its address, Back and Forward treat it as an ordinary page).
          Default false: an answer of 400 or more shows the error page. Every other status of 400 or more still shows the error page, and so does an answer without a body (`Content-Length: 0`). The value
          counts for the next answer, not for the page on screen. A Reload of a kept page loads it again with the rules of its status.
     [CN] 401、403、404 的应答是否保留服务器发来的页面：它按已加载处理（状态为完成、不显示错误页、地址栏显示其地址、后退与前进把它当作普通页面）。默认 false：不小于 400 的应答显示错误页。
          其他不小于 400 的状态码仍显示错误页，没有正文的应答（`Content-Length: 0`）也一样。该值对下一个应答生效，不改变屏幕上的页面。重新加载保留的页面时，按它的状态码规则再次加载。
     */
    @objc public var keepsServerErrorPage = false

    // [EN] Pan from the left edge while the error page covers a page: the same as the Back item (the web view's own swipe would skip the covered page). [CN] 错误页盖住页面时从左边缘滑动：与后退项相同（web view 自己的滑动会跳过被盖住的页面）。
    private lazy var errorEdgeSwipe: UIScreenEdgePanGestureRecognizer = {
        let gesture = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(errorPageEdgeSwiped(_:)))
        gesture.edges = .left
        gesture.isEnabled = false
        return gesture
    }()

    @objc private func errorPageEdgeSwiped(_ gesture: UIScreenEdgePanGestureRecognizer) {
        if gesture.state == .ended { goBack() }
    }

    private func updateState() {
        let canGoBack = (currentWebView?.canGoBack ?? false) || errorPageCoversTheCurrentPage
        let canGoForward = currentWebView?.canGoForward ?? false
        backItem.isEnabled = canGoBack
        forwardItem.isEnabled = canGoForward
        if errorEdgeSwipe.view == nil { view.addGestureRecognizer(errorEdgeSwipe) }
        errorEdgeSwipe.isEnabled = allowsBackForwardNavigationGestures && errorPageCoversTheCurrentPage
        currentWebView?.allowsBackForwardNavigationGestures = allowsBackForwardNavigationGestures && !errorPageCoversTheCurrentPage
        addressBar.canGoBack = canGoBack
        addressBar.canGoForward = canGoForward
        // [EN] While an error page shows, the field names the address that failed (the typed one), as in Chrome: WebKit's own address is the page before it or `about:blank`. For a status error
        //      the failing page is WebKit's own address (it follows the page's `history.replaceState` and `location.hash`), so there `failedURL` is not used. [CN] 错误页显示期间，地址栏显示失败的地址（用户输入的），与 Chrome 一致：
        //      WebKit 自己的地址是之前的页面或 `about:blank`。状态码错误时出错的页面就是 WebKit 自己的地址（随页面的 `history.replaceState` 与 `location.hash` 变化），所以那里不用 `failedURL`。
        // [EN] Not while the user edits the field: what they type stays (the setter writes into the text field also during editing); `searchBarViewDidEndEditing` shows the address after it. [CN] 用户正在编辑地址栏时不赋值：输入的内容保留（setter 在编辑期间也会写入文本框）；编辑结束后由 `searchBarViewDidEndEditing` 显示地址。
        if !addressBar.textField.isFirstResponder {
            addressBar.text = (pageLoadState.showsFailure && statusFailureURL == nil ? failedURL?.absoluteString : nil) ?? currentWebView?.url?.absoluteString
        }
        updatePopGestures()
        reportAddressAndHistory()
        pageCountItem.image = UIImage(systemName: "\(min(max(webViews.count, 1), 50)).square")
    }

    private func reloadItems() {
        var items: [CYLFlatDesignTabBarItem] = navigationStyle == .tabBar ? [backItem, forwardItem] : []
        items.append(newPageItem)
        if showsPageCountItem {
            items.append(pageCountItem)
        }
        tabBar.items = items + customItems
        updateState()
    }

    // [EN] As in Chrome: a usable button is dark, an unusable one (back with no history) is light grey.
    // [CN] 与 Chrome 一致：可用按钮为深色，不可用（无历史时的后退）为浅灰。
    private static func tabBarAppearance() -> UITabBarAppearance {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.stackedLayoutAppearance.normal.iconColor = .label
        appearance.stackedLayoutAppearance.disabled.iconColor = .quaternaryLabel
        return appearance
    }

    private static func item(systemName: String, label: String) -> CYLFlatDesignTabBarItem {
        let image = UIImage(systemName: systemName)
        let item = CYLFlatDesignTabBarItem(title: nil, image: image, selectedImage: image)
        item.accessibilityLabel = label
        return item
    }

    // MARK: - CYLFlatDesignTabBarDelegate

    public func tabBar(_ tabBar: CYLFlatDesignTabBar, didSelect item: CYLFlatDesignTabBarItem) {
        // [EN] A tool bar button leaves the address field. [CN] 点底部按钮即离开地址栏。
        addressBar.hideKeyboard()
        if item === backItem {
            goBack()
        } else if item === forwardItem {
            _ = currentWebView?.goForward()
        } else if item === newPageItem {
            plusButtonTapped()
        } else if item === pageCountItem {
            showPageList()
        } else {
            customItemHandler?(item)
        }
    }

    // [EN] The plus button's tap, and the tap of its item where the bar shows no plus button (inside a host's
    //      CYLTabBarController).
    // [CN] PlusButton 的点击；当 TabBar 不显示 PlusButton（位于宿主 CYLTabBarController 内）时，也是其按钮的点击。
    func plusButtonTapped() {
        addressBar.hideKeyboard()
        openPage(nil)
    }

    private func showPageList() {
        let list = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        for (index, webView) in webViews.enumerated() {
            let title = webView.title.flatMap { $0.isEmpty ? nil : $0 } ?? webView.url?.absoluteString ?? "New page"
            list.addAction(UIAlertAction(title: title, style: .default) { [weak self] _ in self?.showPage(at: index) })
        }
        list.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        list.popoverPresentationController?.sourceView = tabBar
        list.popoverPresentationController?.sourceRect = tabBar.bounds
        present(list, animated: true)
    }

    // MARK: - CYLSearchBarViewDelegate

    public func searchBarViewSearchButtonClicked(_ searchBarView: CYLSearchBarView) {
        // [EN] A web address is completed; anything else goes to `addressBar.searchEngineURLTemplate`. [CN] 网址补全；其他内容用默认搜索引擎搜索。
        let address = searchBarView.submittedAddress
        guard !address.isEmpty, let url = URL(string: address) else { return }
        guard searchesTypedText else {
            submitAddress(searchBarView.text ?? address)
            return
        }
        if showsSuggestions { suggestionView.suggestionCache?.addQuery(searchBarView.text ?? address) }
        _ = searchBarView.resignFirstResponder()
        _ = currentWebView?.load(URLRequest(url: url))
    }

    public func searchBarViewShouldBeginEditing(_ searchBarView: CYLSearchBarView) -> Bool {
        addressBarTapHandler == nil
    }

    public func searchBarViewDidTapWhileNotEditable(_ searchBarView: CYLSearchBarView) {
        addressBarTapHandler?()
    }

    public func searchBarViewDidBeginEditing(_ searchBarView: CYLSearchBarView) {
        // [EN] As in Chrome, the field takes the whole bar while typing. [CN] 与 Chrome 一致：输入时地址框占满整栏。
        searchBarView.showsBackForwardButtons = false
        // [EN] While typing, the only cross is the field's: it ends editing. [CN] 输入时只保留地址框的 ✕（结束编辑）。
        if navigationStyle == .searchBar {
            navigationItem.setHidesBackButton(true, animated: false)
        }
        // [EN] As in Chrome: on focus everything is listed; typing filters. [CN] 与 Chrome 一致：聚焦时展示全部，输入后过滤。
        showSuggestions(for: "")
    }

    public func searchBarView(_ searchBarView: CYLSearchBarView, textDidChange text: String) {
        showSuggestions(for: text)
    }

    // [EN] With nothing to list, the page stays visible. [CN] 没有可展示的内容时保持网页可见。
    private func showSuggestions(for query: String) {
        guard showsSuggestions else { return }
        suggestionView.setQuery(query, submit: false)
        suggestionView.isHidden = !suggestionView.listsContent
        // [EN] The list lies outside the bar: a touch on it (a tag, the fold control) must not end editing. [CN] 备选列表在搜索框之外：点击标签或折叠按钮不应结束编辑。
        addressBar.dismissesKeyboardOnOutsideTouch = suggestionView.isHidden
    }

    public func searchBarViewDidEndEditing(_ searchBarView: CYLSearchBarView) {
        searchBarView.showsBackForwardButtons = navigationStyle == .searchBar
        if navigationStyle == .searchBar {
            navigationItem.setHidesBackButton(false, animated: false)
        }
        suggestionView.isHidden = true
        searchBarView.dismissesKeyboardOnOutsideTouch = true
        // [EN] The user left the field without a submit: it shows the page's address again (after the field has resigned: the call comes while `isFirstResponder` may still be true). [CN] 用户离开地址栏而没有提交：地址栏重新显示页面的地址（在文本框放弃第一响应者之后：调用到达时 `isFirstResponder` 可能仍为 true）。
        scheduleStateUpdate()
    }

    // MARK: - CYLSearchViewDelegate

    public func searchView(_ searchView: CYLSearchView, didSelectSuggestion suggestion: String, at index: UInt) {
        addressBar.text = suggestion
        searchBarViewSearchButtonClicked(addressBar)
    }

    // [EN] The copied-text tag submits through the view itself. [CN] 剪切板标签经由备选框自身提交。
    public func searchView(_ searchView: CYLSearchView, didSubmitText text: String) -> Bool {
        addressBar.text = text
        searchBarViewSearchButtonClicked(addressBar)
        return true
    }

    public func searchBarViewBackButtonClicked(_ searchBarView: CYLSearchBarView) {
        goBack()
    }

    public func searchBarViewForwardButtonClicked(_ searchBarView: CYLSearchBarView) {
        _ = currentWebView?.goForward()
    }
}

// [EN] A tap on the list beside its tags ends editing; a tag or the fold control does not.
// [CN] 点标签以外的空白处结束编辑；点标签或折叠按钮不结束。
final class CYLBesideTagsTapRecognizer: UITapGestureRecognizer, UIGestureRecognizerDelegate {
    private let action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
        super.init(target: nil, action: nil)
        addTarget(self, action: #selector(tapped))
        cancelsTouchesInView = false
        delegate = self
    }

    // [EN] A tag is a collection cell, the trash button a control. Judged at touch-down: folding moves the chevron.
    // [CN] 标签是集合视图单元格，清空按钮是控件。按下时判定：折叠后箭头会移位。
    func accepts(_ touched: UIView) -> Bool {
        !sequence(first: touched, next: \.superview).contains { $0 is UICollectionViewCell || $0 is UIControl }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        touch.view.map(accepts) ?? true
    }

    @objc private func tapped() {
        action()
    }
}
