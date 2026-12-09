import Foundation

/// 播放队列：负责顺序、随机与循环，不关心怎么播放。
struct PlaybackQueue {

    enum RepeatMode {
        case off
        case all
        case one
    }

    private(set) var tracks: [Track] = []
    private var order: [Int] = []
    private var cursor = 0

    var shuffle = false {
        didSet { rebuildOrder(keepingCurrent: true) }
    }

    var repeatMode: RepeatMode = .off

    var current: Track? {
        guard order.indices.contains(cursor), tracks.indices.contains(order[cursor]) else { return nil }
        return tracks[order[cursor]]
    }

    var orderCount: Int { order.count }

    mutating func setTracks(_ tracks: [Track], startAt index: Int = 0) {
        self.tracks = tracks
        rebuildOrder(keepingCurrent: false)
        if tracks.indices.contains(index), let position = order.firstIndex(of: index) {
            cursor = position
        }
    }

    /// 前进到下一首；队列播完且不循环时返回 nil。
    mutating func advance() -> Track? {
        guard !order.isEmpty else { return nil }
        if repeatMode == .one { return current }
        if cursor + 1 < order.count {
            cursor += 1
        } else if repeatMode == .all {
            cursor = 0
        } else {
            return nil
        }
        return current
    }

    /// 回到上一首；已经在第一首且不循环时停在原地。
    mutating func retreat() -> Track? {
        guard !order.isEmpty else { return nil }
        if cursor > 0 {
            cursor -= 1
        } else if repeatMode == .all {
            cursor = order.count - 1
        }
        return current
    }

    private mutating func rebuildOrder(keepingCurrent: Bool) {
        let currentIndex = order.indices.contains(cursor) ? order[cursor] : nil
        order = Array(tracks.indices)
        if shuffle { order.shuffle() }
        if keepingCurrent, let currentIndex, let position = order.firstIndex(of: currentIndex) {
            cursor = position
        } else {
            cursor = 0
        }
    }
}
