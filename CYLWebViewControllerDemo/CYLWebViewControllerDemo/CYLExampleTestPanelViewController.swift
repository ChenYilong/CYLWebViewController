//
//  CYLExampleTestPanelViewController.swift
//  CYLWebViewControllerDemo
//
//  [EN] The Test panel: one CYLSearch field per switch that takes an input, and one CollectionViewClassifyMenu tag list (default
//       style, Liquid Glass; rules 15, 16 and 18 of docs/instructions/examples.md) with the switches (a selected tag is on), the
//       scenarios (a tap runs one), the result of the last run (a tag per probe) and the hook events.
//  [CN] 测试面板：每个带输入的开关一个 CYLSearch 输入框，以及一个 CollectionViewClassifyMenu 标签列表（默认样式、液态玻璃；
//       docs/instructions/examples.md 规则 15、16、18），内含开关（选中即开启）、场景（点击运行）、上次运行结果（每项检查一个标签）与 hook 事件。
//

import CollectionViewClassifyMenu
import CYLSearchViewController
import UIKit

final class CYLExampleTestPanelViewController: UIViewController, CYLMenuDataSource, CYLMenuDelegate, CYLSearchBarViewDelegate {
    private enum Section {
        case showcase, switches, scenarios, localServer, dns, results, events
    }

    private let tester: CYLExampleTester
    private let tagList = CYLTagListView()
    private var fields: [CYLSearchBarView: String] = [:]

    private var sections: [Section] {
        var list: [Section] = [.showcase, .switches, .scenarios, .localServer, .dns]
        // [EN] After the Showcase, which stays the first group. [CN] 放在展示组之后，展示组始终是第一组。
        if !tester.resultTitle.isEmpty { list.insert(.results, at: 1) }
        if !tester.events.isEmpty { list.append(.events) }
        return list
    }

    private func scenarios(in section: Section) -> [CYLExampleScenario] {
        switch section {
        case .scenarios: return tester.data.scenarios
        case .localServer: return tester.data.localServerScenarios
        case .dns: return tester.data.dnsPollutionCases
        case .showcase, .switches, .results, .events: return []
        }
    }

    init(tester: CYLExampleTester) {
        self.tester = tester
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = tester.data.buttonTitle
        view.backgroundColor = .systemGroupedBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 4
        for toggle in tester.data.toggles where toggle.unavailable == nil {
            guard let input = toggle.input else { continue }
            let field = CYLSearchBarView(frame: .zero)
            field.applyPreset(.navigationField)
            field.placeholder = "\(toggle.title): \(input)"
            field.text = tester.inputs[toggle.id]
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
            field.delegate = self
            field.heightAnchor.constraint(equalToConstant: 44).isActive = true
            fields[field] = toggle.id
            stack.addArrangedSubview(field)
        }

        let style = tagList.style
        style.backgroundStyle = .liquidGlass
        tagList.style = style
        tagList.foldControl = CYLMenuFoldControl(position: .tail, content: .icon)
        tagList.defaultVisibleRows = tester.data.foldRows
        tagList.longPressAction = CYLTagLongPressActions.callout
        tagList.selectionMode = .multiple
        tagList.menuDataSource = self
        tagList.menuDelegate = self

        for subview in [stack, tagList] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            tagList.topAnchor.constraint(equalTo: stack.bottomAnchor, constant: 4),
            tagList.leadingAnchor.constraint(equalTo: stack.leadingAnchor),
            tagList.trailingAnchor.constraint(equalTo: stack.trailingAnchor),
            tagList.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        tester.changed = { [weak self] in self?.reload() }
        reload()
    }

    /// [EN] Every switch and every probe stays visible: no section starts folded. [CN] 每个开关与每项检查都可见：各组默认展开。
    private func reload() {
        for field in fields.keys {
            field.isUserInteractionEnabled = !tester.isRunning
            field.alpha = tester.isRunning ? 0.5 : 1
        }
        tagList.reloadMenuData()
        for index in sections.indices {
            tagList.setExpanded(true, forSection: index, animated: false)
        }
        if let section = sections.firstIndex(of: .switches) {
            tagList.selectedIndexPaths = tester.data.toggles.indices
                .filter { tester.data.toggles[$0].unavailable == nil && tester.isOn(tester.data.toggles[$0].id) }
                .map { IndexPath(item: $0, section: section) }
        }
    }

    // MARK: - CYLSearchBarViewDelegate

    func searchBarView(_ searchBarView: CYLSearchBarView, textDidChange text: String) {
        if !tester.isRunning, let id = fields[searchBarView] { tester.inputs[id] = text }
    }

    func searchBarViewSearchButtonClicked(_ searchBarView: CYLSearchBarView) {
        guard !tester.isRunning, let id = fields[searchBarView] else { return searchBarView.hideKeyboard() }
        tester.inputs[id] = searchBarView.text
        searchBarView.hideKeyboard()
        tester.inputSubmitted(id)
    }

    // MARK: - CYLMenuDataSource

    func numberOfSectionsInMenu() -> Int {
        sections.count
    }

