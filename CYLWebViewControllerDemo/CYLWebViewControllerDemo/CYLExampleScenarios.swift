//
//  CYLExampleScenarios.swift
//  CYLWebViewControllerDemo
//
//  [EN] The pure part of the Test panel (docs/Example-Test-Panel.md): reads Example-Shared/catalog/cyl_webview_scenarios.json,
//       decides pass or fail of a probe and parses the two inputs. Foundation only, so it is tested without a simulator
//       (scripts/ios-scenarios-test.sh).
//  [CN] 测试面板（docs/Example-Test-Panel.md）的纯逻辑部分：读取 Example-Shared/catalog/cyl_webview_scenarios.json，判断一项检查通过与否，
//       并解析两种输入。只依赖 Foundation，因此无需模拟器即可测试（scripts/ios-scenarios-test.sh）。
//

import Foundation

struct CYLExampleToggle {
    let id: String
    let title: String
    let subtitle: String
    let input: String?
    /// [EN] Why iOS cannot serve the switch (its `notReady` or `todo` text); nil when it can. [CN] iOS 无法提供该开关的原因（`notReady` 或 `todo` 文字）；可提供时为 nil。
    let unavailable: String?
}

struct CYLExampleProbe {
    let id: String
    /// [EN] `page` (JavaScript `js`) or `native` (the app's cookie store, `host`). [CN] `page`（JavaScript）或 `native`（App 的 cookie 存储）。
    let place: String
    let js: String?
    let host: String?
    let op: String
    let expected: Any
}

struct CYLExampleScenario {
    let id: String
    let title: String
    let url: String
    let runWith: [String]
    let probes: [CYLExampleProbe]
    /// [EN] Set when it cannot run yet. [CN] 尚不能运行时设置。
    let todo: String?
    // [EN] The rest is only set for `localServerScenarios` and `dnsPollutionCases`. [CN] 以下仅 `localServerScenarios` 与 `dnsPollutionCases` 设置。
    var mapping: [String: String] = [:]
    var expectLoadFail = false
    var fallbackToSystemDNS: Bool?
    var isManual = false
    var isNotPorted = false
    var automatedBy: String?

    static let realIP = "<real IP>"

    var needsRealIP: Bool { url.contains(Self.realIP) || mapping.values.contains(Self.realIP) }
    /// [EN] Part of a group run, as on Android: not manual, not ported, no TODO, not left to a JVM test, no IP to type.
    /// [CN] 是否参加整组运行（与 Android 一致）：非手动、已移植、无 TODO、不是改由 JVM 测试覆盖、不需要手填 IP。
    var isAutomated: Bool { !isManual && !isNotPorted && todo == nil && automatedBy == nil && !needsRealIP }
}

struct CYLExampleScenarios {
    static let platform = "ios"

    let buttonTitle: String
    let buttonIcon: String
    let foldRows: Int
    let toggles: [CYLExampleToggle]
    let scenarios: [CYLExampleScenario]
    let localServerScenarios: [CYLExampleScenario]
    let dnsPollutionCases: [CYLExampleScenario]

