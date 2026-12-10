import XCTest
@testable import SkeuoMusic

final class StreamSourceTests: XCTestCase {

    private func makeDefaults() -> UserDefaults {
        let suite = "stream.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    func testAddRejectsNonHTTP() {
        let source = StreamSource(defaults: makeDefaults())
        XCTAssertFalse(source.add(title: "本地文件", url: "ftp://example.com/a.mp3"))
        XCTAssertTrue(source.entries().isEmpty)
    }

    func testAddDerivesTitleFromPath() {
        let source = StreamSource(defaults: makeDefaults())
        XCTAssertTrue(source.add(title: "", url: "https://example.com/audio/song.mp3"))
        XCTAssertEqual(source.entries().first?.title, "song.mp3")
    }

    func testAddManySkipsDuplicates() {
        let source = StreamSource(defaults: makeDefaults())
        XCTAssertEqual(source.addMany(StreamSource.builtInStations), StreamSource.builtInStations.count)
        XCTAssertEqual(source.addMany(StreamSource.builtInStations), 0)
    }

    func testBuiltInStationsAreHTTPS() {
        for station in StreamSource.builtInStations {
            XCTAssertEqual(URL(string: station.url)?.scheme, "https", station.title)
        }
    }

    /// 内置电台要有多个来源：单一电台封了某个地区时还能用。
    func testBuiltInStationsCoverMultipleHosts() {
        let hosts = Set(StreamSource.builtInStations.compactMap { URL(string: $0.url)?.host })
        XCTAssertGreaterThanOrEqual(hosts.count, 3, "内置电台只有一个来源：\(hosts)")
        XCTAssertEqual(StreamSource.builtInStations.count, Set(StreamSource.builtInStations.map(\.url)).count)
    }

    func testParsesM3U() {
        let text = """
        #EXTM3U
        #EXTINF:-1,Radio One
        https://example.com/one.mp3
        https://example.com/two.mp3
        """
        let items = StreamSource.parsePlaylist(text)
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].title, "Radio One")
        XCTAssertEqual(items[0].url, "https://example.com/one.mp3")
        XCTAssertEqual(items[1].title, "two.mp3")
    }

    func testParsesPLS() {
        let text = """
        [playlist]
        File1=https://example.com/a.mp3
        Title1=Station A
        File2=https://example.com/b.mp3
        """
        let items = StreamSource.parsePlaylist(text)
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].title, "Station A")
        XCTAssertEqual(items[1].title, "b.mp3")
    }

    func testDetectsPlaylistURL() {
        XCTAssertTrue(StreamSource.looksLikePlaylist("https://example.com/list.m3u"))
        XCTAssertTrue(StreamSource.looksLikePlaylist("https://example.com/list.M3U8"))
        XCTAssertTrue(StreamSource.looksLikePlaylist("https://example.com/list.pls"))
        XCTAssertFalse(StreamSource.looksLikePlaylist("https://example.com/song.mp3"))
    }
}
