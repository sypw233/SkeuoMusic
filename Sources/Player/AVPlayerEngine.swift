import AVFoundation
import Foundation

/// 基于 AVPlayer 的播放引擎。本地文件、系统资料库与后续流媒体都走同一条路径。
@MainActor
final class AVPlayerEngine: PlayerEngine {

    let events: AsyncStream<PlaybackEvent>
    private(set) var state: PlaybackState = .idle

    var currentTrack: Track? { queue.current }

    var queueTracks: [Track] { queue.tracks }

    var currentIndex: Int? {
        guard let current = queue.current else { return nil }
        return queue.tracks.firstIndex(of: current)
    }

    var shuffleEnabled: Bool { queue.shuffle }

    var repeatMode: PlaybackQueue.RepeatMode { queue.repeatMode }

    private let continuation: AsyncStream<PlaybackEvent>.Continuation
    private let player = AVPlayer()
    private let resolver: TrackSourceResolver
    private var queue = PlaybackQueue()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?

    init(resolver: TrackSourceResolver) {
        var captured: AsyncStream<PlaybackEvent>.Continuation?
        self.events = AsyncStream { captured = $0 }
        self.continuation = captured!
        self.resolver = resolver

        AudioSessionController.activate()
        setupTimeObserver()
    }

    deinit {
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
    }

    func setQueue(_ tracks: [Track], startAt index: Int) async {
        queue.setTracks(tracks, startAt: index)
        await loadCurrent()
    }

    func play() {
        guard player.currentItem != nil else { return }
        player.play()
        setState(.playing)
        refreshNowPlaying()
    }

    func pause() {
        player.pause()
        setState(.paused)
        refreshNowPlaying()
    }

    func seek(to time: TimeInterval) {
        player.seek(to: CMTime(seconds: time, preferredTimescale: 600))
        refreshNowPlaying()
    }

    func next() async {
        guard queue.advance() != nil else { return }
        await loadCurrent()
        play()
    }

    func previous() async {
        let elapsed = player.currentTime().seconds
        if elapsed.isFinite, elapsed > 3 {
            seek(to: 0)
            return
        }
        guard queue.retreat() != nil else { return }
        await loadCurrent()
        play()
    }

    func setShuffle(_ enabled: Bool) {
        queue.shuffle = enabled
    }

    func setRepeatMode(_ mode: PlaybackQueue.RepeatMode) {
        queue.repeatMode = mode
    }

    private func loadCurrent() async {
        guard let track = queue.current else { return }

        continuation.yield(.trackChanged(track))
        setState(.loading)

        guard let source = resolver.source(for: track.source) else {
            continuation.yield(.failed("找不到可用的音乐来源"))
            setState(.idle)
            return
        }

        do {
            let asset = try await source.playableAsset(for: track)
            let item = AVPlayerItem(asset: AVURLAsset(url: asset.url))
            player.replaceCurrentItem(with: item)
            observeEnd(of: item)
            setState(.paused)
            refreshNowPlaying()
            // 立刻推一次进度：播放器的时长可能还没就绪，这时用曲目自带的时长兜底，
            // 否则界面的剩余时间会一直停在 -0:00。
            let itemDuration = item.duration.seconds
            let total = (itemDuration.isFinite && itemDuration > 0) ? itemDuration : track.duration
            if total > 0 {
                continuation.yield(.progress(elapsed: 0, duration: total))
            }
        } catch {
            continuation.yield(.failed(error.localizedDescription))
            setState(.idle)
        }
    }

    private func handleItemEnded() async {
        guard queue.advance() != nil else {
            setState(.paused)
            return
        }
        await loadCurrent()
        play()
    }

    private func setState(_ newState: PlaybackState) {
        state = newState
        continuation.yield(.stateChanged(newState))
    }

    private func refreshNowPlaying() {
        guard let track = queue.current else { return }
        let elapsed = player.currentTime().seconds
        let itemDuration = player.currentItem?.duration.seconds ?? track.duration
        NowPlayingController.shared.update(
            track: track,
            elapsed: elapsed.isFinite ? elapsed : 0,
            duration: itemDuration.isFinite ? itemDuration : track.duration,
            rate: player.rate
        )
    }

    private func observeEnd(of item: AVPlayerItem) {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.handleItemEnded()
            }
        }
    }

    private func setupTimeObserver() {
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self, let item = self.player.currentItem else { return }
                let elapsed = time.seconds
                let itemDuration = item.duration.seconds
                let total = (itemDuration.isFinite && itemDuration > 0)
                    ? itemDuration
                    : (self.queue.current?.duration ?? 0)
                guard elapsed.isFinite, total > 0 else { return }
                self.continuation.yield(.progress(elapsed: max(0, elapsed), duration: total))
            }
        }
    }
}
