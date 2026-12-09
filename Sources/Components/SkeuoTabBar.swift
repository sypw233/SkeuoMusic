import UIKit

struct SkeuoTabItem {
    let title: String
    let icon: SkeuoIcon.Kind
}

/// 自绘标签栏：黑色背景、顶部高光线、等宽标签；选中项是通高的略亮渐变。
final class SkeuoTabBar: UIView {

    var onSelect: ((Int) -> Void)?
    private(set) var selectedIndex = 0

    private let background = SkeuoGradientView(
        colors: [SkeuoTheme.Color.tabBarTop, SkeuoTheme.Color.tabBarBottom]
    )
    private let highlightLine = UIView()
    private var buttons: [SkeuoTabButton] = []

    init(items: [SkeuoTabItem]) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        background.translatesAutoresizingMaskIntoConstraints = false
        addSubview(background)

        highlightLine.backgroundColor = UIColor.white.withAlphaComponent(0.22)
        highlightLine.translatesAutoresizingMaskIntoConstraints = false
        addSubview(highlightLine)

        let stack = UIStackView()
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        for (index, item) in items.enumerated() {
            let button = SkeuoTabButton(item: item)
            button.tag = index
            button.addTarget(self, action: #selector(handleTap(_:)), for: .touchUpInside)
            stack.addArrangedSubview(button)
            buttons.append(button)
        }

        NSLayoutConstraint.activate([
            background.topAnchor.constraint(equalTo: topAnchor),
            background.leadingAnchor.constraint(equalTo: leadingAnchor),
            background.trailingAnchor.constraint(equalTo: trailingAnchor),
            background.bottomAnchor.constraint(equalTo: bottomAnchor),
            highlightLine.topAnchor.constraint(equalTo: topAnchor),
            highlightLine.leadingAnchor.constraint(equalTo: leadingAnchor),
            highlightLine.trailingAnchor.constraint(equalTo: trailingAnchor),
            highlightLine.heightAnchor.constraint(equalToConstant: 1),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.heightAnchor.constraint(equalToConstant: SkeuoTheme.Metrics.tabBarHeight)
        ])

        select(index: 0)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func select(index: Int) {
        guard buttons.indices.contains(index) else { return }
        selectedIndex = index
        for (position, button) in buttons.enumerated() {
            button.isSelected = (position == index)
        }
    }

    @objc private func handleTap(_ sender: SkeuoTabButton) {
        select(index: sender.tag)
        onSelect?(sender.tag)
    }
}

private final class SkeuoTabButton: UIControl {

    private let selectedBackground = SkeuoGradientView(
        colors: [SkeuoTheme.Color.tabSelectedTop, SkeuoTheme.Color.tabSelectedBottom]
    )
    private let iconView = UIImageView()
    private let titleLabel = UILabel()

    override var isSelected: Bool {
        didSet { updateAppearance() }
    }

    override var isHighlighted: Bool {
        didSet { updateAppearance() }
    }

    init(item: SkeuoTabItem) {
        super.init(frame: .zero)

        selectedBackground.translatesAutoresizingMaskIntoConstraints = false
        addSubview(selectedBackground)

        iconView.image = SkeuoIcon.image(item.icon, size: SkeuoTheme.Metrics.tabIconSize)
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconView)

        titleLabel.text = item.title
        titleLabel.font = SkeuoTheme.Font.tabLabel()
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        NSLayoutConstraint.activate([
            selectedBackground.topAnchor.constraint(equalTo: topAnchor),
            selectedBackground.leadingAnchor.constraint(equalTo: leadingAnchor),
            selectedBackground.trailingAnchor.constraint(equalTo: trailingAnchor),
            selectedBackground.bottomAnchor.constraint(equalTo: bottomAnchor),
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            iconView.widthAnchor.constraint(equalToConstant: SkeuoTheme.Metrics.tabIconSize),
            iconView.heightAnchor.constraint(equalToConstant: SkeuoTheme.Metrics.tabIconSize),
            titleLabel.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 1),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = item.title
        accessibilityIdentifier = "tab-\(item.title)"
        updateAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - 触摸跟踪（UIControl 默认不派发 .touchUpInside）

    /// 内部装饰视图（背景、高光线、图标）默认会参与命中测试，触摸会被它们吃掉，
    /// 控件本身永远收不到 tracking，所以这里统一由控件自己接管命中。
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        self.point(inside: point, with: event) ? self : nil
    }

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        isHighlighted = true
        return true
    }

    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        isHighlighted = bounds.contains(touch.location(in: self))
        return true
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        isHighlighted = false
        guard let touch else { return }
        if bounds.contains(touch.location(in: self)) {
            sendActions(for: .touchUpInside)
        }
    }

    override func cancelTracking(with event: UIEvent?) {
        isHighlighted = false
    }

    private func updateAppearance() {
        selectedBackground.isHidden = !isSelected
        let color = isSelected ? SkeuoTheme.Color.tabIcon : SkeuoTheme.Color.tabIconDim
        iconView.tintColor = isHighlighted ? SkeuoTheme.Color.tabIcon : color
        titleLabel.textColor = isSelected ? SkeuoTheme.Color.tabIcon : SkeuoTheme.Color.tabIconDim
    }
}
