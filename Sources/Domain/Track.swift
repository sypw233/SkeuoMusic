import Foundation

/// 曲目来源类型。新增来源时只在这里加一个 case，并实现 TrackSource。
enum TrackSourceKind: String, Codable, Sendable {
    case localFile
    case mediaLibrary
    case stream
}

struct TrackID: Hashable, Codable, Sendable {
    let rawValue: String
}

/// 界面与播放引擎只认识这个结构，不关心它来自文件、资料库还是网络。
struct Track: Identifiable, Hashable, Sendable {
    let id: TrackID
    var title: String
    var artist: String?
    var album: String?
    var duration: TimeInterval
    var artworkFileName: String?   // 封面缓存文件名，后续实现
    var source: TrackSourceKind
    var location: String           // 本地文件名 / 资料库资源地址 / 流媒体地址
}
