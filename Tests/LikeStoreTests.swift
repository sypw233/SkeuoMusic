import XCTest
@testable import SkeuoMusic

@MainActor
final class LikeStoreTests: XCTestCase {

    private let suiteName = "like-store-tests"

    private func makeStore() -> LikeStore {
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return LikeStore(defaults: defaults)
    }

    func testToggleFlipsAndPersists() {
        let store = makeStore()
        let id = TrackID(rawValue: "t1")

        XCTAssertFalse(store.isLiked(id))
        XCTAssertTrue(store.toggle(id))
        XCTAssertTrue(store.isLiked(id))

        // 换一个实例读同一个 defaults：标记要能持久化。
        let defaults = UserDefaults(suiteName: suiteName)!
        XCTAssertTrue(LikeStore(defaults: defaults).isLiked(id), "喜欢标记没有持久化")

        XCTAssertFalse(store.toggle(id))
        XCTAssertFalse(store.isLiked(id))
    }

    func testTracksAreIndependent() {
        let store = makeStore()
        let first = TrackID(rawValue: "t1")
        let second = TrackID(rawValue: "t2")

        store.toggle(first)

        XCTAssertTrue(store.isLiked(first))
        XCTAssertFalse(store.isLiked(second))
    }
}
