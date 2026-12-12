//
//  CYLJSBridgeXMLHttpRequest.h
//  CYLJSBridge
//
//  Created by karos li on 2019/7/23.
//  Copyright © 2019 karosli. All rights reserved.
//

#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>

NS_ASSUME_NONNULL_BEGIN
@class CYLJSBridgeFormDataFile;
@class CYLJSBridgeXMLHttpRequest;

@protocol CYLJSBridgeModuleXMLHttpRequestDelegate <NSObject>

- (void)notifyDispatcherFetchComplete:(CYLJSBridgeXMLHttpRequest *)xmlHttpRequest;
- (void)notifyDispatcherFetchFailed:(CYLJSBridgeXMLHttpRequest *)xmlHttpRequest;

@end

@class CYLJSBridgeEngine;

/**
 由 ajax 模块分发者创建的实际请求对象
 */
@interface CYLJSBridgeXMLHttpRequest : NSObject

@property (nonatomic, weak, readonly) WKWebView *webView;
@property (nonatomic, strong, readonly) NSNumber *objectId;
@property (nonatomic, weak) id<CYLJSBridgeModuleXMLHttpRequestDelegate> delegate;

- (instancetype)initWithObjectId:(NSNumber *)objectId engine:(CYLJSBridgeEngine *)engine;
- (void)open:(NSString *)method url:(NSString *)url userAgent:(NSString *)userAgent referer:(NSString *)referer async:(BOOL)async;
- (void)send:(NSDictionary *)body responseCallback:(void (^)(NSDictionary *responseData))responseCallback;
- (void)setRequestHeader:(NSString *)headerName headerValue:(NSString *)headerValue;
- (void)overrideMimeType:(NSString *)mimeType;
- (BOOL)isOpened;
- (void)abort;

+ (void)evaluateJSToDeleteAjaxCache:(NSNumber *)objectId inWebView:(WKWebView *)webView;
+ (void)evaluateJSToSetAjaxProperties:(NSDictionary *)json inWebView:(WKWebView *)webView;

@end

NS_ASSUME_NONNULL_END
