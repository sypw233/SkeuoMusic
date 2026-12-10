import UIKit

/// 歌词页：iOS 5 音乐里在正在播放页轻扫专辑封面进入的歌词视图。
/// 黑底、居中白字、当前行高亮并自动滚动到屏幕中间。
@MainActor
final class LyricsViewController: SkeuoViewController {

    private let engine: PlayerEngine

    private let navBar = SkeuoNavigationBar(
        title: "",
        showsBack: true,
        barHeight: SkeuoTheme.Metrics.playerNavBarHeight
    )
    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private let emptyLabel = UILabel()

    private var labels: [UILabel] = []
    private var lines: [LyricsLine] = []
    private var currentIndex: Int?
    private var lastElapsed: TimeInterval = 0
    private var stackTop: NSLayoutConstraint?
    private var eventTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?

    init(engine: PlayerEngine) {
        self.engine = engine
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        eventTask?.cancel()
        loadTask?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        view.accessibilityIdentifier = "lyrics-page"

        navBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(navBar)
        navBar.onBack = { [weak self] in self?.dismiss(animated: true) }

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsVerticalScrollIndicator = false
        view.addSubview(scrollView)

        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        emptyLabel.text = "暂无歌词"
        emptyLabel.font = SkeuoTheme.Font.rowTitle()
        emptyLabel.textColor = SkeuoTheme.Color.textOnDarkSecondary
        emptyLabel.textAlignment = .center
        emptyLabel.isHidden = true
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyLabel)

        let top = stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 24)
        stackTop = top

        NSLayoutConstraint.activate([
            navBar.topAnchor.constraint(equalTo: view.topAnchor),
            navBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            navBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            navBar.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: SkeuoTheme.Metrics.playerNavBarHeight
            ),

            scrollView.topAnchor.constraint(equalTo: navBar.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            top,
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20),

            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])

        // 轻扫返回：与进入时相反的方向。
        let swipe = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipeBack))
        swipe.direction = .right
        view.addGestureRecognizer(swipe)

        refreshTitle()
        loadLyrics()
        bindEngine()
    }

    private func refreshTitle() {
        let track = engine.currentTrack
        navBar.setTitleStack(artist: track?.artist, title: track?.title, album: track?.album)
    }

    private func loadLyrics() {
        guard let track = engine.currentTrack else {
            emptyLabel.isHidden = false
            return
        }
        loadTask = Task { @MainActor [weak self] in
            let loaded = await LyricsStore.shared.lyrics(for: track)
            guard let self, !Task.isCancelled else { return }
            self.apply(loaded)
        }
    }

    private func apply(_ loaded: [LyricsLine]) {
        lines = loaded
        labels.forEach { $0.removeFromSuperview() }
        labels.removeAll()
        currentIndex = nil

        guard !loaded.isEmpty else {
            emptyLabel.isHidden = false
            return
        }
        emptyLabel.isHidden = true

        for line in loaded {
            let label = UILabel()
            label.text = line.text
            label.font = SkeuoTheme.Font.lyricsLine()
            label.textColor = SkeuoTheme.Color.lyricsDim
            label.textAlignment = .center
            label.numberOfLines = 0
            stack.addArrangedSubview(label)
            labels.append(label)
        }

        centerIfNeeded()
        highlight(at: lastElapsed)
    }

    /// 歌词不足一屏时整体垂直居中，避免全部堆在屏幕顶部。
    private func centerIfNeeded() {
        view.layoutIfNeeded()
        let visible = scrollView.bounds.height
        let content = stack.bounds.height + 48
        stackTop?.constant = max(24, (visible - content) / 2)
        view.layoutIfNeeded()
    }

    private func bindEngine() {
        eventTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for await event in self.engine.events {
                switch event {
                case .progress(let elapsed, _):
                    self.lastElapsed = elapsed
                    self.highlight(at: elapsed)
                case .trackChanged:
                    self.refreshTitle()
                    self.loadLyrics()
                case .stateChanged, .failed:
                    break
                }
            }
        }
    }

    private func highlight(at elapsed: TimeInterval) {
        guard !lines.isEmpty, lines.contains(where: { $0.time != nil }) else { return }

        var index = 0
        for (position, line) in lines.enumerated() {
            guard let time = line.time else { continue }
            if time <= elapsed { index = position } else { break }
        }
        guard index != currentIndex else { return }
        currentIndex = index

        for (position, label) in labels.enumerated() {
            let isCurrent = position == index
            label.font = isCurrent ? SkeuoTheme.Font.lyricsCurrent() : SkeuoTheme.Font.lyricsLine()
            label.textColor = isCurrent ? SkeuoTheme.Color.textOnDark : SkeuoTheme.Color.lyricsDim
        }

        view.layoutIfNeeded()
        let target = labels[index].frame.midY
        let visible = scrollView.bounds.height
        let offset = max(0, min(target - visible / 2, scrollView.contentSize.height - visible))
        scrollView.setContentOffset(CGPoint(x: 0, y: offset), animated: true)
    }

    @objc private func handleSwipeBack() {
        dismiss(animated: true)
    }
}
