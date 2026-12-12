//
//  CYLJSBridgeStreamingMultipartFormData.h
//  CYLJSBridge
//
//  Created by karos li on 2019/9/24.
//  Copyright © 2019 karosli. All rights reserved.
//

#import <Foundation/Foundation.h>
#import "CYLJSBridgeMultipartFormData.h"

NS_ASSUME_NONNULL_BEGIN

@interface CYLJSBridgeStreamingMultipartFormData : NSObject<CYLJSBridgeMultipartFormData>

- (instancetype)initWithURLRequest:(NSMutableURLRequest *)urlRequest
                    stringEncoding:(NSStringEncoding)encoding;

- (NSMutableURLRequest *)requestByFinalizingMultipartFormData;

@end

NS_ASSUME_NONNULL_END
