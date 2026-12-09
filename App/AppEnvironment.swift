import UIKit

/// 组合根：来源、播放引擎、资料库在这里装配，页面只依赖这些抽象。
@MainActor
final class AppEnvironment {

    static let shared = AppEnvironment()

    let localSource = LocalFileSource()
    let mediaLibrarySource = MediaLibrarySource()

    private(set) lazy var resolver = TrackSourceResolver([localSource, mediaLibrarySource])
    private(set) lazy var engine = AVPlayerEngine(resolver: resolver)
    private(set) lazy var library = LibraryStore(sources: [localSource, mediaLibrarySource])

    private init() {
        NowPlayingController.shared.configureRemoteCommands(engine: engine)
    }
}
