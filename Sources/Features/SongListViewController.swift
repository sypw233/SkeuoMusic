import UIKit

/// 二级歌曲列表页（白底表格）：播放列表、艺人、专辑点进去都用它。
/// 顶部是带返回按钮的自绘导航栏；当前播放行文字为蓝色并带小喇叭。
@MainActor
final class SongListViewController: SkeuoViewController {

    private let engine: PlayerEngine
    private let tracks: [Track]

    private let navBar: SkeuoNavigationBar
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let statusLabel = UILabel()
    private var eventTask: Task<Void, Never>?

    init(title: String, tracks: [Track], engine: PlayerEngine) {
        self.navBar = SkeuoNavigationBar(title: title, showsBack: true)
        self.tracks = tracks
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
        bindEngine()
        updateStatus()

        navBar.onBack = { [weak self] in
            self?.goBack()
        }
    }

    // MARK: - 布局

    private func setupLayout() {
        navBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(navBar)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(SkeuoTableViewCell.self, forCellReuseIdentifier: SkeuoTableViewCell.reuseID)
        tableView.rowHeight = SkeuoTheme.Metrics.rowHeight
        tableView.backgroundColor = SkeuoTheme.Color.tableBackground
        tableView.separatorColor = SkeuoTheme.Color.tableSeparator
        tableView.separatorInset = .zero
        view.addSubview(tableView)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = SkeuoTheme.Font.rowDetail()
        statusLabel.textColor = SkeuoTheme.Color.textSecondary
        statusLabel.numberOfLines = 0
        statusLabel.textAlignment = .center
        statusLabel.isHidden = true
        view.addSubview(statusLabel)

        NSLayoutConstraint.activate([
            navBar.topAnchor.constraint(equalTo: view.topAnchor),
            navBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            navBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            navBar.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: SkeuoTheme.Metrics.navBarHeight
            ),

            tableView.topAnchor.constraint(equalTo: navBar.bottomAnchor),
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

    private func updateStatus() {
        statusLabel.text = "这里还没有歌曲。"
        statusLabel.isHidden = !tracks.isEmpty
    }

    private func bindEngine() {
        eventTask?.cancel()
        eventTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for await event in self.engine.events {
                switch event {
                case .trackChanged, .stateChanged:
                    self.tableView.reloadData()
                default:
                    break
                }
            }
        }
    }

    private static func format(_ time: TimeInterval) -> String {
        guard time.isFinite, time > 0 else { return "--:--" }
        let total = Int(time)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

extension SongListViewController: UITableViewDataSource, UITableViewDelegate {

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        tracks.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: SkeuoTableViewCell.reuseID,
            for: indexPath
        ) as! SkeuoTableViewCell

        let track = tracks[indexPath.row]
        cell.configure(
            title: track.title,
            detail: Self.format(track.duration),
            isPlaying: track.id == engine.currentTrack?.id
        )
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let startIndex = indexPath.row

        Task { @MainActor in
            await engine.setQueue(tracks, startAt: startIndex)
            engine.play()
            presentNowPlaying()
        }
    }

    private func presentNowPlaying() {
        // 和根页面一样：正在播放页自带推入栈，曲目列表/歌词从它上面横向推进来。
        let controller = NowPlayingViewController(engine: engine)
        let container = SkeuoNavigationContainer(rootViewController: controller)
        container.modalPresentationStyle = .fullScreen
        present(container, animated: true)
    }
}
