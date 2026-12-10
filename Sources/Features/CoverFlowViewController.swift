import UIKit

/// Cover Flow：专辑封面翻转流（iOS 5 音乐 App 的标志性视图）。
///
/// 做法是老 iPod 那套：一条横向滚动视图，每个封面按它离屏幕中线的距离做透视旋转，
/// 越远转得越多、越小、越靠后；正中间那张正对屏幕，下面带一块渐隐的倒影。
/// 松手时吸附到最近的一张；点旁边的封面先转过来，再点一次中间的封面就播放这张专辑。
@MainActor
final class CoverFlowViewController: SkeuoViewController, UIScrollViewDelegate {

    private struct Album {
        let name: String
        let artist: String
        let tracks: [Track]
    }

    private let albums: [Album]
    private let engine: PlayerEngine

    private let navBar = SkeuoNavigationBar(title: "Cover Flow", showsBack: true)
    private let scrollView = UIScrollView()
    private let nameLabel = UILabel()
    private let artistLabel = UILabel()

    /// 每张封面一个容器视图，容器里是封面本体 + 倒影。
    private var itemViews: [UIView] = []
    private var artworkTasks: [Task<Void, Never>] = []
    private var coverSize: CGFloat = 200
    private var spacing: CGFloat = 120
    private var centeredIndex = 0
    /// 上一次排版时的滚动区尺寸：尺寸没变就不再重排，避免在 viewDidLayoutSubviews 里反复触发新一轮布局。
    private var laidOutSize: CGSize = .zero

