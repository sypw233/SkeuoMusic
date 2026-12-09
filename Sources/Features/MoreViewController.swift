import UIKit

/// 更多页：导入音乐、媒体库授权、随机播放与版本信息。
@MainActor
final class MoreViewController: SkeuoTablePageViewController {

    private struct Row {
        let title: String
        let detail: String?
        let isAction: Bool
        let handler: (() -> Void)?
    }

    private struct Section {
        let title: String
        let rows: [Row]
    }

    private let store: LibraryStore
    private let engine: PlayerEngine
    private lazy var importer = ImportCoordinator()
    private var sections: [Section] = []

    init(store: LibraryStore, engine: PlayerEngine) {
        self.store = store
        self.engine = engine
        super.init(title: "更多", showsSearch: false)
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

        importer.onFinished = { [weak self] in
            Task { @MainActor in
                await self?.reloadLibrary()
            }
        }

        rebuildSections()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        rebuildSections()
    }

    // MARK: - 数据

    private func reloadLibrary(includingMediaLibrary: Bool = false) async {
        if includingMediaLibrary {
            await store.reloadIncludingOnDemand()
        } else {
            await store.reload()
        }
        rebuildSections()
    }

    private func rebuildSections() {
        let librarySection = Section(
            title: "资料库",
            rows: [
                Row(title: "导入音乐", detail: nil, isAction: true) { [weak self] in
                    guard let self else { return }
                    self.importer.present(from: self)
                },
                Row(title: "重新扫描资料库", detail: "\(store.tracks.count) 首", isAction: false) { [weak self] in
                    Task { @MainActor in
                        await self?.reloadLibrary(includingMediaLibrary: true)
                    }
                }
            ]
        )

        let playbackSection = Section(
            title: "播放",
            rows: [
                Row(title: "随机播放全部歌曲", detail: nil, isAction: true) { [weak self] in
                    self?.shuffleAll()
                }
            ]
        )

        let soundSection = Section(
            title: "声音与网络",
            rows: [
                Row(
                    title: "均衡器",
                    detail: EqualizerController.shared.selectedName,
                    isAction: false
                ) { [weak self] in
                    self?.presentDetail(EqualizerViewController())
                },
                Row(
                    title: "流媒体",
                    detail: "\(AppEnvironment.shared.streamSource.entries().count) 个",
                    isAction: false
                ) { [weak self] in
                    guard let self else { return }
                    self.presentDetail(
                        StreamListViewController(
                            source: AppEnvironment.shared.streamSource,
                            engine: self.engine
                        )
                    )
                }
            ]
        )

        let aboutSection = Section(
            title: "关于",
            rows: [
                Row(title: "版本", detail: Self.versionText, isAction: false, handler: nil),
                Row(title: "界面规范", detail: "iOS 5 HIG", isAction: false, handler: nil)
            ]
        )

        sections = [librarySection, playbackSection, soundSection, aboutSection]
        tableView.reloadData()
    }

    private func shuffleAll() {
        guard !store.tracks.isEmpty else { return }
        let tracks = store.tracks
        Task { @MainActor in
            await engine.setQueue(tracks, startAt: Int.random(in: 0..<tracks.count))
            engine.setShuffle(true)
            engine.play()
            presentDetail(NowPlayingViewController(engine: engine))
        }
    }

    private static var versionText: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "0.1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}

extension MoreViewController: UITableViewDataSource, UITableViewDelegate {

    func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].rows.count
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        SkeuoSectionHeaderView(letter: sections[section].title)
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        SkeuoTheme.Metrics.sectionHeaderHeight
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: SkeuoTableViewCell.reuseID,
            for: indexPath
        ) as! SkeuoTableViewCell

        let row = sections[indexPath.section].rows[indexPath.row]
        cell.configure(title: row.title, detail: row.detail, isAction: row.isAction)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        sections[indexPath.section].rows[indexPath.row].handler?()
    }
}
