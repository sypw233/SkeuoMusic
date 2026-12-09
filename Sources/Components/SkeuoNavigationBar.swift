import UIKit

/// 自绘导航栏：渐变底、顶部高光线、带下阴影的白色标题、可选返回与右侧动作按钮。
/// 使用时把底边对齐到安全区顶部加导航栏高度，顶边贴到视图顶部，状态栏区域由它覆盖。
final class SkeuoNavigationBar: UIView {

    let titleLabel = UILabel()
    var onBack: (() -> Void)?
    var onAction: (() -> Void)?

    private let background = SkeuoGradientView(
        colors: [SkeuoTheme.Color.navBarTop, SkeuoTheme.Color.navBarBottom]
    )
    private let highlightLine = UIView()
    private let backButton = SkeuoButton(title: "‹ 返回", style: .navBar)
    private let actionButton = SkeuoButton(title: "", style: .navBar)

    init(title: String, showsBack: Bool = false, actionTitle: String? = nil) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        background.translatesAutoresizingMaskIntoConstraints = false
        addSubview(background)

        highlightLine.backgroundColor = UIColor.white.withAlphaComponent(0.25)
        highlightLine.translatesAutoresizingMaskIntoConstraints = false
        addSubview(highlightLine)

        titleLabel.text = title
        titleLabel.font = SkeuoTheme.Font.navTitle()
        titleLabel.textColor = SkeuoTheme.Color.textOnDark
        titleLabel.textAlignment = .center
        titleLabel.shadowColor = UIColor.black.withAlphaComponent(0.6)
        titleLabel.shadowOffset = CGSize(width: 0, height: -1)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        backButton.isHidden = !showsBack
        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.addTarget(self, action: #selector(handleBack), for: .touchUpInside)
        addSubview(backButton)

        actionButton.isHidden = (actionTitle == nil)
        actionButton.setTitle(actionTitle, for: .normal)
        actionButton.translatesAutoresizingMaskIntoConstraints = false
        actionButton.addTarget(self, action: #selector(handleAction), for: .touchUpInside)
        addSubview(actionButton)

        NSLayoutConstraint.activate([
            background.topAnchor.constraint(equalTo: topAnchor),
            background.leadingAnchor.constraint(equalTo: leadingAnchor),
            background.trailingAnchor.constraint(equalTo: trailingAnchor),
            background.bottomAnchor.constraint(equalTo: bottomAnchor),
            highlightLine.topAnchor.constraint(equalTo: topAnchor),
            highlightLine.leadingAnchor.constraint(equalTo: leadingAnchor),
            highlightLine.trailingAnchor.constraint(equalTo: trailingAnchor),
            highlightLine.heightAnchor.constraint(equalToConstant: 1),
            titleLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            backButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            backButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            actionButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            actionButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setTitle(_ text: String) {
        titleLabel.text = text
    }

    func setActionTitle(_ text: String?) {
        actionButton.setTitle(text, for: .normal)
        actionButton.isHidden = (text == nil)
    }

    @objc private func handleBack() {
        onBack?()
    }

    @objc private func handleAction() {
        onAction?()
    }
}
