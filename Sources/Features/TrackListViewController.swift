import UIKit

/// 曲目列表页（按定稿设计稿）：从正在播放页右上角进入。
/// 深色导航栏右侧是小封面；下面是五颗星的评分栏；再下面是深色表格：
/// 序号 / 播放标记 / 歌名 / 时长 四列，当前播放行背景略亮。
@MainActor
final class TrackListViewController: SkeuoViewController {

    private let engine: PlayerEngine

    private let navBar = SkeuoNavigationBar(
        title: "",
        showsBack: true,
        barHeight: SkeuoTheme.Metrics.playerNavBarHeight
    )
    private let ratingBar = UIView()
    private var starButtons: [SkeuoButton] = []
    private let tableView = UITableView(frame: .zero, style: .plain)

    private var eventTask: Task<Void, Never>?
    private var artworkTask: Task<Void, Never>?

    private let customTitle: String?

    init(engine: PlayerEngine, title: String? = nil) {
        self.engine = engine
        self.customTitle = title
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        eventTask?.cancel()
        artworkTask?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = SkeuoTheme.Color.nowPlayingBase
        view.accessibilityIdentifier = "track-list-page"
        tableView.accessibilityIdentifier = "track-list-table"

        setupLayout()
        bindEngine()
        refresh()

        navBar.onBack = { [weak self] in
            self?.goBack()
        }
    }

    // MARK: - 布局

    private func setupLayout() {
        navBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(navBar)

        ratingBar.backgroundColor = SkeuoTheme.Color.darkRatingBar
        ratingBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(ratingBar)

        let starStack = UIStackView()
        starStack.axis = .horizontal
        starStack.distribution = .equalCentering
        starStack.translatesAutoresizingMaskIntoConstraints = false
        ratingBar.addSubview(starStack)

        for index in 0..<5 {
            let button = SkeuoButton(icon: .star, style: .plain, iconSize: 30)
            button.tag = index
            button.addTarget(self, action: #selector(handleStarTap(_:)), for: .touchUpInside)
            starStack.addArrangedSubview(button)
            starButtons.append(button)
        }

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(DarkTrackCell.self, forCellReuseIdentifier: DarkTrackCell.reuseID)
        tableView.rowHeight = SkeuoTheme.Metrics.darkRowHeight
        tableView.backgroundColor = SkeuoTheme.Color.nowPlayingBase
        tableView.separatorStyle = .none
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            navBar.topAnchor.constraint(equalTo: view.topAnchor),
            navBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            navBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            navBar.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: SkeuoTheme.Metrics.playerNavBarHeight
            ),

            ratingBar.topAnchor.constraint(equalTo: navBar.bottomAnchor),
            ratingBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            ratingBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            ratingBar.heightAnchor.constraint(equalToConstant: SkeuoTheme.Metrics.ratingBarHeight),

            starStack.centerXAnchor.constraint(equalTo: ratingBar.centerXAnchor),
            starStack.centerYAnchor.constraint(equalTo: ratingBar.centerYAnchor),
            starStack.widthAnchor.constraint(equalToConstant: 5 * 48),

            tableView.topAnchor.constraint(equalTo: ratingBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func bindEngine() {
        eventTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for await event in self.engine.events {
                if case .trackChanged = event {
                    self.refresh()
                }
            }
        }
    }

    // MARK: - 刷新

    private func refresh() {
        let track = engine.currentTrack
        if let customTitle {
            navBar.setTitle(customTitle)
        } else {
            navBar.setTitleStack(artist: track?.artist, title: track?.title, album: track?.album)
        }
        refreshStars()
        loadArtwork(for: track)
        tableView.reloadData()
    }

    /// 打开曲目列表时把当前播放的那一行滚到屏幕中间（老 iPod 的习惯：一眼看到自己在哪）。
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard let index = engine.currentIndex, index < engine.queueTracks.count else { return }
        tableView.scrollToRow(
            at: IndexPath(row: index, section: 0),
            at: .middle,
            animated: false
        )
    }

    private func refreshStars() {
        let rating = engine.currentTrack.map { RatingStore.shared.rating(for: $0.id) } ?? 0
        // 官方手册里五颗星默认就是实心银白星，不是空心线框；
        // 评分只体现在「已评的亮、未评的暗」上。
        for (index, button) in starButtons.enumerated() {
            button.setIcon(.starFilled)
            button.isDimmed = index >= rating
        }
    }

