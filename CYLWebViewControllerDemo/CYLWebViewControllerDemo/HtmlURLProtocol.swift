//
//  HtmlURLProtocol.swift
//  CYLWebViewControllerDemo
//
//  Created by karos li on 2020/7/23.
//
//  [EN] Where an app serves offline packages or replaces resources: every request of the web view passes here.
//       The demo only forwards the request.
//  [CN] App 提供离线包或替换资源的位置：WebView 的每个请求都会经过这里。示例只做转发。
//

import Foundation

final class HtmlURLProtocol: URLProtocol {
    private static let handledKey = "kCYLDemoHtmlURLProtocolKey"
    private static let session = URLSession(configuration: .default)
    private var customTask: URLSessionDataTask?

    override class func canInit(with request: URLRequest) -> Bool {
        // [EN] Already handled: prevents an endless loop. [CN] 已处理过：防止无限循环。
        if URLProtocol.property(forKey: handledKey, in: request) != nil {
            return false
        }
        if request.url?.host?.hasPrefix("redirect.simba.taobao.com") == true {
            return false
        }
        NSLog("HtmlURLProtocol %@", request.url?.absoluteString ?? "")
        return true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let mutableRequest = (request as NSURLRequest).mutableCopy() as? NSMutableURLRequest else { return }
        URLProtocol.setProperty(true, forKey: Self.handledKey, in: mutableRequest)
        // [EN] An app would look the URL up in its offline package here and answer without the network.
        // [CN] App 可以在这里从离线包中查找该 URL，并在不访问网络的情况下返回。
        let task = Self.session.dataTask(with: mutableRequest as URLRequest) { [weak self] data, response, error in
            guard let self else { return }
            if let response {
                self.client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .allowed)
            }
            if let data {
                self.client?.urlProtocol(self, didLoad: data)
            }
            if let error {
                self.client?.urlProtocol(self, didFailWithError: error)
            } else {
                self.client?.urlProtocolDidFinishLoading(self)
            }
        }
        customTask = task
        task.resume()
    }

    override func stopLoading() {
        customTask?.cancel()
        customTask = nil
    }
}
