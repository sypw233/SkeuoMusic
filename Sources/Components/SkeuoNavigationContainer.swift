import UIKit

/// 横向推入的容器：用来做「从哪里来到哪里去」——曲目列表、歌词、均衡器都是推入而不是盖上来，
/// 同时保留系统自带的左缘滑动返回手势。系统导航栏一律隐藏，视觉全部由自绘的 SkeuoNavigationBar 负责。
final class SkeuoNavigationContainer: UINavigationController, UIGestureRecognizerDelegate {

    override var prefersStatusBarHidden: Bool { false }
    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override var childForStatusBarStyle: UIViewController? { topViewController }

    override func viewDidLoad() {
        super.viewDidLoad()
        setNavigationBarHidden(true, animated: false)
        view.backgroundColor = .black
        // 推入动画与系统一致：右侧滑入、返回时滑出，中途可以拖动取消。
        interactivePopGestureRecognizer?.delegate = self
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
