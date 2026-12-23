//
//  CYLJSBridgeMessage.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/7/22.
//  Copyright © 2019 karosli. All rights reserved.
//

import Foundation
import WebKit

@objc public enum CYLJSBridgeMessageType: Int {
    case callback
    case event
}

/**
 [EN] The unified JSBridge message: wraps the message body coming from H5 and the message body sent back to the H5
 callback.
 [CN] 统一 JSBridge 消息，封装来自 H5 的消息体和需要发送给 H5 回调的消息体
*/
@objc(CYLJSBridgeMessage)
public class CYLJSBridgeMessage: NSObject {

    @objc public var messageType: CYLJSBridgeMessageType = .callback
    @objc public var data: [String: Any]?

    // MARK: - [EN] callback related [CN] callback 相关
    @objc public var module: String?
    @objc public var method: String?
    /// [EN] Used for the H5 callback.
    /// [CN] 用于H5调用回调
    @objc public var callbackId: String?
    /// [EN] The origin of the frame that sent the message (from WebKit, `CYLJSBridgeEngine.frameOriginKey`); the answer carries it, so the page hands the answer to that origin only. [CN] 发送消息的 frame 的源（来自 WebKit，`CYLJSBridgeEngine.frameOriginKey`）；应答带着它，页面只把应答交给该源。
    @objc public var frameOrigin: String?
    /// [EN] The frame that sent the message (from WebKit): its answers are evaluated there. nil for native calls and events. [CN] 发送消息的 frame（来自 WebKit）：应答在其中执行。原生调用与事件为 nil。
    @objc public var frameInfo: WKFrameInfo?
    /// [EN] Used for the native callback.
    /// [CN] 用于本地调用回调
    @objc public var callback: (([String: Any]?) -> Void)?

    // MARK: - [EN] event related [CN] event 相关
    @objc public var eventName: String?
}
