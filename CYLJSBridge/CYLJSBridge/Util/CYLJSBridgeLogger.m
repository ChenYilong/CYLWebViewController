//
//  CYLJSBridgeLogger.m
//  CYLJSBridge
//
//  Created by karos li on 2019/7/24.
//  Copyright © 2019 karosli. All rights reserved.
//

#import "CYLJSBridgeLogger.h"
#import "CYLJSBridgeJSExecutor.h"

@implementation CYLJSBridgeLogger

+ (void)log:(NSString * _Nullable)prefix module:(NSString * _Nullable)module method:(NSString * _Nullable)method data:(id _Nullable)data {
#ifdef DEBUG
    NSString *str;
    if (![data isKindOfClass:[NSString class]]) {
        str = [CYLJSBridgeJSExecutor serializeWithJson:data pretty:YES];
    } else {
        str = data;
    }
    
    if ([str length] > 500) {
        NSLog(@"CYLJSBridge %@ %@.%@: %@ [...]", prefix, module, method, [str substringToIndex:500]);
    } else {
        NSLog(@"CYLJSBridge %@ %@.%@: %@", prefix, module, method, str);
    }
#endif
}

@end
