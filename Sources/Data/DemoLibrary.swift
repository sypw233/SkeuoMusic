import Foundation

/// 演示数据：只在启动参数带 `--demo-seed` 时启用（界面走查与 CI 截图用），正式使用不会注入。
/// 曲目的 `location` 用 `demo://` 前缀，封面由 ArtworkProvider 按专辑名合成，音频由 DemoSource 生成静音文件。
enum DemoLibrary {

    static var isEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains("--demo-seed")
    }

    static func tracks() -> [Track] {
        var result: [Track] = []
        for album in albums {
            for (index, song) in album.songs.enumerated() {
                result.append(
                    Track(
                        id: TrackID(rawValue: "demo-\(album.id)-\(index + 1)"),
                        title: song.title,
                        artist: album.artist,
                        album: album.name,
                        duration: song.duration,
                        artworkFileName: nil,
                        source: .stream,
                        location: "demo://\(album.id)/\(index + 1)"
                    )
                )
            }
        }
        return result
    }

    /// 演示曲目的歌词：按曲目时长生成一份带时间戳的 LRC，走查时能看到逐行高亮。
    static func lyrics(for track: Track) -> String? {
        guard track.location.hasPrefix("demo://") else { return nil }
        let lines = [
            "♪ \(track.title) ♪",
            "夜色落在窗台",
            "远处有车灯划过",
            "把今天慢慢收起来",
            "耳机里是旧年的歌",
            "时间走得不紧不慢",
            "明天还会在原地等你",
            "♪ 演示歌词 ♪"
        ]
        let step = max(4, track.duration / Double(lines.count))
        var text = "[ti:\(track.title)]\n"
        if let artist = track.artist {
            text += "[ar:\(artist)]\n"
        }
        for (index, line) in lines.enumerated() {
            let time = Double(index) * step
            let minutes = Int(time) / 60
            let seconds = time - Double(minutes * 60)
            text += String(format: "[%02d:%05.2f]%@\n", minutes, seconds, line)
        }
        return text
    }

    private struct Song {
        let title: String
        let duration: TimeInterval
    }

    private struct Album {
        let id: String
        let name: String
        let artist: String
        let songs: [Song]
    }

    private static let albums: [Album] = [
        Album(
            id: "night-signals",
            name: "Night Signals",
            artist: "Aurora Field",
            songs: [
                Song(title: "Harbour Lights", duration: 214),
                Song(title: "Slow Tide", duration: 187),
                Song(title: "Paper Lanterns", duration: 243),
                Song(title: "Last Train North", duration: 228),
                Song(title: "Quiet Machines", duration: 201)
            ]
        ),
        Album(
            id: "glass-garden",
            name: "Glass Garden",
            artist: "Mira Sol",
            songs: [
                Song(title: "Greenhouse Morning", duration: 196),
                Song(title: "Window Seat", duration: 232),
                Song(title: "Small Talk", duration: 178),
                Song(title: "Orchid Wire", duration: 251)
            ]
        ),
        Album(
            id: "low-tide-radio",
            name: "Low Tide Radio",
            artist: "The Coastline",
            songs: [
                Song(title: "Static Between Towns", duration: 205),
                Song(title: "Salt on the Dial", duration: 189),
                Song(title: "Midnight Weather", duration: 262),
                Song(title: "Ferry Song", duration: 221),
                Song(title: "Lights Out Early", duration: 174),
                Song(title: "Long Way Home", duration: 246)
            ]
        )
    ]
}

/// 演示音频来源：为演示曲目即时生成一段静音 WAV，这样播放控制、进度与时间显示都能真实走通。
struct DemoSource: TrackSource, Sendable {

    let kind: TrackSourceKind = .stream

    func fetchTracks() async throws -> [Track] {
        // 演示曲目由 DemoLibrary 直接注入资料库，这里不需要扫描。
        []
    }

    func playableAsset(for track: Track) async throws -> PlayableAsset {
        PlayableAsset(url: try Self.silentAudio(seconds: max(1, Int(track.duration)), id: track.id.rawValue))
    }

    private static func silentAudio(seconds: Int, id: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("demo-audio", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let url = directory.appendingPathComponent("\(id).wav")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        try wavSilence(seconds: seconds, sampleRate: 8000).write(to: url)
        return url
    }

    /// 16 位单声道静音 WAV：所有播放器都认，生成也很快。
    private static func wavSilence(seconds: Int, sampleRate: Int) -> Data {
        let bytesPerSample = 2
        let dataSize = seconds * sampleRate * bytesPerSample

        var data = Data()
        func appendASCII(_ text: String) {
            data.append(contentsOf: Array(text.utf8))
        }
        func appendUInt32(_ value: UInt32) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: Array($0)) }
        }
        func appendUInt16(_ value: UInt16) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: Array($0)) }
        }

        appendASCII("RIFF")
        appendUInt32(UInt32(36 + dataSize))
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendUInt32(16)
        appendUInt16(1)                                        // PCM
        appendUInt16(1)                                        // 单声道
        appendUInt32(UInt32(sampleRate))
        appendUInt32(UInt32(sampleRate * bytesPerSample))      // 字节率
        appendUInt16(UInt16(bytesPerSample))                   // 块对齐
        appendUInt16(16)                                       // 位深
        appendASCII("data")
        appendUInt32(UInt32(dataSize))
        data.append(Data(repeating: 0, count: dataSize))
        return data
    }
}
