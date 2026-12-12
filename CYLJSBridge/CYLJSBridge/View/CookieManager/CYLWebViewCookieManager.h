//
//  CYLWebViewCookieManager.h
//  CYLJSBridge
//
//  Created by karos li on 2019/7/29.
//  Copyright © 2019 karosli. All rights reserved.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
@class WKWebView;

@interface CYLWebViewCookieManager : NSObject

/**
 用于同步首个同步请求的 cookie
 */
+ (void)syncRequestCookie:(NSMutableURLRequest *)request;

/**
 仅用于用于同步请求的 htp only cookie
*/
+ (void)onlySyncRequestHttpOnlyCookie:(NSMutableURLRequest *)request;
/**
 用于同步 ajax 请求的 cookie
 */
+ (NSString *)ajaxCookieScripts;
/**
 用于同步重定向请求的 cookie
 */
+ (NSMutableURLRequest *)fixRequest:(NSURLRequest *)request;

+ (void)copyNSHTTPCookieStorageToWKHTTPCookieStoreForWebViewOniOS11:(WKWebView *)webView withCompletion:(nullable void (^)(void))completion;

/*!
 * [EN] When YES, copying the web view's cookies to NSHTTPCookieStorage also removes the cookies of the page's URL
 * [EN] that the web view no longer has, so a Set-Cookie that deletes a cookie in the WebContent process is mirrored
 * [EN] in the app. Default NO: with the Ajax hook on, cookies set by intercepted responses live only in
 * [EN] NSHTTPCookieStorage and would be removed too.
 * [CN] 为 YES 时，把 WebView 的 cookie 同步到 NSHTTPCookieStorage 的同时，删除该页面 URL 下 WebView 已不存在的 cookie，
 * [CN] 使 WebContent 进程中由 Set-Cookie 删除的 cookie 在 App 侧也被删除。默认 NO：开启 Ajax hook 时，被拦截的响应设置的
 * [CN] cookie 只存在于 NSHTTPCookieStorage，会被一并删除。
 */
@property (class, nonatomic, assign) BOOL removesCookiesMissingInWebView;

+ (void)copyWKHTTPCookieStoreToNSHTTPCookieStorageForWebViewOniOS11:(WKWebView *)webView withCompletion:(nullable void (^)(void))completion;

+ (NSDateFormatter *)cookieDateFormatter;

@end

NS_ASSUME_NONNULL_END
