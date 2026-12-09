import UIKit

/// 所有页面的基类：统一隐藏状态栏与 Home 指示条，贴近定稿设计稿。
/// 安全区仍按传感器区域计算，导航栏内容不会被灵动岛遮挡。
class SkeuoViewController: UIViewController {

    override var prefersStatusBarHidden: Bool { true }

    override var prefersHomeIndicatorAutoHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = SkeuoTheme.Color.tableBackground
    }
}
