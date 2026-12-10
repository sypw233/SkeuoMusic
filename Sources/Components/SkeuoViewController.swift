import UIKit

/// 所有页面的基类：状态栏改为沉浸式（系统状态栏可见、白色内容），Home 指示条自动隐藏。
/// 安全区仍按传感器区域计算，导航栏内容不会被灵动岛遮挡。
class SkeuoViewController: UIViewController {

    /// 沉浸式：不隐藏系统状态栏，底色由导航栏铺到屏幕顶端，白色时间/电量叠在上面。
    override var prefersStatusBarHidden: Bool { false }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override var prefersHomeIndicatorAutoHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = SkeuoTheme.Color.tableBackground
    }
}
