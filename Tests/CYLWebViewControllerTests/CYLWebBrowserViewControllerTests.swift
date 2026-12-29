import CYLSearchViewController
import CYLTabBarController
import WebKit
import XCTest
@testable import CYLWebViewController

/**
 [EN] The browser's tab bar items and pages in both navigation styles.
 [CN] 两种导航样式下浏览器的 TabBar 项与页面。
 */
@MainActor
final class CYLWebBrowserViewControllerTests: XCTestCase {

    func testTabBarStyleReservesBackForwardAndNewPage() {
        let browser = CYLWebBrowserViewController(navigationStyle: .tabBar)
        browser.loadViewIfNeeded()
        XCTAssertEqual(browser.tabBar.items, [browser.backItem, browser.forwardItem, browser.newPageItem, browser.pageCountItem])
        XCTAssertFalse(browser.backItem.isEnabled)
        XCTAssertFalse(browser.forwardItem.isEnabled)
        XCTAssertFalse(browser.addressBar.showsBackForwardButtons)
    }

    func testTheDefaultBrowserHasBackForwardOnTheTabBar() {
        let browser = CYLWebBrowserViewController()
        browser.loadViewIfNeeded()
        XCTAssertEqual(browser.navigationStyle, .tabBar)
        XCTAssertEqual(browser.tabBar.items?.prefix(2), [browser.backItem, browser.forwardItem])
        XCTAssertFalse(browser.addressBar.showsBackForwardButtons)
    }

    func testSwipeGesturesAreOnForEveryPageUntilTurnedOff() {
        let browser = CYLWebBrowserViewController()
        browser.makeWebView = { CYLWebView(frame: .zero, configuration: cylTestConfiguration()) }
        browser.loadViewIfNeeded()
        browser.openPage(nil)
        XCTAssertEqual(browser.webViews.map(\.allowsBackForwardNavigationGestures), [true, true])
        browser.allowsBackForwardNavigationGestures = false
        browser.openPage(nil)
        XCTAssertEqual(browser.webViews.map(\.allowsBackForwardNavigationGestures), [false, false, false])
    }

    func testTheNavigationPopWaitsWhileThePageCanGoBack() throws {
        let browser = CYLWebBrowserViewController()
        let navigation = UINavigationController(rootViewController: UIViewController())
        // [EN] In a window: a web view outside one does not finish loading on a CI simulator.
        // [CN] 放入窗口：CI 模拟器上，不在窗口中的 web view 不会完成加载。
        let window = show(navigation)
        defer { withExtendedLifetime(window) {} }
        navigation.pushViewController(browser, animated: false)
        browser.loadViewIfNeeded()
        let pop = try XCTUnwrap(navigation.interactivePopGestureRecognizer)
        browser.viewDidAppear(false)
        XCTAssertTrue(pop.isEnabled, "the first page pops")

        for name in ["first", "second"] {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-\(name).html")
            try Data("<p>\(name)</p>".utf8).write(to: file)
            let loaded = XCTNSPredicateExpectation(predicate: NSPredicate { web, _ in
                (web as? CYLWebView)?.url?.lastPathComponent == file.lastPathComponent && (web as? CYLWebView)?.isLoading == false
            }, object: browser.currentWebView)
            browser.currentWebView?.loadFileURL(file, allowingReadAccessTo: file.deletingLastPathComponent())
            wait(for: [loaded], timeout: 60)
        }
        let paused = XCTNSPredicateExpectation(predicate: NSPredicate { gesture, _ in
            (gesture as? UIGestureRecognizer)?.isEnabled == false
        }, object: pop)
        wait(for: [paused], timeout: 10)

        browser.allowsBackForwardNavigationGestures = false
        XCTAssertTrue(pop.isEnabled, "turned off: the pop is untouched")
        browser.allowsBackForwardNavigationGestures = true
        XCTAssertFalse(pop.isEnabled)
        browser.viewWillDisappear(false)
        XCTAssertTrue(pop.isEnabled, "restored on the way out")
    }

