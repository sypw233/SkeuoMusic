import UIKit

/// 流媒体页：列出用户添加的音频直链，点一下就播；右上角「添加」录入新的地址。
@MainActor
final class StreamListViewController: SkeuoTablePageViewController {

    private let source: StreamSource
    private let engine: PlayerEngine
    private var tracks: [Track] = []
    private let emptyLabel = UILabel()

    init(source: StreamSource, engine: PlayerEngine) {
        self.source = source
        self.engine = engine
        super.init(title: "流媒体", actionTitle: "添加", showsSearch: false)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        navBar.setBackVisible(true)
        navBar.onBack = { [weak self] in self?.dismiss(animated: true) }
        navBar.onAction = { [weak self] in self?.presentAdd() }

        registerStandardCell()
        tableView.dataSource = self
        tableView.delegate = self

        emptyLabel.text = "还没有流媒体\n点右上角「添加」填入音频直链"
        emptyLabel.font = SkeuoTheme.Font.rowDetail()
        emptyLabel.textColor = SkeuoTheme.Color.textSecondary
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(emptyLabel)
        NSLayoutConstraint.activate([
            emptyLabel.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 24),
            emptyLabel.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -24)
        ])

        reload()
    }

    private func reload() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.tracks = (try? await self.source.fetchTracks()) ?? []
            self.emptyLabel.isHidden = !self.tracks.isEmpty
            self.tableView.reloadData()
        }
    }

    private func presentAdd() {
        let alert = UIAlertController(
            title: "添加流媒体",
            message: "填入音频直链（http 或 https）",
            preferredStyle: .alert
        )
        alert.addTextField { field in
            field.placeholder = "名称（可留空）"
        }
        alert.addTextField { field in
            field.placeholder = "https://example.com/audio.mp3"
            field.keyboardType = .URL
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "添加", style: .default) { [weak self, weak alert] _ in
            let title = alert?.textFields?[0].text ?? ""
            let url = alert?.textFields?[1].text ?? ""
            self?.add(title: title, url: url)
        })
        present(alert, animated: true)
    }

    private func add(title: String, url: String) {
        guard source.add(title: title, url: url) else {
            let alert = UIAlertController(
                title: "地址无效",
                message: "请填写以 http 或 https 开头的音频地址。",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "好", style: .default))
            present(alert, animated: true)
            return
        }
        reload()
    }
}

extension StreamListViewController: UITableViewDataSource, UITableViewDelegate {

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        tracks.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: SkeuoTableViewCell.reuseID,
            for: indexPath
        ) as! SkeuoTableViewCell
        let track = tracks[indexPath.row]
        cell.configure(title: track.title, detail: "流媒体")
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let queue = tracks
        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.engine.setQueue(queue, startAt: indexPath.row)
            self.engine.play()
            self.presentDetail(NowPlayingViewController(engine: self.engine))
        }
    }

    func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        true
    }

    func tableView(
        _ tableView: UITableView,
        commit editingStyle: UITableViewCell.EditingStyle,
        forRowAt indexPath: IndexPath
    ) {
        guard editingStyle == .delete else { return }
        source.remove(id: tracks[indexPath.row].id.rawValue)
        reload()
    }
}
