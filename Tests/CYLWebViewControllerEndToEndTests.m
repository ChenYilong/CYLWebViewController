//
//  CYLWebViewControllerEndToEndTests.m
//  CYLWebViewController
//
//  [EN] End-to-end tests of the Ajax protocol hook against a real HTTP server on 127.0.0.1:
//       the request must pass through NSURLProtocol, keep its body, and handle redirects (issues #66, #71, 307).
//  [CN] Ajax protocol hook 的端到端测试，使用 127.0.0.1 上的真实 HTTP 服务：
//       请求必须经过 NSURLProtocol、保留 body，并正确处理重定向（issue #66、#71、307）。
//

#import <XCTest/XCTest.h>
#import <WebKit/WebKit.h>
#import <sys/socket.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import "CYLJSBridge.h"
#import "CYLWebView.h"
#import "NSURLProtocol+CYLJSBridgeWKWebView.h"

#pragma mark - Spy protocol

// [EN] Takes no request; it only records what WebKit hands to NSURLProtocol.
// [CN] 不接管任何请求，只记录 WebKit 交给 NSURLProtocol 的 URL。
@interface CYLSpyURLProtocol : NSURLProtocol
+ (NSMutableArray<NSString *> *)seenURLs;
@end

@implementation CYLSpyURLProtocol
+ (NSMutableArray<NSString *> *)seenURLs {
    static NSMutableArray *urls;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ urls = [NSMutableArray new]; });
    return urls;
}
+ (BOOL)canInitWithRequest:(NSURLRequest *)request {
    @synchronized (self) {
        [[self seenURLs] addObject:request.URL.absoluteString ?: @""];
    }
    return NO;
}
@end

#pragma mark - Local HTTP server

@interface CYLLocalHTTPServer : NSObject
@property (nonatomic, assign, readonly) uint16_t port;
// [EN] One entry per request: "METHOD path|body". [CN] 每个请求一条记录："METHOD path|body"。
@property (nonatomic, strong, readonly) NSMutableArray<NSString *> *requests;
- (BOOL)start;
- (void)stop;
@end

@implementation CYLLocalHTTPServer {
    int _listenSocket;
}

- (BOOL)start {
    _requests = [NSMutableArray new];
    _listenSocket = socket(AF_INET, SOCK_STREAM, 0);
    if (_listenSocket < 0) { return NO; }
    int yes = 1;
    setsockopt(_listenSocket, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof(yes));
    struct sockaddr_in address = {0};
    address.sin_len = sizeof(address);
    address.sin_family = AF_INET;
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    address.sin_port = 0;
    if (bind(_listenSocket, (struct sockaddr *)&address, sizeof(address)) != 0 || listen(_listenSocket, 16) != 0) {
        close(_listenSocket);
        return NO;
    }
    socklen_t length = sizeof(address);
    getsockname(_listenSocket, (struct sockaddr *)&address, &length);
    _port = ntohs(address.sin_port);
    int listenSocket = _listenSocket;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        while (true) {
            int client = accept(listenSocket, NULL, NULL);
            if (client < 0) { break; }
            int noSigPipe = 1;
            setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe, sizeof(noSigPipe));
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                [weakSelf serve:client];
                close(client);
            });
        }
    });
    return YES;
}

- (void)stop {
    close(_listenSocket);
}