    func testThePlusButtonIsLargerThanTheItemsAndOpensAPage() throws {
        let browser = CYLWebBrowserViewController()
        let window = show(UINavigationController(rootViewController: browser))
        defer { withExtendedLifetime(window) {} }
        XCTAssertTrue(browser.tabBar.context?.contains("CYLWeb") ?? false)
        XCTAssertTrue(browser.tabBar.hasPlusButton())
        XCTAssertFalse(browser.tabBar.hasPlusChildViewController())
        let button = try XCTUnwrap(plusButton(in: browser.tabBar))
        let icon = try XCTUnwrap(button.image(for: .normal))
        let itemIcon = try XCTUnwrap(browser.pageCountItem.image)
        XCTAssertGreaterThan(icon.size.height, itemIcon.size.height * 1.4, "larger than the bar's items")
        XCTAssertLessThan(icon.size.height, itemIcon.size.height * 2.2, "but not much larger")
        let itemView = try XCTUnwrap(imageView(showing: itemIcon, in: browser.tabBar))
        XCTAssertEqual(button.convert(CGPoint(x: button.bounds.midX, y: button.bounds.midY), to: browser.tabBar).y,
                       itemView.convert(CGPoint(x: itemView.bounds.midX, y: itemView.bounds.midY), to: browser.tabBar).y,
                       accuracy: 1.5, "on the items' centre line")
        XCTAssertTrue(type(of: button).tabBarContext().contains("CYLWeb"))
        let count = browser.webViews.count
        // [EN] A package test has no application to send the event: call the registered action.
        // [CN] 包测试没有 application 派发事件：直接调用已注册的 action。
        let action = try XCTUnwrap(button.actions(forTarget: button, forControlEvent: .touchUpInside)?.first)
        button.perform(NSSelectorFromString(action))
        XCTAssertEqual(browser.webViews.count, count + 1)
    }

    private func imageView(showing image: UIImage, in view: UIView) -> UIImageView? {
        if let imageView = view as? UIImageView, imageView.image?.pngData() == image.pngData() { return imageView }
        return view.subviews.lazy.compactMap { self.imageView(showing: image, in: $0) }.first
    }

    private func plusButton(in view: UIView) -> CYLWebPlusButton? {
        (view as? CYLWebPlusButton) ?? view.subviews.lazy.compactMap { self.plusButton(in: $0) }.first
    }

    func testTheLoadStateFollowsLoadingAndProgress() {
        let browser = CYLWebBrowserViewController()
        browser.loadViewIfNeeded()
        browser.loadChanged(isLoading: true, progress: 0.4, url: "https://example.com/")
        XCTAssertTrue(browser.pageLoadState.isLoading)
        XCTAssertEqual(browser.pageLoadState.progress, 0.4, accuracy: 0.001)
        XCTAssertEqual(browser.addressBar.searchIconLoadProgress, 0.4, accuracy: 0.001)
        XCTAssertNotNil(browser.addressBar.searchIcon, "without an icon nothing animates")
        browser.loadChanged(isLoading: false, progress: 1, url: "https://example.com/")
        XCTAssertFalse(browser.pageLoadState.isLoading)
        XCTAssertEqual(browser.pageLoadState.progress, 1)
        XCTAssertEqual(browser.addressBar.searchIconLoadProgress, 0, "the icon stops when the load ends")
    }

    func testALoadShowsTheTopBarHUDOverThePage() {
        let browser = CYLWebBrowserViewController()
        let window = show(UINavigationController(rootViewController: browser))
        defer { withExtendedLifetime(window) {} }
        browser.loadChanged(isLoading: true, progress: 0.4, url: "https://example.com/")
        XCTAssertTrue(containsHUD(browser.view), "the progress bar is over the page")
    }

    private func containsHUD(_ view: UIView) -> Bool {
        NSStringFromClass(type(of: view)).contains("CYLPlaceholderHUD") || view.subviews.contains { containsHUD($0) }
    }

    func testALoadedPageEndsAtProgressOne() throws {
        let browser = CYLWebBrowserViewController()
        let window = show(UINavigationController(rootViewController: browser))
        defer { withExtendedLifetime(window) {} }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-progress.html")
        try Data("<p>progress</p>".utf8).write(to: file)
        let finished = XCTNSPredicateExpectation(predicate: NSPredicate { state, _ in
            (state as? CYLSearchPageLoadState)?.phase == .finished
        }, object: browser.pageLoadState)
        browser.currentWebView?.loadFileURL(file, allowingReadAccessTo: file.deletingLastPathComponent())
        wait(for: [finished], timeout: 60)
        XCTAssertEqual(browser.pageLoadState.progress, 1)
    }

    func testInsideAHostsTabBarControllerTheHostKeepsItsPlusButton() {
        CYLHostTestPlusButton.register()
        let browser = CYLWebBrowserViewController()
        let host = CYLTabBarController(viewControllers: [UINavigationController(rootViewController: browser), UIViewController()],
                                       tabBarItemsAttributes: [[CYLTabBarItemTitle: "Web"], [CYLTabBarItemTitle: "Me"]])
        let window = show(host)
        defer { withExtendedLifetime(window) {} }
        XCTAssertNotNil(find(CYLHostTestPlusButton.self, in: host.view), "the host's own button")
        XCTAssertNil(find(CYLWebPlusButton.self, in: host.view), "no second plus button in a host")
        XCTAssertTrue(browser.tabBar.items?.contains(browser.newPageItem) ?? false)
    }

    private func find<T: UIView>(_ type: T.Type, in view: UIView) -> T? {
        (view as? T) ?? view.subviews.lazy.compactMap { self.find(type, in: $0) }.first
    }

