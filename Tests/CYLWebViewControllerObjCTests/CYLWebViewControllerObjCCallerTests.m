//
//  CYLWebViewControllerObjCCallerTests.m
//  CYLWebViewControllerObjCTests
//
//  [EN] The only Objective-C file of this repository, on purpose: it proves that an Objective-C caller can still use the
//       Swift package through `@import CYLWebViewController;` with the class names and selectors of the Objective-C
//       version. A Swift test cannot check that.
//  [CN] 本仓库唯一的 Objective-C 文件，特意保留：用于证明 Objective-C 调用方仍可通过 `@import CYLWebViewController;`
//       使用该 Swift Package，且类名与 selector 与 Objective-C 版本一致。Swift 测试无法验证这一点。
//

@import XCTest;
@import WebKit;
@import CYLWebViewController;

// [EN] A module written in Objective-C, as existing apps have them. [CN] 用 Objective-C 编写的模块，与现有 App 中的写法一致。
@interface CYLObjCEchoModule : NSObject <CYLJSBridgeModule>
@end

@implementation CYLObjCEchoModule

+ (NSString *)moduleName {
    return @"objcEcho";
}

+ (BOOL)isSingleton {
    return YES;
}

- (instancetype)initWithEngine:(CYLJSBridgeEngine *)engine context:(id)context {
    return [super init];
}

- (void)echo:(CYLJSBridgeEngine *)engine params:(NSDictionary *)params responseCallback:(void (^)(NSDictionary *responseData))responseCallback {
    if (responseCallback) {
        responseCallback(@{@"echo": params[@"text"] ?: @""});
    }
}

@end

@interface CYLWebViewControllerObjCCallerTests : XCTestCase
@end

@implementation CYLWebViewControllerObjCCallerTests

- (void)testObjectiveCNewGivesTheDefaultBrowser {
    CYLWebBrowserViewController *browser = [CYLWebBrowserViewController new];
    XCTAssertEqual(browser.navigationStyle, CYLWebNavigationStyleTabBar);
    XCTAssertTrue(browser.allowsBackForwardNavigationGestures);
}

- (void)testObjectiveCCallerUsesTheOldNames {
    XCTAssertEqual(CYLJSBridgeEngine.ajaxHookMode, CYLJSBridgeAjaxHookModeProtocolHook);
    XCTAssertFalse(CYLWebViewCookieManager.removesCookiesMissingInWebView);
    [CYLWebView cyl_configCustomUAWithType:CYLWebViewConfigUATypeAppend UAString:@"CYLObjCTest/1.0"];

    CYLWebViewPool *pool = [CYLWebViewPool sharedInstance];
    NSObject *holder = [NSObject new];
    WKWebView *pooled = [pool dequeueWebViewWithClass:CYLWebView.class webViewHolder:holder];
    XCTAssertTrue([pooled isKindOfClass:CYLWebView.class]);
    XCTAssertEqual(pooled.cyl_holderObject, holder);

    CYLJSBridgeEngine *engine = [CYLJSBridgeEngine bridgeForWebView:pooled];
    engine.config.enableAjaxHook = NO;
    XCTAssertFalse(engine.config.isEnableAjaxHook);
    XCTAssertNotNil([engine.moduleRegister registerModuleClass:CYLObjCEchoModule.class]);
    [engine dispatchEvent:@"objcEvent" data:@{@"a": @1}];

    XCTestExpectation *answered = [self expectationWithDescription:@"module answered"];
    __block NSDictionary *answer = nil;
    [engine dispatchCall:@"objcEcho" method:@"echo" data:@{@"text": @"hello"} callback:^(NSDictionary<NSString *, id> *responseData) {
        answer = responseData;
        [answered fulfill];
    }];
    [self waitForExpectations:@[answered] timeout:10];
    XCTAssertEqualObjects(answer[@"echo"], @"hello");

    [pool enqueueWebView:pooled];
}

@end
