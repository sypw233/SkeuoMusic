import UIKit

/// 歌曲列表页：自绘导航栏 + 搜索条 + 表格，点行开始播放。
/// 当前播放行文字为蓝色并带小喇叭；右上角有“导入”，有正在播放的曲目时旁边多一个正在播放按钮。
@MainActor
final class LibraryViewController: SkeuoViewController {

    var onOpenNowPlaying: (() -> Void)?

    private let store: LibraryStore
    private let engine: PlayerEngine

    private let navBar = SkeuoNavigationBar(title: "歌曲", actionTitle: "导入")
    private let searchStrip = SkeuoGradientView(
        colors: [SkeuoTheme.Color.searchStripTop, SkeuoTheme.Color.searchStripBottom]
    )
    private let searchField = SkeuoSearchField(placeholder: "搜索")
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let statusLabel = UILabel()
    private lazy var importer = ImportCoordinator()

    private var visibleTracks: [Track] = []
    private var query = ""
    private var eventTask: Task<Void, Never>?

    init(store: LibraryStore, engine: PlayerEngine) {
        self.store = store
        self.engine = engine
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        eventTask?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupLayout()

        navBar.onAction = { [weak self] in
            guard let self else { return }
            self.importer.present(from: self)
        }
        navBar.onSecondaryAction = { [weak self] in
            self?.onOpenNowPlaying?()
        }
        searchField.onChange = { [weak self] text in
            self?.applyQuery(text)
        }
        importer.onFinished = { [weak self] in
            Task { @MainActor in
                await self?.reload()
            }
        }

        Task { await reload() }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        bindEngine()
        refreshPlayingState()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        eventTask?.cancel()
        eventTask = nil
    }

    // MARK: - 布局

    private func setupLayout() {
        navBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(navBar)

        searchStrip.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(searchStrip)

        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchStrip.addSubview(searchField)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(SkeuoTableViewCell.self, forCellReuseIdentifier: SkeuoTableViewCell.reuseID)
        tableView.rowHeight = SkeuoTheme.Metrics.rowHeight
        tableView.backgroundColor = SkeuoTheme.Color.tableBackground
        tableView.separatorColor = SkeuoTheme.Color.tableSeparator
        tableView.keyboardDismissMode = .onDrag
        view.addSubview(tableView)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = SkeuoTheme.Font.rowDetail()
        statusLabel.textColor = SkeuoTheme.Color.textSecondary
        statusLabel.numberOfLines = 0
        statusLabel.textAlignment = .center
        view.addSubview(statusLabel)

        NSLayoutConstraint.activate([
            navBar.topAnchor.constraint(equalTo: view.topAnchor),
            navBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            navBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            navBar.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: SkeuoTheme.Metrics.navBarHeight
            ),

            searchStrip.topAnchor.constraint(equalTo: navBar.bottomAnchor),
            searchStrip.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            searchStrip.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            searchStrip.heightAnchor.constraint(equalToConstant: SkeuoTheme.Metrics.searchStripHeight),

            searchField.leadingAnchor.constraint(equalTo: searchStrip.leadingAnchor, constant: 12),
            searchField.trailingAnchor.constraint(equalTo: searchStrip.trailingAnchor, constant: -12),
            searchField.centerYAnchor.constraint(equalTo: searchStrip.centerYAnchor),
            searchField.heightAnchor.constraint(equalToConstant: SkeuoTheme.Metrics.searchFieldHeight),

            tableView.topAnchor.constraint(equalTo: searchStrip.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            statusLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: tableView.centerYAnchor),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])
    }

    // MARK: - 数据

    private func reload() async {
        await store.reload()
        applyQuery(query)
    }

    private func applyQuery(_ text: String) {
        query = text
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            visibleTracks = store.tracks
        } else {
            visibleTracks = store.tracks.filter { track in
                track.title.localizedStandardContains(trimmed)
                    || (track.artist?.localizedStandardContains(trimmed) ?? false)
                    || (track.album?.localizedStandardContains(trimmed) ?? false)
            }
        }
        tableView.reloadData()
        updateStatus()
    }

    private func updateStatus() {
        if store.tracks.isEmpty {
            statusLabel.text = "还没有音乐。点右上角“导入”，或用电脑把音频文件放进应用的 Music 目录。"
            statusLabel.isHidden = false
        } else if visibleTracks.isEmpty {
            statusLabel.text = "没有匹配“\(query)”的歌曲。"
            statusLabel.isHidden = false
        } else {
            statusLabel.isHidden = true
        }
    }

    private func bindEngine() {
        eventTask?.cancel()
        eventTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for await event in self.engine.events {
                switch event {
                case .trackChanged, .stateChanged:
                    self.refreshPlayingState()
                default:
                    break
                }
            }
        }
    }

    private func refreshPlayingState() {
        navBar.setSecondaryActionIcon(engine.currentTrack == nil ? nil : .playing)
        tableView.reloadData()
    }

    private static func format(_ time: TimeInterval) -> String {
        guard time.isFinite, time > 0 else { return "--:--" }
        let total = Int(time)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

extension LibraryViewController: UITableViewDataSource, UITableViewDelegate {

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        visibleTracks.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: SkeuoTableViewCell.reuseID,
            for: indexPath
        ) as! SkeuoTableViewCell

        let track = visibleTracks[indexPath.row]
        cell.configure(
            title: track.title,
            detail: Self.format(track.duration),
            isPlaying: track.id == engine.currentTrack?.id
        )
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let tracks = visibleTracks
        let startIndex = indexPath.row

        Task { @MainActor in
            await engine.setQueue(tracks, startAt: startIndex)
            engine.play()
            onOpenNowPlaying?()
        }
    }
}
