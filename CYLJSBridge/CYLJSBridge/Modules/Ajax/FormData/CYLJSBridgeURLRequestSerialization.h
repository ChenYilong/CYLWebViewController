//
//  CYLJSBridgeURLRequestSerialization.h
//  CYLJSBridge
//
//  Created by karos li on 2019/9/24.
//  Copyright © 2019 karosli. All rights reserved.
//

#import <Foundation/Foundation.h>
#import "CYLJSBridgeStreamingMultipartFormData.h"

NS_ASSUME_NONNULL_BEGIN

@interface CYLJSBridgeURLRequestSerialization : NSObject

- (void)multipartFormRequestWithRequest:(NSMutableURLRequest *)mutableRequest
                         parameters:(NSDictionary *)parameters
          constructingBodyWithBlock:(void (^)(id <CYLJSBridgeMultipartFormData> formData))block
                              error:(NSError *__autoreleasing *)error;

@end

NS_ASSUME_NONNULL_END
