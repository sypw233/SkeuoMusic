import Foundation

/// 「喜欢」标记：更多控制里的拇指按钮用，存在 UserDefaults。
@MainActor
final class LikeStore {

    static let shared = LikeStore()

    private static let storageKey = "liked.track.ids"
    private let defaults: UserDefaults
    private var liked: Set<String>

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.array(forKey: Self.storageKey) as? [String] ?? []
        self.liked = Set(saved)
    }

    func isLiked(_ id: TrackID) -> Bool {
        liked.contains(id.rawValue)
    }

    /// 切换喜欢状态，返回切换后的值。
    @discardableResult
    func toggle(_ id: TrackID) -> Bool {
        let nowLiked: Bool
        if liked.contains(id.rawValue) {
            liked.remove(id.rawValue)
            nowLiked = false
        } else {
            liked.insert(id.rawValue)
            nowLiked = true
        }
        defaults.set(Array(liked), forKey: Self.storageKey)
        return nowLiked
    }
}
