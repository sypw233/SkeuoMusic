import Foundation

/// 星级评分：按曲目保存到 UserDefaults，对应曲目列表页的评分栏。
@MainActor
final class RatingStore {

    static let shared = RatingStore()

    private let defaults = UserDefaults.standard

    private init() {}

    func rating(for id: TrackID) -> Int {
        defaults.integer(forKey: key(for: id))
    }

    func setRating(_ value: Int, for id: TrackID) {
        defaults.set(value, forKey: key(for: id))
    }

    private func key(for id: TrackID) -> String {
        "rating.\(id.rawValue)"
    }
}
