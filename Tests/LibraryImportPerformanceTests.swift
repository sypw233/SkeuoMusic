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

    /// 真实文件扫描：往临时目录写 1000 个小 WAV，再走 LocalFileSource 的
    /// 「列目录 → 并行读标签 → 读时长 → 排序」整条链路计时——这才是「1000 首歌 5 秒导完」的真口径。
    func testScanningThousandRealFilesIsUnderFiveSeconds() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("import-perf-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let wav = Self.silentWav(seconds: 0.5, sampleRate: 8000)
        for index in 0..<1000 {
            let url = directory.appendingPathComponent(String(format: "song-%04d.wav", index))
            try wav.write(to: url)
        }

        let source = LocalFileSource(directory: directory)
        let started = Date()
        let tracks = try await source.fetchTracks()
        let elapsed = Date().timeIntervalSince(started)

        print("1000 个真实文件扫描导入耗时：\(String(format: "%.3f", elapsed)) 秒")
        XCTAssertEqual(tracks.count, 1000, "扫描出来的曲目数不对")
        XCTAssertLessThan(elapsed, 5.0, "1000 个真实文件导入超过 5 秒：\(elapsed) 秒")
    }

    /// 诊断用：单个文件的扫描耗时。配合 1000 个文件的总耗时，能看出并行度到底有没有吃满。
    func testSingleFileScanLatency() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("import-latency-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        try Self.silentWav(seconds: 0.5, sampleRate: 8000)
            .write(to: directory.appendingPathComponent("only.wav"))

        let source = LocalFileSource(directory: directory)
        let started = Date()
        let tracks = try await source.fetchTracks()
        let elapsed = Date().timeIntervalSince(started)

        print("单个文件扫描耗时：\(String(format: "%.3f", elapsed)) 秒")
        XCTAssertEqual(tracks.count, 1)
    }

    /// 16 位单声道静音 WAV：AVURLAsset 认得，时长读得出来，体积也小。
    private static func silentWav(seconds: Double, sampleRate: Int) -> Data {
        let frames = Int(seconds * Double(sampleRate))
        let bytesPerSample = 2
        let dataSize = frames * bytesPerSample

        var data = Data()
        func appendASCII(_ text: String) {
            data.append(contentsOf: Array(text.utf8))
        }
        func appendUInt32(_ value: UInt32) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: Array($0)) }
        }
        func appendUInt16(_ value: UInt16) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: Array($0)) }
        }

        appendASCII("RIFF")
        appendUInt32(UInt32(36 + dataSize))
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendUInt32(16)
        appendUInt16(1)
        appendUInt16(1)
        appendUInt32(UInt32(sampleRate))
        appendUInt32(UInt32(sampleRate * bytesPerSample))
        appendUInt16(UInt16(bytesPerSample))
        appendUInt16(16)
        appendASCII("data")
        appendUInt32(UInt32(dataSize))
        data.append(Data(count: dataSize))
        return data
    }
}
