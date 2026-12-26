//
//  CYLExampleShowcaseModel.swift
//  CYLWebViewControllerDemo
//
//  [EN] The pure part of the Showcase (docs/Example-Showcase.md): the demo list of this platform from the shared file, the address
//       of a demo and the words of the card and the banner. Foundation only, so it is tested without a simulator
//       (scripts/ios-scenarios-test.sh). The words are those of the Android example (`CYLExampleShowcaseModel.kt`).
//  [CN] 展示（docs/Example-Showcase.md）的纯逻辑部分：从共用文件读取本平台的示例列表、示例地址，以及卡片和横幅上的文字。
//       只依赖 Foundation，因此无需模拟器即可测试（scripts/ios-scenarios-test.sh）。文字与 Android 示例一致。
//

import Foundation

struct CYLShowcaseText {
    let en: String
    let cn: String

    init(_ en: String, _ cn: String) {
        self.en = en
        self.cn = cn
    }

    init(_ value: Any?) {
        let map = value as? [String: String] ?? [:]
        self.init(map["en"] ?? "", map["cn"] ?? map["en"] ?? "")
    }

    func pick(_ chinese: Bool) -> String { chinese ? cn : en }
}

struct CYLShowcaseDemo {
    enum Compare: String {
        /// [EN] Two web views at once: the switch belongs to a web view. [CN] 同时两个 WebView：开关属于单个 WebView。
        case sideBySide
        /// [EN] One after the other, with a button that flips the switch. [CN] 先后各一次，用按钮切换开关。
        case sequential
        case none
    }

    let id: String
    let title: CYLShowcaseText
    let promise: CYLShowcaseText
    let caption: CYLShowcaseText
    /// [EN] Holds `{port}` and `{token}` when the page is on the app's own server. [CN] 页面在 App 自带服务上时含 `{port}` 与 `{token}`。
    let url: String
    let isLocal: Bool
    /// [EN] What the demo sets when it opens; every other live switch is put off. [CN] 示例打开时设置的开关，其余可用开关一律关闭。
    let switches: [String: Bool]
    let mapping: [String: String]
    let compare: Compare
    let compareSwitch: String?

    var switchesOn: [String] { switches.filter(\.value).keys.sorted() }

    /// [EN] The mapping as the `host=ip` text of the host mapping field. [CN] 映射，写成主机映射输入框中的 `host=ip` 文字。
    var mappingText: String { mapping.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ",") }
}

enum CYLShowcase {
    static let platform = "ios"

    /// [EN] The demos of this platform, in file order. [CN] 本平台的示例，按文件顺序。
    static func demos(json: Data) -> [CYLShowcaseDemo] {
        let root = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any]
        let list = (root?["showcase"] as? [String: Any])?["demos"] as? [[String: Any]] ?? []
        return list.filter { ($0["platforms"] as? [String] ?? []).contains(platform) }.map { item in
            let url = item["url"] as? String ?? ""
            let compareSwitch = item["compareSwitch"] as? String
            var compare = CYLShowcaseDemo.Compare(rawValue: item["compare"] as? String ?? "") ?? .none
            if compareSwitch == nil { compare = .none }
            return CYLShowcaseDemo(id: item["id"] as? String ?? "", title: CYLShowcaseText(item["title"]),
                                   promise: CYLShowcaseText(item["promise"]), caption: CYLShowcaseText(item["caption"]),
                                   url: url, isLocal: url.contains("{port}"), switches: item["switches"] as? [String: Bool] ?? [:],
                                   mapping: item["mapping"] as? [String: String] ?? [:], compare: compare, compareSwitch: compareSwitch)
        }
    }

    /// [EN] `{port}` and `{token}` of a local demo are replaced; a real site is unchanged. [CN] 本地示例的 `{port}`、`{token}` 被替换；真实网站不变。
    static func address(of demo: CYLShowcaseDemo, port: UInt16, token: String) -> String {
        guard demo.isLocal else { return demo.url }
        return demo.url.replacingOccurrences(of: "{port}", with: String(port)).replacingOccurrences(of: "{token}", with: token)
    }

    /// [EN] What a half of a side by side demo loads: the page in its compact form, which runs by itself.
    /// [CN] 并排示例的每一半加载的地址：页面的紧凑形式，并自动运行。
    static func halfAddress(_ address: String) -> String {
        address + (address.contains("?") ? "&" : "?") + "compact=1&auto=1"
    }

    static func placeLine(_ demo: CYLShowcaseDemo, chinese: Bool) -> String {
        (demo.isLocal ? CYLShowcaseText("on the phone", "手机本地") : CYLShowcaseText("real site", "真实网站")).pick(chinese)
    }

    static func compareLine(_ demo: CYLShowcaseDemo, chinese: Bool) -> String {
        switch demo.compare {
        case .sideBySide:
            return CYLShowcaseText("Compare: side by side, ON above and OFF below, at the same time.", "对比：并排，上面开启、下面关闭，同时显示。").pick(chinese)
        case .sequential:
            return CYLShowcaseText("Compare: one after the other, with a button that flips the switch and reloads.", "对比：先后各一次，用按钮切换开关并刷新。").pick(chinese)
        case .none:
            return CYLShowcaseText("Compare: none here, the page shows its own result.", "对比：这里没有，页面自己显示结果。").pick(chinese)
        }
    }

    static func bannerTitle(chinese: Bool) -> String { chinese ? "看什么" : "What to look at" }

    static func hideLabel(chinese: Bool) -> String { chinese ? "收起" : "Hide" }

    static func openLabel(chinese: Bool) -> String { chinese ? "打开示例" : "Open demo" }

    /// [EN] The state of the switch of a sequential demo. [CN] 先后对比示例中开关的状态。
    static func stateLine(_ switchTitle: String, on: Bool, chinese: Bool) -> String {
        chinese ? "\(switchTitle)：\(on ? "开启" : "关闭")" : "\(switchTitle): \(on ? "ON" : "OFF")"
    }

    /// [EN] The tags over the two halves of a side by side demo. [CN] 并排示例两半上方的标签。
    static func halfTitles(_ switchTitle: String) -> (on: String, off: String) { ("\(switchTitle) ON", "\(switchTitle) OFF") }

    /// [EN] The banner button, given whether the switch is on now. [CN] 横幅按钮文字，参数为开关当前是否开启。
    static func flipLabel(on: Bool, chinese: Bool) -> String {
        chinese ? (on ? "关闭并刷新" : "开启并刷新") : (on ? "Turn OFF and reload" : "Turn ON and reload")
    }
}
