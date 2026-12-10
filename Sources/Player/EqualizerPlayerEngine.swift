import AVFoundation
import Foundation

/// 带均衡器的播放引擎。
/// 文件类资源走 AVAudioEngine：AVAudioPlayerNode → AVAudioUnitEQ → 主混音。
/// 流媒体也接进这条链路：先把有明确长度的网络音频缓存成临时文件，
/// 再按文件走 AVAudioPlayerNode → AVAudioUnitEQ → 主混音，所以均衡器预设对流媒体同样真正作用于声音。
/// 直播电台没法缓存，退回纯 AVPlayer（不过均衡器），保证马上能听。
/// 只有当引擎起不来（例如模拟器没有输出设备）时，才退回纯 AVPlayer 保证还能播。
/// 对外仍然是一套事件、一套状态，页面不需要知道当前走的是哪条路径。
@MainActor
final class EqualizerPlayerEngine: PlayerEngine {

    /// 每次访问返回一条新的流（多播）：多个页面同时订阅都能收到全部事件。
    var events: AsyncStream<PlaybackEvent> { broadcaster.stream() }
    private(set) var state: PlaybackState = .idle

    var currentTrack: Track? { queue.current }

    var queueTracks: [Track] { queue.tracks }

    var currentIndex: Int? {
        guard let current = queue.current else { return nil }
        return queue.tracks.firstIndex(of: current)
    }

    var shuffleEnabled: Bool { queue.shuffle }

    var repeatMode: PlaybackQueue.RepeatMode { queue.repeatMode }

    private let broadcaster = PlaybackEventBroadcaster()
    private let resolver: TrackSourceResolver
    private var queue = PlaybackQueue()

    // 文件路径：AVAudioEngine + 均衡器
    private let audioEngine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let eqNode = AVAudioUnitEQ(numberOfBands: EqualizerBands.frequencies.count)
    private var audioFile: AVAudioFile?
    private var currentAsset: PlayableAsset?
    private var isUsingAudioEngine = false
    /// 每次加载新曲目 +1：旧曲目的结束回调迟到时靠它丢弃，避免串台。
    private var loadGeneration = 0
    /// 当前调度片段的起点（秒），用于把节点时间换算成曲内时间。
    private var segmentStart: TimeInterval = 0
    private var progressTimer: Timer?

    // 流媒体：缓存成临时文件后走上面的文件路径（过均衡器）；缓存不了时用纯 AVPlayer
    private var streamCacheURLs: [URL] = []
    private let streamPlayer = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?

    init(resolver: TrackSourceResolver) {
        self.resolver = resolver

        audioEngine.attach(playerNode)
        audioEngine.attach(eqNode)
        EqualizerController.shared.apply(to: eqNode)

        // 音频会话推迟到第一次播放时再激活（见 AudioSessionController.activateIfNeeded）。
        setupStreamObservers()
    }

