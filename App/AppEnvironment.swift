import UIKit

/// 组合根：来源、播放引擎、资料库在这里装配，页面只依赖这些抽象。
@MainActor
final class AppEnvironment {

    static let shared = AppEnvironment()

    let localSource = LocalFileSource()
    let mediaLibrarySource = MediaLibrarySource()
    let streamSource = StreamSource()

    /// 演示模式（启动参数 `--demo-seed`）：注入演示曲目与静音音频来源，界面走查与 CI 截图用。
    let isDemoMode: Bool

    private(set) lazy var resolver: TrackSourceResolver = {
        var sources: [TrackSource] = [self.localSource, self.mediaLibrarySource, self.streamSource]
        // 演示来源放在最后：它和流媒体同为 .stream，后加入的会覆盖前者。
        if self.isDemoMode { sources.append(DemoSource()) }
        return TrackSourceResolver(sources)
    }()

    private(set) lazy var engine = EqualizerPlayerEngine(resolver: self.resolver)

    private(set) lazy var library: LibraryStore = {
        LibraryStore(
            sources: self.isDemoMode ? [] : [self.localSource],
            onDemandSources: self.isDemoMode ? [] : [self.mediaLibrarySource],
            presetTracks: self.isDemoMode ? DemoLibrary.tracks() : []
        )
    }()

    private init() {
        isDemoMode = DemoLibrary.isEnabled
    }

    /// 锁屏与控制中心的播放控制：首帧之后再注册，不占冷启动时间。
    func prepareRemoteCommands() {
        NowPlayingController.shared.configureRemoteCommands(engine: engine)
    }
}
