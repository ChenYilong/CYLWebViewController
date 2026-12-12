//
//  WKWebView+CYLWebViewExtension.swift
//  CYLJSBridge
//
//  [EN] Based on HybridPageKit; uses HybridPageKit/WKWebView + WKWebView + HPKExtension directly.
//  [CN] 参考的是 HybridPageKit；直接使用的是 HybridPageKit/WKWebView + WKWebView + HPKExtension
//
//  Created by karos li on 2019/7/29.
//  Copyright © 2019 karosli. All rights reserved.
//

import WebKit

@objc public enum CYLWebViewConfigUAType: Int {
    /// replace all UA string
    case replace
    /// append to original UA string
    case append
}

extension WKWebView {

    // MARK: - UA

    @objc(cyl_configCustomUAWithType:UAString:)
    public class func cylConfigCustomUA(withType type: CYLWebViewConfigUAType, uaString customString: String?) {
        guard let customString = customString, !customString.isEmpty else {
            NSLog("WKWebView (SyncConfigUA) config with invalid string")
            return
        }

        if type == .replace {
            let dictionary = ["UserAgent": customString]
            UserDefaults.standard.register(defaults: dictionary)
        } else if type == .append {

            // [EN] Read the web view's UserAgent synchronously.
            // [CN] 同步获取webview UserAgent
            var originalUserAgent: String?
            let webView = WKWebView(frame: .zero)
            let privateUASel = NSSelectorFromString("_" + "user" + "Agent")
            if webView.responds(to: privateUASel) {
                originalUserAgent = webView.perform(privateUASel)?.takeUnretainedValue() as? String
            }

            let appUserAgent = "\(originalUserAgent ?? "") \(customString)"
            let dictionary = ["UserAgent": appUserAgent]
            UserDefaults.standard.register(defaults: dictionary)
        } else {
            // [EN] Reachable only when Objective-C passes a raw value that is not a case.
            // [CN] 只有 Objective-C 传入不属于任何 case 的原始值时才会走到这里。
            NSLog("WKWebView (SyncConfigUA) config with invalid type :%ld", type.rawValue)
        }
    }

    // MARK: - clear webview cache

    /// [EN] Removes all website data. The package supports iOS 15+, so the iOS 8 branch (deleting the cache folders by
    /// [EN] hand) is gone and `includeiOS8` is ignored; the parameter stays so the selector does not change.
    /// [CN] 清除全部网站数据。本包只支持 iOS 15+，因此 iOS 8 的分支（手动删除缓存目录）已移除，`includeiOS8` 被忽略；
    /// [CN] 保留该参数是为了不改变 selector。
    @objc(cyl_safeClearAllCacheIncludeiOS8:)
    public class func cylSafeClearAllCache(includeiOS8: Bool) {
        let websiteDataTypes: Set<String> = [
            WKWebsiteDataTypeMemoryCache,
            WKWebsiteDataTypeSessionStorage,
            WKWebsiteDataTypeDiskCache,
            // [EN] Deprecated since iOS 26.2 without a replacement; kept so the same data types are removed.
            // [CN] 自 iOS 26.2 起被废弃且没有替代；为了清除相同的数据类型而保留。
            WKWebsiteDataTypeOfflineWebApplicationCache,
            WKWebsiteDataTypeCookies,
            WKWebsiteDataTypeLocalStorage,
            WKWebsiteDataTypeIndexedDBDatabases,
            WKWebsiteDataTypeWebSQLDatabases,
        ]

        let date = Date(timeIntervalSince1970: 0)
        WKWebsiteDataStore.default().removeData(ofTypes: websiteDataTypes, modifiedSince: date) {
            NSLog("Clear All Cache Done")
        }
    }
}
