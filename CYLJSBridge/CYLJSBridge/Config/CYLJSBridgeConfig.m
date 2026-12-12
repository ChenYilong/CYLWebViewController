//
//  CYLJSBridgeConfig.m
//  CYLJSBridge
//
//  Created by karos li on 2019/7/25.
//  Copyright © 2019 karosli. All rights reserved.
//

#import "CYLJSBridgeConfig.h"
#import "CYLJSBridgeJSExecutor.h"
#import "CYLJSBridgeEngine.h"

#ifdef CYLAjaxProtocolHook
#import "NSURLProtocol+CYLJSBridgeWKWebView.h"
#endif

static id<CYLJSBridgeAjaxDelegateManager> globalAjaxDelegateManager;

@interface CYLJSBridgeConfig()

@property (nonatomic, weak) CYLJSBridgeEngine *engine;

@end

@implementation CYLJSBridgeConfig

- (instancetype)initWithEngine:(CYLJSBridgeEngine *)engine {
    if (self = [super init]) {
        _engine = engine;
        _enableCookieSetHook = YES;
        _enableCookieGetHook = YES;
    }
    
    return self;
}

#pragma mark - public
- (void)setEnableAjaxHook:(BOOL)enableAjaxHook {
    _enableAjaxHook = enableAjaxHook;
    
#ifdef CYLAjaxProtocolHook
    if (enableAjaxHook) {
        [NSURLProtocol cyl_registerScheme:@"https"];
        [NSURLProtocol cyl_registerScheme:@"http"];
    } else {
        [NSURLProtocol cyl_unregisterScheme:@"https"];
        [NSURLProtocol cyl_unregisterScheme:@"http"];
    }
#endif
    
    NSString *script = [NSString stringWithFormat:@"window.KKJSBridgeConfig.enableAjaxHook(%@)", [NSNumber numberWithBool:enableAjaxHook]];
    [self evaluateConfigScript:script];
}

- (void)setEnableCookieSetHook:(BOOL)enableCookieSetHook {
    _enableCookieSetHook = enableCookieSetHook;
    
    NSString *script = [NSString stringWithFormat:@"window.KKJSBridgeConfig.enableCookieSetHook(%@)", [NSNumber numberWithBool:enableCookieSetHook]];
    [self evaluateConfigScript:script];
}

- (void)setEnableCookieGetHook:(BOOL)enableCookieGetHook {
    _enableCookieGetHook = enableCookieGetHook;
    
    NSString *script = [NSString stringWithFormat:@"window.KKJSBridgeConfig.enableCookieGetHook(%@)", [NSNumber numberWithBool:enableCookieGetHook]];
    [self evaluateConfigScript:script];
}

#pragma mark - public static
+ (void)setAjaxDelegateManager:(id<CYLJSBridgeAjaxDelegateManager>)ajaxDelegateManager {
    globalAjaxDelegateManager = ajaxDelegateManager;
}

+ (id<CYLJSBridgeAjaxDelegateManager>)ajaxDelegateManager {
    return globalAjaxDelegateManager;
}

#pragma mark - private
- (void)evaluateConfigScript:(NSString *)script {
    if (self.engine.isBridgeReady) {
        [CYLJSBridgeJSExecutor evaluateJavaScript:script inWebView:self.engine.webView completionHandler:nil];
    } else {
        WKUserScript *userScript = [[WKUserScript alloc] initWithSource:script injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:NO];
        [self.engine.webView.configuration.userContentController addUserScript:userScript];
    }
}

@end

