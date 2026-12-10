import AVFoundation
import Foundation

/// 沙盒文件来源：扫描 Documents/Music 下的音频文件，读取标签与时长。
struct LocalFileSource: TrackSource, Sendable {

    let kind: TrackSourceKind = .localFile
    let directory: URL

    private let supportedExtensions: Set<String> = [
        "mp3", "m4a", "aac", "wav", "aiff", "aif", "flac", "alac", "caf", "mp4"
    ]

    /// 同时读取标签的文件数上限：读标签是 I/O 密集型（每个文件都要开一次媒体解析），
    /// 开得宽一点整体更快，又不会一次打开太多文件把内存顶起来。
    private static let concurrentReads = 48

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
        let files = urls.filter { supportedExtensions.contains($0.pathExtension.lowercased()) }

        // 标签读取是 I/O 密集型，逐个读会很慢；这里用任务组并行读，最多同时 concurrentReads 个。
        var tracks: [Track] = []
        await withTaskGroup(of: Track.self) { group in
            var next = 0
            while next < min(Self.concurrentReads, files.count) {
                let url = files[next]
                group.addTask { await Self.makeTrack(from: url) }
                next += 1
            }
            while let track = await group.next() {
                tracks.append(track)
                if next < files.count {
                    let url = files[next]
                    group.addTask { await Self.makeTrack(from: url) }
                    next += 1
                }
            }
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

    private static func makeTrack(from url: URL) async -> Track {
        let asset = AVURLAsset(url: url)
        var title = url.deletingPathExtension().lastPathComponent
        var artist: String?
        var album: String?

        // 标签和时长一起读：两个 load 并行发出，单个文件的等待时间直接砍掉一半。
        async let metadataLoad: [AVMetadataItem]? = try? asset.load(.commonMetadata)
        async let durationLoad: CMTime? = try? asset.load(.duration)

        if let metadata = await metadataLoad {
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
        let loadedDuration = (await durationLoad)?.seconds ?? 0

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
