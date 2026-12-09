import UIKit

/// 占位页：用于尚未实现的标签页，保持与正式页面一致的自绘导航栏。
final class PlaceholderViewController: UIViewController {

    private let navBar: SkeuoNavigationBar
    private let messageLabel = UILabel()

    init(title: String, message: String) {
        self.navBar = SkeuoNavigationBar(title: title)
        super.init(nibName: nil, bundle: nil)
        messageLabel.text = message
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = SkeuoTheme.Color.tableBackground

        navBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(navBar)

        messageLabel.font = SkeuoTheme.Font.rowDetail()
        messageLabel.textColor = SkeuoTheme.Color.textSecondary
        messageLabel.numberOfLines = 0
        messageLabel.textAlignment = .center
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(messageLabel)

        NSLayoutConstraint.activate([
            navBar.topAnchor.constraint(equalTo: view.topAnchor),
            navBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            navBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            navBar.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: SkeuoTheme.Metrics.navBarHeight
            ),
            messageLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            messageLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            messageLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            messageLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])
    }
}
