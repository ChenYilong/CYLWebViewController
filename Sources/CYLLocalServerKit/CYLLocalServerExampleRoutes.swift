//
//  CYLLocalServerExampleRoutes.swift
//  CYLLocalServerKit
//
//  [EN] The endpoints of the "Local server" scenarios, shared by the demo app and the Flutter plugin, the same as Android's `CYLLocalServerExampleRoutes`.
//  [CN] “Local server” 场景的接口，演示 App 与 Flutter 插件共用，与 Android 的 `CYLLocalServerExampleRoutes` 一致。
//

import Foundation

extension CYLLocalServer {
    /// [EN] Adds `/echo`, `/sso/start` -> `/sso/hop` -> `/sso/final`, `/status/<n>`, `/slow?ms=`, `/cookie` and `/dns`. Use a token with them.
    /// [CN] 添加 `/echo`、`/sso/start` -> `/sso/hop` -> `/sso/final`、`/status/<n>`、`/slow?ms=`、`/cookie`、`/dns`。应配合令牌使用。
    public func addExampleRoutes() {
        let plain = "text/plain; charset=utf-8"
        self.route("/echo") { request in
            let contentType: Any = request.headers["content-type"] ?? NSNull()
            let json: [String: Any] = [
                "method": request.method,
                "contentType": contentType,
                "body": request.bodyText,
                "length": request.body.count,
                "sentBy": request.headers["sec-fetch-mode"] != nil || request.headers["priority"] != nil ? "web view" : "app",
            ]
            // [EN] No `\/` escapes: the page compares the text. [CN] 不转义 `/`：页面会比较文本。
            let data = try JSONSerialization.data(withJSONObject: json, options: [.sortedKeys, .withoutEscapingSlashes])
            return CYLLocalResponse(status: 200, body: data, contentType: "application/json; charset=utf-8")
        }
        self.route("/status/") { request in
            let last = request.path.split(separator: "/").last.map(String.init) ?? ""
            // [EN] Only 200...599: a 1xx is not a final answer, and a huge or junk number is a 400. [CN] 只接受 200...599：1xx 不是最终应答，过大或无效的数字返回 400。
            let code = Int(last) ?? 400
            // [EN] The burst page asks from 127.0.0.1 for api.cyl.test, another origin. [CN] 并发页面从 127.0.0.1 请求 api.cyl.test，属于跨源。
            return CYLLocalResponse("status \(last)", status: (200...599).contains(code) ? code : 400, contentType: plain,
                                    headers: [("Access-Control-Allow-Origin", "*")])
        }
        self.route("/slow") { request in
            let ms = min(max(Int(request.param("ms") ?? "") ?? 1000, 0), 10_000)
            Thread.sleep(forTimeInterval: Double(ms) / 1000)
            return CYLLocalResponse("slow done after \(ms) ms", contentType: plain)
        }
        self.route("/cookie") { request in
            CYLLocalResponse("Cookie header the server got: \(request.headers["cookie"] ?? "(none)")", contentType: plain,
                             headers: [("Set-Cookie", "cylLocal=1; Path=/; Max-Age=60")])
        }
        self.route("/dns") { request in
            CYLLocalResponse("host \(request.host)", contentType: plain)
        }
        // [EN] The single sign-on style chain over two hosts of one server; each hop passes on the Cookie header it received.
        // [CN] 同一服务两个主机之间的单点登录式重定向链；每一跳把收到的 Cookie 头传下去。
        // [EN] `[weak self]`: the routes live inside the self. [CN] `[weak self]`：路由存放在服务器内部。
        self.route("/sso/start") { [weak self] request in
            guard let server = self else { return CYLLocalResponse("gone", status: 500, contentType: plain) }
            return CYLLocalResponse.redirect(CYLLocalServer.passingToken(of: request, to: server.origin(host: "localhost") + "/sso/hop?start=" + CYLLocalServer.encode(request.headers["cookie"])),
                                             headers: [("Set-Cookie", "sid=chain; Path=/; Max-Age=60")])
        }
        self.route("/sso/hop") { [weak self] request in
            guard let server = self else { return CYLLocalResponse("gone", status: 500, contentType: plain) }
            let next = server.origin(host: "127.0.0.1") + "/sso/final?start=" + CYLLocalServer.encode(request.param("start"))
                + "&hop=" + CYLLocalServer.encode(request.headers["cookie"])
            return CYLLocalResponse.redirect(CYLLocalServer.passingToken(of: request, to: next), headers: [("Set-Cookie", "hop=chain; Path=/; Max-Age=60")])
        }
        self.route("/sso/final") { request in
            let next = "/web/local/sso.html?start=" + CYLLocalServer.encode(request.param("start")) + "&hop=" + CYLLocalServer.encode(request.param("hop"))
                + "&final=" + CYLLocalServer.encode(request.headers["cookie"])
            return CYLLocalResponse.redirect(CYLLocalServer.passingToken(of: request, to: next))
        }
    }

    /// [EN] A redirect cannot add a header, so the token of `request` goes on in the query. [CN] 重定向不能加请求头，所以把 `request` 的令牌放进查询参数传下去。
    private static func passingToken(of request: CYLLocalRequest, to url: String) -> String {
        guard let token = request.param("token") else { return url }
        return url + (url.contains("?") ? "&" : "?") + "token=" + encode(token)
    }

    private static func encode(_ text: String?) -> String {
        (text ?? "(none)").addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
    }
}
