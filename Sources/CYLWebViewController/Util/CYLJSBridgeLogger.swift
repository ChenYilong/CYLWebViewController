//
//  CYLJSBridgeLogger.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/7/24.
//  Copyright © 2019 karosli. All rights reserved.
//

import Foundation

@objc(CYLJSBridgeLogger)
public class CYLJSBridgeLogger: NSObject {

    @objc(log:module:method:data:)
    public class func log(_ prefix: String?, module: String?, method: String?, data: Any?) {
        #if DEBUG
        let str: String
        if let string = data as? String {
            str = string
        } else {
            // [EN] The calling frame (`WKFrameInfo`) is not JSON. [CN] 调用方 frame（`WKFrameInfo`）不是 JSON。
            var loggable = data
            if var dictionary = data as? [String: Any], dictionary[CYLJSBridgeEngine.frameInfoKey] != nil {
                dictionary[CYLJSBridgeEngine.frameInfoKey] = nil
                loggable = dictionary
            }
            str = CYLJSBridgeJSExecutor.serialize(withJsonObject: loggable, pretty: true)
        }

        let prefixText = prefix ?? "(null)"
        let moduleText = module ?? "(null)"
        let methodText = method ?? "(null)"
        let nsString = str as NSString
        if nsString.length > 500 {
            NSLog("CYLJSBridge %@ %@.%@: %@ [...]", prefixText, moduleText, methodText, nsString.substring(to: 500))
        } else {
            NSLog("CYLJSBridge %@ %@.%@: %@", prefixText, moduleText, methodText, str)
        }
        #endif
    }
}