    init?(json: Data) {
        guard let root = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any],
              let button = root["topRightButton"] as? [String: Any],
              let toggles = root["toggles"] as? [[String: Any]],
              let scenarios = root["scenarios"] as? [[String: Any]] else { return nil }
        buttonTitle = button["title"] as? String ?? "Test"
        buttonIcon = button["icon"] as? String ?? ""
        foldRows = root["foldRows"] as? Int ?? 3
        self.toggles = toggles.map { item in
            let todo = item["status"] as? String == "todo"
            let served = !todo && (item["api"] as? [String: String])?[Self.platform] != nil
            let reason = (item["notReady"] as? [String: String])?[Self.platform] ?? item["todo"] as? String
            return CYLExampleToggle(id: item["id"] as? String ?? "", title: item["title"] as? String ?? "",
                                    subtitle: item["subtitle"] as? String ?? "", input: item["input"] as? String,
                                    unavailable: served ? nil : reason ?? "no API on iOS")
        }
        self.scenarios = scenarios.map { item in
            let probes = (item["probes"] as? [[String: Any]] ?? []).map { probe in
                let expect = probe["expect"] as? [String: Any] ?? [:]
                return CYLExampleProbe(id: probe["id"] as? String ?? "", place: probe["where"] as? String ?? "",
                                       js: probe["js"] as? String, host: probe["host"] as? String,
                                       op: expect["op"] as? String ?? "", expected: expect["value"] ?? NSNull())
            }
            return CYLExampleScenario(id: item["id"] as? String ?? "", title: item["title"] as? String ?? "",
                                      url: item["url"] as? String ?? "", runWith: item["runWith"] as? [String] ?? [],
                                      probes: probes,
                                      todo: item["status"] as? String == "todo" ? item["verified"] as? String ?? "TODO" : nil)
        }
        localServerScenarios = Self.cases(root["localServerScenarios"])
        dnsPollutionCases = Self.cases(root["dnsPollutionCases"])
    }

    /// [EN] The two groups: `switches` is a map (the `true` ones are `runWith`), and a `path` is read against the app's own server.
    /// [CN] 两个分组：`switches` 是映射（值为 `true` 的是 `runWith`），`path` 相对 App 自己的服务。
    private static func cases(_ list: Any?) -> [CYLExampleScenario] {
        (list as? [[String: Any]] ?? []).map { item in
            let probes = (item["probes"] as? [[String: Any]] ?? []).map { probe in
                let expect = probe["expect"] as? [String: Any] ?? [:]
                return CYLExampleProbe(id: probe["id"] as? String ?? "", place: "page", js: probe["js"] as? String, host: nil,
                                       op: expect["op"] as? String ?? "", expected: expect["value"] ?? NSNull())
            }
            let path = item["path"] as? String ?? ""
            let url = item["url"] as? String ?? "http://127.0.0.1:{port}\(path)\(path.contains("?") ? "&" : "?")token={token}"
            let switches = (item["switches"] as? [String: Bool] ?? [:]).filter(\.value).keys.sorted()
            var scenario = CYLExampleScenario(id: item["id"] as? String ?? "", title: (item["title"] as? [String: String])?["en"] ?? "",
                                              url: url, runWith: switches, probes: probes, todo: nil)
            scenario.mapping = item["mapping"] as? [String: String] ?? [:]
            scenario.expectLoadFail = item["expectLoadFail"] as? Bool ?? false
            scenario.fallbackToSystemDNS = item["fallbackToSystemDns"] as? Bool
            scenario.isManual = item["manual"] as? Bool ?? false
            scenario.isNotPorted = item["notPorted"] as? Bool ?? false
            scenario.automatedBy = item["automated"] as? String
            return scenario
        }
    }

    /// [EN] Whether a probe passes. `actualJSON` is the result as JSON text (`"text"`, `true`, `88`, `["a"]`), nil when there is none.
    /// [CN] 一项检查是否通过。`actualJSON` 是 JSON 文本形式的结果，没有结果时为 nil。
    static func passes(op: String, expected: Any, actualJSON: String?) -> Bool {
        guard let actualJSON, let actual = try? JSONSerialization.jsonObject(with: Data(actualJSON.utf8), options: .fragmentsAllowed) else { return false }
        switch op {
        case "equals":
            return text(actual) == text(expected)
        case "contains":
            return text(actual).contains(text(expected))
        case "greaterThan":
            guard let have = (actual as? NSNumber)?.doubleValue, let want = (expected as? NSNumber)?.doubleValue else { return false }
            return have > want
        case "containsAll":
            guard let have = actual as? [Any], let want = expected as? [Any] else { return false }
            let names = Set(have.map(text))
            return want.allSatisfy { names.contains(text($0)) }
        default:
            return false
        }
    }

    /// [EN] A value as compared: JSON booleans stay apart from the numbers 0 and 1. [CN] 用于比较的文本：JSON 布尔值与数字 0、1 区分开。
    static func text(_ value: Any) -> String {
        if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return number.boolValue ? "true" : "false" }
            return number.stringValue
        }
        if value is NSNull { return "null" }
        return value as? String ?? String(describing: value)
    }

    /// [EN] `host=ip` pairs separated by commas; nil when a pair is malformed, empty when there is no text (the
    ///      host mapping switch refuses that, as on Android). [CN] 逗号分隔的 `host=ip`；格式错误返回 nil，没有内容时返回空映射（主机映射开关会拒绝它，与 Android 一致）。
    static func hostMappings(_ input: String?) -> [String: String]? {
        var result: [String: String] = [:]
        for pair in list(input) {
            let parts = pair.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else { return nil }
            result[parts[0]] = parts[1]
        }
        return result
    }

    /// [EN] The field text a case brings; nil for a case without a mapping: what the user typed stays. [CN] 用例带来的输入框内容；没有映射的用例返回 nil：保留用户输入的内容。
    static func caseFieldText(_ mapping: [String: String]) -> String? {
        mapping.isEmpty ? nil : mapping.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ",")
    }

    /// [EN] What a case does with the field: a blank one leaves the mapping off, a malformed one does not run (as on Android).
    /// [CN] 用例如何处理输入框内容：空白时映射保持关闭，格式错误时不运行（与 Android 一致）。
    static func mappingChoice(_ input: String?) -> CYLExampleMappingChoice {
        guard let pairs = hostMappings(input) else { return .malformed }
        return pairs.isEmpty ? .leaveOff : .apply(pairs)
    }

    /// [EN] An IPv4 or IPv6 literal. [CN] IPv4 或 IPv6 字面量。
    static func isIPLiteral(_ text: String) -> Bool {
        var buffer = in6_addr()
        return inet_pton(AF_INET, text, &buffer) == 1 || inet_pton(AF_INET6, text, &buffer) == 1
    }

    /// [EN] The mapping of a case that needs a real IP, from the field: one IP literal takes the place of `<real IP>`; `host=ip`
    ///      pairs are used as typed when they name every host of the case and every value is an IP literal. Else nil.
    /// [CN] 需要真实 IP 的用例按输入框得到的映射：单个 IP 字面量替换 `<real IP>`；`host=ip` 对在包含用例的每个域名且每个值都是
    ///      IP 字面量时原样使用。否则为 nil。
    static func realMapping(_ own: [String: String], typed: String) -> [String: String]? {
        let text = typed.trimmingCharacters(in: .whitespaces)
        if isIPLiteral(text) { return own.mapValues { $0 == CYLExampleScenario.realIP ? text : $0 } }
        guard let pairs = hostMappings(text), !pairs.isEmpty, pairs.values.allSatisfy(isIPLiteral),
              own.keys.allSatisfy({ pairs[$0] != nil }) else { return nil }
        return pairs
    }

    /// [EN] A comma separated list without empty entries (the origin rules). [CN] 去掉空项的逗号分隔列表（来源规则）。
    static func list(_ input: String?) -> [String] {
        (input ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}

enum CYLExampleMappingChoice: Equatable {
    case apply([String: String]), leaveOff, malformed
}
