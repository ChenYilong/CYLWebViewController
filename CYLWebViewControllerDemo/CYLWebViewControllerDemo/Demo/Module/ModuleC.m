//
//  ModuleC.m
//  CYLWebViewControllerDemo
//
//  Created by karos li on 2019/8/30.
//  Copyright © 2019 karosli. All rights reserved.
//

#import "ModuleC.h"
#import <CYLJSBridge/CYLJSBridge.h>

@interface ModuleC()<CYLJSBridgeModule>

@end

@implementation ModuleC

+ (nonnull NSString *)moduleName {
    return @"c";
}

- (void)method:(CYLJSBridgeEngine *)engine params:(NSDictionary *)params responseCallback:(void (^)(NSDictionary *responseData))responseCallback {
    responseCallback ? responseCallback(@{@"desc": @"我是c模块"}) : nil;
}

@end
