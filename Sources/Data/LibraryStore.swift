import Foundation

/// 资料库聚合：把各个来源的曲目合并成一份列表，供页面展示。
/// 后续的索引库与封面缓存也挂在这里。
@MainActor
final class LibraryStore {

    private let sources: [TrackSource]
    /// 需要用户明确授权的来源（系统资料库）：只在用户主动要求时才扫描，避免一启动就弹权限框。
    private let onDemandSources: [TrackSource]
    private let presetTracks: [Track]

    private(set) var tracks: [Track] = []
    private(set) var lastError: String?

    init(
        sources: [TrackSource],
        onDemandSources: [TrackSource] = [],
        presetTracks: [Track] = []
    ) {
        self.sources = sources
        self.onDemandSources = onDemandSources
        self.presetTracks = presetTracks
    }

    /// 启动时的常规刷新：只扫不需要授权的来源。
    func reload() async {
        await reload(includingOnDemand: false)
    }

    /// 用户主动点“重新扫描”时调用：连同系统资料库一起扫（会触发系统授权弹窗）。
    func reloadIncludingOnDemand() async {
        await reload(includingOnDemand: true)
    }

    private func reload(includingOnDemand: Bool) async {
        var result: [Track] = presetTracks
        var errors: [String] = []

        let activeSources = includingOnDemand ? sources + onDemandSources : sources
        for source in activeSources {
            do {
                let fetched = try await source.fetchTracks()
                result.append(contentsOf: fetched)
            } catch {
                errors.append(error.localizedDescription)
            }
        }

        tracks = result.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        lastError = errors.isEmpty ? nil : errors.joined(separator: "\n")
    }

    /// 按艺人聚合，字典序排列，供“艺人”页使用。
    func artists() -> [(name: String, tracks: [Track])] {
        var buckets: [String: [Track]] = [:]
        for track in tracks {
            let name = track.artist?.trimmingCharacters(in: .whitespacesAndNewlines)
            buckets[name?.isEmpty == false ? name! : "未知艺人", default: []].append(track)
        }
        return buckets
            .map { (name: $0.key, tracks: $0.value) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// 按专辑聚合，供“专辑”页与播放列表里的专辑入口使用。
    func albums() -> [(name: String, artist: String, tracks: [Track])] {
        var buckets: [String: [Track]] = [:]
        for track in tracks {
            let name = track.album?.trimmingCharacters(in: .whitespacesAndNewlines)
            buckets[name?.isEmpty == false ? name! : "未知专辑", default: []].append(track)
        }
        return buckets
            .map { entry in
                let artist = entry.value.first?.artist ?? "未知艺人"
                return (name: entry.key, artist: artist, tracks: entry.value)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
