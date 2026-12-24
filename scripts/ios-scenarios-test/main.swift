// [EN] Tests the pure logic of the iOS Test panel against the shared data file; run: scripts/ios-scenarios-test.sh
// [CN] 用共用数据文件测试 iOS 测试面板的纯逻辑；运行：scripts/ios-scenarios-test.sh
import Foundation

var failures = 0
var checks = 0
func expect(_ ok: Bool, _ what: String) {
    checks += 1
    if !ok { failures += 1; print("FAIL: \(what)") }
}

let file = CommandLine.arguments[1]
guard let data = CYLExampleScenarios(json: FileManager.default.contents(atPath: file) ?? Data()) else { fatalError("cannot read \(file)") }

expect(data.toggles.count == 13, "13 switches")
expect(data.toggles.filter { $0.unavailable != nil }.map(\.id) == ["remoteBridgeScript"], "only the TODO switch is unavailable on iOS")
expect(data.scenarios.first { $0.id == "githubLoginPost" }?.todo != nil, "the POST scenario is TODO")
expect(data.scenarios.first { $0.id == "githubLogin" }?.probes.count == 8, "githubLogin has 8 probes")

expect(data.localServerScenarios.count == 8, "8 local server scenarios")
expect(data.localServerScenarios.filter(\.isAutomated).count == 8, "all of them are automated")
expect(data.localServerScenarios.first?.url == "http://127.0.0.1:{port}/web/local/index.html?token={token}", "a path gets the server and the token")
expect(data.localServerScenarios.first { $0.id == "localEcho" }?.url.hasSuffix("?auto=1&token={token}") == true, "a path with a query")
expect(data.dnsPollutionCases.count == 14, "14 DNS cases")
expect(data.dnsPollutionCases.filter(\.isAutomated).map(\.id) == ["dnsBaseline", "dnsPollutedLoopback", "dnsBadIpFallsBack", "dnsNxdomainHijack", "dnsBurst"], "the automated DNS cases")
expect(data.dnsPollutionCases.first { $0.id == "dnsPollutedLoopback" }?.fallbackToSystemDNS == false, "case B turns the fallback off")

let passes = CYLExampleScenarios.passes
expect(passes("equals", true, "true"), "boolean equals")
expect(!passes("equals", true, "1"), "1 is not true")
expect(!passes("equals", true, "false"), "false is not true")
expect(passes("equals", "/login", "\"\\/login\""), "string equals, escaped slash")
expect(passes("contains", "GitHub", "\"Sign in to GitHub · GitHub\""), "contains")
expect(passes("greaterThan", 20, "88"), "greaterThan")
expect(!passes("greaterThan", 20, "0"), "not greaterThan")
expect(passes("containsAll", ["a", "b"], "[\"b\",\"a\",\"c\"]"), "containsAll")
expect(!passes("containsAll", ["a", "b"], "[\"a\"]"), "containsAll missing one")
expect(!passes("equals", "x", nil), "no result fails")
expect(!passes("matches", "x", "\"x\""), "unknown operator fails")

expect(CYLExampleScenarios.hostMappings(" a.com = 1.2.3.4 , b.com=5.6.7.8,") == ["a.com": "1.2.3.4", "b.com": "5.6.7.8"], "host mappings")
expect(CYLExampleScenarios.hostMappings("a.com") == nil, "no =")
expect(CYLExampleScenarios.hostMappings("") == [:], "empty input maps nothing")
expect(CYLExampleScenarios.list(" https://a.com, ,https://") == ["https://a.com", "https://"], "rule list")

// [EN] `sentBy` of `/echo`, with the header names measured from WKWebView and from the hook. [CN] `/echo` 的 `sentBy`，用实测到的头名称。
let plain = ["accept": "*/*", "content-type": "text/plain", "host": "127.0.0.1:1", "user-agent": "x"]
let form = ["origin": "null", "priority": "u=0, i", "upgrade-insecure-requests": "1"]
let fetched = ["origin": "http://api.cyl.test:1", "priority": "u=3, i"]
let secure = ["sec-fetch-mode": "cors", "sec-fetch-dest": "empty", "sec-fetch-site": "same-origin"]
func sentBy(_ extra: [String: String]...) -> String {
    CYLExampleSentBy.sentBy(headers: extra.reduce(plain) { $0.merging($1) { _, new in new } })
}
expect(sentBy() == "app", "the hook's own connection")
expect(sentBy(["origin": "http://127.0.0.1:1"]) == "app", "the hook's cross-origin request has Origin")
expect(sentBy(fetched, secure) == "web view", "a fetch of the web view to 127.0.0.1")
expect(sentBy(form, ["sec-fetch-mode": "navigate"]) == "web view", "a form of the web view to 127.0.0.1")
expect(sentBy(fetched) == "web view", "a fetch of the web view to a mapped name has no Sec-Fetch")
expect(sentBy(form) == "web view", "a form of the web view to a mapped name has no Sec-Fetch")

print("\(checks - failures)/\(checks) passed")
exit(failures == 0 ? 0 : 1)
