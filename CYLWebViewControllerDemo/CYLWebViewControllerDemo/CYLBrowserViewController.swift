//
//  CYLBrowserViewController.swift
//  CYLWebViewControllerDemo
//
//  [EN] The 2015 example of this repository (a browser screen with a toolbar: back, forward, share, done;
//       pull to refresh; the toolbar hides while scrolling down), rewritten in Swift. Changes from the
//       Objective-C version: `UIWebView` (removed by Apple) is `CYLWebView`, PureLayout is Auto Layout anchors,
//       and the hand-drawn arrow / share buttons are SF Symbols.
//  [CN] 本仓库 2015 年的示例（带工具栏的浏览器页面：后退、前进、分享、完成；下拉刷新；向下滚动时隐藏工具栏），
//       用 Swift 重写。与 Objective-C 版本的差异：`UIWebView`（已被 Apple 移除）换为 `CYLWebView`，
//       PureLayout 换为 Auto Layout anchor，手绘的箭头 / 分享按钮换为 SF Symbols。
//

import CYLWebViewController
import UIKit
import WebKit

final class CYLBrowserViewController: UIViewController, WKNavigationDelegate, UIScrollViewDelegate {
    private static let toolbarHeight: CGFloat = 44
    private static let lightBlue = UIColor(red: 1 / 255, green: 126 / 255, blue: 204 / 255, alpha: 1)

    /// [EN] The page to show; setting it after the view loaded loads it. [CN] 要显示的页面；视图加载后再设置会立即加载。
    var url: URL? {
        didSet {
            if isViewLoaded {
                load()
            }
        }
    }

    /// [EN] Called before the built-in action of each button. [CN] 在各按钮的内置动作之前调用。
    var tappedBackButton: (() -> Void)?
    var tappedForwardButton: (() -> Void)?
    /// [EN] Replaces the system share sheet when set. [CN] 设置后替代系统分享面板。
    var tappedShareButton: (() -> Void)?

    let toolbar = UIToolbar()
    private let webView = CYLWebView(frame: .zero, configuration: WKWebViewConfiguration())
    private let refreshControl = UIRefreshControl()
    private var backItem = UIBarButtonItem()
    private var forwardItem = UIBarButtonItem()
    private var toolbarBottomConstraint: NSLayoutConstraint?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        webView.navigationDelegate = self
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)

        toolbar.isTranslucent = true
        toolbar.tintColor = Self.lightBlue
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(toolbar)

        backItem = UIBarButtonItem(image: UIImage(systemName: "arrow.left"), style: .plain, target: self, action: #selector(goBack))
        forwardItem = UIBarButtonItem(image: UIImage(systemName: "arrow.right"), style: .plain, target: self, action: #selector(goForward))
        let shareItem = UIBarButtonItem(image: UIImage(systemName: "square.and.arrow.up"), style: .plain, target: self, action: #selector(showSharingOptions))
        let doneItem = UIBarButtonItem(title: NSLocalizedString("Done", comment: ""), style: .done, target: self, action: #selector(dismissAnimated))
        let fixedSpace = UIBarButtonItem(barButtonSystemItem: .fixedSpace, target: nil, action: nil)
        fixedSpace.width = 10
        let flexibleSpace = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
        toolbar.items = [backItem, fixedSpace, forwardItem, flexibleSpace, shareItem, fixedSpace, doneItem]

        refreshControl.addTarget(self, action: #selector(refreshWebView), for: .valueChanged)
        webView.scrollView.refreshControl = refreshControl
        webView.scrollView.delegate = self

        let bottom = toolbar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        toolbarBottomConstraint = bottom
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            toolbar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            toolbar.heightAnchor.constraint(equalToConstant: Self.toolbarHeight),
            bottom,
        ])

        updateBrowserButtons()
        load()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: true)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: false)
    }

    override var prefersStatusBarHidden: Bool { true }

    /// [EN] Loads `url`. [CN] 加载 `url`。
    func load() {
        if let url {
            webView.load(URLRequest(url: url))
        }
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        setToolbarVisible(true)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        updateBrowserButtons()
        refreshControl.endRefreshing()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        updateBrowserButtons()
        refreshControl.endRefreshing()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        refreshControl.endRefreshing()
    }

    // MARK: - UIScrollViewDelegate

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let translation = scrollView.panGestureRecognizer.translation(in: scrollView.superview).y
        if !webView.isLoading {
            setToolbarVisible(translation > 0)
        }
    }

    // MARK: - Actions

    @objc private func goBack() {
        tappedBackButton?()
        webView.goBack()
    }

    @objc private func goForward() {
        tappedForwardButton?()
        webView.goForward()
    }

    @objc private func refreshWebView() {
        webView.stopLoading()
        webView.reload()
    }

    @objc private func showSharingOptions() {
        if let tappedShareButton {
            tappedShareButton()
        } else if let url {
            let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            activity.popoverPresentationController?.barButtonItem = toolbar.items?.first { $0.action == #selector(showSharingOptions) }
            present(activity, animated: true)
        }
    }

    @objc private func dismissAnimated() {
        let isPresented = presentingViewController?.presentedViewController == self
            || (navigationController != nil && navigationController?.presentingViewController?.presentedViewController == navigationController)
        if isPresented {
            dismiss(animated: true)
        } else {
            navigationController?.popViewController(animated: true)
        }
    }

    private func updateBrowserButtons() {
        backItem.isEnabled = webView.canGoBack
        forwardItem.isEnabled = webView.canGoForward
    }

    private func setToolbarVisible(_ visible: Bool) {
        let hiddenOffset = Self.toolbarHeight + view.safeAreaInsets.bottom
        toolbarBottomConstraint?.constant = visible ? 0 : hiddenOffset
        UIView.animate(withDuration: 0.4, delay: 0, usingSpringWithDamping: 0.75, initialSpringVelocity: 0, options: .curveEaseInOut) {
            self.view.layoutIfNeeded()
        }
    }
}
