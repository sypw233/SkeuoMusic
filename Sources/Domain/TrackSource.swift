import Foundation

/// 可播放资源。本地文件只有 url；流媒体后续会带上鉴权头与缓冲策略。
struct PlayableAsset {
    let url: URL
    var headers: [String: String] = [:]
    var isStreaming: Bool = false
}

enum TrackSourceError: LocalizedError {
    case notAuthorized
    case fileMissing(String)
    case unsupportedItem

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "没有获得音乐资料库访问权限"
        case .fileMissing(let name):
            return "找不到文件：\(name)"
        case .unsupportedItem:
            return "这个项目无法在应用内播放"
        }
    }
}

/// 曲目来源抽象。本地文件、系统资料库与未来的流媒体都实现它。
protocol TrackSource {
    var kind: TrackSourceKind { get }
    func fetchTracks() async throws -> [Track]
    func playableAsset(for track: Track) async throws -> PlayableAsset
}

/// 按来源类型分发到具体实现，播放引擎通过它解析任意曲目。
struct TrackSourceResolver {

    private var sources: [TrackSourceKind: TrackSource] = [:]

    init(_ sources: [TrackSource]) {
        for source in sources {
            self.sources[source.kind] = source
        }
    }

    func source(for kind: TrackSourceKind) -> TrackSource? {
        sources[kind]
    }
}