    init(albums: [(name: String, artist: String, tracks: [Track])], engine: PlayerEngine) {
        self.albums = albums.map { Album(name: $0.name, artist: $0.artist, tracks: $0.tracks) }
        self.engine = engine
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        for task in artworkTasks { task.cancel() }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        view.accessibilityIdentifier = "cover-flow-page"

        navBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(navBar)
        navBar.onBack = { [weak self] in self?.goBack() }

        nameLabel.font = SkeuoTheme.Font.rowTitle()
        nameLabel.textColor = SkeuoTheme.Color.textOnDark
        nameLabel.textAlignment = .center
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(nameLabel)

        artistLabel.font = SkeuoTheme.Font.rowDetail()
        artistLabel.textColor = SkeuoTheme.Color.textOnDarkSecondary
        artistLabel.textAlignment = .center
        artistLabel.lineBreakMode = .byTruncatingTail
        artistLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(artistLabel)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.decelerationRate = .fast
        scrollView.delegate = self
        scrollView.backgroundColor = .black
        scrollView.clipsToBounds = false
        view.addSubview(scrollView)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.cancelsTouchesInView = false
        scrollView.addGestureRecognizer(tap)

        NSLayoutConstraint.activate([
            navBar.topAnchor.constraint(equalTo: view.topAnchor),
            navBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            navBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            navBar.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: SkeuoTheme.Metrics.navBarHeight
            ),

            nameLabel.topAnchor.constraint(equalTo: navBar.bottomAnchor, constant: 10),
            nameLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            nameLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            artistLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 2),
            artistLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            artistLabel.trailingAnchor.constraint(equalTo: nameLabel.trailingAnchor),

            scrollView.topAnchor.constraint(equalTo: artistLabel.bottomAnchor, constant: 6),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])

        buildItems()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard scrollView.bounds.size != laidOutSize else { return }
        laidOutSize = scrollView.bounds.size
        layoutCovers()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        laidOutSize = .zero
        view.setNeedsLayout()
        view.layoutIfNeeded()
        updateTitles()
    }

    // MARK: - 搭建

    private func buildItems() {
        for (index, album) in albums.enumerated() {
            let container = UIView()
            container.isAccessibilityElement = true
            container.accessibilityTraits = .button
            container.accessibilityIdentifier = "cover-\(index)"
            container.accessibilityLabel = "\(album.name)，\(album.artist)"

            let cover = UIImageView()
            cover.contentMode = .scaleAspectFill
            cover.clipsToBounds = true
            cover.layer.borderWidth = 1
            cover.layer.borderColor = UIColor(white: 0.25, alpha: 1).cgColor
            cover.tag = 1
            container.addSubview(cover)

            // 倒影：外层容器只露出封面下方一小截并带从白到透明的渐变蒙版，
            // 内层放整幅上下翻转后的图并顶对齐——露出来的正好是原图最底下那一截。
            let reflection = UIView()
            reflection.clipsToBounds = true
            reflection.tag = 2
            reflection.alpha = 0.42
            let fade = CAGradientLayer()
            fade.colors = [UIColor.white.cgColor, UIColor.clear.cgColor]
            fade.startPoint = CGPoint(x: 0.5, y: 0)
            fade.endPoint = CGPoint(x: 0.5, y: 1)
            reflection.layer.mask = fade
            container.addSubview(reflection)

            let mirrored = UIImageView()
            mirrored.contentMode = .scaleAspectFill
            mirrored.clipsToBounds = true
            mirrored.tag = 3
            reflection.addSubview(mirrored)

            scrollView.addSubview(container)
            itemViews.append(container)

            guard let first = album.tracks.first else { continue }
            let task = Task { @MainActor [weak container] in
                let image = await ArtworkProvider.shared.artwork(for: first)
                guard !Task.isCancelled, let container, let image else { return }
                (container.viewWithTag(1) as? UIImageView)?.image = image
                (container.viewWithTag(3) as? UIImageView)?.image = image.flippedVertically()
            }
            artworkTasks.append(task)
        }
    }

    /// 尺寸随屏幕走：封面边长取可用高度的七成多、屏宽的八成，间距比边长窄，封面之间才会互相压住。
    private func layoutCovers() {
        let height = scrollView.bounds.height
        let width = scrollView.bounds.width
        guard height > 1, width > 1, !itemViews.isEmpty else { return }

        let side = max(120, min(height * 0.74, width * 0.80))
        // 封面放大后间距跟着收窄一点，两侧的封面才不会被挤出屏幕外。
        let gap = side * 0.52
        let reflectionHeight = side * 0.42
        let total = side + 2 + reflectionHeight
        // 倒影是渐隐的，视觉上只算一半高：按这个「看得见的高度」居中，上下留白才对称，
        // 否则下面会空出一大块（几何居中会把渐隐掉的那半截也算进重心）。
        let visible = side + 2 + reflectionHeight * 0.5
        let top = max(0, min((height - visible) / 2, height - total))
        let previousSpacing = spacing
        let previousSize = coverSize
        coverSize = side
        spacing = gap

        let top = max(0, (height - total) / 2)
        for (index, container) in itemViews.enumerated() {
            container.bounds = CGRect(x: 0, y: 0, width: side, height: total)
            container.center = CGPoint(x: CGFloat(index) * gap + side / 2, y: top + total / 2)

            let cover = container.viewWithTag(1)
            cover?.frame = CGRect(x: 0, y: 0, width: side, height: side)

            let reflection = container.viewWithTag(2)
            reflection?.frame = CGRect(x: 0, y: side + 2, width: side, height: reflectionHeight)
            (reflection?.layer.mask as? CAGradientLayer)?.frame = CGRect(
                x: 0, y: 0, width: side, height: reflectionHeight
            )
            // 内层图保持整幅尺寸并顶对齐，容器负责裁掉下面多余的部分。
            reflection?.viewWithTag(3)?.frame = CGRect(x: 0, y: 0, width: side, height: side)
        }

        scrollView.contentSize = CGSize(
            width: CGFloat(itemViews.count - 1) * gap + side,
            height: height
        )
        // 左右留白，让第一张和最后一张也能转到正中间。
        let inset = max(0, (width - side) / 2)
        scrollView.contentInset = UIEdgeInsets(top: 0, left: inset, bottom: 0, right: inset)

        if previousSpacing != gap || previousSize != side {
            scrollView.contentOffset = CGPoint(x: offsetFor(index: centeredIndex), y: 0)
        }
        applyTransforms()
    }

    private func offsetFor(index: Int) -> CGFloat {
        CGFloat(index) * spacing - scrollView.contentInset.left
    }

    /// 核心：每张封面按离中线的距离做透视旋转、缩放和前后层级。
    private func applyTransforms() {
        let midX = scrollView.contentOffset.x + scrollView.bounds.width / 2
        for container in itemViews {
            let distance = (container.center.x - midX) / spacing
            let clamped = max(-1.6, min(1.6, distance))
            let angle = -clamped * 0.95
            let scale = 1 - min(abs(clamped), 1) * 0.12

            var transform = CATransform3DIdentity
            transform.m34 = -1 / 520
            transform = CATransform3DRotate(transform, angle, 0, 1, 0)
            transform = CATransform3DTranslate(transform, clamped * spacing * 0.32, 0, 0)
            transform = CATransform3DScale(transform, scale, scale, 1)

            container.layer.transform = transform
            container.layer.zPosition = -abs(clamped) * 100
        }

        let index = nearestIndex()
        if index != centeredIndex {
            centeredIndex = index
            updateTitles()
        }
    }

    private func nearestIndex() -> Int {
        guard !itemViews.isEmpty, spacing > 0 else { return 0 }
        let midX = scrollView.contentOffset.x + scrollView.bounds.width / 2
        let raw = (midX - coverSize / 2) / spacing
        return max(0, min(itemViews.count - 1, Int(raw.rounded())))
    }

    private func updateTitles() {
        guard albums.indices.contains(centeredIndex) else { return }
        nameLabel.text = albums[centeredIndex].name
        artistLabel.text = albums[centeredIndex].artist
    }

    // MARK: - 滚动

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        applyTransforms()
    }

    /// 松手后吸附到最近的一张封面，手感才像 iPod 的转盘。
    func scrollViewWillEndDragging(
        _ scrollView: UIScrollView,
        withVelocity velocity: CGPoint,
        targetContentOffset: UnsafeMutablePointer<CGPoint>
    ) {
        let projected = targetContentOffset.pointee.x + scrollView.bounds.width / 2
        let raw = (projected - coverSize / 2) / max(spacing, 1)
        let index = max(0, min(itemViews.count - 1, Int(raw.rounded())))
        targetContentOffset.pointee = CGPoint(x: offsetFor(index: index), y: 0)
    }

    // MARK: - 点击

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        let point = recognizer.location(in: scrollView)
        // 从前到后找最靠前（zPosition 最高）的封面。
        let candidate = itemViews
            .filter { $0.frame.insetBy(dx: -8, dy: -8).contains(point) }
            .max(by: { $0.layer.zPosition < $1.layer.zPosition })
        guard let container = candidate, let index = itemViews.firstIndex(of: container) else { return }

        if index == centeredIndex {
            play(index: index)
        } else {
            scrollView.setContentOffset(CGPoint(x: offsetFor(index: index), y: 0), animated: true)
        }
    }

    private func play(index: Int) {
        let album = albums[index]
        guard !album.tracks.isEmpty else { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            await engine.setQueue(album.tracks, startAt: 0)
            engine.play()
            let controller = NowPlayingViewController(engine: engine)
            pushOrPresent(controller)
        }
    }
}

private extension UIImage {
    /// 上下翻转一份副本，用来做封面下方的倒影。
    func flippedVertically() -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            context.cgContext.translateBy(x: 0, y: size.height)
            context.cgContext.scaleBy(x: 1, y: -1)
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
