import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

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

    /// 内置示例电台：公开可听的直链，点一下就能试流媒体链路。
    /// 2026-12-10 实测（HTTP 200 + audio/mpeg|aac + icy-name）：SomaFM 四台、Radio Paradise 三台、
    /// WALM Classic Vinyl 均可拉流；SomaFM 会 302 到带 _ic2 参数的同一地址，播放器自动跟随。
    static let builtInStations: [(title: String, url: String)] = [
        ("SomaFM · Groove Salad", "https://ice1.somafm.com/groovesalad-128-mp3"),
        ("SomaFM · Drone Zone", "https://ice1.somafm.com/dronezone-128-mp3"),
        ("SomaFM · Indie Pop Rocks", "https://ice1.somafm.com/indiepop-128-mp3"),
        ("SomaFM · Lush", "https://ice1.somafm.com/lush-128-mp3"),
        ("Radio Paradise · Main", "https://stream.radioparadise.com/mp3-128"),
        ("Radio Paradise · Mellow", "https://stream.radioparadise.com/mellow-128"),
        ("Radio Paradise · Rock", "https://stream.radioparadise.com/rock-128"),
        ("WALM · Classic Vinyl", "https://icecast.walmradio.com:8443/classic")
    ]

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// 判断一个地址是不是播放列表（M3U / PLS），用来决定是导入列表还是当作单条直链。
    static func looksLikePlaylist(_ url: String) -> Bool {
        let lower = url.lowercased()
        return lower.hasSuffix(".m3u") || lower.hasSuffix(".m3u8") || lower.hasSuffix(".pls")
    }

    /// 解析 M3U / PLS 文本，返回「标题 + 地址」列表。纯函数，方便单测。
    static func parsePlaylist(_ text: String) -> [(title: String, url: String)] {
        var result: [(title: String, url: String)] = []
        var pendingTitle: String?
        var plsTitles: [Int: String] = [:]
        var plsFiles: [Int: String] = [:]

        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }

            if line.hasPrefix("#EXTINF:") {
                if let comma = line.firstIndex(of: ",") {
                    pendingTitle = String(line[line.index(after: comma)...])
                        .trimmingCharacters(in: .whitespaces)
                }
                continue
            }
            if line.hasPrefix("#") { continue }

            if line.lowercased().hasPrefix("file") {
                // PLS：File1=http://... / Title1=名称
                let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
                guard parts.count == 2, let index = Int(parts[0].dropFirst(4)) else { continue }
                plsFiles[index] = parts[1].trimmingCharacters(in: .whitespaces)
                continue
            }
            if line.lowercased().hasPrefix("title") {
                let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
                guard parts.count == 2, let index = Int(parts[0].dropFirst(5)) else { continue }
                plsTitles[index] = parts[1].trimmingCharacters(in: .whitespaces)
                continue
            }
            if line.hasPrefix("[") { continue }

            guard line.lowercased().hasPrefix("http") else { continue }
            let fallback = URL(string: line)?.lastPathComponent ?? line
            result.append((pendingTitle?.isEmpty == false ? pendingTitle! : fallback, line))
            pendingTitle = nil
        }

        for index in plsFiles.keys.sorted() {
            guard let url = plsFiles[index] else { continue }
            let fallback = URL(string: url)?.lastPathComponent ?? url
            result.append((plsTitles[index] ?? fallback, url))
        }

        return result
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

    /// 批量添加（导入播放列表或示例电台时用），返回实际新增的条数。
    @discardableResult
    func addMany(_ items: [(title: String, url: String)]) -> Int {
        var entries = entries()
        var added = 0
        for item in items {
            let trimmed = item.url.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let parsed = URL(string: trimmed),
                  let scheme = parsed.scheme?.lowercased(),
                  scheme == "http" || scheme == "https" else { continue }
            guard !entries.contains(where: { $0.url == trimmed }) else { continue }
            let name = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
            entries.append(
                Entry(
                    id: "stream-\(entries.count)-\(Int(Date().timeIntervalSince1970))-\(added)",
                    title: name.isEmpty ? (parsed.lastPathComponent.isEmpty ? trimmed : parsed.lastPathComponent) : name,
                    url: trimmed
                )
            )
            added += 1
        }
        save(entries)
        return added
    }

    /// 一键加入内置示例电台，返回新增条数。
    @discardableResult
    func addBuiltInStations() -> Int {
        addMany(Self.builtInStations)
    }

    /// 拉取一个 M3U / PLS 播放列表并把里面的地址全部加进来，返回新增条数。
    @discardableResult
    func importPlaylist(from url: URL) async throws -> Int {
        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw TrackSourceError.fileMissing(url.absoluteString)
        }
        let text = String(data: data, encoding: .utf8) ?? ""
        return addMany(Self.parsePlaylist(text))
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
