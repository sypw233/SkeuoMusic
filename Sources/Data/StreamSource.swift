import Foundation

/// 流媒体来源：用户自己添加的音频直链（http / https），保存在 UserDefaults。
/// 播放走 AVPlayer（AVAudioFile 读不了网络流），所以引擎会按 `isStreaming` 分流。
struct StreamSource: TrackSource {

    let kind: TrackSourceKind = .stream

    static let storageKey = "stream.entries"

    struct Entry: Codable {
        let id: String
        let title: String
        let url: String
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: - 存取

    func entries() -> [Entry] {
        guard let data = defaults.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode([Entry].self, from: data) else {
            return []
        }
        return decoded
    }

    private func save(_ entries: [Entry]) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }

    /// 添加一条流媒体；地址不合法时返回 false。
    @discardableResult
    func add(title: String, url: String) -> Bool {
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = URL(string: trimmed),
              let scheme = parsed.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return false
        }
        var entries = entries()
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = name.isEmpty
            ? (parsed.lastPathComponent.isEmpty ? trimmed : parsed.lastPathComponent)
            : name
        entries.append(
            Entry(
                id: "stream-\(entries.count)-\(Int(Date().timeIntervalSince1970))",
                title: finalTitle,
                url: trimmed
            )
        )
        save(entries)
        return true
    }

    func remove(id: String) {
        save(entries().filter { $0.id != id })
    }

    // MARK: - TrackSource

    func fetchTracks() async throws -> [Track] {
        entries().map { entry in
            Track(
                id: TrackID(rawValue: entry.id),
                title: entry.title,
                artist: "流媒体",
                album: nil,
                duration: 0,
                artworkFileName: nil,
                source: .stream,
                location: entry.url
            )
        }
    }

    func playableAsset(for track: Track) async throws -> PlayableAsset {
        guard let url = URL(string: track.location),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            throw TrackSourceError.fileMissing(track.location)
        }
        return PlayableAsset(url: url, headers: [:], isStreaming: true)
    }
}
