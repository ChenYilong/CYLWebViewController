import CYLTabBarController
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

    func testSearchBarStyleMovesBackForwardToTheSearchBar() {
        let browser = CYLWebBrowserViewController(navigationStyle: .searchBar)
        browser.loadViewIfNeeded()
        XCTAssertEqual(browser.tabBar.items, [browser.newPageItem, browser.pageCountItem])
        XCTAssertTrue(browser.addressBar.showsBackForwardButtons)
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
}
