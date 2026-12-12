//
//  CYLWebViewControllerIssueTests.m
//  CYLWebViewController
//
//  [EN] Regression tests for the upstream KKJSBridge issues fixed in this repository (docs/Issues.md).
//  [CN] 本仓库修复的上游 KKJSBridge issue 的回归测试（docs/Issues.md）。
//

#import <XCTest/XCTest.h>
#import <WebKit/WebKit.h>
#import "KKJSBridge.h"
#import "KKJSBridgeAjaxBodyHelper.h"
#import "KKJSBridgeModuleCookie.h"
#import "KKWebView.h"
#import "WKWebView+KKWebViewReusable.h"

extern Class KKJSBridge_WKWebView_ContextControllerClass(void);

@interface KKJSBridgeModuleCookie (CYLTests)
- (void)cookie:(KKJSBridgeEngine *)engine params:(NSDictionary *)params responseCallback:(void (^)(NSDictionary *responseData))responseCallback;
@end

@interface CYLMovingViewController : UIViewController
@end

@implementation CYLMovingViewController
- (BOOL)isMovingToParentViewController {
    return YES;
}
@end

@interface CYLWebViewControllerIssueTests : XCTestCase <WKNavigationDelegate>
@property (nonatomic, strong) XCTestExpectation *navigationExpectation;
@end

@implementation CYLWebViewControllerIssueTests

#pragma mark - Helpers

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    [self.navigationExpectation fulfill];
}

- (void)loadHTML:(NSString *)html baseURL:(NSURL *)baseURL inWebView:(WKWebView *)webView {
    self.navigationExpectation = [self expectationWithDescription:html];
    [webView loadHTMLString:html baseURL:baseURL];
    [self waitForExpectations:@[self.navigationExpectation] timeout:20];
}

- (id)evaluate:(NSString *)script inWebView:(WKWebView *)webView {
    __block id value = nil;
    XCTestExpectation *expectation = [self expectationWithDescription:script];
    [webView evaluateJavaScript:script completionHandler:^(id result, NSError *error) {
        XCTAssertNil(error, @"%@", error);
        value = result;
        [expectation fulfill];
    }];
    [self waitForExpectations:@[expectation] timeout:20];
    return value;
}

#pragma mark - Issue #81: -[__NSArrayM bytes] crash

- (void)testIssue81ArrayBodyIsSerializedAsJSON {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://example.com"]];
    [KKJSBridgeAjaxBodyHelper setBodyRequest:@{@"bodyType": @"String", @"value": @[@1, @"a"]} toRequest:request];
    XCTAssertEqualObjects([[NSString alloc] initWithData:request.HTTPBody encoding:NSUTF8StringEncoding], @"[1,\"a\"]");
}

- (void)testIssue81NumberBodyIsSentAsText {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://example.com"]];
    [KKJSBridgeAjaxBodyHelper setBodyRequest:@{@"bodyType": @"String", @"value": @42} toRequest:request];
    XCTAssertEqualObjects([[NSString alloc] initWithData:request.HTTPBody encoding:NSUTF8StringEncoding], @"42");
}

- (void)testUnpaddedBase64BlobIsDecoded {
    // "abcde" is "YWJjZGU=" in base64; JS may drop the padding.
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://example.com"]];
    [KKJSBridgeAjaxBodyHelper setBodyRequest:@{@"bodyType": @"Blob", @"value": @"data:text/plain;base64,YWJjZGU"} toRequest:request];
    XCTAssertEqualObjects([[NSString alloc] initWithData:request.HTTPBody encoding:NSUTF8StringEncoding], @"abcde");
}

#pragma mark - Issue #75: cookiesForURL: crash

- (void)testIssue75CookieModuleSurvivesBadURLs {
    KKJSBridgeModuleCookie *module = [KKJSBridgeModuleCookie new];
    NSArray *urls = @[@"https://example.com/?city=北 京", NSNull.null, @"", @123];
    for (id url in urls) {
        __block NSDictionary *response = nil;
        [module cookie:nil params:@{@"url": url} responseCallback:^(NSDictionary *responseData) {
            response = responseData;
        }];
        XCTAssertNotNil(response[@"cookie"], @"url %@", url);
    }
}

#pragma mark - Issue #87: browsingContextController is nil on iOS 18

- (void)testIssue87SchemeRegistrationClassIsFound {
    Class cls = KKJSBridge_WKWebView_ContextControllerClass();
    XCTAssertNotNil(cls);
    XCTAssertTrue([(id)cls respondsToSelector:NSSelectorFromString(@"registerSchemeForCustomProtocol:")]);
}

#pragma mark - Issue #65: Chinese query parameters

