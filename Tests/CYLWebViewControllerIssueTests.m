//
//  CYLWebViewControllerIssueTests.m
//  CYLWebViewController
//
//  [EN] Regression tests for the upstream CYLJSBridge issues fixed in this repository (docs/Issues.md).
//  [CN] 本仓库修复的上游 CYLJSBridge issue 的回归测试（docs/Issues.md）。
//

#import <XCTest/XCTest.h>
#import <WebKit/WebKit.h>
#import "CYLJSBridge.h"
#import "CYLJSBridgeAjaxBodyHelper.h"
#import "CYLJSBridgeModuleCookie.h"
#import "CYLWebView.h"
#import "WKWebView+CYLWebViewReusable.h"
#import "CYLWebViewCookieManager.h"

extern Class CYLJSBridge_WKWebView_ContextControllerClass(void);

@interface CYLJSBridgeModuleCookie (CYLTests)
- (void)cookie:(CYLJSBridgeEngine *)engine params:(NSDictionary *)params responseCallback:(void (^)(NSDictionary *responseData))responseCallback;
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
    [CYLJSBridgeAjaxBodyHelper setBodyRequest:@{@"bodyType": @"String", @"value": @[@1, @"a"]} toRequest:request];
    XCTAssertEqualObjects([[NSString alloc] initWithData:request.HTTPBody encoding:NSUTF8StringEncoding], @"[1,\"a\"]");
}

- (void)testIssue81NumberBodyIsSentAsText {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://example.com"]];
    [CYLJSBridgeAjaxBodyHelper setBodyRequest:@{@"bodyType": @"String", @"value": @42} toRequest:request];
    XCTAssertEqualObjects([[NSString alloc] initWithData:request.HTTPBody encoding:NSUTF8StringEncoding], @"42");
}

- (void)testUnpaddedBase64BlobIsDecoded {
    // "abcde" is "YWJjZGU=" in base64; JS may drop the padding.
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://example.com"]];
    [CYLJSBridgeAjaxBodyHelper setBodyRequest:@{@"bodyType": @"Blob", @"value": @"data:text/plain;base64,YWJjZGU"} toRequest:request];
    XCTAssertEqualObjects([[NSString alloc] initWithData:request.HTTPBody encoding:NSUTF8StringEncoding], @"abcde");
}

#pragma mark - Issue #75: cookiesForURL: crash

- (void)testIssue75CookieModuleSurvivesBadURLs {
    CYLJSBridgeModuleCookie *module = [CYLJSBridgeModuleCookie new];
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
    Class cls = CYLJSBridge_WKWebView_ContextControllerClass();
    XCTAssertNotNil(cls);
    XCTAssertTrue([(id)cls respondsToSelector:NSSelectorFromString(@"registerSchemeForCustomProtocol:")]);
}

#pragma mark - Issue #65: Chinese query parameters

