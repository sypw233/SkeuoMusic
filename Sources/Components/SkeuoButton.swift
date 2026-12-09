import UIKit

/// iOS 5 风格圆角按钮：深色亮面渐变、细描边、顶部高光，按下时整体变暗。
/// 也可以只放图标（播放控制用无背景的 plain 样式）。
final class SkeuoButton: UIControl {

    enum Style {
        case navBar   // 深色导航栏上的边框按钮
        case plain    // 无背景，只有图标
    }

    private let background = SkeuoGradientView(colors: [])
    private let highlightLine = UIView()
    private let titleLabel = UILabel()
    private let iconView = UIImageView()
    private let style: Style
    private var title = ""
    private var iconKind: SkeuoIcon.Kind?

    /// 图标边长：导航栏按钮 20 点；播放控制图标默认 30 点，可按设计稿覆盖。
    private let iconSize: CGFloat

    /// 未启用状态用暗一些的白色（评分栏的未评分星）。
    var isDimmed = false {
        didSet { updateAppearance() }
    }

    /// 开启状态：图标换成蓝色（重复 / 随机按钮用）。
    var isActive = false {
        didSet { updateAppearance() }
    }

    override var isHighlighted: Bool {
        didSet { updateAppearance() }
    }

    override var isEnabled: Bool {
        didSet { updateAppearance() }
    }

    override var intrinsicContentSize: CGSize {
        let contentWidth: CGFloat
        if iconKind != nil {
            contentWidth = iconSize
        } else {
            contentWidth = titleLabel.intrinsicContentSize.width
        }
        let padding: CGFloat = (style == .plain) ? 0 : 12
        let height: CGFloat = (style == .plain)
            ? SkeuoTheme.Metrics.minTouchTarget
            : SkeuoTheme.Metrics.buttonHeight
        let width: CGFloat = (style == .plain)
            ? SkeuoTheme.Metrics.minTouchTarget
            : contentWidth + padding * 2
        return CGSize(width: width, height: height)
    }

    init(title: String, style: Style = .navBar) {
        self.style = style
        self.iconSize = (style == .plain) ? 30 : SkeuoTheme.Metrics.navIconSize
        super.init(frame: .zero)
        setup()
        setTitle(title, for: .normal)
    }

    init(icon: SkeuoIcon.Kind, style: Style = .navBar, iconSize: CGFloat? = nil) {
        self.style = style
        self.iconSize = iconSize ?? ((style == .plain) ? 30 : SkeuoTheme.Metrics.navIconSize)
        super.init(frame: .zero)
        setup()
        setIcon(icon)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setTitle(_ text: String?, for state: UIControl.State) {
        title = text ?? ""
        titleLabel.text = title
        iconKind = nil
        iconView.isHidden = true
        titleLabel.isHidden = title.isEmpty
        accessibilityLabel = title
        invalidateIntrinsicContentSize()
        updateAppearance()
    }

    func setIcon(_ kind: SkeuoIcon.Kind?) {
        iconKind = kind
        if let kind {
            iconView.image = SkeuoIcon.image(kind, size: iconSize)
            iconView.isHidden = false
            titleLabel.isHidden = true
            accessibilityLabel = kind.accessibilityName
        } else {
            iconView.isHidden = true
            titleLabel.isHidden = title.isEmpty
        }
        invalidateIntrinsicContentSize()
        updateAppearance()
    }

    /// 把可点击区域撑到至少 44×44 点，符合 iOS 5 的最小点击区要求。
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let target = SkeuoTheme.Metrics.minTouchTarget
        let dx = max(0, (target - bounds.width) / 2)
        let dy = max(0, (target - bounds.height) / 2)
        let expanded = bounds.inset(by: UIEdgeInsets(top: -dy, left: -dx, bottom: -dy, right: -dx))
        return expanded.contains(point)
    }


