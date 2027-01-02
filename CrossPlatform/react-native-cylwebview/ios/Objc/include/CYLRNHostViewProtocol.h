//
//  CYLRNHostViewProtocol.h
//
//  [EN] What the Objective-C++ view class needs from its Swift object. The view makes it by the class name `CYLRNHostView`.
//  [CN] Objective-C++ 视图类对其 Swift 对象的要求。视图按类名 `CYLRNHostView` 创建它。
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// [EN] An event of the view: "bridgeMessage", "bridgeReady", "addressBarPress", "addressChange", "historyChange" or "loadStateChange".
/// [CN] 视图事件："bridgeMessage"、"bridgeReady"、"addressBarPress"、"addressChange"、"historyChange" 或 "loadStateChange"。
typedef void (^CYLRNEventBlock)(NSString *name, NSDictionary *body);

@protocol CYLRNHostViewProtocol <NSObject>

@property (nonatomic, readonly) UIView *view;
@property (nonatomic, copy, nullable) CYLRNEventBlock onEvent;

/// [EN] All props of one update, by their JavaScript names; a source that changed is loaded after the others. [CN] 一次更新的全部属性（按 JavaScript 名称）；变化了的 source 最后加载。
- (void)applyProps:(NSDictionary *)props;
/// [EN] A command of the JavaScript side with its arguments. [CN] JavaScript 侧的命令及其参数。
- (void)command:(NSString *)name args:(NSArray *)args;
- (void)invalidate;

@end

NS_ASSUME_NONNULL_END
