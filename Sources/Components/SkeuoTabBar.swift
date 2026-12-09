import UIKit

struct SkeuoTabItem {
    let title: String
    let icon: UIImage?   // 设计稿定稿后替换为自绘图标
}

/// 自绘标签栏：金属灰渐变底、顶部高光线、等分按钮。图标待设计稿确定后补齐。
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

        highlightLine.backgroundColor = UIColor.white.withAlphaComponent(0.35)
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

    private let iconView = UIImageView()
    private let titleLabel = UILabel()

    override var isSelected: Bool {
        didSet { updateAppearance() }
    }

    init(item: SkeuoTabItem) {
        super.init(frame: .zero)

        iconView.image = item.icon
        iconView.contentMode = .scaleAspectFit
        iconView.tintColor = .white
        iconView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconView)

        titleLabel.text = item.title
        titleLabel.font = SkeuoTheme.Font.rowDetail()
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            iconView.widthAnchor.constraint(equalToConstant: 24),
            iconView.heightAnchor.constraint(equalToConstant: 24),
            titleLabel.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 2),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = item.title
        updateAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func updateAppearance() {
        titleLabel.textColor = isSelected ? UIColor.white : UIColor.white.withAlphaComponent(0.6)
        iconView.alpha = isSelected ? 1 : 0.6
    }
}