- (void)serve:(int)client {
    NSMutableData *data = [NSMutableData new];
    NSData *separator = [@"\r\n\r\n" dataUsingEncoding:NSASCIIStringEncoding];
    NSRange headerEnd = NSMakeRange(NSNotFound, 0);
    NSInteger contentLength = 0;
    char buffer[4096];
    while (true) {
        if (headerEnd.location != NSNotFound && (NSInteger)data.length >= (NSInteger)NSMaxRange(headerEnd) + contentLength) { break; }
        ssize_t count = recv(client, buffer, sizeof(buffer), 0);
        if (count <= 0) { break; }
        [data appendBytes:buffer length:(NSUInteger)count];
        if (headerEnd.location == NSNotFound) {
            headerEnd = [data rangeOfData:separator options:0 range:NSMakeRange(0, data.length)];
            if (headerEnd.location != NSNotFound) {
                NSString *head = [[NSString alloc] initWithData:[data subdataWithRange:NSMakeRange(0, headerEnd.location)] encoding:NSUTF8StringEncoding];
                for (NSString *line in [head componentsSeparatedByString:@"\r\n"]) {
                    if ([line.lowercaseString hasPrefix:@"content-length:"]) {
                        contentLength = [[line substringFromIndex:15] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet].integerValue;
                    }
                }
            }
        }
    }
    if (headerEnd.location == NSNotFound) { return; }
    NSString *head = [[NSString alloc] initWithData:[data subdataWithRange:NSMakeRange(0, headerEnd.location)] encoding:NSUTF8StringEncoding];
    NSArray<NSString *> *requestLine = [[head componentsSeparatedByString:@"\r\n"].firstObject componentsSeparatedByString:@" "];
    if (requestLine.count < 2) { return; }
    NSString *method = requestLine[0];
    NSString *path = [requestLine[1] componentsSeparatedByString:@"?"].firstObject;
    NSUInteger bodyStart = NSMaxRange(headerEnd);
    NSString *body = [[NSString alloc] initWithData:[data subdataWithRange:NSMakeRange(bodyStart, data.length - bodyStart)] encoding:NSUTF8StringEncoding] ?: @"";
    @synchronized (self) {
        [self.requests addObject:[NSString stringWithFormat:@"%@ %@|%@", method, path, body]];
    }

    NSString *status = @"200 OK";
    NSString *extraHeaders = @"";
    NSString *responseBody = @"";
    if ([path isEqualToString:@"/page"]) {
        responseBody = @"<html><head><title>page</title></head><body>page</body></html>";
    } else if ([path isEqualToString:@"/echo"]) {
        responseBody = [NSString stringWithFormat:@"echo:%@:%@", method, body];
    } else if ([path isEqualToString:@"/landing"]) {
        responseBody = [NSString stringWithFormat:@"landing:%@:%@", method, body];
    } else if ([path isEqualToString:@"/r302"]) {
        status = @"302 Found";
        extraHeaders = @"Location: /landing\r\nSet-Cookie: cyl302=1; Path=/\r\n";
    } else if ([path isEqualToString:@"/r307"]) {
        status = @"307 Temporary Redirect";
        extraHeaders = @"Location: /echo\r\n";
    } else {
        status = @"404 Not Found";
    }
    NSData *bodyData = [responseBody dataUsingEncoding:NSUTF8StringEncoding];
    NSString *responseHead = [NSString stringWithFormat:@"HTTP/1.1 %@\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %lu\r\nCache-Control: no-store\r\nConnection: close\r\n%@\r\n", status, (unsigned long)bodyData.length, extraHeaders];
    NSMutableData *response = [[responseHead dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];
    [response appendData:bodyData];
    const char *bytes = response.bytes;
    NSUInteger sent = 0;
    while (sent < response.length) {
        ssize_t count = send(client, bytes + sent, response.length - sent, 0);
        if (count <= 0) { break; }
        sent += (NSUInteger)count;
    }
}

- (NSArray<NSString *> *)requestsSnapshot {
    @synchronized (self) {
        return [self.requests copy];
    }
}

@end

#pragma mark - Tests

@interface CYLWebViewControllerEndToEndTests : XCTestCase <WKNavigationDelegate>
@property (nonatomic, strong) CYLLocalHTTPServer *server;
@property (nonatomic, strong) CYLWebView *webView;
@property (nonatomic, strong) CYLJSBridgeEngine *engine;
@property (nonatomic, strong) XCTestExpectation *navigationExpectation;
@end

@implementation CYLWebViewControllerEndToEndTests

- (void)setUp {
    [super setUp];
    self.server = [CYLLocalHTTPServer new];
    XCTAssertTrue([self.server start]);
    [NSURLProtocol registerClass:CYLSpyURLProtocol.class];
    @synchronized (CYLSpyURLProtocol.class) {
        [[CYLSpyURLProtocol seenURLs] removeAllObjects];
    }

    self.webView = [[CYLWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:[WKWebViewConfiguration new]];
    self.webView.navigationDelegate = self;
    self.engine = [CYLJSBridgeEngine bridgeForWebView:self.webView];
    // [EN] Registers http / https for NSURLProtocol in WebKit and turns the JS hook on.
    // [CN] 在 WebKit 中为 NSURLProtocol 注册 http / https，并打开 JS hook。
    self.engine.config.enableAjaxHook = YES;

    self.navigationExpectation = [self expectationWithDescription:@"page"];
    [self.webView loadRequest:[NSURLRequest requestWithURL:[self URLForPath:@"/page"]]];
    [self waitForExpectations:@[self.navigationExpectation] timeout:30];
}

- (void)tearDown {
    self.engine.config.enableAjaxHook = NO;
    [NSURLProtocol cyl_unregisterScheme:@"http"];
    [NSURLProtocol cyl_unregisterScheme:@"https"];
    [NSURLProtocol unregisterClass:CYLSpyURLProtocol.class];
    self.webView.navigationDelegate = nil;
    self.webView = nil;
    self.engine = nil;
    [self.server stop];
    [super tearDown];
}

- (NSURL *)URLForPath:(NSString *)path {
    return [NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%d%@", self.server.port, path]];
}

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    [self.navigationExpectation fulfill];
    self.navigationExpectation = nil;
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    XCTFail(@"%@", error);
    [self.navigationExpectation fulfill];
    self.navigationExpectation = nil;
}

- (id)evaluate:(NSString *)script {
    __block id value = nil;
    XCTestExpectation *expectation = [self expectationWithDescription:script];
    [self.webView evaluateJavaScript:script completionHandler:^(id result, NSError *error) {
        XCTAssertNil(error, @"%@", error);
        value = result;
        [expectation fulfill];
    }];
    [self waitForExpectations:@[expectation] timeout:20];
    return value;
}

// [EN] Sends an XMLHttpRequest POST with the body "a=1" and returns { status, text, url } when it finishes.
// [CN] 发送 body 为 "a=1" 的 XMLHttpRequest POST，结束后返回 { status, text, url }。
- (NSDictionary *)postWithXHRToPath:(NSString *)path {
    NSString *script = [NSString stringWithFormat:
        @"window.cylResult = null;"
        "var xhr = new XMLHttpRequest();"
        "xhr.open('POST', '%@', true);"
        "xhr.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');"
        "xhr.onloadend = function () { window.cylResult = { status: xhr.status, text: xhr.responseText, url: xhr.responseURL || '' }; };"
        "xhr.send('a=1'); 1", path];
    [self evaluate:script];
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:30];
    while ([deadline timeIntervalSinceNow] > 0) {
        id result = [self evaluate:@"window.cylResult"];
        if ([result isKindOfClass:NSDictionary.class]) {
            return result;
        }
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
    }
    XCTFail(@"the request to %@ did not finish", path);
    return @{};
}

- (BOOL)protocolSawPath:(NSString *)path {
    @synchronized (CYLSpyURLProtocol.class) {
        for (NSString *url in [CYLSpyURLProtocol seenURLs]) {
            if ([url containsString:path]) { return YES; }
        }
    }
    return NO;
}

#pragma mark - Issue #87 at run time: WebKit still hands requests to NSURLProtocol

- (void)testRequestsPassThroughNSURLProtocol {
    XCTAssertTrue([self protocolSawPath:@"/page"], @"the page request did not reach NSURLProtocol: the scheme registration has no effect on this system");
}

#pragma mark - The body of an XMLHttpRequest POST reaches the server

- (void)testXHRPostBodyReachesTheServer {
    NSDictionary *result = [self postWithXHRToPath:@"/echo"];
    XCTAssertTrue([self protocolSawPath:@"/echo"], @"the request did not pass through NSURLProtocol");
    XCTAssertEqualObjects(result[@"status"], @200);
    XCTAssertEqualObjects(result[@"text"], @"echo:POST:a=1");
    XCTAssertTrue([[self.server requestsSnapshot] containsObject:@"POST /echo|a=1"], @"%@", [self.server requestsSnapshot]);
}

#pragma mark - Issue #66 / #71: a 302 goes back to the web view

- (void)testIssue66Redirect302IsFollowedByTheWebView {
    NSDictionary *result = [self postWithXHRToPath:@"/r302"];
    NSArray<NSString *> *requests = [self.server requestsSnapshot];
    XCTAssertTrue([requests containsObject:@"POST /r302|a=1"], @"%@", requests);
    XCTAssertTrue([requests containsObject:@"GET /landing|"], @"%@", requests);
    XCTAssertEqualObjects(result[@"status"], @200);
    XCTAssertEqualObjects(result[@"text"], @"landing:GET:");
    XCTAssertTrue([result[@"url"] hasSuffix:@"/landing"], @"%@", result[@"url"]);
    // [EN] #71: the cookie set by the 302 response is saved. [CN] #71：302 响应设置的 cookie 被保存。
    BOOL saved = NO;
    for (NSHTTPCookie *cookie in [NSHTTPCookieStorage sharedHTTPCookieStorage].cookies) {
        if ([cookie.name isEqualToString:@"cyl302"]) { saved = YES; }
    }
    XCTAssertTrue(saved, @"the Set-Cookie of the 302 response was not saved");
}

#pragma mark - 307 keeps the method and the body

- (void)testRedirect307KeepsTheBody {
    NSDictionary *result = [self postWithXHRToPath:@"/r307"];
    NSArray<NSString *> *requests = [self.server requestsSnapshot];
    XCTAssertTrue([requests containsObject:@"POST /r307|a=1"], @"%@", requests);
    XCTAssertTrue([requests containsObject:@"POST /echo|a=1"], @"%@", requests);
    XCTAssertEqualObjects(result[@"status"], @200);
    XCTAssertEqualObjects(result[@"text"], @"echo:POST:a=1");
}

@end