    func menuNumberOfItems(inSection section: Int) -> Int {
        switch sections[section] {
        case .showcase: return tester.demos.count
        case .switches: return tester.data.toggles.count
        case .scenarios, .localServer, .dns: return scenarios(in: sections[section]).count
        case .results: return tester.results.count
        case .events: return tester.events.count
        }
    }

    func menuTitle(forSection section: Int) -> String {
        switch sections[section] {
        case .showcase: return "Showcase: see what the component does"
        case .switches: return "Switches"
        case .scenarios: return "Scenarios (a tap runs one)"
        case .localServer: return "Local server"
        case .dns: return "DNS pollution cases"
        case .results: return tester.resultTitle
        case .events: return "Hook events"
        }
    }

    @objc(menuTitleForItemAtIndexPath:)
    func menuTitleForItem(at indexPath: IndexPath) -> String {
        switch sections[indexPath.section] {
        case .showcase: return tester.demos[indexPath.item].title.en
        case .switches:
            let toggle = tester.data.toggles[indexPath.item]
            return toggle.unavailable.map { "\(toggle.title) (\($0))" } ?? toggle.title
        case .scenarios, .localServer, .dns:
            let scenario = scenarios(in: sections[indexPath.section])[indexPath.item]
            if scenario.todo != nil { return "\(scenario.title) (TODO)" }
            if scenario.isNotPorted { return "\(scenario.title) (not ported)" }
            return scenario.isManual ? "\(scenario.title) (manual)" : scenario.title
        case .results: return tester.results[indexPath.item].title
        case .events: return tester.events[indexPath.item]
        }
    }

    @objc(menuImageForItemAtIndexPath:)
    func menuImageForItem(at indexPath: IndexPath) -> UIImage? {
        func icon(_ name: String, _ color: UIColor) -> UIImage? {
            UIImage(systemName: name)?.withTintColor(color, renderingMode: .alwaysOriginal)
        }
        switch sections[indexPath.section] {
        case .showcase: return icon("sparkles", .systemPurple)
        case .switches:
            let toggle = tester.data.toggles[indexPath.item]
            if toggle.unavailable != nil { return icon("slash.circle", .systemGray) }
            return tester.isOn(toggle.id) ? icon("checkmark.circle.fill", .systemGreen) : icon("circle", .systemGray)
        case .scenarios, .localServer, .dns: return icon("play.circle", .systemBlue)
        case .results:
            switch tester.results[indexPath.item].passed {
            case true: return icon("checkmark.circle.fill", .systemGreen)
            case false: return icon("xmark.circle.fill", .systemRed)
            default: return icon("info.circle", .systemGray)
            }
        case .events: return icon("bell", .systemGray)
        }
    }

    @objc(menuSubtitleForItemAtIndexPath:)
    func menuSubtitleForItem(at indexPath: IndexPath) -> String? {
        switch sections[indexPath.section] {
        case .showcase: return tester.demos[indexPath.item].promise.en
        case .switches:
            let toggle = tester.data.toggles[indexPath.item]
            return toggle.unavailable ?? "\(tester.isOn(toggle.id) ? "on" : "off"): \(toggle.subtitle)"
        case .scenarios, .localServer, .dns:
            let scenario = scenarios(in: sections[indexPath.section])[indexPath.item]
            return scenario.todo ?? "runs with: \(scenario.runWith.joined(separator: ", "))"
        case .results: return tester.results[indexPath.item].detail
        case .events: return tester.events[indexPath.item]
        }
    }

    @objc(menuItemIsEnabledAtIndexPath:)
    func menuItemIsEnabled(at indexPath: IndexPath) -> Bool {
        switch sections[indexPath.section] {
        case .switches: return tester.data.toggles[indexPath.item].unavailable == nil && !tester.isRunning
        case .scenarios, .localServer, .dns:
            let scenario = scenarios(in: sections[indexPath.section])[indexPath.item]
            return scenario.todo == nil && !scenario.isNotPorted
        case .showcase, .results, .events: return true
        }
    }

    @objc(menuItemIsSelectableAtIndexPath:)
    func menuItemIsSelectable(at indexPath: IndexPath) -> Bool {
        sections[indexPath.section] == .switches
    }

    // MARK: - CYLMenuDelegate

    @objc(menu:didSelectItemAtIndexPath:)
    func menu(_ menu: Any, didSelectItemAt indexPath: IndexPath) {
        switch sections[indexPath.section] {
        case .showcase:
            navigationController?.pushViewController(CYLExampleShowcaseCardViewController(demo: tester.demos[indexPath.item], tester: tester), animated: true)
        case .switches: tester.toggle(tester.data.toggles[indexPath.item], on: true)
        case .scenarios, .localServer, .dns: tester.run(scenarios(in: sections[indexPath.section])[indexPath.item])
        case .results, .events: break
        }
    }

    @objc(menu:didDeselectItemAtIndexPath:)
    func menu(_ menu: Any, didDeselectItemAt indexPath: IndexPath) {
        if sections[indexPath.section] == .switches { tester.toggle(tester.data.toggles[indexPath.item], on: false) }
    }
}
