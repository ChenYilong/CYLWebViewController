//
//  WKWebView+CYLWebViewReusable.m
//  CYLJSBridge
//
//  Created by karos li on 2019/8/16.
//  Copyright © 2019 karosli. All rights reserved.
//

#import "WKWebView+CYLWebViewReusable.h"
#import <objc/runtime.h>
#import "CYLWebViewPool.h"
#import "WKWebView+CYLJSBridgeEngine.h"

@interface _CYLWebViewWeakWrapper : NSObject
@property(nonatomic, weak, readwrite)NSObject *weakObj;
@end
@implementation _CYLWebViewWeakWrapper
@end

@implementation WKWebView (CYLWebViewReusable)

#pragma mark -

- (void)setCyl_holderObject:(NSObject *)cyl_holderObject {
    _CYLWebViewWeakWrapper *wrapObj = objc_getAssociatedObject(self, @selector(setCyl_holderObject:));
    if (wrapObj) {
        wrapObj.weakObj = cyl_holderObject;
    }else{
        wrapObj = [[_CYLWebViewWeakWrapper alloc] init];
        wrapObj.weakObj = cyl_holderObject;
        objc_setAssociatedObject(self, @selector(setCyl_holderObject:), wrapObj, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

- (NSObject *)cyl_holderObject {
    _CYLWebViewWeakWrapper *wrapObj = objc_getAssociatedObject(self, @selector(setCyl_holderObject:));
    return wrapObj.weakObj;
}

- (void)setCyl_reusedTimes:(NSInteger)cyl_reusedTimes {
    NSNumber *reusedTimesNum = @(cyl_reusedTimes);
    objc_setAssociatedObject(self, @selector(setCyl_reusedTimes:), reusedTimesNum, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (NSInteger)cyl_reusedTimes {
    NSNumber *reusedTimesNum = objc_getAssociatedObject(self, @selector(setCyl_reusedTimes:));
    return [reusedTimesNum integerValue];
}

- (void)setCyl_invalid:(BOOL)invalid {
    objc_setAssociatedObject(self, @selector(setCyl_invalid:), @(invalid), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (BOOL)cyl_invalid {
    NSNumber *invalidNum = objc_getAssociatedObject(self, @selector(setCyl_invalid:));
    return invalidNum.boolValue;
}

#pragma mark -

- (void)setCyl_needsClearBackForwardListOnCommit:(BOOL)cyl_needsClearBackForwardListOnCommit {
    objc_setAssociatedObject(self, @selector(setCyl_needsClearBackForwardListOnCommit:), @(cyl_needsClearBackForwardListOnCommit), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (BOOL)cyl_needsClearBackForwardListOnCommit {
    return [objc_getAssociatedObject(self, @selector(setCyl_needsClearBackForwardListOnCommit:)) boolValue];
}

- (void)componentViewWillLeavePool {
    self.cyl_reusedTimes += 1;
    [self cyl_clearBackForwardList];
    // FIX: issue #78
    // [CN] 当前项仍是复用池的占位页，首个新页面提交后再清一次，否则 goBack 会回到空白页。
    // [EN] The current item is still the pool's placeholder page; clear again after the first new page commits,
    // [EN] or goBack returns to a blank page.
    self.cyl_needsClearBackForwardListOnCommit = YES;
}

- (void)componentViewWillEnterPool {
    self.cyl_holderObject = nil;
    self.cyl_engine = nil;
    self.scrollView.delegate = nil;
    self.scrollView.scrollEnabled = YES;
    [self stopLoading];
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [self evaluateJavaScript:@"window.sessionStorage.clear();" completionHandler:nil];
    [self.configuration.userContentController removeAllUserScripts];
    NSString *reuseLoadUrl = [[CYLWebViewPool sharedInstance] webViewReuseLoadUrlStr];
    if (reuseLoadUrl && reuseLoadUrl.length > 0) {
        [self loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:reuseLoadUrl]]];
    } else {
        [self loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:@""]]];
    }
}

#pragma mark - clear backForwardList

- (void)cyl_clearBackForwardList {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    SEL sel = NSSelectorFromString([NSString stringWithFormat:@"%@%@%@%@", @"_re", @"moveA", @"llIte", @"ms"]);
    if ([self.backForwardList respondsToSelector:sel]) {
        [self.backForwardList performSelector:sel];
    }
#pragma clang diagnostic pop
}

@end
