import CarPlay
import UIKit

/// CarPlay 场景：车机上只给一份歌曲列表，点一下就播，播起来后切到系统的「正在播放」模板。
/// 注意：CarPlay 音频应用需要 Apple 授予 `com.apple.developer.carplay-audio` 权限，
/// 没有这个权限时车机不会列出本应用，但代码与场景配置已经就绪。
@MainActor
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {

    private var interfaceController: CPInterfaceController?

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController
    ) {
        self.interfaceController = interfaceController

        let engine = AppEnvironment.shared.engine
        let tracks = AppEnvironment.shared.library.tracks

        let template = CarPlayContent.listTemplate(tracks: tracks) { [weak self] index in
            Task { @MainActor in
                await engine.setQueue(tracks, startAt: index)
                engine.play()
                self?.showNowPlaying()
            }
        }
        interfaceController.setRootTemplate(template, animated: false, completion: nil)
    }

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didDisconnect interfaceController: CPInterfaceController
    ) {
        self.interfaceController = nil
    }

    private func showNowPlaying() {
        interfaceController?.pushTemplate(CPNowPlayingTemplate.shared, animated: true, completion: nil)
    }
}
