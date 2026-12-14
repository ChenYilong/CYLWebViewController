//
//  DemoHistory.swift
//  CYLWebViewControllerDemo
//
//  [EN] The search history of the example: every submitted search and address in a local database, shown as a
//       CollectionViewClassifyMenu tag list. Example code only, the library keeps no database of its own.
//  [CN] 示例的搜索记录：提交过的搜索与网址写入本地数据库，用 CollectionViewClassifyMenu 标签列表展示。仅示例代码，核心库不含。
//

import CollectionViewClassifyMenu
import CYLTabBarController
import CYLSearchViewController
import CYLWebViewController
import SQLite3
import UIKit

struct DemoHistoryRecord: Equatable {
    let text: String
    let url: String
    let time: Date
}

/// [EN] One row per submitted text: submitting it again moves it to the top. [CN] 每个提交文本一行：再次提交则移到最前。
final class DemoHistoryDatabase {
    static let shared = DemoHistoryDatabase(file: FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("CYLDemoHistory.sqlite"))

    private var database: OpaquePointer?

    init(file: URL) {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard sqlite3_open(file.path, &database) == SQLITE_OK else { return }
        run("CREATE TABLE IF NOT EXISTS history (text TEXT PRIMARY KEY, url TEXT NOT NULL, time REAL NOT NULL)")
    }

    deinit {
        sqlite3_close(database)
    }

    func save(_ record: DemoHistoryRecord) {
        run("INSERT OR REPLACE INTO history (text, url, time) VALUES (?, ?, ?)",
            [record.text, record.url], record.time.timeIntervalSince1970)
    }

    func remove(_ text: String) {
        run("DELETE FROM history WHERE text = ?", [text])
    }

    func removeAll() {
        run("DELETE FROM history")
    }

    /// [EN] Newest first. [CN] 最新在前。
    func records() -> [DemoHistoryRecord] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, "SELECT text, url, time FROM history ORDER BY time DESC", -1, &statement, nil) == SQLITE_OK else {
            return []
        }
        defer { sqlite3_finalize(statement) }
        var records: [DemoHistoryRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            records.append(DemoHistoryRecord(text: String(cString: sqlite3_column_text(statement, 0)),
                                             url: String(cString: sqlite3_column_text(statement, 1)),
                                             time: Date(timeIntervalSince1970: sqlite3_column_double(statement, 2))))
        }
        return records
    }

    private func run(_ sql: String, _ texts: [String] = [], _ number: Double? = nil) {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(statement) }
        // [EN] SQLITE_TRANSIENT: SQLite copies the string. [CN] 让 SQLite 复制字符串。
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (index, text) in texts.enumerated() {
            sqlite3_bind_text(statement, Int32(index + 1), text, -1, transient)
        }
        if let number {
            sqlite3_bind_double(statement, Int32(texts.count + 1), number)
        }
        sqlite3_step(statement)
    }
}

/// [EN] Stands in front of the address field's own suggestion cache: the suggestions work as before, and every
///      submitted text is also written to the database with the address it opens.
/// [CN] 包在地址栏自带的备选缓存外层：备选行为不变，同时把提交文本及其打开的网址写入数据库。
final class DemoHistoryStore: NSObject, CYLSearchSuggestionCache {
    private let suggestions: CYLSearchSuggestionCache
    private let database: DemoHistoryDatabase
    private let address: () -> String?

    init(suggestions: CYLSearchSuggestionCache, database: DemoHistoryDatabase = .shared, address: @escaping () -> String?) {
        self.suggestions = suggestions
        self.database = database
        self.address = address
    }

    func cachedQueries() -> [String] {
        suggestions.cachedQueries()
    }

    func addQuery(_ query: String) {
        suggestions.addQuery(query)
        guard !query.isEmpty, let url = address(), !url.isEmpty else { return }
        database.save(DemoHistoryRecord(text: query, url: url, time: Date()))
    }

    func removeQuery(_ query: String) {
        suggestions.removeQuery(query)
        database.remove(query)
    }

    func removeAllQueries() {
        suggestions.removeAllQueries()
        database.removeAll()
    }
}

/// [EN] All records as tags, newest first; a tap calls `open` with the record's address.
/// [CN] 全部记录以标签展示，最新在前；点击标签以该记录的网址调用 `open`。
final class DemoHistoryViewController: UIViewController {
    private let records: [DemoHistoryRecord]
    private let open: (URL) -> Void
    let tagList = CYLTagListView()

    init(database: DemoHistoryDatabase = .shared, open: @escaping (URL) -> Void) {
        records = database.records()
        self.open = open
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Search history"
        view.backgroundColor = .systemGroupedBackground
        // [EN] The default Liquid Glass tags of the address field's suggestions. [CN] 与地址栏备选一致的默认液态玻璃标签。
        CYLSearchTagListStyle.applyDefaultStyle(to: tagList)
        CYLSearchTagListStyle.applyBackgroundStyle(named: "liquidGlass", to: tagList)
        tagList.setTags(withTitles: records.map(\.text))
        tagList.tagClickHandler = { [weak self] index, _ in self?.select(index) }
        tagList.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tagList)
        NSLayoutConstraint.activate([
            tagList.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            tagList.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            tagList.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            tagList.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    func select(_ index: Int) {
        guard records.indices.contains(index), let url = URL(string: records[index].url) else { return }
        open(url)
    }
}

extension CYLWebBrowserViewController {
    /// [EN] Records what is submitted here; with a tab bar of its own back and forward, puts the history right of the
    ///      plus button in place of the page count.
    /// [CN] 记录在此提交的内容；默认（TabBar 导航）样式下，在 PlusButton 右侧放搜索记录，取代页面数量按钮。
    func useDemoHistory() {
        // [EN] The suggestion cache is named when the view loads. [CN] 备选缓存在视图加载时命名。
        loadViewIfNeeded()
        if let suggestions = suggestionView.suggestionCache {
            suggestionView.suggestionCache = DemoHistoryStore(suggestions: suggestions) { [weak self] in
                self?.addressBar.submittedAddress
            }
        }
        guard navigationStyle == .tabBar else { return }
        let image = UIImage(systemName: "clock")
        let item = CYLFlatDesignTabBarItem(title: nil, image: image, selectedImage: image)
        item.accessibilityLabel = "Search history"
        showsPageCountItem = false
        customItems = [item]
        customItemHandler = { [weak self] _ in self?.showDemoHistory() }
    }

    func showDemoHistory() {
        navigationController?.pushViewController(DemoHistoryViewController { [weak self] url in
            self?.navigationController?.popViewController(animated: true)
            self?.openPage(url)
        }, animated: true)
    }
}
