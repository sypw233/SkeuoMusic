import UIKit

/// 艺人页：按首字母分组的白底表格，带浅灰渐变分组标题；点进去是该艺人的歌曲列表。
@MainActor
final class ArtistsViewController: SkeuoTablePageViewController {

    private let store: LibraryStore
    private let engine: PlayerEngine

    private var sections: [(letter: String, artists: [(name: String, tracks: [Track])])] = []

    init(store: LibraryStore, engine: PlayerEngine) {
        self.store = store
        self.engine = engine
        super.init(title: "艺人")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        registerStandardCell()
        tableView.dataSource = self
        tableView.delegate = self
        tableView.sectionHeaderHeight = SkeuoTheme.Metrics.sectionHeaderHeight
        tableView.sectionHeaderTopPadding = 0
        // iOS 5 艺人页右侧的 A–Z 字母索引：点字母直接跳到该组。
        tableView.sectionIndexColor = SkeuoTheme.Color.textSecondary
        tableView.sectionIndexBackgroundColor = .clear
        tableView.sectionIndexTrackingBackgroundColor = UIColor.white.withAlphaComponent(0.6)
        onSearch = { [weak self] text in
            self?.applyQuery(text)
        }

        Task { await reload() }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        applyQuery("")
    }

    // MARK: - 数据

    private func reload() async {
        await store.reload()
        applyQuery("")
    }

    private func applyQuery(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let artists = store.artists().filter { artist in
            trimmed.isEmpty || artist.name.localizedStandardContains(trimmed)
        }

        var buckets: [String: [(name: String, tracks: [Track])]] = [:]
        for artist in artists {
            buckets[Self.sectionLetter(for: artist.name), default: []].append(artist)
        }
        sections = buckets
            .map { (letter: $0.key, artists: $0.value) }
            .sorted { $0.letter.localizedStandardCompare($1.letter) == .orderedAscending }

        tableView.reloadData()
        if store.tracks.isEmpty {
            setStatus("还没有音乐。")
        } else if sections.isEmpty {
            setStatus("没有匹配的艺人。")
        } else {
            setStatus(nil)
        }
    }

    /// 分组字母：英文取首字母大写，中文等取“#”。
    private static func sectionLetter(for name: String) -> String {
        guard let first = name.first else { return "#" }
        let upper = String(first).uppercased()
        guard let character = upper.first, "ABCDEFGHIJKLMNOPQRSTUVWXYZ".contains(character) else {
            return "#"
        }
        return String(character)
    }
}

extension ArtistsViewController: UITableViewDataSource, UITableViewDelegate {

    func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].artists.count
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let header = SkeuoSectionHeaderView(letter: sections[section].letter)
        return header
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        SkeuoTheme.Metrics.sectionHeaderHeight
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: SkeuoTableViewCell.reuseID,
            for: indexPath
        ) as! SkeuoTableViewCell

        let artist = sections[indexPath.section].artists[indexPath.row]
        cell.configure(
            title: artist.name,
            detail: "\(artist.tracks.count) 首",
            showsChevron: true
        )
        return cell
    }

    /// 右侧字母索引：显示当前有哪些分组字母。
    func sectionIndexTitles(for tableView: UITableView) -> [String]? {
        sections.count > 1 ? sections.map { $0.letter } : nil
    }

    /// 点索引字母：跳到对应分组（找不到就跳到第一组）。
    func tableView(_ tableView: UITableView, sectionForSectionIndexTitle title: String, at index: Int) -> Int {
        sections.firstIndex { $0.letter == title } ?? 0
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let artist = sections[indexPath.section].artists[indexPath.row]
        presentDetail(
            SongListViewController(title: artist.name, tracks: artist.tracks, engine: engine)
        )
    }
}

/// 分组标题：浅灰渐变底 + 深色加粗字母，与 iOS 5 列表的分组标题一致。
final class SkeuoSectionHeaderView: UIView {

    private let background = SkeuoGradientView(
        colors: [SkeuoTheme.Color.searchStripTop, SkeuoTheme.Color.searchStripBottom]
    )
    private let letterLabel = UILabel()

    init(letter: String) {
        super.init(frame: .zero)

        background.translatesAutoresizingMaskIntoConstraints = false
        addSubview(background)

        letterLabel.text = letter
        letterLabel.font = SkeuoTheme.Font.sectionHeader()
        letterLabel.textColor = SkeuoTheme.Color.textPrimary
        letterLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(letterLabel)

        NSLayoutConstraint.activate([
            background.topAnchor.constraint(equalTo: topAnchor),
            background.leadingAnchor.constraint(equalTo: leadingAnchor),
            background.trailingAnchor.constraint(equalTo: trailingAnchor),
            background.bottomAnchor.constraint(equalTo: bottomAnchor),

            letterLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            letterLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
