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

    private func items(of template: CPListTemplate) -> [CPListItem] {
        (template.sections.first?.items ?? []).compactMap { $0 as? CPListItem }
    }

    func testListTemplateMirrorsLibrary() {
        let template = CarPlayContent.listTemplate(tracks: makeTracks(3)) { _ in }
        XCTAssertEqual(template.sections.count, 1)
        let list = items(of: template)
        XCTAssertEqual(list.count, 3)
        XCTAssertEqual(list.first?.text, "Song 0")
        XCTAssertEqual(list.first?.detailText, "Artist 0")
    }

    func testListTemplateIsCapped() {
        let template = CarPlayContent.listTemplate(tracks: makeTracks(120)) { _ in }
        XCTAssertEqual(items(of: template).count, CarPlayContent.maxItems)
    }

    func testSelectingItemReportsItsIndex() {
        var selected: Int?
        let template = CarPlayContent.listTemplate(tracks: makeTracks(3)) { index in
            selected = index
        }
        let list = items(of: template)
        guard list.count > 2 else {
            return XCTFail("列表里没有第三项")
        }
        list[2].handler?(list[2], {})
        XCTAssertEqual(selected, 2)
    }
}
