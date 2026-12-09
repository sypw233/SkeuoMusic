import UIKit

/// 自绘搜索框：圆角浅色底、细描边、左侧放大镜图标。
/// 文本输入仍用系统 UITextField（无边框），外观由这里统一控制。
final class SkeuoSearchField: UIView {

    let textField = UITextField()
    var onChange: ((String) -> Void)?

    private let backgroundView = UIView()
    private let iconView = UIImageView()

    init(placeholder: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        backgroundView.backgroundColor = SkeuoTheme.Color.searchFieldBackground
        backgroundView.layer.borderWidth = 1
        backgroundView.layer.borderColor = SkeuoTheme.Color.searchFieldBorder.cgColor
        backgroundView.layer.cornerRadius = 8
        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(backgroundView)

        iconView.image = SkeuoIcon.image(.search, size: 16)
        iconView.tintColor = SkeuoTheme.Color.textSecondary
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconView)

        textField.borderStyle = .none
        textField.font = SkeuoTheme.Font.rowDetail()
        textField.textColor = SkeuoTheme.Color.textPrimary
        textField.tintColor = SkeuoTheme.Color.playingBlue
        textField.clearButtonMode = .whileEditing
        textField.returnKeyType = .search
        textField.autocorrectionType = .no
        textField.autocapitalizationType = .none
        textField.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: SkeuoTheme.Color.textSecondary]
        )
        textField.translatesAutoresizingMaskIntoConstraints = false
        textField.addTarget(self, action: #selector(handleEditingChanged), for: .editingChanged)
        addSubview(textField)

        NSLayoutConstraint.activate([
            backgroundView.topAnchor.constraint(equalTo: topAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: trailingAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: bottomAnchor),

            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),

            textField.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 8),
            textField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            textField.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            textField.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func handleEditingChanged() {
        onChange?(textField.text ?? "")
    }
}
