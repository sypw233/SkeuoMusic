import AVFoundation
import Foundation

/// 歌词读取：按优先级找 演示歌词 → 同名 .lrc/.txt 旁挂文件 → 文件内嵌歌词。
@MainActor
final class LyricsStore {

    static let shared = LyricsStore()

    private init() {}

    func lyrics(for track: Track) async -> [LyricsLine] {
        if track.location.hasPrefix("demo://") {
            return LyricsParser.parse(DemoLibrary.lyrics(for: track) ?? "")
        }

        guard let source = AppEnvironment.shared.resolver.source(for: track.source),
              let asset = try? await source.playableAsset(for: track) else {
            return []
        }

        if let sidecar = sidecarLyrics(nextTo: asset.url) {
            return LyricsParser.parse(sidecar)
        }
        if let embedded = await embeddedLyrics(url: asset.url) {
            return LyricsParser.parse(embedded)
        }
        return []
    }

    /// 与音频同名的 .lrc / .txt 旁挂歌词。
    private func sidecarLyrics(nextTo url: URL) -> String? {
        let base = url.deletingPathExtension()
        for ext in ["lrc", "txt"] {
            let candidate = base.appendingPathExtension(ext)
            if let text = try? String(contentsOf: candidate, encoding: .utf8), !text.isEmpty {
                return text
            }
        }
        return nil
    }

    /// 文件内嵌歌词（ID3 USLT / iTunes 歌词字段）。
    private func embeddedLyrics(url: URL) async -> String? {
        let asset = AVURLAsset(url: url)
        guard let items = try? await asset.load(.commonMetadata) else { return nil }
        for item in items {
            let identifier = item.identifier?.rawValue.lowercased() ?? ""
            let common = item.commonKey?.rawValue.lowercased() ?? ""
            guard identifier.contains("lyric") || common.contains("lyric") else { continue }
            if let value = item.stringValue, !value.isEmpty {
                return value
            }
        }
        return nil
    }
}
