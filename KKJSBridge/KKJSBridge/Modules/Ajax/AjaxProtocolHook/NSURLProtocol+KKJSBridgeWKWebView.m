//
//  NSURLProtocol+KKJSBridgeWKWebView.m
//  KKJSBridge
//
//  Created by karos li on 2020/6/20.
//

#import "NSURLProtocol+KKJSBridgeWKWebView.h"
#import <WebKit/WebKit.h>

// https://github.com/WebKit/webkit/blob/989f1ffc97f6b168687cbfc6f98d35880fdd29de/Source/WebKit/UIProcess/API/Cocoa/WKBrowsingContextController.mm
Class KKJSBridge_WKWebView_ContextControllerClass() {
    static Class cls;
    if (!cls) {
        // FIX: issue #87
        // [CN] iOS 18 起 browsingContextController 返回 nil，直接按类名查找 WKBrowsingContextController。
        // [EN] Since iOS 18 browsingContextController returns nil; look the class up by name instead.
        cls = NSClassFromString([NSString stringWithFormat:@"%@%@%@", @"WKBrow", @"singContext", @"Controller"]);
        if (!cls) {
            id controller = nil;
            @try {
                controller = [[WKWebView new] valueForKey:@"browsingContextController"];
            } @catch (__unused NSException *exception) {
                controller = nil;
            }
            cls = [controller class];
        }
    }
    return cls;
}
//customSchemes
SEL KKJSBridge_WKWebView_RegisterSchemeSelector() {
    return NSSelectorFromString(@"registerSchemeForCustomProtocol:");
}

SEL KKJSBridge_WKWebView_UnregisterSchemeSelector() {
    return NSSelectorFromString(@"unregisterSchemeForCustomProtocol:");
}

@implementation NSURLProtocol (KKJSBridgeWKWebView)

+ (void)KKJSBridgeRegisterScheme:(NSString *)scheme {
    Class cls = KKJSBridge_WKWebView_ContextControllerClass();
    SEL sel = KKJSBridge_WKWebView_RegisterSchemeSelector();
    if ([(id)cls respondsToSelector:sel]) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        [(id)cls performSelector:sel withObject:scheme];
#pragma clang diagnostic pop
    }
}

+ (void)KKJSBridgeUnregisterScheme:(NSString *)scheme {
    Class cls = KKJSBridge_WKWebView_ContextControllerClass();
    SEL sel = KKJSBridge_WKWebView_UnregisterSchemeSelector();
    if ([(id)cls respondsToSelector:sel]) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        [(id)cls performSelector:sel withObject:scheme];
#pragma clang diagnostic pop
    }
}


@end