    /// 内部装饰视图（背景、高光线、图标）默认会参与命中测试，触摸会被它们吃掉，
    /// 控件本身永远收不到 tracking，所以这里统一由控件自己接管命中。
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        self.point(inside: point, with: event) ? self : nil
    }

    // MARK: - 触摸跟踪
    // UIControl 本身不会派发 .touchUpInside（只有 UIButton 会），这里自己实现，
    // 否则所有按钮点了都没反应。

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        isHighlighted = true
        return true
    }

    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        isHighlighted = point(inside: touch.location(in: self), with: event)
        return true
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        isHighlighted = false
        // .touchUpInside 由 UIControl 自己派发，这里不能再发一次，
        // 否则一次点击会触发两次动作（表现为“弹出两个页面”“暂停键点了没反应”）。
        super.endTracking(touch, with: event)
    }

    override func cancelTracking(with event: UIEvent?) {
        isHighlighted = false
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let radius = SkeuoTheme.Metrics.buttonCornerRadius
        background.layer.cornerRadius = radius
        layer.cornerRadius = radius
    }

    private func setup() {
        translatesAutoresizingMaskIntoConstraints = false

        background.translatesAutoresizingMaskIntoConstraints = false
        background.clipsToBounds = true
        addSubview(background)

        highlightLine.backgroundColor = UIColor.white.withAlphaComponent(0.16)
        highlightLine.translatesAutoresizingMaskIntoConstraints = false
        addSubview(highlightLine)

        titleLabel.font = SkeuoTheme.Font.control()
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconView)

        NSLayoutConstraint.activate([
            background.topAnchor.constraint(equalTo: topAnchor),
            background.leadingAnchor.constraint(equalTo: leadingAnchor),
            background.trailingAnchor.constraint(equalTo: trailingAnchor),
            background.bottomAnchor.constraint(equalTo: bottomAnchor),
            highlightLine.topAnchor.constraint(equalTo: topAnchor, constant: 1),
            highlightLine.leadingAnchor.constraint(
                equalTo: leadingAnchor,
                constant: SkeuoTheme.Metrics.buttonCornerRadius
            ),
            highlightLine.trailingAnchor.constraint(
                equalTo: trailingAnchor,
                constant: -SkeuoTheme.Metrics.buttonCornerRadius
            ),
            highlightLine.heightAnchor.constraint(equalToConstant: 1),
            titleLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: iconSize),
            iconView.heightAnchor.constraint(equalToConstant: iconSize)
        ])

        layer.borderWidth = (style == .plain) ? 0 : 1
        layer.borderColor = UIColor.black.withAlphaComponent(0.55).cgColor

        isAccessibilityElement = true
        accessibilityTraits = .button

        updateAppearance()
    }

    private func updateAppearance() {
        let pressed = isHighlighted || !isEnabled

        switch style {
        case .navBar:
            background.isHidden = false
            highlightLine.isHidden = false
            background.setColors(
                pressed
                    ? [SkeuoTheme.Color.navButtonPressedTop, SkeuoTheme.Color.navButtonPressedBottom]
                    : [SkeuoTheme.Color.navButtonTop, SkeuoTheme.Color.navButtonBottom]
            )
            titleLabel.textColor = SkeuoTheme.Color.textOnDark
            titleLabel.shadowColor = UIColor.black.withAlphaComponent(0.6)
            titleLabel.shadowOffset = CGSize(width: 0, height: -1)
            iconView.tintColor = SkeuoTheme.Color.textOnDark
        case .plain:
            background.isHidden = true
            highlightLine.isHidden = true
            if pressed {
                iconView.tintColor = SkeuoTheme.Color.textOnDarkSecondary
            } else {
                iconView.tintColor = isActive ? SkeuoTheme.Color.activeBlue : SkeuoTheme.Color.textOnDark
            }
        }

        alpha = isEnabled ? (isDimmed ? 0.55 : 1) : 0.5
    }
}
