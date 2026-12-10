import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// 流媒体缓存：把「有明确长度」的网络音频下载成临时文件，
/// 这样它就能和本地文件一样走「AVAudioPlayerNode → 均衡器 → 主混音」这条链路。
///
/// 直播电台（永远下载不完）或者下载超时都返回 nil，调用方退回纯 AVPlayer，
/// 保证「马上能听」这件事不被均衡器链路拖住。
enum StreamCache {

    /// 下载并返回本地临时文件地址；直播流 / 出错 / 超时返回 nil。
    static func fetch(_ asset: PlayableAsset, timeout: TimeInterval = 2.0) async -> URL? {
        var request = URLRequest(url: asset.url)
        for (key, value) in asset.headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        request.timeoutInterval = timeout

        do {
            return try await withThrowingTaskGroup(of: URL?.self, returning: URL?.self) { group in
                group.addTask { try await download(request) }
                group.addTask {
                    try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                    return nil
                }
                guard let first = try await group.next() else { return nil }
                group.cancelAll()
                return first
            }
        } catch {
            return nil
        }
    }

    private static func download(_ request: URLRequest) async throws -> URL? {
        let (temporaryURL, response) = try await URLSession.shared.download(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            return nil
        }
        let ext = request.url?.pathExtension ?? ""
        let suffix = ext.isEmpty ? "mp3" : ext
        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("skeuo-stream-\(UUID().uuidString).\(suffix)")
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.moveItem(at: temporaryURL, to: destination)
        return destination
    }
}
