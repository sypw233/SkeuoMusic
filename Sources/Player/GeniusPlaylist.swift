import Foundation

/// Genius 播放列表：按「和当前这首合得来」从曲库里挑一批歌。
/// 规则是纯函数，方便单测：
/// 1. 种子曲目排第一；
/// 2. 同艺人 > 同专辑 > 时长相近（±25%）> 同音源，分数高的优先；
/// 3. 分数相同按 id 排序，保证同样的输入得到同样的结果；
/// 4. 最多 25 首。
enum GeniusPlaylist {

    static let maxCount = 25

    static func make(seed: Track, library: [Track]) -> [Track] {
        var scored: [(track: Track, score: Double)] = []

        for track in library where track.id != seed.id {
            var score = 0.0
            if let artist = seed.artist, track.artist == artist { score += 3 }
            if let album = seed.album, track.album == album { score += 2 }
            if seed.duration > 0, track.duration > 0 {
                let ratio = abs(track.duration - seed.duration) / seed.duration
                if ratio <= 0.25 { score += 1 }
            }
            if track.source == seed.source { score += 0.5 }
            scored.append((track, score))
        }

        scored.sort { lhs, rhs in
            lhs.score == rhs.score
                ? lhs.track.id.rawValue < rhs.track.id.rawValue
                : lhs.score > rhs.score
        }

        return [seed] + scored.prefix(maxCount - 1).map(\.track)
    }
}
