//
//  CYLJSBridgeMessageDispatcher.m
//  CYLJSBridge
//
//  Created by karos li on 2019/7/22.
//  Copyright © 2019 karosli. All rights reserved.
//

#import "CYLJSBridgeMessageDispatcher.h"
#import <objc/message.h>
#import "CYLJSBridgeJSExecutor.h"
#import "CYLJSBridgeEngine.h"
#import "CYLJSBridgeMessage.h"
#import "CYLJSBridgeModuleRegister.h"
#import "CYLJSBridgeLogger.h"

typedef void (^CYLJSBridgeMessageCallback)(NSDictionary *responseData);

@interface CYLJSBridgeMessageDispatcher()

@property (nonatomic, weak) CYLJSBridgeEngine *engine;
@property (nonatomic, strong) NSOperationQueue *dispatchQueue;

@end

@implementation CYLJSBridgeMessageDispatcher

- (instancetype)initWithEngine:(CYLJSBridgeEngine *)engine {
    if (self = [super init]) {
        _engine = engine;
        _dispatchQueue = [NSOperationQueue new];
        _dispatchQueue.maxConcurrentOperationCount = 1;
    }
    
    return self;
}

- (CYLJSBridgeMessage *)convertMessageFromMessageJson:(NSDictionary *)json {
    CYLJSBridgeMessage *message = [CYLJSBridgeMessage new];
    message.module = json[@"module"];
    message.method = json[@"method"];
    message.data = json[@"data"];
    message.callbackId = json[@"callbackId"];
    message.callback = json[@"callback"];
    
    return message;
}

- (void)dispatchCallbackMessage:(CYLJSBridgeMessage *)message {
    // 收到消息表示已经准备好了
    if (!self.engine.bridgeReady) {
        self.engine.bridgeReady = YES;
        if (self.engine.bridgeReadyCallback) {
            self.engine.bridgeReadyCallback(self.engine);
        }
    }
    
    __weak typeof(self) weakSelf = self;
    [self.dispatchQueue addOperationWithBlock:^{
        [weakSelf dispatchCallbackMessageInQueue:message];
    }];
}