- (void)testIssue65RequestIdIsAddedOnceToChineseQuery {
    KKWebView *webView = [[KKWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
    webView.navigationDelegate = self;
    KKJSBridgeEngine *engine = [KKJSBridgeEngine bridgeForWebView:webView];
    XCTAssertNotNil(engine);
    [self loadHTML:@"<html><body>65</body></html>" baseURL:[NSURL URLWithString:@"https://example.com/"] inWebView:webView];
    NSString *url = [self evaluate:@"window._KKJSBridgeXHR.generateNewUrlWithRequestId('https://aa.com/p?city=北京#top', '123')" inWebView:webView];
    XCTAssertEqualObjects(url, @"https://aa.com/p?city=%E5%8C%97%E4%BA%AC&KKJSBridge-RequestId=123#top");
    NSString *again = [self evaluate:[NSString stringWithFormat:@"window._KKJSBridgeXHR.generateNewUrlWithRequestId('%@', '456')", url] inWebView:webView];
    XCTAssertEqualObjects(again, @"https://aa.com/p?city=%E5%8C%97%E4%BA%AC&KKJSBridge-RequestId=456#top");
    NSString *plain = [self evaluate:@"window._KKJSBridgeXHR.generateNewUrlWithRequestId('/api', '7')" inWebView:webView];
    XCTAssertEqualObjects(plain, @"https://example.com/api?KKJSBridge-RequestId=7");
}

#pragma mark - Upstream PR #72: sendBeacon hook

- (void)testSendBeaconIsHooked {
    KKWebView *webView = [[KKWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
    webView.navigationDelegate = self;
    [KKJSBridgeEngine bridgeForWebView:webView];
    [self loadHTML:@"<html><body>72</body></html>" baseURL:[NSURL URLWithString:@"https://example.com/"] inWebView:webView];
    NSString *source = [self evaluate:@"String(navigator.sendBeacon).indexOf('[native code]') === -1 ? 'hooked' : 'native'" inWebView:webView];
    XCTAssertEqualObjects(source, @"hooked");
}

#pragma mark - Issue #64: sync call returns null while the holder is pushed

- (void)testIssue64SyncCallWorksDuringPush {
    KKWebView *webView = [[KKWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
    [KKJSBridgeEngine bridgeForWebView:webView];
    CYLMovingViewController *holder = [CYLMovingViewController new];
    webView.holderObject = holder;
    NSString *message = @"{\"module\":\"cookie\",\"method\":\"cookie\",\"data\":{\"url\":\"https://example.com/\"}}";
    XCTestExpectation *expectation = [self expectationWithDescription:@"sync call"];
    __block NSString *result = nil;
    [(id<WKUIDelegate>)webView webView:webView runJavaScriptTextInputPanelWithPrompt:@"KKJSBridge" defaultText:message initiatedByFrame:(WKFrameInfo *)nil completionHandler:^(NSString *value) {
        result = value;
        [expectation fulfill];
    }];
    [self waitForExpectations:@[expectation] timeout:10];
    XCTAssertTrue([result containsString:@"cookie"], @"%@", result);
}

#pragma mark - Issue #78: reused web view goes back to a blank page

- (void)testIssue78ReusedWebViewHasNoPlaceholderInBackList {
    KKWebView *webView = [[KKWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
    webView.navigationDelegate = self;
    [self loadHTML:@"<html><body>placeholder</body></html>" baseURL:[NSURL URLWithString:@"https://example.com/blank"] inWebView:webView];
    [webView componentViewWillLeavePool];
    [self loadHTML:@"<html><body>page</body></html>" baseURL:[NSURL URLWithString:@"https://example.com/page"] inWebView:webView];
    XCTAssertFalse(webView.canGoBack);
    XCTAssertFalse(webView.needsClearBackForwardListOnCommit);
}

#pragma mark - Cookie script is not added again on every load

- (void)testCookieScriptIsNotDuplicated {
    KKWebView *webView = [[KKWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
    NSHTTPCookie *cookie = [NSHTTPCookie cookieWithProperties:@{NSHTTPCookieName: @"cylTest", NSHTTPCookieValue: @"1", NSHTTPCookieDomain: @"example.com", NSHTTPCookiePath: @"/"}];
    [[NSHTTPCookieStorage sharedHTTPCookieStorage] setCookie:cookie];
    for (int i = 0; i < 3; i++) {
        [webView loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:@"about:blank"]]];
    }
    NSUInteger count = 0;
    for (WKUserScript *script in webView.configuration.userContentController.userScripts) {
        if ([script.source containsString:@"cylTest"]) {
            count++;
        }
    }
    XCTAssertEqual(count, 1u);
    [[NSHTTPCookieStorage sharedHTTPCookieStorage] deleteCookie:cookie];
}

@end
