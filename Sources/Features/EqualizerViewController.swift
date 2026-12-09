import UIKit

/// 均衡器页：iOS 5 音乐的均衡器就是一份预设列表，选中项右边打勾。
@MainActor
final class EqualizerViewController: SkeuoTablePageViewController {

    private let presets = EqualizerController.presets

    init() {
        super.init(title: "均衡器", showsSearch: false)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        navBar.setBackVisible(true)
        navBar.onBack = { [weak self] in self?.dismiss(animated: true) }

        registerStandardCell()
        tableView.dataSource = self
        tableView.delegate = self
    }
}

extension EqualizerViewController: UITableViewDataSource, UITableViewDelegate {

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        presets.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: SkeuoTableViewCell.reuseID,
            for: indexPath
        ) as! SkeuoTableViewCell
        let preset = presets[indexPath.row]
        let isSelected = preset.name == EqualizerController.shared.selectedName
        cell.configure(title: preset.name)
        cell.accessoryType = isSelected ? .checkmark : .none
        cell.accessibilityIdentifier = "eq-\(preset.name)"
        cell.accessibilityValue = isSelected ? "已选中" : "未选中"
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        EqualizerController.shared.select(presets[indexPath.row].name)
        AppEnvironment.shared.engine.applyEqualizer()
        tableView.reloadData()
    }
}
