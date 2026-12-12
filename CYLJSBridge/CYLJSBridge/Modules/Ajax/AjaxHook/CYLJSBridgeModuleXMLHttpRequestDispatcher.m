//
//  CYLJSBridgeModuleXMLHttpRequest.m
//  CYLJSBridge
//
//  Created by karos li on 2019/7/21.
//  Copyright © 2019 karosli. All rights reserved.
//

#import "CYLJSBridgeModuleXMLHttpRequestDispatcher.h"
#import "CYLJSBridgeXMLHttpRequest.h"
#import "CYLJSBridgeModuleRegister.h"
#import "CYLJSBridgeEngine.h"
#import "CYLJSBridgeFormDataFile.h"
#import "CYLJSBridgeSafeDictionary.h"

@interface CYLJSBridgeModuleXMLHttpRequestDispatcher()<CYLJSBridgeModule, CYLJSBridgeModuleXMLHttpRequestDelegate>

@property (nonatomic, copy) CYLJSBridgeSafeDictionary *xhrMap;
@property (nonatomic, copy) NSOperationQueue *queue;

@end

@implementation CYLJSBridgeModuleXMLHttpRequestDispatcher

+ (nonnull NSString *)moduleName {
    return @"ajax";
}

+ (BOOL)isSingleton {
    return true;
}

- (instancetype)initWithEngine:(CYLJSBridgeEngine *)engine context:(id)context {
    if (self = [super init]) {
        _xhrMap = [CYLJSBridgeSafeDictionary dictionary];
        _queue = [NSOperationQueue new];
        _queue.maxConcurrentOperationCount = 1;
    }
    
    return self;
}

- (NSOperationQueue *)methodInvokeQueue {
    return self.queue;
}

- (void)create:(CYLJSBridgeEngine *)engine params:(NSDictionary *)params responseCallback:(void (^)(NSDictionary *responseData))responseCallback {
    NSNumber *objectId = params[@"id"];
    [self generateXHR:engine objectId:objectId responseCallback:responseCallback];
}

- (void)open:(CYLJSBridgeEngine *)engine params:(NSDictionary *)params responseCallback:(void (^)(NSDictionary *responseData))responseCallback {
    NSNumber *objectId = params[@"id"];
    CYLJSBridgeXMLHttpRequest *xhr = [self getXHR:engine.webView objectId:objectId];
    if (!xhr) {
        xhr = [self generateXHR:engine objectId:objectId responseCallback:responseCallback];
    }
    NSString *method = params[@"method"];
    NSString *url = params[@"url"];
    NSString *userAgent = params[@"useragent"] ? params[@"useragent"] : @"iOS";
    NSString *referer = params[@"referer"];
    NSString *scheme = params[@"scheme"];
    NSString *host = params[@"host"];
    NSString *port = params[@"port"] ? params[@"port"] : @"";
    NSString *href = params[@"href"];
    BOOL async = [params[@"async"] boolValue];
  
    NSURL *nativeURL = [NSURL URLWithString:url];
    if (!nativeURL.scheme) {
        if (nativeURL.pathComponents > 0) {
            if (nativeURL.host) {
                url = [NSString stringWithFormat:@"%@%@",scheme, url];
            } else {
                if ([url hasPrefix:@"/"]) {// 处理 【/】情况
                    NSString *tmpPath = url;
                    NSString *tmpPort = port.length > 0 ? [NSString stringWithFormat:@":%@", port] : @"";
                    url = [NSString stringWithFormat:@"%@//%@%@%@",scheme, host, tmpPort, tmpPath];
                } else { // 处理 【./】 【../】 【../../】和前面没有前缀的情况
                    NSURL *newUrl = [NSURL URLWithString:url relativeToURL:[NSURL URLWithString:href]];
                    url = newUrl.absoluteString;
                }
            }
        } else {
            url = href;
        }
    }
    
    [xhr open:method url:url userAgent:userAgent referer:referer async:async];
}

