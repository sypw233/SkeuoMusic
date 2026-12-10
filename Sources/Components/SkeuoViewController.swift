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

    /// 统一返回：在推入栈里就 pop（带横向动画），否则 dismiss。
    func goBack() {
        if let nav = navigationController, nav.viewControllers.count > 1 {
            nav.popViewController(animated: true)
        } else {
            dismiss(animated: true)
        }
    }

    /// 统一前进：已经在推入栈里就 push；否则包一层 SkeuoNavigationContainer 再呈现，
    /// 这样从任何入口进来都能获得同一套横向动画与左缘返回手势。
    func pushOrPresent(_ controller: UIViewController) {
        if let nav = navigationController {
            nav.pushViewController(controller, animated: true)
            return
        }
        let container = SkeuoNavigationContainer(rootViewController: controller)
        container.modalPresentationStyle = .fullScreen
        present(container, animated: true)
    }
}
