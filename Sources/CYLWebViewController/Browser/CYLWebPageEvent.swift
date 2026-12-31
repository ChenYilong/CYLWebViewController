//
//  CYLWebPageEvent.swift
//  CYLWebViewController
//

import Foundation

/**
 [EN] What happened to the page on screen of a `CYLWebBrowserViewController` (`pageEventHandler`). Order of a load:
      addressChanged, historyChanged, started, progress, pageStarted, historyChanged, finished. A failed load sends
      failed and then exactly one finished. Back over the error page of a load that never committed sends finished,
      addressChanged, historyChanged, without started.
 [CN] `CYLWebBrowserViewController` 当前页面发生的事件（`pageEventHandler`）。一次加载的顺序：addressChanged、historyChanged、
      started、progress、pageStarted、historyChanged、finished。加载失败时发送 failed，随后恰好一次 finished。从从未提交的
      加载的错误页后退时发送 finished、addressChanged、historyChanged，没有 started。
 */
@objc(CYLWebPageEventKind)
public enum CYLWebPageEventKind: Int {
    case addressChanged
    case historyChanged
    case started
    case progress
    case finished
    case failed
    /// [EN] The new document committed (`CYLJSBridgeEngine.isPageBridgeReady` is false again). [CN] 新文档已提交（`isPageBridgeReady` 重新为 false）。
    case pageStarted
}

@objc(CYLWebPageEvent)
public final class CYLWebPageEvent: NSObject {
    @objc public let kind: CYLWebPageEventKind
    /// [EN] The address shown; for `failed`, the address that failed. [CN] 显示的地址；`failed` 时为失败的地址。
    @objc public let url: String?
    /// [EN] 0 to 100, for `progress`. [CN] 0 到 100，用于 `progress`。
    @objc public let progress: Int
    @objc public let canGoBack: Bool
    @objc public let canGoForward: Bool
    /// [EN] Why the load failed, for `failed`. [CN] 加载失败原因，用于 `failed`。
    @objc public let failureDescription: String?

    init(kind: CYLWebPageEventKind, url: String? = nil, progress: Int = 0, canGoBack: Bool = false, canGoForward: Bool = false,
         failureDescription: String? = nil) {
        self.kind = kind
        self.url = url
        self.progress = progress
        self.canGoBack = canGoBack
        self.canGoForward = canGoForward
        self.failureDescription = failureDescription
        super.init()
    }
}
