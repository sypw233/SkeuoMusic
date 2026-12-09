import UIKit

/// 列表型标签页的公共骨架：自绘导航栏 + 浅灰渐变搜索条 + 内容区 + 居中的空状态文字。
/// 播放列表 / 艺人 / 歌曲 / 专辑 / 更多 都从这里继承，保证几张页面长得一模一样。
@MainActor
class SkeuoListPageViewController: SkeuoViewController {

    let navBar: SkeuoNavigationBar
    let contentView = UIView()

    private let searchStrip = SkeuoGradientView(
        colors: [SkeuoTheme.Color.searchStripTop, SkeuoTheme.Color.searchStripBottom]
    )
    private let searchField = SkeuoSearchField(placeholder: "搜索")
    private let statusLabel = UILabel()
    private let showsSearch: Bool

    var onSearch: ((String) -> Void)?

    init(title: String, actionTitle: String? = nil, showsSearch: Bool = true) {
        self.navBar = SkeuoNavigationBar(title: title, actionTitle: actionTitle)
        self.showsSearch = showsSearch
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        navBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(navBar)

        searchStrip.translatesAutoresizingMaskIntoConstraints = false
        searchStrip.isHidden = !showsSearch
        view.addSubview(searchStrip)

        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchField.isHidden = !showsSearch
        searchStrip.addSubview(searchField)

        contentView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(contentView)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = SkeuoTheme.Font.rowDetail()
        statusLabel.textColor = SkeuoTheme.Color.textSecondary
        statusLabel.numberOfLines = 0
        statusLabel.textAlignment = .center
        statusLabel.isHidden = true
        view.addSubview(statusLabel)

        searchField.onChange = { [weak self] text in
            self?.onSearch?(text)
        }

        NSLayoutConstraint.activate([
            navBar.topAnchor.constraint(equalTo: view.topAnchor),
            navBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            navBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            navBar.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: SkeuoTheme.Metrics.statusBarHeight + SkeuoTheme.Metrics.navBarHeight
            ),

            searchStrip.topAnchor.constraint(equalTo: navBar.bottomAnchor),
            searchStrip.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            searchStrip.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            searchStrip.heightAnchor.constraint(equalToConstant: showsSearch ? SkeuoTheme.Metrics.searchStripHeight : 0),

            searchField.leadingAnchor.constraint(equalTo: searchStrip.leadingAnchor, constant: SkeuoTheme.Metrics.searchFieldInset),
            searchField.trailingAnchor.constraint(equalTo: searchStrip.trailingAnchor, constant: -SkeuoTheme.Metrics.searchFieldInset),
            searchField.centerYAnchor.constraint(equalTo: searchStrip.centerYAnchor),
            searchField.heightAnchor.constraint(equalToConstant: SkeuoTheme.Metrics.searchFieldHeight),

            contentView.topAnchor.constraint(equalTo: searchStrip.bottomAnchor),
            contentView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            statusLabel.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            statusLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            statusLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24)
        ])
    }

    /// 空状态文字；传 nil 隐藏。
    func setStatus(_ text: String?) {
        statusLabel.text = text
        statusLabel.isHidden = (text == nil)
    }

    /// 二级页面统一用全屏模态呈现，返回按钮就是导航栏上的箭头。
    func presentDetail(_ controller: UIViewController) {
        controller.modalPresentationStyle = .fullScreen
        present(controller, animated: true)
    }
}

/// 表格型标签页：再把表格铺满内容区。
@MainActor
class SkeuoTablePageViewController: SkeuoListPageViewController {

    let tableView = UITableView(frame: .zero, style: .plain)

    override func viewDidLoad() {
        super.viewDidLoad()

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.rowHeight = SkeuoTheme.Metrics.rowHeight
        tableView.backgroundColor = SkeuoTheme.Color.tableBackground
        tableView.separatorColor = SkeuoTheme.Color.tableSeparator
        tableView.separatorInset = .zero
        tableView.keyboardDismissMode = .onDrag
        contentView.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: contentView.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])
    }

    func registerStandardCell() {
        tableView.register(SkeuoTableViewCell.self, forCellReuseIdentifier: SkeuoTableViewCell.reuseID)
    }
}
