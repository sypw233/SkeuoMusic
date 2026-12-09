import CarPlay
import XCTest
@testable import SkeuoMusic

@MainActor
final class CarPlayContentTests: XCTestCase {

    private func makeTracks(_ count: Int) -> [Track] {
        (0..<count).map { index in
            Track(
                id: TrackID(rawValue: "t\(index)"),
                title: "Song \(index)",
                artist: "Artist \(index)",
                album: nil,
                duration: 1,
                artworkFileName: nil,
                source: .localFile,
                location: "\(index).mp3"
            )
        }
    }

    func testListTemplateMirrorsLibrary() {
        let template = CarPlayContent.listTemplate(tracks: makeTracks(3)) { _ in }
        XCTAssertEqual(template.sections.count, 1)
        let items = template.sections.first?.items ?? []
        XCTAssertEqual(items.count, 3)
        XCTAssertEqual(items.first?.text, "Song 0")
        XCTAssertEqual(items.first?.detailText, "Artist 0")
    }

    func testListTemplateIsCapped() {
        let template = CarPlayContent.listTemplate(tracks: makeTracks(120)) { _ in }
        XCTAssertEqual(template.sections.first?.items.count, CarPlayContent.maxItems)
    }

    func testSelectingItemReportsItsIndex() {
        var selected: Int?
        let template = CarPlayContent.listTemplate(tracks: makeTracks(3)) { index in
            selected = index
        }
        guard let item = template.sections.first?.items[2] else {
            return XCTFail("列表里没有第三项")
        }
        item.handler?(item, {})
        XCTAssertEqual(selected, 2)
    }
}