- (void)dispatchCallbackMessageInQueue:(CYLJSBridgeMessage *)message {
    NSString *moduleName = message.module;
    NSString *methodName = message.method;
    NSDictionary *params = message.data;
    if (!moduleName || !methodName) {
#ifdef DEBUG
        NSLog(@"CYLJSBridge Error: module or method is not found");
#endif
        return;
    }
    
    CYLJSBridgeModuleMetaClass *metaClass = [self.engine.moduleRegister getModuleMetaClassByModuleName:moduleName];
    if (!metaClass) {
#ifdef DEBUG
        NSLog(@"CYLJSBridge Error: module %@ is not registered", moduleName);
#endif
        return;
    }
    
    Class nativeClass = metaClass.moduleClass;
    Class<CYLJSBridgeModule> moduleClass = nativeClass;
    /**
     方法调用映射，只做一层映射，不会递归处理
     */
    if ([moduleClass respondsToSelector:@selector(methodInvokeMapper)]) {
        NSDictionary *methodMapper = [moduleClass methodInvokeMapper];
        NSString *value = methodMapper[methodName];
        if ([value containsString:@"."]) {
            NSArray<NSString *> *components = [value componentsSeparatedByString:@"."];
            if (components.count == 2) {
                moduleName = components[0];
                methodName = components[1];
                
                metaClass = [self.engine.moduleRegister getModuleMetaClassByModuleName:moduleName];
                if (!metaClass) {
#ifdef DEBUG
                    NSLog(@"CYLJSBridge Error: module %@ is not registered", moduleName);
#endif
                    return;
                }
                
                nativeClass = metaClass.moduleClass;
                moduleClass = nativeClass;
            }
        }
    }
    
    /**
     模块初始化
     */
    id instance = [self.engine.moduleRegister generateInstanceFromMetaClass:metaClass];
    
    /**
     获取方法调用 Queue
     */
    NSOperationQueue *methodInvokeQueue;
    if ([instance respondsToSelector:@selector(methodInvokeQueue)]) {
        methodInvokeQueue = [instance methodInvokeQueue];
    }
    if (!methodInvokeQueue) {
        methodInvokeQueue = [NSOperationQueue mainQueue];
    }
    
    /**
     模块方法调用与回调处理
     */
    if (instance) {
        NSString *apiMethodName = [NSString stringWithFormat:@"%@:params:responseCallback:", methodName];
        SEL apiMethodNameSEL = NSSelectorFromString(apiMethodName);
        
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        if ([instance respondsToSelector:apiMethodNameSEL]) { // 在调用实际 API
            CYLJSBridgeMessageCallback callback = nil;
            if (message.callbackId) { // 当存在 callback 时，才需要把处理结果交给 H5
                callback = ^(NSDictionary *responseData) {
                    CYLJSBridgeMessage *callbackMessageResponse = [CYLJSBridgeMessage new];
                    callbackMessageResponse.messageType = CYLJSBridgeMessageTypeCallback;
                    callbackMessageResponse.callbackId = message.callbackId;
                    callbackMessageResponse.data = responseData;
                    [CYLJSBridgeLogger log:@"Send out" module:moduleName method:methodName data:responseData];
                    [self dispatchMessageResponse:callbackMessageResponse];
                };
            } else if (message.callback) {
                callback = message.callback;
            }
            
            [CYLJSBridgeLogger log:@"Receive" module:moduleName method:methodName data:params];
            [methodInvokeQueue addOperationWithBlock:^{
                CFTimeInterval start = CFAbsoluteTimeGetCurrent();
                ((void (*)(id, SEL, CYLJSBridgeEngine *, NSDictionary *, CYLJSBridgeMessageCallback))objc_msgSend)(instance, apiMethodNameSEL, self.engine, params, callback);
#ifdef DEBUG
                CFTimeInterval end = CFAbsoluteTimeGetCurrent();
                CFTimeInterval duration = (end - start) * 1000.0;
                if (duration > 16) {
                    NSLog(@"CYLJSBridge Warnning: %@:%@ took '%f' ms.", moduleName, methodName, duration);
                }
#endif
            }];
        } else {
#ifdef DEBUG
            NSLog(@"CYLJSBridge Error: method %@ is not defined in module %@", methodName, moduleName);
#endif
        }
#pragma clang diagnostic pop
    }
}

- (void)dispatchEventMessage:(NSString *)eventName data:(NSDictionary * _Nullable)data {
    __weak typeof(self) weakSelf = self;
    [self.dispatchQueue addOperationWithBlock:^{
        CYLJSBridgeMessage *eventMessageResponse = [CYLJSBridgeMessage new];
        eventMessageResponse.messageType = CYLJSBridgeMessageTypeEvent;
        eventMessageResponse.eventName = eventName;
        eventMessageResponse.data = data;
        [CYLJSBridgeLogger log:@"dispatch event" module:nil method:eventName data:data];
        [weakSelf dispatchMessageResponse:eventMessageResponse];
    }];
}

- (void)dispatchMessageResponse:(CYLJSBridgeMessage *)message {
    NSMutableDictionary *messageJson = [NSMutableDictionary dictionary];
    messageJson[@"messageType"] = message.messageType == CYLJSBridgeMessageTypeCallback ? @"callback" : @"event";
    messageJson[@"callbackId"] = message.callbackId;
    messageJson[@"eventName"] = message.eventName;
    messageJson[@"data"] = message.data;
    
    [CYLJSBridgeJSExecutor evaluateJavaScriptFunction:@"window.KKJSBridge._handleMessageFromNative" withJson:messageJson inWebView:self.engine.webView completionHandler:^(id _Nullable result, NSError * _Nullable error) {
#ifdef DEBUG
        if (error) {
            NSLog(@"CYLJSBridge Error: evaluate JavaScript error %@", error);
        }
#endif
    }];
}

@end
