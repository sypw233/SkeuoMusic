import Foundation

/// 资料库聚合：把各个来源的曲目合并成一份列表，供页面展示。
/// 后续的索引库与封面缓存也挂在这里。
@MainActor
final class LibraryStore {

    private let sources: [TrackSource]

    private(set) var tracks: [Track] = []
    private(set) var lastError: String?

    init(sources: [TrackSource]) {
        self.sources = sources
    }

    func reload() async {
        var result: [Track] = []
        var errors: [String] = []

        for source in sources {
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
}
