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
    /// iPad 布局：左边一列深色资料库列表，右边是内容，和 iOS 5 的 iPad 音乐 App 一致。
    private let sidebar = UITableView(frame: .zero, style: .plain)
    private let sidebarItems = [
        SkeuoTabItem(title: "播放列表", icon: .playlist),
        SkeuoTabItem(title: "艺人", icon: .artist),
        SkeuoTabItem(title: "歌曲", icon: .song),
        SkeuoTabItem(title: "专辑", icon: .album),
        SkeuoTabItem(title: "更多", icon: .more)
    ]
    private let sidebarWidth: CGFloat = 264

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

        let isPad = traitCollection.userInterfaceIdiom == .pad
        if isPad {
            // iPad：标签栏换成左侧资料库栏，底部只留迷你播放条。
            tabBar.isHidden = true
            tabBarHeightConstraint?.constant = 0
            sidebar.translatesAutoresizingMaskIntoConstraints = false
            sidebar.backgroundColor = SkeuoTheme.Color.nowPlayingBase
            sidebar.separatorColor = UIColor(white: 0.22, alpha: 1)
            sidebar.rowHeight = 50
            sidebar.dataSource = self
            sidebar.delegate = self
            sidebar.register(SkeuoSidebarCell.self, forCellReuseIdentifier: SkeuoSidebarCell.reuseID)
            sidebar.accessibilityIdentifier = "sidebar"
            view.addSubview(sidebar)
        }

        var constraints: [NSLayoutConstraint] = [
            contentView.topAnchor.constraint(equalTo: view.topAnchor),
            contentView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: miniPlayer.topAnchor),
            miniPlayer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            miniPlayer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            miniPlayer.bottomAnchor.constraint(equalTo: tabBar.topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabBar.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ]
        if isPad {
            constraints += [
                sidebar.topAnchor.constraint(equalTo: view.topAnchor),
                sidebar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                sidebar.widthAnchor.constraint(equalToConstant: sidebarWidth),
                sidebar.bottomAnchor.constraint(equalTo: miniPlayer.topAnchor),
                contentView.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor)
            ]
        } else {
            constraints.append(contentView.leadingAnchor.constraint(equalTo: view.leadingAnchor))
        }
        NSLayoutConstraint.activate(constraints)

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

        // 封面每次换歌都要重取，不能因为高度没变就跳过。
        miniPlayerArtworkTask?.cancel()
        if let track {
            miniPlayerArtworkTask = Task { @MainActor [weak self] in
                let image = await ArtworkProvider.shared.artwork(for: track)
                guard !Task.isCancelled else { return }
                self?.miniPlayer.setArtwork(image)
            }
        } else {
            miniPlayer.setArtwork(nil)
        }

        // 出现/消失带动画；高度没变就什么都不做。
        let target = track == nil ? 0 : SkeuoTheme.Metrics.miniPlayerHeight
        guard miniPlayerHeightConstraint?.constant != target else { return }
        miniPlayerHeightConstraint?.constant = target
        if track != nil { miniPlayer.isHidden = false }
        view.setNeedsLayout()
        UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
            self.view.layoutIfNeeded()
        } completion: { _ in
            self.miniPlayer.isHidden = (track == nil)
        }
    }

    private func show(index: Int) {
        guard tabViewControllers.indices.contains(index) else { return }

        // 再点一次当前标签：滚回顶部（iOS 5 的习惯），而不是什么都不做。
        if index == currentIndex, !contentView.subviews.isEmpty {
            scrollToTop(in: tabViewControllers[index].view)
            return
        }

        // 五个页面只创建一次并常驻：切走时保留滚动位置、搜索词和展开状态，
        // 切回来还是原样——之前每次切换都销毁重建，滚动位置和搜索都会丢。
        for (position, controller) in tabViewControllers.enumerated() {
            if controller.parent == nil {
                addChild(controller)
                controller.view.translatesAutoresizingMaskIntoConstraints = false
                contentView.addSubview(controller.view)
                NSLayoutConstraint.activate([
                    controller.view.topAnchor.constraint(equalTo: contentView.topAnchor),
                    controller.view.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
                    controller.view.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
                    controller.view.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
                ])
                controller.didMove(toParent: self)
                controller.view.isHidden = (position != index)
                // 第一次进来：只有可见的那一页随父控制器走出现回调，隐藏页不触发。
                continue
            }

            // 之后切换：只改 isHidden 不会触发 viewWillAppear/viewDidDisappear，
            // 而这几页都靠 viewWillAppear 重新取数据，所以这里显式补上出现/消失回调。
            let shouldShow = (position == index)
            guard controller.view.isHidden == shouldShow else { continue }
            controller.beginAppearanceTransition(shouldShow, animated: false)
            controller.view.isHidden = !shouldShow
            controller.endAppearanceTransition()
        }

        currentIndex = index
        tabBar.select(index: index)
        if sidebar.superview != nil {
            sidebar.reloadData()
            sidebar.selectRow(at: IndexPath(row: index, section: 0), animated: false, scrollPosition: .none)
        }
    }

    /// 找到页面里第一个可滚动的视图并滚回顶部。
    private func scrollToTop(in view: UIView) {
        for subview in view.subviews {
            if let scrollView = subview as? UIScrollView {
                scrollView.setContentOffset(
                    CGPoint(x: scrollView.contentOffset.x, y: -scrollView.adjustedContentInset.top),
                    animated: true
                )
                return
            }
            scrollToTop(in: subview)
        }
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

// MARK: - iPad 侧栏

extension RootTabBarController: UITableViewDataSource, UITableViewDelegate {

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sidebarItems.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: SkeuoSidebarCell.reuseID,
            for: indexPath
        ) as? SkeuoSidebarCell ?? SkeuoSidebarCell(style: .default, reuseIdentifier: SkeuoSidebarCell.reuseID)
        let item = sidebarItems[indexPath.row]
        cell.configure(item: item, isSelectedRow: indexPath.row == currentIndex)
        cell.accessibilityIdentifier = "sidebar-\(item.title)"
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        show(index: indexPath.row)
    }
}

/// iPad 侧栏的单元格：深色底、白字、图标在左；选中行是 iOS 5 的深蓝渐变。
final class SkeuoSidebarCell: UITableViewCell {

    static let reuseID = "SkeuoSidebarCell"

    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let selectionBackground = SkeuoGradientView(
        colors: [SkeuoTheme.Color.navBarTop, SkeuoTheme.Color.navBarBottom]
    )

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = SkeuoTheme.Color.nowPlayingBase

        selectedBackgroundView = selectionBackground

        iconView.tintColor = SkeuoTheme.Color.textOnDark
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(iconView)

        titleLabel.font = SkeuoTheme.Font.rowTitle()
        titleLabel.textColor = SkeuoTheme.Color.textOnDark
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(titleLabel)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 18),
            iconView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 26),
            iconView.heightAnchor.constraint(equalToConstant: 26),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 14),
            titleLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(item: SkeuoTabItem, isSelectedRow: Bool) {
        iconView.image = SkeuoIcon.image(item.icon, size: 22)
        titleLabel.text = item.title
        titleLabel.textColor = isSelectedRow ? .white : SkeuoTheme.Color.textOnDark
        accessibilityLabel = item.title
        accessibilityTraits = .button
    }
}
