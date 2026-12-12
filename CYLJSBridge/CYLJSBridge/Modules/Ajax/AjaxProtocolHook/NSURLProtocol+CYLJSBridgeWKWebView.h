//
//  NSURLProtocol+CYLJSBridgeWKWebView.h
//  CYLJSBridge
//
//  Created by karos li on 2020/6/20.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface NSURLProtocol (CYLJSBridgeWKWebView)

+ (void)cyl_registerScheme:(NSString *)scheme;
+ (void)cyl_unregisterScheme:(NSString *)scheme;

@end

NS_ASSUME_NONNULL_END
