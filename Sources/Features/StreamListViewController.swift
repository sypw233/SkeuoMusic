import UIKit

/// 流媒体页：列出用户添加的音频直链，点一下就播；右上角「添加」录入新的地址。
@MainActor
final class StreamListViewController: SkeuoTablePageViewController {

    private let source: StreamSource
    private let engine: PlayerEngine
    private var tracks: [Track] = []
    private let emptyLabel = UILabel()
    private var emptyActions: UIStackView?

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

        emptyLabel.text = "还没有流媒体\n点右上角「添加」填入音频直链或 M3U 播放列表"
        emptyLabel.font = SkeuoTheme.Font.rowDetail()
        emptyLabel.textColor = SkeuoTheme.Color.textSecondary
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(emptyLabel)
        let stationsButton = SkeuoButton(title: "添加示例电台")
        stationsButton.accessibilityIdentifier = "stream-add-stations"
        stationsButton.addTarget(self, action: #selector(handleAddStations), for: .touchUpInside)

        let pasteButton = SkeuoButton(title: "从剪贴板粘贴")
        pasteButton.accessibilityIdentifier = "stream-paste"
        pasteButton.addTarget(self, action: #selector(handlePaste), for: .touchUpInside)

        let actions = UIStackView(arrangedSubviews: [stationsButton, pasteButton])
        actions.axis = .horizontal
        actions.spacing = 12
        actions.distribution = .equalCentering
        actions.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(actions)
        emptyActions = actions

        NSLayoutConstraint.activate([
            emptyLabel.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor, constant: -30),
            emptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 24),
            emptyLabel.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -24),

            actions.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            actions.topAnchor.constraint(equalTo: emptyLabel.bottomAnchor, constant: 18)
        ])

        reload()
    }

    private func reload() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.tracks = (try? await self.source.fetchTracks()) ?? []
            self.emptyLabel.isHidden = !self.tracks.isEmpty
            self.emptyActions?.isHidden = !self.tracks.isEmpty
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

    @objc private func handleAddStations() {
        let added = source.addBuiltInStations()
        reload()
        presentMessage(title: "已添加示例电台", message: "新增 \(added) 个公开电台，点一下就能播。")
    }

    @objc private func handlePaste() {
        guard let text = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else {
            presentMessage(title: "剪贴板是空的", message: "先复制一条音频直链或 M3U 播放列表地址。")
            return
        }
        add(title: "", url: text)
    }

    private func presentMessage(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default))
        present(alert, animated: true)
    }

    private func add(title: String, url: String) {
        // 播放列表地址：拉下来解析，把里面的条目全部加进来。
        if StreamSource.looksLikePlaylist(url), let playlistURL = URL(string: url.trimmingCharacters(in: .whitespacesAndNewlines)) {
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    let added = try await self.source.importPlaylist(from: playlistURL)
                    self.reload()
                    self.presentMessage(title: "播放列表已导入", message: "新增 \(added) 条。")
                } catch {
                    self.presentMessage(title: "导入失败", message: "拉取播放列表时出错：\(error.localizedDescription)")
                }
            }
            return
        }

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