    func testSearchBarStyleMovesBackForwardToTheSearchBar() {
        let browser = CYLWebBrowserViewController(navigationStyle: .searchBar)
        browser.loadViewIfNeeded()
        XCTAssertEqual(browser.tabBar.items, [browser.newPageItem, browser.pageCountItem])
        XCTAssertTrue(browser.addressBar.showsBackForwardButtons)
    }

    func testOnlyTheSearchBarStyleShowsACrossAsTheWayOut() {
        for style in [CYLWebNavigationStyle.tabBar, .searchBar] {
            let browser = CYLWebBrowserViewController(navigationStyle: style)
            let navigation = UINavigationController(rootViewController: UIViewController())
            navigation.pushViewController(browser, animated: false)
            browser.loadViewIfNeeded()
            browser.viewWillAppear(false)
            XCTAssertEqual(browser.navigationItem.standardAppearance?.backIndicatorImage == UIImage(systemName: "xmark"),
                           style == .searchBar)
            browser.searchBarViewDidBeginEditing(browser.addressBar)
            XCTAssertEqual(browser.navigationItem.hidesBackButton, style == .searchBar)
            browser.searchBarViewDidEndEditing(browser.addressBar)
            XCTAssertFalse(browser.navigationItem.hidesBackButton)
        }
    }

    func testOnlyASecondLevelPageOrDeeperShowsBack() {
        for style in [CYLWebNavigationStyle.tabBar, .searchBar] {
            let first = CYLWebBrowserViewController(navigationStyle: style)
            let rootStack = UINavigationController(rootViewController: first)
            first.loadViewIfNeeded()
            first.viewWillAppear(false)
            XCTAssertTrue(first.isFirstLevel)
            XCTAssertNil(rootStack.navigationBar.backItem, "level 1 has no back")
            XCTAssertNil(first.navigationItem.standardAppearance?.backIndicatorImage, "no cross at level 1")

            let second = CYLWebBrowserViewController(navigationStyle: style)
            rootStack.pushViewController(second, animated: false)
            second.loadViewIfNeeded()
            second.viewWillAppear(false)
            XCTAssertFalse(second.isFirstLevel)
            XCTAssertNotNil(rootStack.navigationBar.backItem, "level 2 has back")
            XCTAssertEqual(second.navigationItem.standardAppearance?.backIndicatorImage == UIImage(systemName: "xmark"),
                           style == .searchBar)
        }
        XCTAssertTrue(CYLWebBrowserViewController().isFirstLevel, "no navigation stack: level 1")
    }

    func testTheAddressFieldDoesNotRewriteWhatIsTyped() {
        let browser = CYLWebBrowserViewController()
        browser.loadViewIfNeeded()
        XCTAssertEqual(browser.addressBar.autocapitalizationType, .none)
        XCTAssertEqual(browser.addressBar.autocorrectionType, .no)
    }

    func testSearchBarStyleHidesBackForwardWhileEditing() {
        let browser = CYLWebBrowserViewController(navigationStyle: .searchBar)
        browser.loadViewIfNeeded()
        browser.searchBarViewDidBeginEditing(browser.addressBar)
        XCTAssertFalse(browser.addressBar.showsBackForwardButtons)
        browser.searchBarViewDidEndEditing(browser.addressBar)
        XCTAssertTrue(browser.addressBar.showsBackForwardButtons)
    }

    func testTabBarStyleKeepsBackForwardOffTheAddressBarAfterEditing() {
        let browser = CYLWebBrowserViewController(navigationStyle: .tabBar)
        browser.loadViewIfNeeded()
        browser.searchBarViewDidBeginEditing(browser.addressBar)
        browser.searchBarViewDidEndEditing(browser.addressBar)
        XCTAssertFalse(browser.addressBar.showsBackForwardButtons)
    }

    func testNewPageItemAddsAndShowsAPage() {
        let browser = CYLWebBrowserViewController(navigationStyle: .tabBar)
        browser.loadViewIfNeeded()
        let first = browser.currentWebView
        browser.tabBar(browser.tabBar, didSelect: browser.newPageItem)
        XCTAssertEqual(browser.webViews.count, 2)
        XCTAssertFalse(browser.currentWebView === first)
        XCTAssertNil(first?.superview)
    }

    func testAPageOpenedBeforeTheViewLoadsIsTheOnlyPage() {
        let browser = CYLWebBrowserViewController(navigationStyle: .tabBar)
        browser.openPage(nil)
        XCTAssertEqual(browser.webViews.count, 1)
        XCTAssertTrue(browser.currentWebView === browser.webViews.first)
    }

    func testTheAddressFieldSearchesTextAndHasTheIconCancelButton() {
        let browser = CYLWebBrowserViewController(navigationStyle: .tabBar)
        browser.loadViewIfNeeded()
        XCTAssertEqual(browser.addressBar.cancelButtonStyle, .icon)
        browser.addressBar.text = "hello world"
        XCTAssertEqual(browser.addressBar.submittedAddress, "https://www.google.com/search?q=hello%20world")
    }