    deinit {
        for url in streamCacheURLs {
            try? FileManager.default.removeItem(at: url)
        }
        progressTimer?.invalidate()
        if let timeObserver {
            streamPlayer.removeTimeObserver(timeObserver)
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        statusObservation?.invalidate()
    }

    // MARK: - 对外接口

    func setQueue(_ tracks: [Track], startAt index: Int) async {
        queue.setTracks(tracks, startAt: index)
        await loadCurrent()
    }

    func play() {
        if isUsingAudioEngine {
            if audioFile != nil, startEngineIfNeeded() {
                playerNode.play()
                setState(.playing)
                refreshNowPlaying()
                return
            }
            // 均衡器链路起不来（例如模拟器没有输出设备）时退回 AVPlayer，保证还能播。
            guard let asset = currentAsset else { return }
            Task { @MainActor in
                await self.loadStream(asset, allowCache: false)
                self.playStreamPlayer()
            }
            return
        }
        playStreamPlayer()
    }

    private func playStreamPlayer() {
        guard streamPlayer.currentItem != nil else { return }
        streamPlayer.play()
        setState(.playing)
        refreshNowPlaying()
    }

    /// 启动音频引擎；失败时换一种接法（让引擎自己协商格式）再试一次。
    private func startEngineIfNeeded() -> Bool {
        AudioSessionController.activateIfNeeded()
        if audioEngine.isRunning { return true }
        do {
            try audioEngine.start()
            return true
        } catch {
            audioEngine.disconnectNodeOutput(playerNode)
            audioEngine.disconnectNodeOutput(eqNode)
            audioEngine.connect(playerNode, to: eqNode, format: nil)
            audioEngine.connect(eqNode, to: audioEngine.mainMixerNode, format: nil)
            do {
                try audioEngine.start()
                return true
            } catch {
                broadcaster.send(.failed("音频引擎启动失败：\(error.localizedDescription)"))
                return false
            }
        }
    }

    func pause() {
        if isUsingAudioEngine {
            playerNode.pause()
        } else {
            streamPlayer.pause()
        }
        setState(.paused)
        refreshNowPlaying()
    }

    func seek(to time: TimeInterval) {
        if isUsingAudioEngine {
            guard let file = audioFile else { return }
            let sampleRate = file.processingFormat.sampleRate
            let frame = AVAudioFramePosition(max(0, time) * sampleRate)
            guard frame < file.length else { return }
            schedule(file: file, from: frame)
            if state == .playing { playerNode.play() }
        } else {
            streamPlayer.seek(to: CMTime(seconds: time, preferredTimescale: 600))
        }
        refreshNowPlaying()
    }

    func next() async {
        guard queue.advance() != nil else { return }
        await loadCurrent()
        play()
    }

    func previous() async {
        if currentElapsed() > 3 {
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

    /// 均衡器预设变了：立刻重新应用到节点，正在播放的声音马上改变。
    func applyEqualizer() {
        EqualizerController.shared.apply(to: eqNode)
    }

    // MARK: - 加载

    private func loadCurrent() async {
        guard let track = queue.current else { return }

        loadGeneration += 1
        broadcaster.send(.trackChanged(track))
        setState(.loading)

        guard let source = resolver.source(for: track.source) else {
            broadcaster.send(.failed("找不到可用的音乐来源"))
            setState(.idle)
            return
        }

        do {
            let asset = try await source.playableAsset(for: track)
            currentAsset = asset
            if !asset.isStreaming, let file = try? AVAudioFile(forReading: asset.url) {
                await load(file: file)
            } else {
                await loadStream(asset)
            }
            setState(.paused)
            refreshNowPlaying()
            // 立刻推一次进度：播放器时长可能还没就绪，先用曲目自带的时长兜底。
            if isLiveStream {
                broadcaster.send(.progress(elapsed: 0, duration: 0))
            } else {
                let total = currentDuration() ?? track.duration
                if total > 0 {
                    broadcaster.send(.progress(elapsed: 0, duration: total))
                }
            }
        } catch {
            broadcaster.send(.failed(error.localizedDescription))
            setState(.idle)
        }
    }

    private func load(file: AVAudioFile) async {
        stopStream()
        audioFile = file
        isUsingAudioEngine = true

        playerNode.stop()
        audioEngine.stop()
        audioEngine.disconnectNodeOutput(playerNode)
        audioEngine.disconnectNodeOutput(eqNode)
        audioEngine.connect(playerNode, to: eqNode, format: file.processingFormat)
        audioEngine.connect(eqNode, to: audioEngine.mainMixerNode, format: file.processingFormat)
        EqualizerController.shared.apply(to: eqNode)

        guard startEngineIfNeeded() else {
            // 均衡器链路不可用：退回 AVPlayer，功能不因此不可用。
            if let asset = currentAsset { await loadStream(asset, allowCache: false) }
            return
        }

        schedule(file: file, from: 0)
        startProgressTimer()
    }

    private func schedule(file: AVAudioFile, from frame: AVAudioFramePosition) {
        playerNode.stop()
        let remaining = file.length - frame
        guard remaining > 0 else { return }
        segmentStart = Double(frame) / file.processingFormat.sampleRate
        let generation = loadGeneration
        playerNode.scheduleSegment(
            file,
            startingFrame: frame,
            frameCount: AVAudioFrameCount(remaining),
            at: nil,
            completionCallbackType: .dataPlayedBack
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self,
                      self.loadGeneration == generation,
                      self.isUsingAudioEngine,
                      self.audioEngine.isRunning else { return }
                await self.handleItemEnded()
            }
        }
    }

    /// 流媒体：先试着缓存成文件走均衡器链路；缓存不了（直播电台 / 超时）就退回纯 AVPlayer。
    private func loadStream(_ asset: PlayableAsset, allowCache: Bool = true) async {
        stopAudioEngine()
        stopStream()
        clearStreamCache()
        isUsingAudioEngine = false

        if allowCache, let cached = await StreamCache.fetch(asset),
           let file = try? AVAudioFile(forReading: cached) {
            streamCacheURLs.append(cached)
            await load(file: file)
            return
        }

        var options: [String: Any] = [:]
        if !asset.headers.isEmpty {
            options["AVURLAssetHTTPHeaderFieldsKey"] = asset.headers
        }
        let item = AVPlayerItem(asset: AVURLAsset(url: asset.url, options: options))
        item.preferredForwardBufferDuration = 8
        streamPlayer.replaceCurrentItem(with: item)
        observeEnd(of: item)
        observeStatus(of: item)
    }

    /// 流媒体地址播不了时 AVPlayer 只会把 item 标成 failed、不会发通知，
    /// 所以这里直接盯状态：一旦失败就把原因抛给界面，页面不再僵在假进度上。
    private func observeStatus(of item: AVPlayerItem) {
        statusObservation?.invalidate()
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            let reason = Self.failureReason(of: item)
            Task { @MainActor [weak self] in
                self?.handleStreamFailure(reason: reason)
            }
        }
    }

    private nonisolated static func failureReason(of item: AVPlayerItem) -> String {
        (item.error as NSError?)?.localizedDescription ?? "这个地址播不了"
    }

    private func handleStreamFailure(reason: String) {
        guard !isUsingAudioEngine else { return }
        broadcaster.send(.failed("流媒体播放失败：\(reason)"))
        streamPlayer.pause()
        setState(.idle)
    }

    private func clearStreamCache() {
        for url in streamCacheURLs {
            try? FileManager.default.removeItem(at: url)
        }
        streamCacheURLs.removeAll()
    }

    private func stopAudioEngine() {
        progressTimer?.invalidate()
        progressTimer = nil
        playerNode.stop()
        audioEngine.stop()
        audioFile = nil
    }

    private func stopStream() {
        streamPlayer.pause()
        streamPlayer.replaceCurrentItem(with: nil)
        statusObservation?.invalidate()
        statusObservation = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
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
        broadcaster.send(.stateChanged(newState))
    }

    // MARK: - 时间

    private func currentElapsed() -> TimeInterval {
        if isUsingAudioEngine {
            guard let nodeTime = playerNode.lastRenderTime,
                  nodeTime.isSampleTimeValid,
                  let playerTime = playerNode.playerTime(forNodeTime: nodeTime) else {
                return segmentStart
            }
            return segmentStart + max(0, Double(playerTime.sampleTime) / playerTime.sampleRate)
        }
        let seconds = streamPlayer.currentTime().seconds
        return seconds.isFinite ? max(0, seconds) : 0
    }

    /// 直播电台：走纯 AVPlayer 且拿不到有限时长。
    private var isLiveStream: Bool {
        guard !isUsingAudioEngine, let item = streamPlayer.currentItem else { return false }
        let seconds = item.duration.seconds
        return !seconds.isFinite || seconds <= 0
    }

    private func currentDuration() -> TimeInterval? {
        if isUsingAudioEngine, let file = audioFile {
            return Double(file.length) / file.processingFormat.sampleRate
        }
        if let item = streamPlayer.currentItem {
            let seconds = item.duration.seconds
            if seconds.isFinite, seconds > 0 { return seconds }
        }
        return nil
    }

    private func startProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.emitProgress()
            }
        }
    }

    private func emitProgress() {
        guard state == .playing || state == .paused else { return }
        // 兜底：KVO 没接住时（例如 item 是后来才换成失败的），每半秒再看一眼。
        if !isUsingAudioEngine, let item = streamPlayer.currentItem, item.status == .failed {
            handleStreamFailure(reason: Self.failureReason(of: item))
            return
        }
        if isLiveStream {
            broadcaster.send(.progress(elapsed: currentElapsed(), duration: 0))
            return
        }
        let total = currentDuration() ?? queue.current?.duration ?? 0
        guard total > 0 else { return }
        broadcaster.send(.progress(elapsed: min(currentElapsed(), total), duration: total))
    }

    private func refreshNowPlaying() {
        guard let track = queue.current else { return }
        let total = currentDuration() ?? track.duration
        let isPlaying = state == .playing
        NowPlayingController.shared.update(
            track: track,
            elapsed: currentElapsed(),
            duration: total,
            rate: isPlaying ? 1 : 0
        )
    }

    // MARK: - 流媒体观察

    private func observeEnd(of item: AVPlayerItem) {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        let generation = loadGeneration
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.loadGeneration == generation else { return }
                await self.handleItemEnded()
            }
        }
    }

    private func setupStreamObservers() {
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserver = streamPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, !self.isUsingAudioEngine else { return }
                self.emitProgress()
            }
        }
    }
}
