import AVFoundation
import Foundation

/// 沙盒文件来源：扫描 Documents/Music 下的音频文件，读取标签与时长。
struct LocalFileSource: TrackSource {

    let kind: TrackSourceKind = .localFile
    let directory: URL

    private let supportedExtensions: Set<String> = [
        "mp3", "m4a", "aac", "wav", "aiff", "aif", "flac", "alac", "caf", "mp4"
    ]

    init(directory: URL = LocalFileSource.defaultDirectory) {
        self.directory = directory
    }

    static var defaultDirectory: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("Music", isDirectory: true)
    }

    func fetchTracks() async throws -> [Track] {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let urls = try FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )

        var tracks: [Track] = []
        for url in urls where supportedExtensions.contains(url.pathExtension.lowercased()) {
            tracks.append(await makeTrack(from: url))
        }
        return tracks.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    func playableAsset(for track: Track) async throws -> PlayableAsset {
        let url = directory.appendingPathComponent(track.location)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw TrackSourceError.fileMissing(track.location)
        }
        return PlayableAsset(url: url)
    }

    private func makeTrack(from url: URL) async -> Track {
        let asset = AVURLAsset(url: url)
        var title = url.deletingPathExtension().lastPathComponent
        var artist: String?
        var album: String?

        if let metadata = try? await asset.load(.commonMetadata) {
            for item in metadata {
                guard let key = item.commonKey else { continue }
                switch key {
                case .commonKeyTitle:
                    if let value = try? await item.load(.stringValue), !value.isEmpty { title = value }
                case .commonKeyArtist:
                    if let value = try? await item.load(.stringValue), !value.isEmpty { artist = value }
                case .commonKeyAlbumName:
                    if let value = try? await item.load(.stringValue), !value.isEmpty { album = value }
                default:
                    break
                }
            }
        }

        // 封面提取留到界面阶段：读取 commonKeyArtwork 的 dataValue 并写入缓存。
        let loadedDuration = (try? await asset.load(.duration))?.seconds ?? 0

        return Track(
            id: TrackID(rawValue: "local-\(url.lastPathComponent)"),
            title: title,
            artist: artist,
            album: album,
            duration: loadedDuration.isFinite ? loadedDuration : 0,
            artworkFileName: nil,
            source: .localFile,
            location: url.lastPathComponent
        )
    }
}
