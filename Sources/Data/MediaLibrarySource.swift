import Foundation
import MediaPlayer

/// 系统资料库来源：读取同步进设备的歌曲。
/// 注意：Apple Music 流媒体曲目受 DRM 限制，没有资源地址，这里会被跳过。
struct MediaLibrarySource: TrackSource {

    let kind: TrackSourceKind = .mediaLibrary

    func fetchTracks() async throws -> [Track] {
        let status = await requestAuthorization()
        guard status == .authorized else {
            throw TrackSourceError.notAuthorized
        }

        let items = MPMediaQuery.songs()?.items ?? []
        return items.compactMap { item in
            guard let assetURL = item.assetURL else { return nil }
            return Track(
                id: TrackID(rawValue: "library-\(item.persistentID)"),
                title: item.title ?? "未知标题",
                artist: item.artist,
                album: item.albumTitle,
                duration: item.playbackDuration,
                artworkFileName: nil,
                source: .mediaLibrary,
                location: assetURL.absoluteString
            )
        }
    }

    func playableAsset(for track: Track) async throws -> PlayableAsset {
        guard let url = URL(string: track.location) else {
            throw TrackSourceError.unsupportedItem
        }
        return PlayableAsset(url: url)
    }

    private func requestAuthorization() async -> MPMediaLibraryAuthorizationStatus {
        await withCheckedContinuation { continuation in
            MPMediaLibrary.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }
}
