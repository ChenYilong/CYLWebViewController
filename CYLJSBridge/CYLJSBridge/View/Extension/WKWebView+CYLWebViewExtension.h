//
//  WKWebView+CYLWebViewExtension.h
//  CYLJSBridge
//
//  参考的是 HybridPageKit
//
//  Created by karos li on 2019/7/29.
//  Copyright © 2019 karosli. All rights reserved.
//

#import <WebKit/WebKit.h>

NS_ASSUME_NONNULL_BEGIN
typedef NS_ENUM (NSInteger, CYLWebViewConfigUAType) {
    CYLWebViewConfigUATypeReplace,     //replace all UA string
    CYLWebViewConfigUATypeAppend,      //append to original UA string
};

@interface WKWebView (CYLWebViewExtension)

#pragma mark - UA
+ (void)cyl_configCustomUAWithType:(CYLWebViewConfigUAType)type
                      UAString:(NSString *)customString;

#pragma mark - clear webview cache

+ (void)cyl_safeClearAllCacheIncludeiOS8:(BOOL)includeiOS8;

@end

NS_ASSUME_NONNULL_END
