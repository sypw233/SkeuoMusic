import UIKit

/// 根容器：自绘标签栏 + 内容区。系统标签栏与导航栏一律不用。
@MainActor
final class RootTabBarController: UIViewController {

    private let environment = AppEnvironment.shared
    private let contentView = UIView()
    private let tabBar = SkeuoTabBar(items: [
        SkeuoTabItem(title: "歌曲", icon: nil),
        SkeuoTabItem(title: "专辑", icon: nil),
        SkeuoTabItem(title: "更多", icon: nil)
    ])
    private var tabBarHeightConstraint: NSLayoutConstraint?

    private lazy var libraryViewController = LibraryViewController(
        store: environment.library,
        engine: environment.engine
    )
    private lazy var albumsViewController = PlaceholderViewController(
        title: "专辑",
        message: "专辑聚合在后续里程碑实现。"
    )
    private lazy var moreViewController = PlaceholderViewController(
        title: "更多",
        message: "设置与更多功能在后续里程碑实现。"
    )

    private lazy var children: [UIViewController] = [
        libraryViewController,
        albumsViewController,
        moreViewController
    ]
    private var currentIndex = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = SkeuoTheme.Color.tableBackground

        libraryViewController.onOpenNowPlaying = { [weak self] in
            self?.presentNowPlaying()
        }

        contentView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(contentView)
        view.addSubview(tabBar)

        let heightConstraint = tabBar.heightAnchor.constraint(equalToConstant: SkeuoTheme.Metrics.tabBarHeight)
        heightConstraint.isActive = true
        tabBarHeightConstraint = heightConstraint

        NSLayoutConstraint.activate([
            contentView.topAnchor.constraint(equalTo: view.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: tabBar.topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabBar.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        tabBar.onSelect = { [weak self] index in
            self?.show(index: index)
        }
        show(index: 0)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        tabBarHeightConstraint?.constant = SkeuoTheme.Metrics.tabBarHeight + view.safeAreaInsets.bottom
    }

    private func show(index: Int) {
        guard children.indices.contains(index) else { return }
        if index == currentIndex, !contentView.subviews.isEmpty { return }

        let previous = children.indices.contains(currentIndex) ? children[currentIndex] : nil
        previous?.willMove(toParent: nil)
        previous?.view.removeFromSuperview()
        previous?.removeFromParent()

        let next = children[index]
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

    private func presentNowPlaying() {
        let nowPlaying = NowPlayingViewController(engine: environment.engine)
        nowPlaying.modalPresentationStyle = .fullScreen
        present(nowPlaying, animated: true)
    }
}
