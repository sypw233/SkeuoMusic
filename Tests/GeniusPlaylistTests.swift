import XCTest
@testable import SkeuoMusic

final class GeniusPlaylistTests: XCTestCase {

    private func track(
        _ id: String,
        artist: String? = nil,
        album: String? = nil,
        duration: TimeInterval = 200,
        source: TrackSourceKind = .localFile
    ) -> Track {
        Track(
            id: TrackID(rawValue: id),
            title: "Song \(id)",
            artist: artist,
            album: album,
            duration: duration,
            artworkFileName: nil,
            source: source,
            location: "\(id).mp3"
        )
    }

    func testSeedIsFirstAndNotDuplicated() {
        let seed = track("a", artist: "A", album: "X")
        let library = [seed, track("b", artist: "A", album: "X"), track("c", artist: "B", album: "Y")]

        let mix = GeniusPlaylist.make(seed: seed, library: library)

        XCTAssertEqual(mix.first?.id, seed.id)
        XCTAssertEqual(mix.filter { $0.id == seed.id }.count, 1)
    }

    func testSimilarTracksComeFirst() {
        let seed = track("a", artist: "A", album: "X", duration: 200)
        let library = [
            seed,
            track("b", artist: "Z", album: "Z", duration: 500),
            track("c", artist: "A", album: "X", duration: 210),
            track("d", artist: "A", album: "W", duration: 400)
        ]

        let mix = GeniusPlaylist.make(seed: seed, library: library)

        XCTAssertEqual(mix.map(\.id.rawValue), ["a", "c", "d", "b"])
    }

    func testCapsAtTwentyFive() {
        let seed = track("a", artist: "A")
        let library = [seed] + (0..<60).map { track("t\($0)", artist: "A\($0)") }

        let mix = GeniusPlaylist.make(seed: seed, library: library)

        XCTAssertEqual(mix.count, GeniusPlaylist.maxCount)
        XCTAssertEqual(mix.first?.id, seed.id)
    }

    func testEmptyLibraryReturnsSeedOnly() {
        let seed = track("a")

        XCTAssertEqual(GeniusPlaylist.make(seed: seed, library: []).map(\.id.rawValue), ["a"])
    }

    func testResultIsDeterministic() {
        let seed = track("a", artist: "A", album: "X")
        let library = [seed] + (0..<20).map {
            track("t\($0)", artist: "A\($0 % 3)", album: "X\($0 % 2)", duration: 180 + Double($0) * 5)
        }

        XCTAssertEqual(
            GeniusPlaylist.make(seed: seed, library: library).map(\.id.rawValue),
            GeniusPlaylist.make(seed: seed, library: library).map(\.id.rawValue)
        )
    }
}