    private func loadArtwork(for track: Track?) {
        artworkTask?.cancel()
        guard let track else {
            navBar.setArtwork(nil)
            return
        }
        artworkTask = Task { @MainActor [weak self] in
            let image = await ArtworkProvider.shared.artwork(for: track)
            guard !Task.isCancelled else { return }
            self?.navBar.setArtwork(image)
        }
    }

    @objc private func handleStarTap(_ sender: SkeuoButton) {
        guard let track = engine.currentTrack else { return }
        let tapped = sender.tag + 1
        let current = RatingStore.shared.rating(for: track.id)
        RatingStore.shared.setRating(current == tapped ? 0 : tapped, for: track.id)
        refreshStars()
    }

    private static func format(_ time: TimeInterval) -> String {
        guard time.isFinite, time > 0 else { return "--:--" }
        let total = Int(time)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

extension TrackListViewController: UITableViewDataSource, UITableViewDelegate {

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        engine.queueTracks.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: DarkTrackCell.reuseID,
            for: indexPath
        ) as! DarkTrackCell

        let track = engine.queueTracks[indexPath.row]
        cell.configure(
            number: indexPath.row + 1,
            title: track.title,
            duration: Self.format(track.duration),
            isPlaying: track.id == engine.currentTrack?.id
        )
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let tracks = engine.queueTracks
        let startIndex = indexPath.row

        Task { @MainActor in
            await engine.setQueue(tracks, startAt: startIndex)
            engine.play()
        }
    }
}

/// 深色曲目行：序号列、播放标记列、歌名列、时长列，列间有细的深色分隔线。
private final class DarkTrackCell: UITableViewCell {

    static let reuseID = "DarkTrackCell"

    private let rowBackground = SkeuoGradientView(colors: [])
    private let numberLabel = UILabel()
    private let indicatorView = UIImageView()
    private let titleLabel = UILabel()
    private let durationLabel = UILabel()
    private let numberDivider = UIView()
    private let durationDivider = UIView()
    private let bottomDivider = UIView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)

        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none

        rowBackground.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(rowBackground)

        for divider in [numberDivider, durationDivider, bottomDivider] {
            divider.backgroundColor = SkeuoTheme.Color.darkSeparator
            divider.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(divider)
        }

        for label in [numberLabel, titleLabel, durationLabel] {
            label.font = SkeuoTheme.Font.darkRowBold()
            label.textColor = SkeuoTheme.Color.textOnDark
            label.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(label)
        }
        numberLabel.textAlignment = .right
        durationLabel.textAlignment = .right

        indicatorView.image = SkeuoIcon.image(.play, size: 16)
        indicatorView.tintColor = SkeuoTheme.Color.playingBlue
        indicatorView.contentMode = .scaleAspectFit
        indicatorView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(indicatorView)

        NSLayoutConstraint.activate([
            rowBackground.topAnchor.constraint(equalTo: contentView.topAnchor),
            rowBackground.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            rowBackground.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            rowBackground.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            numberLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            numberLabel.widthAnchor.constraint(equalToConstant: 30),
            numberLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            numberDivider.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 68),
            numberDivider.topAnchor.constraint(equalTo: contentView.topAnchor),
            numberDivider.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            numberDivider.widthAnchor.constraint(equalToConstant: 1),

            // 官方截图里播放行是「序号 + 蓝色三角」，两者并存。
            indicatorView.leadingAnchor.constraint(equalTo: numberLabel.trailingAnchor, constant: 6),
            indicatorView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            indicatorView.widthAnchor.constraint(equalToConstant: 14),
            indicatorView.heightAnchor.constraint(equalToConstant: 14),

            titleLabel.leadingAnchor.constraint(equalTo: numberDivider.trailingAnchor, constant: 20),
            titleLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: durationDivider.leadingAnchor, constant: -10),

            durationDivider.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -76),
            durationDivider.topAnchor.constraint(equalTo: contentView.topAnchor),
            durationDivider.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            durationDivider.widthAnchor.constraint(equalToConstant: 1),

            durationLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            durationLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            bottomDivider.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            bottomDivider.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            bottomDivider.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            bottomDivider.heightAnchor.constraint(equalToConstant: 1)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(number: Int, title: String, duration: String, isPlaying: Bool) {
        numberLabel.text = "\(number)."
        titleLabel.text = title
        durationLabel.text = duration
        indicatorView.isHidden = !isPlaying
        rowBackground.setColors(
            isPlaying
                ? [SkeuoTheme.Color.darkRowPlayingTop, SkeuoTheme.Color.darkRowPlayingBottom]
                : [SkeuoTheme.Color.darkRowTop, SkeuoTheme.Color.darkRowBottom]
        )
        accessibilityLabel = "\(number)，\(title)，\(duration)"
    }
}
