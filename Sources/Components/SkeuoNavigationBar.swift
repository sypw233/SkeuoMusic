import UIKit

/// 自绘导航栏：黑色亮面渐变、顶部高光线、底部阴影线。
/// 内容区固定 44 点高并贴住安全区顶部；背景向上延伸覆盖状态栏与灵动岛区域。
final class SkeuoNavigationBar: UIView {

    var onBack: (() -> Void)?
    var onAction: (() -> Void)?
    var onSecondaryAction: (() -> Void)?

    /// 状态栏与灵动岛区域：纯黑。
    private let background = SkeuoGradientView(colors: [.black, .black])
    /// 44 点内容区：iOS 5 的亮面渐变。
    private let barGradient = SkeuoGradientView(
        colors: SkeuoTheme.Color.navBarGradient,
        locations: SkeuoTheme.Color.navBarGradientLocations
    )
    private let statusBar = SkeuoStatusBar()
    private let topHighlight = UIView()
    private let bottomShadow = UIView()
    private let barArea = UIView()

    private let titleLabel = UILabel()
    private let artistLabel = UILabel()
    private let stackTitleLabel = UILabel()
    private let albumLabel = UILabel()
    private let titleStack = UIStackView()
    private let barHeight: CGFloat

    private let backButton = SkeuoButton(icon: .back)
    private let actionButton = SkeuoButton(title: "")
    private let secondaryButton = SkeuoButton(icon: .playing)
    private let artworkView = UIImageView()

