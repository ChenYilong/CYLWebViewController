//
//  WKWebView+CYLWebViewReusable.h
//  CYLJSBridge
//
//  Created by karos li on 2019/8/16.
//  Copyright © 2019 karosli. All rights reserved.
//

#import <WebKit/WebKit.h>

NS_ASSUME_NONNULL_BEGIN

@protocol CYLWebViewReusableProtocol <NSObject>
@optional

- (void)componentViewWillLeavePool;   //即将离开回收池
- (void)componentViewWillEnterPool;   //即将进入回收池

@end

@interface WKWebView (CYLWebViewReusable)<CYLWebViewReusableProtocol>

@property (nonatomic, weak, readwrite) NSObject *cyl_holderObject;
@property (nonatomic, assign, readwrite) NSInteger cyl_reusedTimes;
@property (nonatomic, assign, readwrite) BOOL cyl_invalid;

/*!
 * [EN] YES after the web view left the pool, until its first navigation commits; the placeholder page it showed in
 * [EN] the pool is then removed from the back list (FIX: issue #78).
 * [CN] 离开复用池后为 YES，直到首个导航提交；届时把复用池里的占位页从返回列表移除（FIX: issue #78）。
 */
@property (nonatomic, assign, readwrite) BOOL cyl_needsClearBackForwardListOnCommit;

- (void)componentViewWillLeavePool __attribute__((objc_requires_super));   //即将离开回收池
- (void)componentViewWillEnterPool __attribute__((objc_requires_super));   //即将进入回收池

#pragma mark - clear backForwardList

- (void)cyl_clearBackForwardList;

@end

NS_ASSUME_NONNULL_END
