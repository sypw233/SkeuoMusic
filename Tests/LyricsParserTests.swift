import XCTest
@testable import SkeuoMusic

final class LyricsParserTests: XCTestCase {

    func testParsesTimedLines() {
        let raw = """
        [00:12.50]第一行
        [00:20.00]第二行
        """

        let lines = LyricsParser.parse(raw)

        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines[0].time ?? -1, 12.5, accuracy: 0.001)
        XCTAssertEqual(lines[0].text, "第一行")
        XCTAssertEqual(lines[1].time ?? -1, 20.0, accuracy: 0.001)
    }

    func testSortsByTime() {
        let raw = """
        [00:30.00]后面的
        [00:05.00]前面的
        """

        XCTAssertEqual(LyricsParser.parse(raw).map(\.text), ["前面的", "后面的"])
    }

    func testOneLineWithMultipleTimestampsExpands() {
        let lines = LyricsParser.parse("[00:10.00][00:40.00]重复的一句")

        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines.map(\.text), ["重复的一句", "重复的一句"])
        XCTAssertEqual(lines.compactMap(\.time), [10, 40])
    }

    func testSkipsMetadataTags() {
        let raw = """
        [ti:歌名]
        [ar:艺人]
        [00:01.00]正文
        """

        let lines = LyricsParser.parse(raw)

        XCTAssertEqual(lines.map(\.text), ["正文"])
    }

    func testUntimedLyricsAreKeptInOrder() {
        let raw = """
        第一句
        第二句
        """

        let lines = LyricsParser.parse(raw)

        XCTAssertEqual(lines.map(\.text), ["第一句", "第二句"])
        XCTAssertTrue(lines.allSatisfy { $0.time == nil })
    }

    func testCommaDecimalIsAccepted() {
        let lines = LyricsParser.parse("[00:05,25]逗号小数")

        XCTAssertEqual(lines.first?.time ?? -1, 5.25, accuracy: 0.001)
    }
}