    func testTheAppsItemsFollowTheReservedOnesAndReportTheirTap() {
        let browser = CYLWebBrowserViewController(navigationStyle: .tabBar)
        browser.loadViewIfNeeded()
        let item = CYLFlatDesignTabBarItem(title: "History", image: nil, selectedImage: nil)
        var tapped: CYLFlatDesignTabBarItem?
        browser.customItemHandler = { tapped = $0 }
        browser.customItems = [item]
        XCTAssertTrue(browser.tabBar.items?.last === item)
        XCTAssertEqual(browser.tabBar.items?.count, 5)
        browser.tabBar(browser.tabBar, didSelect: item)
        XCTAssertTrue(tapped === item)
        XCTAssertEqual(browser.webViews.count, 1)
    }

    private func show(_ root: UIViewController) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = root
        window.makeKeyAndVisible()
        // The page's view is added on layout; the search bar moves on the next turn of the run loop.
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        window.layoutIfNeeded()
        return window
    }

    func testTheAddressBarIsInTheNavigationBarAndTheContentStartsBelowIt() throws {
        let browser = CYLWebBrowserViewController(navigationStyle: .tabBar)
        let navigation = UINavigationController(rootViewController: browser)
        let window = show(navigation)
        XCTAssertTrue(browser.navigationItem.titleView === browser.addressBar)

        let barBottom = navigation.navigationBar.convert(navigation.navigationBar.bounds, to: nil).maxY
        let page = try XCTUnwrap(browser.currentWebView?.superview)
        XCTAssertEqual(page.convert(page.bounds, to: nil).minY, barBottom, accuracy: 1)
        let list = browser.suggestionView
        XCTAssertEqual(list.convert(list.bounds, to: nil).minY, barBottom, accuracy: 1)

        // The list's own hidden search field leaves no blank strip above the suggestions.
        list.isHidden = false
        window.layoutIfNeeded()
        let table = list.suggestionsTableView
        // Only the 44 pt "Recent searches" header may sit between the bar and the list.
        XCTAssertLessThanOrEqual(table.convert(table.bounds, to: nil).minY, barBottom + 45)
        window.isHidden = true
    }

    func testWithoutANavigationControllerTheCoreAddsOneNavigationBar() {
        let browser = CYLWebBrowserViewController(navigationStyle: .tabBar)
        let window = show(browser)
        XCTAssertEqual(browser.view.subviews.filter { $0 is CYLSearchNavigationBar }.count, 1)
        XCTAssertEqual(browser.additionalSafeAreaInsets.top, CYLSearchNavigationBar.standardHeight)
        window.isHidden = true
    }

    func testOnlyATapBesideTheSuggestionTagsEndsEditing() throws {
        let browser = CYLWebBrowserViewController(navigationStyle: .tabBar)
        browser.loadViewIfNeeded()
        let recognizer = try XCTUnwrap(browser.suggestionView.gestureRecognizers?.compactMap { $0 as? CYLBesideTagsTapRecognizer }.first)
        let tag = UICollectionViewCell()
        let label = UILabel()
        tag.contentView.addSubview(label)
        XCTAssertFalse(recognizer.accepts(label))
        XCTAssertFalse(recognizer.accepts(UIButton()))
        XCTAssertTrue(recognizer.accepts(browser.suggestionView))
        XCTAssertTrue(recognizer.accepts(browser.suggestionView.suggestionsTagView))
    }

    func testTheSuggestionsAreShownWhileTypingAndASuggestionIsLoaded() {
        let browser = CYLWebBrowserViewController(navigationStyle: .tabBar)
        browser.loadViewIfNeeded()
        browser.suggestionView.showsCopiedTextTag = false
        browser.suggestionView.suggestionCacheName = UUID().uuidString
        XCTAssertTrue(browser.suggestionView.isHidden)

        // Nothing to list: the page stays visible.
        browser.searchBarViewDidBeginEditing(browser.addressBar)
        XCTAssertTrue(browser.suggestionView.isHidden)

        browser.suggestionView.suggestionCache?.addQuery("https://example.com/a")
        browser.searchBarViewDidBeginEditing(browser.addressBar)
        XCTAssertFalse(browser.suggestionView.isHidden)
        // A touch on the list (the fold control) must not end editing.
        XCTAssertFalse(browser.addressBar.dismissesKeyboardOnOutsideTouch)

        browser.searchView(browser.suggestionView, didSelectSuggestion: "https://example.com/a", at: 0)
        XCTAssertEqual(browser.addressBar.submittedAddress, "https://example.com/a")

        browser.searchBarViewDidEndEditing(browser.addressBar)
        XCTAssertTrue(browser.suggestionView.isHidden)
        XCTAssertTrue(browser.addressBar.dismissesKeyboardOnOutsideTouch)
    }

    // MARK: - Failed load, retry, refresh

    func testAMainFrameFailureSetsTheFailureStateAndACancelDoesNot() throws {
        let browser = CYLWebBrowserViewController()
        browser.loadViewIfNeeded()
        let web = try XCTUnwrap(browser.currentWebView)
        browser.pageLoadState.pageStarted("https://example.com/a")

        browser.navigationFailed(of: web, error: NSError(domain: NSURLErrorDomain, code: NSURLErrorCancelled))
        XCTAssertFalse(browser.pageLoadState.showsFailure, "-999: a new navigation replaced the load")
        browser.navigationFailed(of: web, error: NSError(domain: "WebKitErrorDomain", code: 102))
        XCTAssertFalse(browser.pageLoadState.showsFailure, "102: the response became a download")

        let error = NSError(domain: NSURLErrorDomain, code: NSURLErrorCannotConnectToHost, userInfo: [
            NSURLErrorFailingURLStringErrorKey: "https://example.com/a", NSLocalizedDescriptionKey: "refused"])
        browser.navigationFailed(of: web, error: error)
        XCTAssertTrue(browser.pageLoadState.showsFailure)
        XCTAssertEqual(browser.pageLoadState.failureDescription, "refused")
        XCTAssertEqual(browser.pageLoadState.url, "https://example.com/a")
    }

    func testAFailureOfAPageThatIsNotShownIsIgnored() throws {
        let browser = CYLWebBrowserViewController()
        browser.loadViewIfNeeded()
        let first = try XCTUnwrap(browser.currentWebView)
        browser.openPage(nil)
        browser.navigationFailed(of: first, error: NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut))
        XCTAssertFalse(browser.pageLoadState.showsFailure)
    }

    func testAFailedLoadReachesTheStateThroughTheNavigationDelegateAndRetryReloads() throws {
        let browser = CYLWebBrowserViewController()
        let window = show(UINavigationController(rootViewController: browser))
        defer { withExtendedLifetime(window) {} }
        browser.loadViewIfNeeded()
        let web = try XCTUnwrap(browser.currentWebView)
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-missing-\(UUID().uuidString).html")
        _ = web.load(URLRequest(url: missing))
        let failed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in browser.pageLoadState.showsFailure }, object: nil)
        wait(for: [failed], timeout: 30)
        XCTAssertEqual(browser.pageLoadState.url.flatMap { URL(string: $0) }?.lastPathComponent, missing.lastPathComponent)

        browser.retry()
        XCTAssertFalse(browser.pageLoadState.showsFailure, "retryStarted: the error state leaves at once")
        XCTAssertEqual(browser.pageLoadState.phase, .loading)
        let failedAgain = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in browser.pageLoadState.showsFailure }, object: nil)
        wait(for: [failedAgain], timeout: 30)
    }

    // [EN] FIX: [137] A navigation from a loaded page A to page B fails: Retry (the method and the error page's button) loads B, not A.
    // [CN] FIX: [137] 从已加载的页面 A 导航到页面 B 失败：重试（方法与错误页的按钮）加载的是 B，不是 A。
    func testRetryAfterAFailedNavigationFromALoadedPageLoadsTheFailedAddress() throws {
        let browser = CYLWebBrowserViewController()
        let window = show(UINavigationController(rootViewController: browser))
        defer { withExtendedLifetime(window) {} }
        browser.loadViewIfNeeded()
        let web = try XCTUnwrap(browser.currentWebView)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-retry-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let pageA = folder.appendingPathComponent("a.html")
        try "<html><body>A</body></html>".write(to: pageA, atomically: true, encoding: .utf8)
        let pageB = folder.appendingPathComponent("b-missing.html")
        _ = web.loadFileURL(pageA, allowingReadAccessTo: folder)
        let loaded = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in web.url?.lastPathComponent == "a.html" && !web.isLoading }, object: nil)
        wait(for: [loaded], timeout: 30)

        _ = web.load(URLRequest(url: pageB))
        let failed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in browser.pageLoadState.showsFailure }, object: nil)
        wait(for: [failed], timeout: 30)
        XCTAssertEqual(web.url?.lastPathComponent, "a.html", "the web view still shows page A")

        for useButton in [false, true] {
            if useButton {
                // [EN] What CYLSearch's Retry button does: `retryStarted()`, then the handler. [CN] 重试按钮所做的：`retryStarted()`，再调用回调。
                browser.pageLoadState.retryStarted()
                browser.addressBar.loadRetryHandler?()
            } else {
                browser.retry()
            }
            // [EN] B is missing, so loading B fails again; loading A would succeed. [CN] B 不存在，加载 B 会再次失败；加载 A 则会成功。
            let failedAgain = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in browser.pageLoadState.showsFailure }, object: nil)
            wait(for: [failedAgain], timeout: 30)
            XCTAssertEqual(browser.pageLoadState.url.flatMap { URL(string: $0) }?.lastPathComponent, "b-missing.html", useButton ? "button" : "retry()")
        }
    }

    // MARK: - what Retry and refresh load after a failure

    private struct RetryPages {
        let folder: URL
        func url(_ name: String) -> URL { folder.appendingPathComponent(name) }
        func write(_ name: String) throws { try "<html><body>\(name)</body></html>".write(to: url(name), atomically: true, encoding: .utf8) }
        func remove(_ name: String) { try? FileManager.default.removeItem(at: url(name)) }
    }

    private func makeRetryPages(_ names: [String]) throws -> RetryPages {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-retry-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let pages = RetryPages(folder: folder)
        for name in names { try pages.write(name) }
        return pages
    }

    private func openFile(_ pages: RetryPages, _ name: String, in web: WKWebView) {
        _ = web.loadFileURL(pages.url(name), allowingReadAccessTo: pages.folder)
        let loaded = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in web.url?.lastPathComponent == name && !web.isLoading }, object: nil)
        wait(for: [loaded], timeout: 30)
    }

    private func waitFor(_ description: String, timeout: TimeInterval = 30, _ condition: @escaping () -> Bool) {
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)], timeout: timeout)
    }

    // [EN] FIX: [137] B failed on page 1; the user shows page 2 and refreshes it: page 2 reloads itself, not B.
    // [CN] FIX: [137] B 在第 1 页失败；用户切换到第 2 页并刷新：第 2 页重新加载自己，而不是 B。
    func testAFailedAddressOfOnePageIsNotLoadedByARefreshOfAnotherPage() throws {
        let pages = try makeRetryPages(["a.html", "c.html"])
        let browser = CYLWebBrowserViewController()
        let window = show(UINavigationController(rootViewController: browser))
        defer { withExtendedLifetime(window) {} }
        browser.loadViewIfNeeded()
        let first = try XCTUnwrap(browser.currentWebView)
        let second = browser.openPage(nil)
        showInWindow(second)
        openFile(pages, "c.html", in: second)
        browser.showPage(at: 0)
        openFile(pages, "a.html", in: first)
        _ = first.load(URLRequest(url: pages.url("b-missing.html")))
        waitFor("failure") { browser.pageLoadState.showsFailure }

        browser.showPage(at: 1)
        browser.refresh(second)
        waitFor("reloaded") { !second.isLoading && browser.pageLoadState.phase != .loading }
        XCTAssertEqual(second.url?.lastPathComponent, "c.html", "page 2 keeps its address")
        XCTAssertFalse(browser.pageLoadState.showsFailure)
    }

    // [EN] FIX: [137] B failed; the page loads C: a refresh in between goes to the shown page, not to B.
    // [CN] FIX: [137] B 失败；页面加载 C：其间的刷新作用于当前页面，而不是 B。
    func testARefreshWhileTheNextPageLoadsDoesNotGoToTheFailedAddress() throws {
        let pages = try makeRetryPages(["a.html"])
        let browser = CYLWebBrowserViewController()
        let window = show(UINavigationController(rootViewController: browser))
        defer { withExtendedLifetime(window) {} }
        browser.loadViewIfNeeded()
        let web = try XCTUnwrap(browser.currentWebView)
        openFile(pages, "a.html", in: web)
        _ = web.load(URLRequest(url: pages.url("b-missing.html")))
        waitFor("failure") { browser.pageLoadState.showsFailure }
        // [EN] The next page starts loading (what the web view's `isLoading` reports). [CN] 下一个页面开始加载（web view 的 `isLoading` 所报告的）。
        browser.loadChanged(isLoading: true, progress: 0.2, url: pages.url("c.html").absoluteString)
        XCTAssertFalse(browser.pageLoadState.showsFailure, "the new load ends the error state")
        browser.refresh(web)
        waitFor("reloaded") { !web.isLoading && browser.pageLoadState.phase != .loading }
        XCTAssertEqual(web.url?.lastPathComponent, "a.html")
        XCTAssertFalse(browser.pageLoadState.showsFailure, "the refresh loaded the shown page, not the failed address")
    }

    // [EN] FIX: [137] A refresh of the shown page fails: Retry is a reload (the page's own headers and body stay), not a new plain GET.
    // [CN] FIX: [137] 刷新当前页面失败：重试是 reload（页面自己的请求头与请求体保留），不是新的普通 GET。
    func testRetryAfterAFailedRefreshIsAReload() throws {
        let pages = try makeRetryPages(["a.html"])
        let browser = CYLWebBrowserViewController()
        let window = show(UINavigationController(rootViewController: browser))
        defer { withExtendedLifetime(window) {} }
        browser.loadViewIfNeeded()
        let web = try XCTUnwrap(browser.currentWebView)
        openFile(pages, "a.html", in: web)
        pages.remove("a.html")
        browser.refresh(web)
        waitFor("failure") { browser.pageLoadState.showsFailure }
        XCTAssertNil(browser.failedURL, "the failed address is the shown page's own: Retry is a reload, which keeps the page's headers and body")
        try pages.write("a.html")
        // [EN] A plain `load(URLRequest)` of a file address has no read access: only `reload()` brings the page back. [CN] 对文件地址的普通 `load(URLRequest)` 没有读取权限：只有 `reload()` 能让页面回来。
        browser.retry()
        waitFor("page back") { !web.isLoading && browser.pageLoadState.phase != .loading }
        XCTAssertFalse(browser.pageLoadState.showsFailure, "the reload loaded the page again")
        XCTAssertEqual(web.url?.lastPathComponent, "a.html")
    }

    // [EN] FIX: [137] An app link (an address no web view loads) fails from page A: Retry shows page A again instead of failing every time.
    // [CN] FIX: [137] 从页面 A 打开 App 链接（没有 web view 能加载的地址）失败：重试重新显示页面 A，而不是每次都失败。
    func testRetryAfterAnAppLinkShowsThePageAgain() throws {
        let pages = try makeRetryPages(["a.html"])
        let browser = CYLWebBrowserViewController()
        let window = show(UINavigationController(rootViewController: browser))
        defer { withExtendedLifetime(window) {} }
        browser.loadViewIfNeeded()
        let web = try XCTUnwrap(browser.currentWebView)
        openFile(pages, "a.html", in: web)
        browser.navigationFailed(of: web, error: NSError(domain: NSURLErrorDomain, code: NSURLErrorUnsupportedURL,
                                                         userInfo: [NSURLErrorFailingURLErrorKey: URL(string: "weixin://dl/business")!]))
        XCTAssertTrue(browser.pageLoadState.showsFailure)
        XCTAssertNil(browser.failedURL, "an address no web view loads is not remembered")
        browser.retry()
        waitFor("page back") { !web.isLoading && browser.pageLoadState.phase != .loading }
        XCTAssertFalse(browser.pageLoadState.showsFailure, "page A is shown again")
        XCTAssertEqual(web.url?.lastPathComponent, "a.html")
    }

    // [EN] A failed Back (the failed address is a history entry): Retry goes to that entry again, so the entries after it stay.
    // [CN] 后退失败（失败的地址是一个历史条目）：重试回到该条目，其后的条目保留。
    func testRetryAfterAFailedBackKeepsTheForwardEntries() throws {
        let pages = try makeRetryPages(["a.html", "b.html", "c.html"])
        let browser = CYLWebBrowserViewController()
        let window = show(UINavigationController(rootViewController: browser))
        defer { withExtendedLifetime(window) {} }
        browser.loadViewIfNeeded()
        let web = try XCTUnwrap(browser.currentWebView)
        for name in ["a.html", "b.html", "c.html"] { openFile(pages, name, in: web) }
        // [EN] The failure is handed in: WebKit answers a Back to a file from its page cache, so a real failed Back cannot be made with a file. [CN] 失败由测试交入：WebKit 对文件的后退会从页面缓存应答，因此无法用文件制造真实的后退失败。
        browser.navigationFailed(of: web, error: NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut, userInfo: [NSURLErrorFailingURLErrorKey: pages.url("b.html")]))
        XCTAssertTrue(browser.pageLoadState.showsFailure)
        browser.retry()
        waitFor("b shown") { web.url?.lastPathComponent == "b.html" && !web.isLoading && browser.pageLoadState.phase != .loading }
        XCTAssertFalse(browser.pageLoadState.showsFailure)
        XCTAssertEqual(web.backForwardList.forwardList.map { $0.url.lastPathComponent }, ["c.html"], "c is still forward of b")
        XCTAssertEqual(web.backForwardList.backList.map { $0.url.lastPathComponent }, ["a.html"])
    }

    func testTheAppsOwnNavigationDelegateStillHearsAFailureOfAPageTheBrowserOpens() throws {
        final class FailureCatcher: NSObject, WKNavigationDelegate {
            var failures = 0
            func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { failures += 1 }
            func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failures += 1 }
        }
        let catcher = FailureCatcher()
        let browser = CYLWebBrowserViewController()
        browser.makeWebView = {
            let web = CYLWebView(frame: .zero)
            web.navigationDelegate = catcher
            return web
        }
        let window = show(UINavigationController(rootViewController: browser))
        defer { withExtendedLifetime(window) {} }
        browser.loadViewIfNeeded()
        let web = try XCTUnwrap(browser.currentWebView)
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-missing-\(UUID().uuidString).html")
        _ = web.load(URLRequest(url: missing))
        let failed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in browser.pageLoadState.showsFailure && catcher.failures > 0 }, object: nil)
        wait(for: [failed], timeout: 30)
        XCTAssertTrue(browser.pageLoadState.showsFailure, "the browser sees the failure")
        XCTAssertGreaterThan(catcher.failures, 0, "and so does the app's own navigation delegate")
    }

    func testTheErrorPagesRetryHandlerReloadsTheFailedPageAndAPageDeallocRunsItsTeardown() throws {
        var browser: CYLWebBrowserViewController? = CYLWebBrowserViewController()
        let window = show(UINavigationController(rootViewController: try XCTUnwrap(browser)))
        defer { withExtendedLifetime(window) {} }
        let shown = try XCTUnwrap(browser)
        shown.loadViewIfNeeded()
        XCTAssertNotNil(shown.addressBar.loadRetryHandler, "CYLSearch's Retry button has something to call")
        let web = try XCTUnwrap(shown.currentWebView)
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-missing-\(UUID().uuidString).html")
        _ = web.load(URLRequest(url: missing))
        let failed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in shown.pageLoadState.showsFailure }, object: nil)
        wait(for: [failed], timeout: 30)
        // [EN] What CYLSearch's Retry button does: `retryStarted()`, then the handler. [CN] 重试按钮所做的：`retryStarted()`，再调用回调。
        shown.pageLoadState.retryStarted()
        shown.addressBar.loadRetryHandler?()
        let failedAgain = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in shown.pageLoadState.showsFailure }, object: nil)
        wait(for: [failedAgain], timeout: 30)
        browser = nil
    }

    // [EN] A handler that the app sets on the address bar is called by the error page's Retry button.
    // [CN] App 设在搜索栏上的回调，由错误页的"重试"按钮调用。
    func testTheAppsRetryHandlerOnTheAddressBarIsCalledByTheErrorPagesRetry() {
        let browser = CYLWebBrowserViewController()
        let window = show(UINavigationController(rootViewController: browser))
        defer { withExtendedLifetime(window) {} }
        browser.loadViewIfNeeded()
        var calls = 0
        browser.addressBar.loadRetryHandler = { calls += 1 }
        browser.loadErrorPage?.retryHandler?()
        XCTAssertEqual(calls, 1)
    }

    // [EN] A handler that the app set before the view loaded is not replaced.
    // [CN] App 在视图加载之前设置的回调不会被替换。
    func testAHandlerSetBeforeTheViewLoadsStays() {
        let browser = CYLWebBrowserViewController()
        var calls = 0
        browser.addressBar.loadRetryHandler = { calls += 1 }
        let window = show(UINavigationController(rootViewController: browser))
        defer { withExtendedLifetime(window) {} }
        browser.loadViewIfNeeded()
        browser.loadErrorPage?.retryHandler?()
        XCTAssertEqual(calls, 1)
    }

    func testAPageThatDeallocatesRunsItsTeardown() {
        let before = CYLWebBrowserViewController.pageTeardownCount
        autoreleasepool {
            let browser = CYLWebBrowserViewController()
            browser.loadViewIfNeeded()
            XCTAssertEqual(CYLWebBrowserViewController.pageTeardownCount, before)
        }
        let ran = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in CYLWebBrowserViewController.pageTeardownCount > before }, object: nil)
        wait(for: [ran], timeout: 10)
    }

    func testRetryWithoutAnAddressDoesNothing() {
        let browser = CYLWebBrowserViewController()
        browser.loadViewIfNeeded()
        browser.retry()
        XCTAssertEqual(browser.pageLoadState.phase, .idle)
    }

    func testEveryPageHasARefreshHandlerThatStartsTheRefreshAndTheLoadEndEndsIt() throws {
        let browser = CYLWebBrowserViewController()
        browser.loadViewIfNeeded()
        let web = try XCTUnwrap(browser.currentWebView)
        // [EN] No address yet: the pull ends at once and the state is untouched. [CN] 尚无地址：刷新立即结束，状态不变。
        browser.refresh(web)
        XCTAssertFalse(browser.pageLoadState.isRefreshing)

        browser.pageLoadState.pageStarted("https://example.com/a")
        browser.pageLoadState.pageFinished("https://example.com/a")
        browser.refresh(web)
        XCTAssertTrue(browser.pageLoadState.isRefreshing)
        browser.pageLoadState.pageStarted("https://example.com/a")
        browser.pageLoadState.pageFinished("https://example.com/a")
        XCTAssertFalse(browser.pageLoadState.isRefreshing)
        XCTAssertFalse(CYLSearchView.isRefreshing(in: web.scrollView))
    }
}

private final class CYLHostTestPlusButton: CYLPlusButton, CYLPlusButtonSubclassing {
    static func plusButton() -> Any {
        let button = CYLHostTestPlusButton(frame: CGRect(x: 0, y: 0, width: 44, height: 44))
        button.setImage(UIImage(systemName: "star.circle.fill"), for: .normal)
        return button
    }
}
