import XCTest
@testable import SkeuoMusic

/// 性能要求：1000 首歌 5 秒内导完。这里用 1000 条曲目走真实的 LibraryStore 聚合路径计时。
final class LibraryImportPerformanceTests: XCTestCase {

    private struct StubSource: TrackSource {
        let kind: TrackSourceKind = .localFile
        let count: Int
        func fetchTracks() async throws -> [Track] {
            (0..<count).map { index in
                Track(
                    id: TrackID(rawValue: String(format: "stub-%04d", index)),
                    title: "Song \(index)",
                    artist: "Artist \(index % 120)",
                    album: "Album \(index % 200)",
                    duration: TimeInterval(180 + index % 120),
                    artworkFileName: nil,
                    source: .localFile,
                    location: "song-\(index).mp3"
                )
            }
        }
        func playableAsset(for track: Track) async throws -> PlayableAsset {
            throw NSError(domain: "stub", code: 0)
        }
    }

    @MainActor
    func testImportingThousandTracksIsUnderFiveSeconds() async {
        let store = LibraryStore(sources: [StubSource(count: 1000)])
        let started = Date()
        await store.reload()
        let elapsed = Date().timeIntervalSince(started)

        print("1000 首导入耗时：\(String(format: "%.3f", elapsed)) 秒")
        XCTAssertEqual(store.tracks.count, 1000, "导入后曲目数不对")
        XCTAssertLessThan(elapsed, 5.0, "1000 首歌导入超过 5 秒：\(elapsed) 秒")
    }

    /// 艺人、专辑聚合也跟着一起计时：列表页首次渲染靠它。
    @MainActor
    func testAggregatingThousandTracksIsFast() async {
        let store = LibraryStore(sources: [StubSource(count: 1000)])
        await store.reload()

        let started = Date()
        let artists = store.artists()
        let albums = store.albums()
        let elapsed = Date().timeIntervalSince(started)

        print("1000 首聚合成 艺人/专辑 耗时：\(String(format: "%.3f", elapsed)) 秒")
        XCTAssertEqual(artists.count, 120)
        XCTAssertEqual(albums.count, 200)
        XCTAssertLessThan(elapsed, 1.0, "聚合超过 1 秒：\(elapsed) 秒")
    }
}
