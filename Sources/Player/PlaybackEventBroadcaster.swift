import Foundation

/// 播放事件广播器：每个订阅者拿到的都是自己那条流。
///
/// 之前引擎只暴露一条 `AsyncStream`，多个页面同时 `for await` 会互相抢事件——
/// 进度、播放状态随机落到其中一个页面，另一个页面就停在 0:00。
/// 这里给每个订阅者单独开一条流，事件发给所有订阅者。
@MainActor
final class PlaybackEventBroadcaster {

    private var continuations: [UUID: AsyncStream<PlaybackEvent>.Continuation] = [:]

    /// 每次调用返回一条新的流；订阅者结束后自动注销。
    func stream() -> AsyncStream<PlaybackEvent> {
        let id = UUID()
        let stream = AsyncStream<PlaybackEvent> { continuation in
            continuation.onTermination = { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.continuations[id] = nil
                }
            }
            self.continuations[id] = continuation
        }
        return stream
    }

    func send(_ event: PlaybackEvent) {
        for continuation in continuations.values {
            continuation.yield(event)
        }
    }
}