    init(
        title: String,
        showsBack: Bool = false,
        actionTitle: String? = nil,
        barHeight: CGFloat = SkeuoTheme.Metrics.navBarHeight
    ) {
        self.barHeight = barHeight
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        setup()
        setTitle(title)
        setBackVisible(showsBack)
        setActionTitle(actionTitle)
        setSecondaryActionIcon(nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - 对外接口

    func setTitle(_ text: String) {
        titleLabel.text = text
        titleLabel.isHidden = false
        titleStack.isHidden = true
    }

    /// 正在播放页的三行标题栈：艺人 / 歌名 / 专辑。
    func setTitleStack(artist: String?, title: String?, album: String?) {
        artistLabel.text = artist
        stackTitleLabel.text = title
        albumLabel.text = album
        titleLabel.isHidden = true
        titleStack.isHidden = false
        artistLabel.isHidden = (artist == nil)
        albumLabel.isHidden = (album == nil)
    }

    func setBackVisible(_ visible: Bool) {
        backButton.isHidden = !visible
    }

    func setActionTitle(_ text: String?) {
        artworkView.isHidden = true
        if let text, !text.isEmpty {
            actionButton.setTitle(text, for: .normal)
            actionButton.isHidden = false
        } else {
            actionButton.setIcon(nil)
            actionButton.setTitle("", for: .normal)
            actionButton.isHidden = true
        }
    }

    func setActionIcon(_ kind: SkeuoIcon.Kind?) {
        artworkView.isHidden = true
        if let kind {
            actionButton.setIcon(kind)
            actionButton.isHidden = false
        } else {
            actionButton.setIcon(nil)
            actionButton.setTitle("", for: .normal)
            actionButton.isHidden = true
        }
    }

    func setSecondaryActionIcon(_ kind: SkeuoIcon.Kind?) {
        if let kind {
            secondaryButton.setIcon(kind)
            secondaryButton.isHidden = false
        } else {
            secondaryButton.isHidden = true
        }
    }

    /// 曲目列表页右上角的小封面。
    func setArtwork(_ image: UIImage?) {
        if let image {
            artworkView.image = image
            artworkView.isHidden = false
            actionButton.isHidden = true
        } else {
            artworkView.isHidden = true
        }
    }

    // MARK: - 布局

    private func setup() {
        background.translatesAutoresizingMaskIntoConstraints = false
        addSubview(background)

        barGradient.translatesAutoresizingMaskIntoConstraints = false
        addSubview(barGradient)

        statusBar.translatesAutoresizingMaskIntoConstraints = false
        // 本应用整屏隐藏系统状态栏（`SkeuoViewController.prefersStatusBarHidden = true`），
        // 所以这里把 iOS 5 那条状态栏铺满安全区顶部：iPhone SE 上是 20 点（与 2011 完全一致），
        // 全面屏上是 59 点，内容垂直居中，刘海下方留黑——不会出现两条时钟，也不会留一块空白。
        addSubview(statusBar)

        topHighlight.backgroundColor = SkeuoTheme.Color.navBarHighlight
        topHighlight.translatesAutoresizingMaskIntoConstraints = false
        addSubview(topHighlight)

        bottomShadow.backgroundColor = SkeuoTheme.Color.navBarShadow
        bottomShadow.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bottomShadow)

        barArea.translatesAutoresizingMaskIntoConstraints = false
        addSubview(barArea)

        titleLabel.font = SkeuoTheme.Font.navTitle()
        titleLabel.textColor = SkeuoTheme.Color.textOnDark
        titleLabel.textAlignment = .center
        titleLabel.shadowColor = UIColor.black.withAlphaComponent(0.7)
        titleLabel.shadowOffset = CGSize(width: 0, height: -1)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        barArea.addSubview(titleLabel)

        for label in [artistLabel, albumLabel] {
            label.font = SkeuoTheme.Font.navStackSecondary()
            label.textColor = SkeuoTheme.Color.textOnDarkSecondary
            label.textAlignment = .center
            label.lineBreakMode = .byTruncatingTail
            label.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
            label.translatesAutoresizingMaskIntoConstraints = false
        }

        stackTitleLabel.font = SkeuoTheme.Font.navStackPrimary()
        stackTitleLabel.textColor = SkeuoTheme.Color.textOnDark
        stackTitleLabel.textAlignment = .center
        stackTitleLabel.lineBreakMode = .byTruncatingTail
        stackTitleLabel.shadowColor = UIColor.black.withAlphaComponent(0.7)
        stackTitleLabel.shadowOffset = CGSize(width: 0, height: -1)
        stackTitleLabel.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        stackTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        // 三行标题用竖直栈排布，超出时按行截断而不是互相重叠。
        titleStack.axis = .vertical
        titleStack.alignment = .center
        titleStack.distribution = .fill
        titleStack.spacing = 0
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.addArrangedSubview(artistLabel)
        titleStack.addArrangedSubview(stackTitleLabel)
        titleStack.addArrangedSubview(albumLabel)
        titleStack.isHidden = true
        barArea.addSubview(titleStack)

        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.addTarget(self, action: #selector(handleBack), for: .touchUpInside)
        barArea.addSubview(backButton)

        actionButton.translatesAutoresizingMaskIntoConstraints = false
        actionButton.addTarget(self, action: #selector(handleAction), for: .touchUpInside)
        barArea.addSubview(actionButton)

        secondaryButton.translatesAutoresizingMaskIntoConstraints = false
        secondaryButton.addTarget(self, action: #selector(handleSecondary), for: .touchUpInside)
        barArea.addSubview(secondaryButton)

        artworkView.contentMode = .scaleAspectFill
        artworkView.clipsToBounds = true
        artworkView.layer.borderWidth = 1
        artworkView.layer.borderColor = UIColor.black.withAlphaComponent(0.6).cgColor
        artworkView.isHidden = true
        artworkView.translatesAutoresizingMaskIntoConstraints = false
        barArea.addSubview(artworkView)

        let artworkSize = SkeuoTheme.Metrics.artworkThumbnailSize

        NSLayoutConstraint.activate([
            background.topAnchor.constraint(equalTo: topAnchor),
            background.leadingAnchor.constraint(equalTo: leadingAnchor),
            background.trailingAnchor.constraint(equalTo: trailingAnchor),
            background.bottomAnchor.constraint(equalTo: bottomAnchor),

            barGradient.topAnchor.constraint(equalTo: barArea.topAnchor),
            barGradient.leadingAnchor.constraint(equalTo: barArea.leadingAnchor),
            barGradient.trailingAnchor.constraint(equalTo: barArea.trailingAnchor),
            barGradient.bottomAnchor.constraint(equalTo: barArea.bottomAnchor),

            statusBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            statusBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            // 全面屏 iPhone 上系统自己会画状态栏（时间/电量），再叠一条假状态栏会出现两条时间。
            // 所以这里只保留系统状态栏：44 点亮面导航栏直接贴在安全区下沿。
            statusBar.bottomAnchor.constraint(equalTo: barArea.topAnchor),
            statusBar.heightAnchor.constraint(equalToConstant: SkeuoTheme.Metrics.statusBarHeight),

            // 高光线压在 44 点内容区的上沿，也就是 2011 年导航栏顶端那条亮边。
            topHighlight.topAnchor.constraint(equalTo: barArea.topAnchor),
            topHighlight.leadingAnchor.constraint(equalTo: leadingAnchor),
            topHighlight.trailingAnchor.constraint(equalTo: trailingAnchor),
            topHighlight.heightAnchor.constraint(equalToConstant: 1),

            bottomShadow.bottomAnchor.constraint(equalTo: bottomAnchor),
            bottomShadow.leadingAnchor.constraint(equalTo: leadingAnchor),
            bottomShadow.trailingAnchor.constraint(equalTo: trailingAnchor),
            bottomShadow.heightAnchor.constraint(equalToConstant: 1),

            barArea.leadingAnchor.constraint(equalTo: leadingAnchor),
            barArea.trailingAnchor.constraint(equalTo: trailingAnchor),
            barArea.bottomAnchor.constraint(equalTo: bottomAnchor),
            barArea.heightAnchor.constraint(equalToConstant: barHeight),

            titleLabel.centerXAnchor.constraint(equalTo: barArea.centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: barArea.centerYAnchor),
            titleLabel.leadingAnchor.constraint(greaterThanOrEqualTo: barArea.leadingAnchor, constant: 60),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: barArea.trailingAnchor, constant: -60),

            titleStack.centerXAnchor.constraint(equalTo: barArea.centerXAnchor),
            titleStack.centerYAnchor.constraint(equalTo: barArea.centerYAnchor),
            titleStack.leadingAnchor.constraint(greaterThanOrEqualTo: barArea.leadingAnchor, constant: 60),
            titleStack.trailingAnchor.constraint(lessThanOrEqualTo: barArea.trailingAnchor, constant: -60),
            titleStack.topAnchor.constraint(greaterThanOrEqualTo: barArea.topAnchor, constant: 1),
            titleStack.bottomAnchor.constraint(lessThanOrEqualTo: barArea.bottomAnchor, constant: -1),

            backButton.leadingAnchor.constraint(equalTo: barArea.leadingAnchor, constant: 8),
            backButton.centerYAnchor.constraint(equalTo: barArea.centerYAnchor),

            actionButton.trailingAnchor.constraint(equalTo: barArea.trailingAnchor, constant: -8),
            actionButton.centerYAnchor.constraint(equalTo: barArea.centerYAnchor),

            secondaryButton.trailingAnchor.constraint(equalTo: actionButton.leadingAnchor, constant: -8),
            secondaryButton.centerYAnchor.constraint(equalTo: barArea.centerYAnchor),

            artworkView.trailingAnchor.constraint(equalTo: barArea.trailingAnchor, constant: -8),
            artworkView.centerYAnchor.constraint(equalTo: barArea.centerYAnchor),
            artworkView.widthAnchor.constraint(equalToConstant: artworkSize),
            artworkView.heightAnchor.constraint(equalToConstant: artworkSize)
        ])
    }

    @objc private func handleBack() {
        onBack?()
    }

    @objc private func handleAction() {
        onAction?()
    }

    @objc private func handleSecondary() {
        onSecondaryAction?()
    }
}
