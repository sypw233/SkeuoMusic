import Foundation

enum PlaybackState {
    case idle
    case loading
    case playing
    case paused
}

enum PlaybackEvent {
    case stateChanged(PlaybackState)
    case progress(elapsed: TimeInterval, duration: TimeInterval)
    case trackChanged(Track?)
    case failed(String)
}

/// 播放引擎抽象。界面只依赖它，底层换实现不影响页面。
@MainActor
protocol PlayerEngine: AnyObject {
    var events: AsyncStream<PlaybackEvent> { get }
    var state: PlaybackState { get }
    var currentTrack: Track? { get }

    /// 当前队列里的全部曲目，以及当前曲目在队列中的位置（界面用于“第 n 首，共 m 首”）。
    var queueTracks: [Track] { get }
    var currentIndex: Int? { get }
    var shuffleEnabled: Bool { get }
    var repeatMode: PlaybackQueue.RepeatMode { get }

    func setQueue(_ tracks: [Track], startAt index: Int) async
    func play()
    func pause()
    func seek(to time: TimeInterval)
    func next() async
    func previous() async
    func setShuffle(_ enabled: Bool)
    func setRepeatMode(_ mode: PlaybackQueue.RepeatMode)
}
