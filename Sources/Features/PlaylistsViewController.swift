import UIKit

/// 播放列表页：全部歌曲 / 喜爱歌曲 / 随机播放，点进去是二级歌曲列表。
@MainActor
final class PlaylistsViewController: SkeuoTablePageViewController {

    /// 动作行：点了直接做事，不进二级列表。
    private enum Action {
        case shuffleAll
        case genius
    }

    private struct Playlist {
        let name: String
        let tracks: [Track]
        let action: Action?

        var isAction: Bool { action != nil }
    }

    private let store: LibraryStore
    private let engine: PlayerEngine
    private var playlists: [Playlist] = []
    private var visiblePlaylists: [Playlist] = []
    private var searchText = ""
    private var eventTask: Task<Void, Never>?

    init(store: LibraryStore, engine: PlayerEngine) {
        self.store = store
        self.engine = engine
        super.init(title: "播放列表")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        eventTask?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        registerStandardCell()
        tableView.dataSource = self
        tableView.delegate = self
        onSearch = { [weak self] text in
            self?.applyQuery(text)
        }

        Task { await reload() }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadPlaylists()
        // 只在换歌时刷新：进度事件每 0.5 秒一次，跟着它重建整张表会把页面刷得发抖。
        eventTask?.cancel()
        eventTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for await event in self.engine.events {
                if case .trackChanged = event {
                    self.reloadPlaylists()
                }
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        eventTask?.cancel()
        eventTask = nil
    }

    // MARK: - 数据

    private func reload() async {
        await store.reload()
        reloadPlaylists()
    }

    private func reloadPlaylists() {
        let favorites = store.tracks.filter { RatingStore.shared.rating(for: $0.id) >= 4 }
        playlists = [
            Playlist(name: "全部歌曲", tracks: store.tracks, action: nil),
            Playlist(name: "喜爱歌曲", tracks: favorites, action: nil),
            Playlist(name: "Genius 播放列表", tracks: store.tracks, action: .genius),
            Playlist(name: "随机播放全部歌曲", tracks: store.tracks, action: .shuffleAll)
        ]
        applyQuery(searchText)
        updateStatus()
    }

    private func applyQuery(_ text: String) {
        searchText = text
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        visiblePlaylists = trimmed.isEmpty
            ? playlists
            : playlists.filter { $0.name.localizedStandardContains(trimmed) }
        tableView.reloadData()
        updateStatus()
    }

    private func updateStatus() {
        if store.tracks.isEmpty {
            setStatus("还没有音乐。先在“歌曲”页导入，或在“更多”里授权访问系统资料库。")
        } else if visiblePlaylists.isEmpty {
            setStatus("没有匹配的播放列表。")
        } else {
            setStatus(nil)
        }
    }
}

extension PlaylistsViewController: UITableViewDataSource, UITableViewDelegate {

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        visiblePlaylists.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: SkeuoTableViewCell.reuseID,
            for: indexPath
        ) as! SkeuoTableViewCell

        let playlist = visiblePlaylists[indexPath.row]
        cell.configure(
            title: playlist.name,
            detail: playlist.isAction ? nil : "\(playlist.tracks.count) 首",
            showsChevron: !playlist.isAction,
            isAction: playlist.isAction
        )
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let playlist = visiblePlaylists[indexPath.row]

        switch playlist.action {
        case .shuffleAll:
            guard !playlist.tracks.isEmpty else { return }
            Task { @MainActor in
                await engine.setQueue(playlist.tracks, startAt: Int.random(in: 0..<playlist.tracks.count))
                engine.setShuffle(true)
                engine.play()
                presentDetail(NowPlayingViewController(engine: engine))
            }

        case .genius:
            // 以当前曲目（没有就取第一首）为种子，从整个曲库挑一批合得来的歌。
            guard let seed = engine.currentTrack ?? playlist.tracks.first else { return }
            let mix = GeniusPlaylist.make(seed: seed, library: store.tracks)
            guard mix.count > 1 else { return }
            Task { @MainActor in
                await engine.setQueue(mix, startAt: 0)
                engine.play()
                presentDetail(TrackListViewController(engine: engine, title: "Genius 播放列表"))
            }

        case nil:
            presentDetail(
                SongListViewController(title: playlist.name, tracks: playlist.tracks, engine: engine)
            )
        }
    }
}
