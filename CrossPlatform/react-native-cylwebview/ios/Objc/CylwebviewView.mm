//
//  CylwebviewView.mm
//
//  [EN] The Fabric component view and the exported method tables of the native modules. No logic: everything is done in Swift.
//  [CN] Fabric 组件视图与原生模块的导出方法表。不含逻辑：全部由 Swift 完成。
//

#import <React/RCTBridgeModule.h>
#import <React/RCTEventEmitter.h>
#import <React/RCTConversions.h>
#import <React/RCTViewComponentView.h>

#import <react/renderer/components/CylwebviewViewSpec/ComponentDescriptors.h>
#import <react/renderer/components/CylwebviewViewSpec/EventEmitters.h>
#import <react/renderer/components/CylwebviewViewSpec/Props.h>
#import <react/renderer/components/CylwebviewViewSpec/RCTComponentViewHelpers.h>

#import "CYLRNHostViewProtocol.h"

using namespace facebook::react;

static std::string CYLString(id value) { return value ? std::string([(NSString *)value UTF8String]) : std::string(); }

static NSArray *CYLStrings(const std::vector<std::string> &values) {
  NSMutableArray *array = [NSMutableArray arrayWithCapacity:values.size()];
  for (const auto &value : values) [array addObject:RCTNSStringFromString(value)];
  return array;
}

@interface CylwebviewView : RCTViewComponentView <RCTCylwebviewViewViewProtocol>
@end

@implementation CylwebviewView {
  id<CYLRNHostViewProtocol> _host;
}

+ (ComponentDescriptorProvider)componentDescriptorProvider {
  return concreteComponentDescriptorProvider<CylwebviewViewComponentDescriptor>();
}

// [EN] A web view with one user's page must not be handed to another. [CN] 带某个页面的 WebView 不能交给别的组件复用。
+ (BOOL)shouldBeRecycled { return NO; }

- (instancetype)initWithFrame:(CGRect)frame {
  if (self = [super initWithFrame:frame]) {
    _props = std::make_shared<const CylwebviewViewProps>();
    _host = [NSClassFromString(@"CYLRNHostView") new];
    __weak CylwebviewView *weakSelf = self;
    _host.onEvent = ^(NSString *name, NSDictionary *body) { [weakSelf cyl_send:name body:body]; };
    self.contentView = _host.view;
  }
  return self;
}

// [EN] Not in `updateProps`: on mount that runs before the event emitter is set, and the events of the first load would be lost.
// [CN] 不放在 `updateProps` 中：挂载时它早于事件发射器的设置，首次加载的事件会丢失。
- (void)finalizeUpdates:(RNComponentViewUpdateMask)updateMask {
  [super finalizeUpdates:updateMask];
  if (!(updateMask & RNComponentViewUpdateMaskProps)) return;
  const auto &p = *std::static_pointer_cast<const CylwebviewViewProps>(_props);
  [_host applyProps:@{
    @"uri" : RCTNSStringFromString(p.source.uri),
    @"html" : RCTNSStringFromString(p.source.html),
    @"baseUrl" : RCTNSStringFromString(p.source.baseUrl),
    @"moduleMethods" : CYLStrings(p.moduleMethods),
    @"addressBarVisible" : @(p.addressBarVisible),
    @"addressBarEditable" : @(p.addressBarEditable),
    @"refreshEnabled" : @(p.refreshEnabled),
    @"keepsServerErrorPage" : @(p.keepsServerErrorPage),
    @"ajaxSameSiteHosts" : CYLStrings(p.ajaxSameSiteHosts),
    @"ajaxMaxResponseBytes" : @(p.ajaxMaxResponseBytes),
  }];
}

- (void)cyl_send:(NSString *)name body:(NSDictionary *)body {
  if (!_eventEmitter) return;
  const auto &emitter = *std::static_pointer_cast<const CylwebviewViewEventEmitter>(_eventEmitter);
  if ([name isEqualToString:@"bridgeMessage"]) {
    emitter.onBridgeMessage({.message = CYLString(body[@"message"])});
  } else if ([name isEqualToString:@"bridgeReady"]) {
    emitter.onBridgeReady({});
  } else if ([name isEqualToString:@"addressBarPress"]) {
    emitter.onAddressBarPress({});
  } else if ([name isEqualToString:@"addressChange"]) {
    emitter.onAddressChange({.url = CYLString(body[@"url"])});
  } else if ([name isEqualToString:@"historyChange"]) {
    emitter.onHistoryChange({.canGoBack = [body[@"canGoBack"] boolValue], .canGoForward = [body[@"canGoForward"] boolValue]});
  } else if ([name isEqualToString:@"loadStateChange"]) {
    emitter.onLoadStateChange({.state = CYLString(body[@"state"]), .url = CYLString(body[@"url"]),
                               .progress = [body[@"progress"] intValue], .description = CYLString(body[@"description"])});
  }
}

- (void)handleCommand:(const NSString *)commandName args:(const NSArray *)args {
  [_host command:(NSString *)commandName args:(NSArray *)args];
}

- (void)invalidate {
  [_host invalidate];
}

@end

@interface RCT_EXTERN_REMAP_MODULE (CYLWebViewHttpDns, CYLRNHttpDns, NSObject)
RCT_EXTERN_METHOD(enable : (NSDictionary *)hostMappings resolver : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(setFallbackToSystemDns : (BOOL)value resolver : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(getFallbackToSystemDns : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(setHostMappings : (NSDictionary *)hostMappings resolver : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(setHostAddresses : (NSDictionary *)hostAddresses resolver : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(setConnectTimeoutMillis : (NSDictionary *)options resolver : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(disable : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(isEnabled : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
@end

@interface RCT_EXTERN_REMAP_MODULE (CYLLocalServer, CYLRNLocalServer, NSObject)
RCT_EXTERN_METHOD(start : (NSDictionary *)options resolver : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(stop : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(isRunning : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
@end

@interface RCT_EXTERN_REMAP_MODULE (CYLWebViewHostControl, CYLRNHostControl, RCTEventEmitter)
RCT_EXTERN_METHOD(getState : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(getAllowedOriginRules : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(setAjaxHookIncludedPageRules : (NSArray *)rules resolver : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(setAjaxHookExcludedPageRules : (NSArray *)rules resolver : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(setAjaxHook : (BOOL)enabled resolver : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(setAjaxHookEventHandlerEnabled : (BOOL)enabled resolver : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(setUsesWebViewPool : (BOOL)enabled resolver : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(evaluateJavaScript : (NSString *)urlPrefix script : (NSString *)script resolver : (RCTPromiseResolveBlock)resolve rejecter : (RCTPromiseRejectBlock)reject)
@end
