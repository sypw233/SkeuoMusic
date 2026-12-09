import UIKit

/// 歌曲列表页：自绘导航栏 + 表格，右上角导入，点行开始播放。
@MainActor
final class LibraryViewController: UIViewController {

    var onOpenNowPlaying: (() -> Void)?

    private let store: LibraryStore
    private let engine: PlayerEngine
    private let navBar = SkeuoNavigationBar(title: "歌曲", actionTitle: "导入")
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let statusLabel = UILabel()
    private lazy var importer = ImportCoordinator()

    init(store: LibraryStore, engine: PlayerEngine) {
        self.store = store
        self.engine = engine
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = SkeuoTheme.Color.tableBackground

        setupLayout()

        navBar.onAction = { [weak self] in
            guard let self else { return }
            self.importer.present(from: self)
        }
        importer.onFinished = { [weak self] in
            Task { @MainActor in
                await self?.reload()
            }
        }

        Task { await reload() }
    }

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

    private func reload() async {
        await store.reload()
        tableView.reloadData()
        updateStatus()
    }

    private func updateStatus() {
        if store.tracks.isEmpty {
            statusLabel.text = "还没有音乐。点右上角“导入”，或用电脑把音频文件放进应用的 Music 目录。"
            statusLabel.isHidden = false
        } else {
            statusLabel.isHidden = true
        }
    }
}

extension LibraryViewController: UITableViewDataSource, UITableViewDelegate {

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        store.tracks.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: SkeuoTableViewCell.reuseID,
            for: indexPath
        ) as! SkeuoTableViewCell

        let track = store.tracks[indexPath.row]
        let detail = [track.artist, track.album].compactMap { $0 }.joined(separator: " — ")
        cell.configure(title: track.title, detail: detail.isEmpty ? nil : detail)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let tracks = store.tracks
        let startIndex = indexPath.row

        Task { @MainActor in
            await engine.setQueue(tracks, startAt: startIndex)
            engine.play()
            onOpenNowPlaying?()
        }
    }
}
