//
//  NSURLProtocol+CYLJSBridgeWKWebView.m
//  CYLJSBridge
//
//  Created by karos li on 2020/6/20.
//

#import "NSURLProtocol+CYLJSBridgeWKWebView.h"
#import <WebKit/WebKit.h>

// https://github.com/WebKit/webkit/blob/989f1ffc97f6b168687cbfc6f98d35880fdd29de/Source/WebKit/UIProcess/API/Cocoa/WKBrowsingContextController.mm
Class CYLJSBridge_WKWebView_ContextControllerClass(void);
Class CYLJSBridge_WKWebView_ContextControllerClass(void) {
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
static SEL CYLJSBridge_WKWebView_RegisterSchemeSelector(void) {
    return NSSelectorFromString(@"registerSchemeForCustomProtocol:");
}

static SEL CYLJSBridge_WKWebView_UnregisterSchemeSelector(void) {
    return NSSelectorFromString(@"unregisterSchemeForCustomProtocol:");
}

@implementation NSURLProtocol (CYLJSBridgeWKWebView)

+ (void)cyl_registerScheme:(NSString *)scheme {
    Class cls = CYLJSBridge_WKWebView_ContextControllerClass();
    SEL sel = CYLJSBridge_WKWebView_RegisterSchemeSelector();
    if ([(id)cls respondsToSelector:sel]) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        [(id)cls performSelector:sel withObject:scheme];
#pragma clang diagnostic pop
    }
}

+ (void)cyl_unregisterScheme:(NSString *)scheme {
    Class cls = CYLJSBridge_WKWebView_ContextControllerClass();
    SEL sel = CYLJSBridge_WKWebView_UnregisterSchemeSelector();
    if ([(id)cls respondsToSelector:sel]) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        [(id)cls performSelector:sel withObject:scheme];
#pragma clang diagnostic pop
    }
}


@end