- (void)send:(CYLJSBridgeEngine *)engine params:(NSDictionary *)params responseCallback:(void (^)(NSDictionary *responseData))responseCallback {
    NSNumber *objectId = params[@"id"];
    CYLJSBridgeXMLHttpRequest *xhr = [self getXHR:engine.webView objectId:objectId];
    if (xhr) {
        [xhr send:params responseCallback:responseCallback];
    }
}

- (void)setRequestHeader:(CYLJSBridgeEngine *)engine params:(NSDictionary *)params responseCallback:(void (^)(NSDictionary *responseData))responseCallback {
    NSNumber *objectId = params[@"id"];
    CYLJSBridgeXMLHttpRequest *xhr = [self getXHR:engine.webView objectId:objectId];
    if (xhr) {
        NSString *headerName = params[@"headerName"];
        id headerValue = params[@"headerValue"];
        NSString *headerValueString = @"";
        if ([headerValue isKindOfClass:[NSString class]]) {
            headerValueString = headerValue;
        } else if([headerValue isKindOfClass:[NSNumber class]]) {
            headerValueString = [(NSNumber *)headerValue stringValue];
        }
        [xhr setRequestHeader:headerName headerValue:headerValueString];
    }
}

- (void)overrideMimeType:(CYLJSBridgeEngine *)engine params:(NSDictionary *)params responseCallback:(void (^)(NSDictionary *responseData))responseCallback {
    NSNumber *objectId = params[@"id"];
    CYLJSBridgeXMLHttpRequest *xhr = [self getXHR:engine.webView objectId:objectId];
    if (xhr) {
        [xhr overrideMimeType:params[@"mimetype"]];
    }
}

- (void)abort:(CYLJSBridgeEngine *)engine params:(NSDictionary *)params responseCallback:(void (^)(NSDictionary *responseData))responseCallback {
    NSNumber *objectId = params[@"id"];
    CYLJSBridgeXMLHttpRequest *xhr = [self getXHR:engine.webView objectId:objectId];
    if (xhr) {
        [xhr abort];
    }
}

#pragma mark - CYLJSBridgeXMLHttpRequestDelegate
- (void)notifyDispatcherFetchComplete:(CYLJSBridgeXMLHttpRequest*)xmlHttpRequest {
    [self freeXMLHttpRequestObject:xmlHttpRequest.webView objectId:xmlHttpRequest.objectId];
}

- (void)notifyDispatcherFetchFailed:(CYLJSBridgeXMLHttpRequest*)xmlHttpRequest {
    [self freeXMLHttpRequestObject:xmlHttpRequest.webView objectId:xmlHttpRequest.objectId];
}

#pragma mark - util
- (CYLJSBridgeXMLHttpRequest *)generateXHR:(CYLJSBridgeEngine *)engine objectId:(NSNumber *)objectId responseCallback:(void (^)(NSDictionary *responseData))responseCallback {
    CYLJSBridgeXMLHttpRequest *xhr = [[CYLJSBridgeXMLHttpRequest alloc] initWithObjectId:objectId engine:engine];
    xhr.delegate = self;
    
    [self.xhrMap setValue:xhr forKey:[self uniqueIdWithWebView:engine.webView objectId:objectId]];
    
    return xhr;
}

- (CYLJSBridgeXMLHttpRequest *)getXHR:(WKWebView *)webView objectId:(NSNumber *)objectId {
    CYLJSBridgeXMLHttpRequest *xhr = self.xhrMap[[self uniqueIdWithWebView:webView objectId:objectId]];
    
    return xhr;
}

- (void)freeXMLHttpRequestObject:(WKWebView *)webView objectId:(NSNumber *)objectId {
    if (objectId) {
        NSString *uniqueString = [self uniqueIdWithWebView:webView objectId:objectId];
        [CYLJSBridgeXMLHttpRequest evaluateJSToDeleteAjaxCache:objectId inWebView:webView];
        [self.xhrMap removeObjectForKey:uniqueString];
    }
}

- (NSString *)uniqueIdWithWebView:(WKWebView *)webView objectId:(NSNumber *)objectId {
    return [NSString stringWithFormat:@"%lu%@", (unsigned long)webView.hash, [objectId stringValue]];
}

@end