- (void)testIssue65RequestIdIsAddedOnceToChineseQuery {
    CYLWebView *webView = [[CYLWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
    webView.navigationDelegate = self;
    CYLJSBridgeEngine *engine = [CYLJSBridgeEngine bridgeForWebView:webView];
    XCTAssertNotNil(engine);
    [self loadHTML:@"<html><body>65</body></html>" baseURL:[NSURL URLWithString:@"https://example.com/"] inWebView:webView];
    NSString *url = [self evaluate:@"window._KKJSBridgeXHR.generateNewUrlWithRequestId('https://aa.com/p?city=北京#top', '123')" inWebView:webView];
    XCTAssertEqualObjects(url, @"https://aa.com/p?city=%E5%8C%97%E4%BA%AC&KKJSBridge-RequestId=123#top");
    NSString *again = [self evaluate:[NSString stringWithFormat:@"window._KKJSBridgeXHR.generateNewUrlWithRequestId('%@', '456')", url] inWebView:webView];
    XCTAssertEqualObjects(again, @"https://aa.com/p?city=%E5%8C%97%E4%BA%AC&KKJSBridge-RequestId=456#top");
    NSString *plain = [self evaluate:@"window._KKJSBridgeXHR.generateNewUrlWithRequestId('/api', '7')" inWebView:webView];
    XCTAssertEqualObjects(plain, @"https://example.com/api?KKJSBridge-RequestId=7");
}

#pragma mark - Rename: window.CYLJSBridge is the same object as window.KKJSBridge

- (void)testCYLJSBridgeAliasExists {
    CYLWebView *webView = [[CYLWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
    webView.navigationDelegate = self;
    [CYLJSBridgeEngine bridgeForWebView:webView];
    [self loadHTML:@"<html><body>alias</body></html>" baseURL:[NSURL URLWithString:@"https://example.com/"] inWebView:webView];
    NSNumber *same = [self evaluate:@"window.CYLJSBridge === window.KKJSBridge && typeof window.CYLJSBridge.call === 'function'" inWebView:webView];
    XCTAssertTrue(same.boolValue);
}

#pragma mark - Upstream PR #72: sendBeacon hook

- (void)testSendBeaconIsHooked {
    CYLWebView *webView = [[CYLWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
    webView.navigationDelegate = self;
    [CYLJSBridgeEngine bridgeForWebView:webView];
    [self loadHTML:@"<html><body>72</body></html>" baseURL:[NSURL URLWithString:@"https://example.com/"] inWebView:webView];
    NSString *source = [self evaluate:@"String(navigator.sendBeacon).indexOf('[native code]') === -1 ? 'hooked' : 'native'" inWebView:webView];
    XCTAssertEqualObjects(source, @"hooked");
}

#pragma mark - Issue #64: sync call returns null while the holder is pushed

- (void)testIssue64SyncCallWorksDuringPush {
    CYLWebView *webView = [[CYLWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
    [CYLJSBridgeEngine bridgeForWebView:webView];
    CYLMovingViewController *holder = [CYLMovingViewController new];
    webView.cyl_holderObject = holder;
    NSString *message = @"{\"module\":\"cookie\",\"method\":\"cookie\",\"data\":{\"url\":\"https://example.com/\"}}";
    XCTestExpectation *expectation = [self expectationWithDescription:@"sync call"];
    __block NSString *result = nil;
    // [EN] The frame is not used by the sync call path.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wnonnull"
    [(id<WKUIDelegate>)webView webView:webView runJavaScriptTextInputPanelWithPrompt:@"KKJSBridge" defaultText:message initiatedByFrame:nil completionHandler:^(NSString *value) {
        result = value;
        [expectation fulfill];
    }];
#pragma clang diagnostic pop
    [self waitForExpectations:@[expectation] timeout:10];
    XCTAssertTrue([result containsString:@"cookie"], @"%@", result);
}

#pragma mark - Issue #78: reused web view goes back to a blank page

- (void)testIssue78ReusedWebViewHasNoPlaceholderInBackList {
    CYLWebView *webView = [[CYLWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
    webView.navigationDelegate = self;
    [self loadHTML:@"<html><body>placeholder</body></html>" baseURL:[NSURL URLWithString:@"https://example.com/blank"] inWebView:webView];
    [webView componentViewWillLeavePool];
    [self loadHTML:@"<html><body>page</body></html>" baseURL:[NSURL URLWithString:@"https://example.com/page"] inWebView:webView];
    XCTAssertFalse(webView.canGoBack);
    XCTAssertFalse(webView.cyl_needsClearBackForwardListOnCommit);
}

#pragma mark - Enhancement: <input type="submit"> forms keep their body

- (void)testSubmitButtonFormIsTakenOverByTheHook {
    CYLWebView *webView = [[CYLWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
    webView.navigationDelegate = self;
    [CYLJSBridgeEngine bridgeForWebView:webView];
    NSString *html = @"<html><body>"
        "<form id='post' method='post' action='https://example.invalid/post'><input name='a' value='1'><input id='postButton' type='submit' name='go' value='yes'></form>"
        "<form id='get' method='get' action='https://example.invalid/get'><input name='a' value='1'><input id='getButton' type='submit'></form>"
        "<script>window.cylSeen = {};"
        "window.addEventListener('submit', function (e) { window.cylSeen[e.target.id] = e.defaultPrevented; if (e.target.id === 'get') { e.preventDefault(); } });"
        "</script></body></html>";
    [self loadHTML:html baseURL:[NSURL URLWithString:@"https://example.com/"] inWebView:webView];
    // [EN] Only the JS switch: the native scheme registration is process-wide and is not needed here.
    [self evaluate:@"window.KKJSBridgeConfig.enableAjaxHook(true); document.getElementById('getButton').click(); document.getElementById('postButton').click(); 1" inWebView:webView];
    NSDictionary *seen = [self evaluate:@"window.cylSeen" inWebView:webView];
    XCTAssertEqualObjects(seen[@"post"], @YES, @"the POST form is taken over by the hook");
    XCTAssertEqualObjects(seen[@"get"], @NO, @"a GET form has no body and is left to the browser");
}

#pragma mark - Enhancement: a cookie deleted in the web view is deleted in the app (opt-in)

- (void)testCookiesMissingInWebViewAreRemovedWhenEnabled {
    CYLWebView *webView = [[CYLWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
    webView.navigationDelegate = self;
    [self loadHTML:@"<html><body>cookie</body></html>" baseURL:[NSURL URLWithString:@"https://cyl-cookie-test.example.com/"] inWebView:webView];
    NSHTTPCookieStorage *storage = [NSHTTPCookieStorage sharedHTTPCookieStorage];
    NSHTTPCookie *cookie = [NSHTTPCookie cookieWithProperties:@{NSHTTPCookieName: @"cylGone", NSHTTPCookieValue: @"1", NSHTTPCookieDomain: @"cyl-cookie-test.example.com", NSHTTPCookiePath: @"/"}];
    for (NSNumber *enabled in @[@NO, @YES]) {
        [storage setCookie:cookie];
        CYLWebViewCookieManager.removesCookiesMissingInWebView = enabled.boolValue;
        XCTestExpectation *expectation = [self expectationWithDescription:@"copy"];
        [CYLWebViewCookieManager copyWKHTTPCookieStoreToNSHTTPCookieStorageForWebViewOniOS11:webView withCompletion:^{
            [expectation fulfill];
        }];
        [self waitForExpectations:@[expectation] timeout:20];
        BOOL stillThere = NO;
        for (NSHTTPCookie *stored in [storage cookiesForURL:webView.URL]) {
            stillThere = stillThere || [stored.name isEqualToString:@"cylGone"];
        }
        XCTAssertEqual(stillThere, !enabled.boolValue);
    }
    CYLWebViewCookieManager.removesCookiesMissingInWebView = NO;
    [storage deleteCookie:cookie];
}

#pragma mark - Cookie script is not added again on every load

- (void)testCookieScriptIsNotDuplicated {
    CYLWebView *webView = [[CYLWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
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
