//
//  CYLJSBridgeEngine.m
//  CYLJSBridge
//
//  Created by karos li on 2019/7/19.
//  Copyright © 2019 karosli. All rights reserved.
//

#import "CYLJSBridgeEngine.h"
#import "CYLJSBridgeMessageDispatcher.h"
#import "CYLJSBridgeMessage.h"
#import "CYLJSBridgeModuleCookie.h"
#import "CYLJSBridgeWeakScriptMessageDelegate.h"
#import "WKWebView+CYLJSBridgeEngine.h"

static NSString * const CYLJSBridgeMessageName = @"KKJSBridgeMessage";

@interface CYLJSBridgeEngine()<WKScriptMessageHandler>

@property (nonatomic, weak, readwrite) WKWebView *webView;
@property (nonatomic, strong, readwrite) CYLJSBridgeModuleRegister *moduleRegister; // 模块注册者
@property (nonatomic, strong, readwrite) CYLJSBridgeMessageDispatcher *dispatcher; // 消息分发者
@property (nonatomic, strong, readwrite) CYLJSBridgeConfig *config; // jsbridge 配置
@end

@implementation CYLJSBridgeEngine

- (void)dealloc {
#ifdef DEBUG
    NSLog(@"CYLJSBridgeEngine dealloc");
#endif
    
    WKWebView *webView = (WKWebView *)self.webView;
    [webView.configuration.userContentController removeScriptMessageHandlerForName:CYLJSBridgeMessageName];
}

+ (instancetype)bridgeForWebView:(WKWebView *)webView {
    CYLJSBridgeEngine *bridge = [[self alloc] initWithWebView:webView];
    webView.cyl_engine = bridge;
    return bridge;
}

- (void)dispatchEvent:(NSString *)eventName data:(NSDictionary * _Nullable)data {
    [self.dispatcher dispatchEventMessage:eventName data:data];
}

- (void)dispatchCall:(NSString *)module method:(NSString *)method data:(NSDictionary * _Nullable)data callback:(void (^)(NSDictionary * _Nullable responseData))callback {
    CYLJSBridgeMessage *message = [CYLJSBridgeMessage new];
    message.module = module;
    message.method = method;
    message.data = data;
    message.callback = callback;
    
    [self.dispatcher dispatchCallbackMessage:message];
}

- (instancetype)initWithWebView:(WKWebView *)webView {
    if (self = [super init]) {
        _webView = webView;
        [self commonInit];
        [self setup];
    }
    
    return self;
}

- (void)commonInit {
    _moduleRegister = [[CYLJSBridgeModuleRegister alloc] initWithEngine:self];
    _dispatcher = [[CYLJSBridgeMessageDispatcher alloc] initWithEngine:self];
    _config = [[CYLJSBridgeConfig alloc] initWithEngine:self];// 用于记录外部配置
}

#pragma mark - 安装
- (void)setup {
    [self setupJSBridge];
    [self setupDefaultModuleRegister];
}

- (void)setupJSBridge {
    WKWebViewConfiguration *webViewConfiguration = self.webView.configuration;
    if (webViewConfiguration && !webViewConfiguration.userContentController) {
        self.webView.configuration.userContentController = [WKUserContentController new];
    }
    
    NSString *bridgeJSName = @"CYLJSBridgeAJAXProtocolHook";
#ifdef CYLAjaxProtocolHook
    bridgeJSName = @"CYLJSBridgeAJAXProtocolHook";
#else
    bridgeJSName = @"CYLJSBridgeAJAXHook";
#endif

    NSString *bridgeJSString = [[NSString alloc] initWithContentsOfFile:[[NSBundle bundleForClass:self.class] pathForResource:bridgeJSName ofType:@"js"] encoding:NSUTF8StringEncoding error:NULL];
    WKUserScript *userScript = [[WKUserScript alloc] initWithSource:bridgeJSString injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:NO];
    [self.webView.configuration.userContentController removeScriptMessageHandlerForName:CYLJSBridgeMessageName];
    [self.webView.configuration.userContentController addUserScript:userScript];
    // 防止内存泄露
    [self.webView.configuration.userContentController addScriptMessageHandler:[[CYLJSBridgeWeakScriptMessageDelegate alloc] initWithDelegate:self] name:CYLJSBridgeMessageName];
}

- (void)setupDefaultModuleRegister {
#ifdef CYLAjaxProtocolHook
    [self.moduleRegister registerModuleClass:NSClassFromString(@"CYLJSBridgeXMLBodyCacheRequest")];
#else
    [self.moduleRegister registerModuleClass:NSClassFromString(@"CYLJSBridgeModuleXMLHttpRequestDispatcher")];
#endif
    [self.moduleRegister registerModuleClass:CYLJSBridgeModuleCookie.class];
}

#pragma mark - WKScriptMessageHandler
- (void)userContentController:(WKUserContentController *)userContentController didReceiveScriptMessage:(WKScriptMessage *)message {
    if ([message.name isEqualToString:CYLJSBridgeMessageName]) {
        NSMutableDictionary *messageJson = [[NSMutableDictionary alloc] initWithDictionary:message.body];
        CYLJSBridgeMessage *messageInstance = [self.dispatcher convertMessageFromMessageJson:messageJson];
        [self.dispatcher dispatchCallbackMessage:messageInstance];
    }
}

@end
