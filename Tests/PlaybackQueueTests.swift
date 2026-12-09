import XCTest
@testable import SkeuoMusic

final class PlaybackQueueTests: XCTestCase {

    private func makeTracks(_ count: Int) -> [Track] {
        (0..<count).map { index in
            Track(
                id: TrackID(rawValue: "t\(index)"),
                title: "Song \(index)",
                artist: nil,
                album: nil,
                duration: 1,
                artworkFileName: nil,
                source: .localFile,
                location: "\(index).mp3"
            )
        }
    }

    func testAdvanceStopsAtEndWhenRepeatOff() {
        var queue = PlaybackQueue()
        queue.setTracks(makeTracks(2), startAt: 0)

        XCTAssertEqual(queue.current?.id, TrackID(rawValue: "t0"))
        XCTAssertEqual(queue.advance()?.id, TrackID(rawValue: "t1"))
        XCTAssertNil(queue.advance())
    }

    func testRepeatAllWrapsToFirstTrack() {
        var queue = PlaybackQueue()
        queue.setTracks(makeTracks(2), startAt: 1)
        queue.repeatMode = .all

        XCTAssertEqual(queue.advance()?.id, TrackID(rawValue: "t0"))
    }

    func testRepeatOneStaysOnCurrentTrack() {
        var queue = PlaybackQueue()
        queue.setTracks(makeTracks(3), startAt: 1)
        queue.repeatMode = .one

        XCTAssertEqual(queue.advance()?.id, TrackID(rawValue: "t1"))
    }

    func testRetreatStopsAtFirstWhenRepeatOff() {
        var queue = PlaybackQueue()
        queue.setTracks(makeTracks(2), startAt: 0)

        XCTAssertEqual(queue.retreat()?.id, TrackID(rawValue: "t0"))
    }

    func testStartAtSelectsRequestedTrack() {
        var queue = PlaybackQueue()
        queue.setTracks(makeTracks(5), startAt: 3)

        XCTAssertEqual(queue.current?.id, TrackID(rawValue: "t3"))
    }

    func testShuffleKeepsCurrentTrackAndAllTracks() {
        var queue = PlaybackQueue()
        queue.setTracks(makeTracks(10), startAt: 4)
        let before = queue.current

        queue.shuffle = true

        XCTAssertEqual(queue.current, before)
        XCTAssertEqual(queue.orderCount, 10)
    }

    func testEmptyQueueHasNoCurrentTrack() {
        var queue = PlaybackQueue()
        queue.setTracks([], startAt: 0)

        XCTAssertNil(queue.current)
        XCTAssertNil(queue.advance())
        XCTAssertNil(queue.retreat())
    }
}
