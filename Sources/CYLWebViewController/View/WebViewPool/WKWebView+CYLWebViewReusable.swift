//
//  WKWebView+CYLWebViewReusable.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/8/16.
//  Copyright © 2019 karosli. All rights reserved.
//

import ObjectiveC
import WebKit

@objc public protocol CYLWebViewReusableProtocol: NSObjectProtocol {

    /// [EN] About to leave the reuse pool.
    /// [CN] 即将离开回收池
    @objc optional func componentViewWillLeavePool()

    /// [EN] About to enter the reuse pool.
    /// [CN] 即将进入回收池
    @objc optional func componentViewWillEnterPool()
}

private final class CYLWebViewWeakWrapper: NSObject {
    weak var weakObj: NSObject?
}

private var cylHolderObjectKey: UInt8 = 0
private var cylReusedTimesKey: UInt8 = 0
private var cylInvalidKey: UInt8 = 0
private var cylNeedsClearBackForwardListOnCommitKey: UInt8 = 0

extension WKWebView: CYLWebViewReusableProtocol {

    // MARK: -

    /// [EN] The holder of the web view, held weakly; the pool takes the web view back once the holder is gone.
    /// [CN] webView 的持有者，弱引用；持有者释放后复用池会自动回收该 webView。
    @objc(cyl_holderObject)
    public var cylHolderObject: NSObject? {
        get {
            let wrapObj = objc_getAssociatedObject(self, &cylHolderObjectKey) as? CYLWebViewWeakWrapper
            return wrapObj?.weakObj
        }
        set {
            if let wrapObj = objc_getAssociatedObject(self, &cylHolderObjectKey) as? CYLWebViewWeakWrapper {
                wrapObj.weakObj = newValue
            } else {
                let wrapObj = CYLWebViewWeakWrapper()
                wrapObj.weakObj = newValue
                objc_setAssociatedObject(self, &cylHolderObjectKey, wrapObj, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            }
        }
    }

    @objc(cyl_reusedTimes)
    public var cylReusedTimes: Int {
        get {
            return (objc_getAssociatedObject(self, &cylReusedTimesKey) as? NSNumber)?.intValue ?? 0
        }
        set {
            objc_setAssociatedObject(self, &cylReusedTimesKey, NSNumber(value: newValue), .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    @objc(cyl_invalid)
    public var cylInvalid: Bool {
        get {
            return (objc_getAssociatedObject(self, &cylInvalidKey) as? NSNumber)?.boolValue ?? false
        }
        set {
            objc_setAssociatedObject(self, &cylInvalidKey, NSNumber(value: newValue), .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    // MARK: -

    /// [EN] true after the web view left the pool, until its first navigation commits; the placeholder page it showed in
    /// [EN] the pool is then removed from the back list (FIX: issue #78).
    /// [CN] 离开复用池后为 true，直到首个导航提交；届时把复用池里的占位页从返回列表移除（FIX: issue #78）。
    @objc(cyl_needsClearBackForwardListOnCommit)
    public var cylNeedsClearBackForwardListOnCommit: Bool {
        get {
            return (objc_getAssociatedObject(self, &cylNeedsClearBackForwardListOnCommitKey) as? NSNumber)?.boolValue ?? false
        }
        set {
            objc_setAssociatedObject(self, &cylNeedsClearBackForwardListOnCommitKey, NSNumber(value: newValue), .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    /// [EN] About to leave the reuse pool. An override must call super (`objc_requires_super` in the Objective-C
    /// [EN] header; Swift has no such attribute).
    /// [CN] 即将离开回收池。重写时必须调用 super（Objective-C 头文件中为 `objc_requires_super`；Swift 没有对应的属性）。
    @objc open func componentViewWillLeavePool() {
        cylReusedTimes += 1
        cylClearBackForwardList()
        // FIX: issue #78
        // [EN] The current item is still the pool's placeholder page; clear again after the first new page commits,
        // [EN] or goBack returns to a blank page.
        // [CN] 当前项仍是复用池的占位页，首个新页面提交后再清一次，否则 goBack 会回到空白页。
        cylNeedsClearBackForwardListOnCommit = true
    }

    /// [EN] About to enter the reuse pool. An override must call super (`objc_requires_super` in the Objective-C
    /// [EN] header; Swift has no such attribute).
    /// [CN] 即将进入回收池。重写时必须调用 super（Objective-C 头文件中为 `objc_requires_super`；Swift 没有对应的属性）。
    @objc open func componentViewWillEnterPool() {
        cylHolderObject = nil
        cylEngine = nil
        scrollView.delegate = nil
        scrollView.isScrollEnabled = true
        stopLoading()
        NSObject.cancelPreviousPerformRequests(withTarget: self)
        evaluateJavaScript("window.sessionStorage.clear();", completionHandler: nil)
        configuration.userContentController.removeAllUserScripts()
        let reuseLoadUrl = CYLWebViewPool.sharedInstance().webViewReuseLoadUrlStr
        // [EN] `URL(string: "")` is nil in Swift while `[NSURL URLWithString:@""]` is an empty URL; go through NSURL so
        //      the empty placeholder request is still loaded.
        // [CN] Swift 的 `URL(string: "")` 为 nil，而 `[NSURL URLWithString:@""]` 是一个空 URL；这里经由 NSURL，
        //      保证仍然加载空的占位请求。
        let emptyURL = NSURL(string: "") as URL?
        let reuseURL = reuseLoadUrl.isEmpty ? emptyURL : (URL(string: reuseLoadUrl) ?? emptyURL)
        if let reuseURL = reuseURL {
            load(URLRequest(url: reuseURL))
        }
    }

    // MARK: - clear backForwardList

    @objc(cyl_clearBackForwardList)
    public func cylClearBackForwardList() {
        // [EN] Private WebKit API, written out in full (see docs/FAQ.md). If a later WebKit renames it, the call is
        //      skipped and the back list keeps the placeholder page again (issue #78).
        // [CN] WebKit 私有 API，完整写出（见 docs/FAQ.md）。如果之后的 WebKit 改名，此调用会被跳过，返回列表会重新
        //      保留占位页（issue #78）。
        let sel = NSSelectorFromString("_removeAllItems")
        if backForwardList.responds(to: sel) {
            _ = backForwardList.perform(sel)
        }
    }

    /// [EN] Removes every item of the back list except the page shown now. Used when the first page after the pool
    /// [EN] commits: `_removeAllItems` there also removed the new page, so the page opened after it had no way back.
    /// [CN] 移除返回列表中除当前页面以外的所有项。用于离开复用池后首个页面提交时：此时用 `_removeAllItems`
    /// [CN] 会把新页面也移除，之后打开的页面无法返回到它。
    @objc(cyl_clearBackForwardListKeepingCurrentItem)
    public func cylClearBackForwardListKeepingCurrentItem() {
        // [EN] Private WebKit API (`_clear` keeps the current item). Without it the old call is used.
        // [CN] WebKit 私有 API（`_clear` 保留当前项）。不存在时使用原来的调用。
        let sel = NSSelectorFromString("_clear")
        if backForwardList.responds(to: sel) {
            _ = backForwardList.perform(sel)
        } else {
            cylClearBackForwardList()
        }
    }
}
