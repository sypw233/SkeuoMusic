import UIKit

/// 玻璃质感按钮：上亮下暗渐变、顶部高光条、深色细描边、外投影，按下整体变暗。
final class SkeuoButton: UIControl {

    enum Style {
        case navBar
        case glass
        case blue
    }

    private let titleLabel = UILabel()
    private let background = SkeuoGradientView(colors: [])
    private let highlight = UIView()
    private let style: Style
    private var title: String

    override var isHighlighted: Bool {
        didSet { updateAppearance() }
    }

    override var isEnabled: Bool {
        didSet { updateAppearance() }
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: max(64, titleLabel.intrinsicContentSize.width + 32), height: 32)
    }

    init(title: String, style: Style = .glass) {
        self.style = style
        self.title = title
        super.init(frame: .zero)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setTitle(_ text: String?, for state: UIControl.State) {
        title = text ?? ""
        titleLabel.text = title
        accessibilityLabel = title
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let radius = SkeuoTheme.Metrics.buttonCornerRadius
        background.layer.cornerRadius = radius
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: radius).cgPath
    }

    private func setup() {
        background.translatesAutoresizingMaskIntoConstraints = false
        background.clipsToBounds = true
        addSubview(background)

        highlight.backgroundColor = UIColor.white.withAlphaComponent(0.35)
        highlight.translatesAutoresizingMaskIntoConstraints = false
        addSubview(highlight)

        titleLabel.font = SkeuoTheme.Font.control()
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        NSLayoutConstraint.activate([
            background.topAnchor.constraint(equalTo: topAnchor),
            background.leadingAnchor.constraint(equalTo: leadingAnchor),
            background.trailingAnchor.constraint(equalTo: trailingAnchor),
            background.bottomAnchor.constraint(equalTo: bottomAnchor),
            highlight.topAnchor.constraint(equalTo: topAnchor, constant: 1),
            highlight.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 1),
            highlight.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -1),
            highlight.heightAnchor.constraint(equalToConstant: 1),
            titleLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -12)
        ])

        layer.borderWidth = 1
        layer.borderColor = UIColor.black.withAlphaComponent(0.45).cgColor
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.35
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowRadius = 2

        isAccessibilityElement = true
        accessibilityTraits = .button

        setTitle(title, for: .normal)
        updateAppearance()
    }

    private func updateAppearance() {
        let colors: [UIColor]
        switch style {
        case .navBar:
            colors = [UIColor(hex: 0x8E8E8E), UIColor(hex: 0x3C3C3C)]
        case .glass:
            colors = [UIColor(hex: 0xF2F2F2), UIColor(hex: 0xB4B4B4)]
        case .blue:
            colors = [SkeuoTheme.Color.selectionTop, SkeuoTheme.Color.selectionBottom]
        }

        let dimmed = isHighlighted || !isEnabled
        background.setColors(dimmed ? colors.map { $0.withAlphaComponent(0.72) } : colors)
        titleLabel.textColor = (style == .glass) ? SkeuoTheme.Color.textPrimary : .white
        alpha = isEnabled ? 1 : 0.5
    }
}
