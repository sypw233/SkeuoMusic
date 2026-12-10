import UIKit

/// 根容器：自绘标签栏 + 内容区。系统标签栏与导航栏一律不用。
/// 五个标签与 iOS 5 音乐 App 一致：播放列表 / 艺人 / 歌曲 / 专辑 / 更多，默认停在“歌曲”。
@MainActor
final class RootTabBarController: SkeuoViewController {

    private let environment = AppEnvironment.shared
    private let contentView = UIView()
    private let miniPlayer = SkeuoMiniPlayerBar()
    private var miniPlayerHeightConstraint: NSLayoutConstraint?
    private var miniPlayerArtworkTask: Task<Void, Never>?
    private var engineEventTask: Task<Void, Never>?
    private let tabBar = SkeuoTabBar(items: [
        SkeuoTabItem(title: "播放列表", icon: .playlist),
        SkeuoTabItem(title: "艺人", icon: .artist),
        SkeuoTabItem(title: "歌曲", icon: .song),
        SkeuoTabItem(title: "专辑", icon: .album),
        SkeuoTabItem(title: "更多", icon: .more)
    ])
    private var tabBarHeightConstraint: NSLayoutConstraint?

    private lazy var playlistsViewController = PlaylistsViewController(
        store: environment.library,
        engine: environment.engine
    )
    private lazy var artistsViewController = ArtistsViewController(
        store: environment.library,
        engine: environment.engine
    )
    private lazy var libraryViewController = LibraryViewController(
        store: environment.library,
        engine: environment.engine
    )
    private lazy var albumsViewController = AlbumsViewController(
        store: environment.library,
        engine: environment.engine
    )
    private lazy var moreViewController = MoreViewController(
        store: environment.library,
        engine: environment.engine
    )

    private lazy var tabViewControllers: [UIViewController] = [
        playlistsViewController,
        artistsViewController,
        libraryViewController,
        albumsViewController,
        moreViewController
    ]
    private var currentIndex = 2

    override func viewDidLoad() {
        super.viewDidLoad()

        libraryViewController.onOpenNowPlaying = { [weak self] in
            self?.presentNowPlaying()
        }

        contentView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(contentView)
        view.addSubview(miniPlayer)
        view.addSubview(tabBar)

        let heightConstraint = tabBar.heightAnchor.constraint(equalToConstant: SkeuoTheme.Metrics.tabBarHeight)
        heightConstraint.isActive = true
        tabBarHeightConstraint = heightConstraint

        let miniHeight = miniPlayer.heightAnchor.constraint(equalToConstant: 0)
        miniHeight.isActive = true
        miniPlayerHeightConstraint = miniHeight

        NSLayoutConstraint.activate([
            contentView.topAnchor.constraint(equalTo: view.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: miniPlayer.topAnchor),
            miniPlayer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            miniPlayer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            miniPlayer.bottomAnchor.constraint(equalTo: tabBar.topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabBar.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        tabBar.onSelect = { [weak self] index in
            self?.show(index: index)
        }

        miniPlayer.onOpen = { [weak self] in self?.presentNowPlaying() }
        miniPlayer.onPlayPause = { [weak self] in
            guard let self else { return }
            let engine = self.environment.engine
            if engine.state == .playing {
                engine.pause()
            } else {
                engine.play()
            }
        }
        miniPlayer.onNext = { [weak self] in
            guard let self else { return }
            let engine = self.environment.engine
            Task { @MainActor in await engine.next() }
        }

        bindEngine()
        show(index: currentIndex)

        if environment.isDemoMode {
            prepareDemoQueue()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        tabBarHeightConstraint?.constant = SkeuoTheme.Metrics.tabBarHeight + view.safeAreaInsets.bottom
    }

    /// 播放状态常驻主页底部：有正在播放的曲目就显示迷你播放条，没有就收起。
    private func bindEngine() {
        let engine = environment.engine
        engineEventTask = Task { @MainActor [weak self] in
            for await event in engine.events {
                guard let self else { return }
                switch event {
                case .trackChanged, .stateChanged:
                    self.refreshMiniPlayer()
                case .progress, .failed:
                    break
                }
            }
        }
        refreshMiniPlayer()
    }

    private func refreshMiniPlayer() {
        let engine = environment.engine
        let track = engine.currentTrack
        miniPlayer.configure(track: track, isPlaying: engine.state == .playing)
        miniPlayerHeightConstraint?.constant = track == nil ? 0 : SkeuoTheme.Metrics.miniPlayerHeight
        miniPlayer.isHidden = (track == nil)
        view.setNeedsLayout()

        miniPlayerArtworkTask?.cancel()
        guard let track else { return }
        miniPlayerArtworkTask = Task { @MainActor [weak self] in
            let image = await ArtworkProvider.shared.artwork(for: track)
            guard !Task.isCancelled else { return }
            self?.miniPlayer.setArtwork(image)
        }
    }

    private func show(index: Int) {
        guard tabViewControllers.indices.contains(index) else { return }
        if index == currentIndex, !contentView.subviews.isEmpty { return }

        let previous = tabViewControllers.indices.contains(currentIndex) ? tabViewControllers[currentIndex] : nil
        previous?.willMove(toParent: nil)
        previous?.view.removeFromSuperview()
        previous?.removeFromParent()

        let next = tabViewControllers[index]
        addChild(next)
        next.view.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(next.view)
        NSLayoutConstraint.activate([
            next.view.topAnchor.constraint(equalTo: contentView.topAnchor),
            next.view.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            next.view.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            next.view.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])
        next.didMove(toParent: self)

        currentIndex = index
        tabBar.select(index: index)
    }

    /// 演示模式：先把队列装好并开始播放，这样“正在播放”页一打开就有内容。
    private func prepareDemoQueue() {
        Task { @MainActor in
            await environment.library.reload()
            let tracks = environment.library.tracks
            guard !tracks.isEmpty else { return }
            await environment.engine.setQueue(tracks, startAt: 0)
            environment.engine.play()
        }
    }

    private func presentNowPlaying() {
        // 正在播放页自己带一个推入栈：曲目列表、歌词都从它上面横向推进来，左缘可以滑回去。
        let nowPlaying = NowPlayingViewController(engine: environment.engine)
        let container = SkeuoNavigationContainer(rootViewController: nowPlaying)
        container.modalPresentationStyle = .fullScreen
        present(container, animated: true)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        PerfProbe.shared.markFirstFrame()
        PerfProbe.shared.attachReport(to: view)
    }
}
