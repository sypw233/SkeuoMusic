import AVFoundation
import Foundation

/// 带均衡器的播放引擎。
/// 文件类资源走 AVAudioEngine：AVAudioPlayerNode → AVAudioUnitEQ → 主混音。
/// 流媒体同样接进这条链路：AVPlayerNode（播放 AVPlayerItem）→ AVAudioUnitEQ → 主混音，
/// 所以均衡器预设对本地文件和流媒体都真正作用于声音。
/// 只有当引擎起不来（例如模拟器没有输出设备）时，才退回纯 AVPlayer 保证还能播。
/// 对外仍然是一套事件、一套状态，页面不需要知道当前走的是哪条路径。
@MainActor
final class EqualizerPlayerEngine: PlayerEngine {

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

    // 流媒体路径一：AVPlayerNode 接进引擎（过均衡器）
    private let streamNode = AVPlayerNode()
    private var streamAVPlayer: AVPlayer?
    private var isStreamViaEngine = false

    // 流媒体路径二（兜底）：纯 AVPlayer
    private let streamPlayer = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?

    init(resolver: TrackSourceResolver) {
        var captured: AsyncStream<PlaybackEvent>.Continuation?
        self.events = AsyncStream { captured = $0 }
        self.continuation = captured!
        self.resolver = resolver

        audioEngine.attach(playerNode)
        audioEngine.attach(streamNode)
        audioEngine.attach(eqNode)
        EqualizerController.shared.apply(to: eqNode)

        AudioSessionController.activate()
        setupStreamObservers()
    }

    deinit {
        progressTimer?.invalidate()
        if let timeObserver {
            streamPlayer.removeTimeObserver(timeObserver)
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
    }

    // MARK: - 对外接口

    func setQueue(_ tracks: [Track], startAt index: Int) async {
        queue.setTracks(tracks, startAt: index)
        await loadCurrent()
    }

    func play() {
        if isStreamViaEngine {
            streamNode.play()
            streamAVPlayer?.play()
            setState(.playing)
            refreshNowPlaying()
            return
        }
        if isUsingAudioEngine {
            if audioFile != nil, startEngineIfNeeded() {
                playerNode.play()
                setState(.playing)
                refreshNowPlaying()
                return
            }
            // 均衡器链路起不来（例如模拟器没有输出设备）时退回 AVPlayer，保证还能播。
            if let asset = currentAsset {
                loadStream(asset)
            } else {
                return
            }
        }
        guard streamPlayer.currentItem != nil else { return }
        streamPlayer.play()
        setState(.playing)
        refreshNowPlaying()
    }

    /// 启动音频引擎；失败时换一种接法（让引擎自己协商格式）再试一次。
    private func startEngineIfNeeded() -> Bool {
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
                continuation.yield(.failed("音频引擎启动失败：\(error.localizedDescription)"))
                return false
            }
        }
    }

    func pause() {
        if isStreamViaEngine {
            streamNode.pause()
            streamAVPlayer?.pause()
        } else if isUsingAudioEngine {
            playerNode.pause()
        } else {
            streamPlayer.pause()
        }
        setState(.paused)
        refreshNowPlaying()
    }

    func seek(to time: TimeInterval) {
        if isStreamViaEngine {
            streamAVPlayer?.seek(to: CMTime(seconds: time, preferredTimescale: 600))
            refreshNowPlaying()
            return
        }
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
        continuation.yield(.trackChanged(track))
        setState(.loading)

        guard let source = resolver.source(for: track.source) else {
            continuation.yield(.failed("找不到可用的音乐来源"))
            setState(.idle)
            return
        }

        do {
            let asset = try await source.playableAsset(for: track)
            currentAsset = asset
            if !asset.isStreaming, let file = try? AVAudioFile(forReading: asset.url) {
                load(file: file)
            } else {
                loadStream(asset)
            }
            setState(.paused)
            refreshNowPlaying()
            // 立刻推一次进度：播放器时长可能还没就绪，先用曲目自带的时长兜底。
            let total = currentDuration() ?? track.duration
            if total > 0 {
                continuation.yield(.progress(elapsed: 0, duration: total))
            }
        } catch {
            continuation.yield(.failed(error.localizedDescription))
            setState(.idle)
        }
    }

    private func load(file: AVAudioFile) {
        stopStream()
        stopStreamNode()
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
            if let asset = currentAsset { loadStream(asset) }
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
                      !self.isStreamViaEngine,
                      self.audioEngine.isRunning else { return }
                await self.handleItemEnded()
            }
        }
    }

    private func loadStream(_ asset: PlayableAsset) {
        stopAudioEngine()
        stopStreamNode()
        isUsingAudioEngine = false

        if loadStreamViaEngine(asset) { return }

        isStreamViaEngine = false
        var options: [String: Any] = [:]
        if !asset.headers.isEmpty {
            options["AVURLAssetHTTPHeaderFieldsKey"] = asset.headers
        }
        let item = AVPlayerItem(asset: AVURLAsset(url: asset.url, options: options))
        item.preferredForwardBufferDuration = 8
        streamPlayer.replaceCurrentItem(with: item)
        observeEnd(of: item)
    }

    /// 把流媒体接进 AVAudioEngine：AVPlayerNode → 均衡器 → 主混音。
    /// 成功返回 true；引擎起不来就返回 false，由调用方退回纯 AVPlayer。
    private func loadStreamViaEngine(_ asset: PlayableAsset) -> Bool {
        audioEngine.stop()
        audioEngine.disconnectNodeOutput(playerNode)
        audioEngine.disconnectNodeOutput(streamNode)
        audioEngine.disconnectNodeOutput(eqNode)
        audioEngine.connect(streamNode, to: eqNode, format: nil)
        audioEngine.connect(eqNode, to: audioEngine.mainMixerNode, format: nil)
        EqualizerController.shared.apply(to: eqNode)

        guard startEngineIfNeeded() else { return false }

        var options: [String: Any] = [:]
        if !asset.headers.isEmpty {
            options["AVURLAssetHTTPHeaderFieldsKey"] = asset.headers
        }
        let item = AVPlayerItem(asset: AVURLAsset(url: asset.url, options: options))
        item.preferredForwardBufferDuration = 8
        let player = AVPlayer(playerItem: item)
        streamNode.player = player
        streamAVPlayer = player
        isStreamViaEngine = true
        observeEnd(of: item)
        startProgressTimer()
        return true
    }

    private func stopStreamNode() {
        streamNode.stop()
        streamNode.player = nil
        streamAVPlayer?.pause()
        streamAVPlayer = nil
        isStreamViaEngine = false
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
        continuation.yield(.stateChanged(newState))
    }

    // MARK: - 时间

    private func currentElapsed() -> TimeInterval {
        if isStreamViaEngine {
            let seconds = streamAVPlayer?.currentTime().seconds ?? 0
            return seconds.isFinite ? max(0, seconds) : 0
        }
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

    private func currentDuration() -> TimeInterval? {
        if isUsingAudioEngine, let file = audioFile {
            return Double(file.length) / file.processingFormat.sampleRate
        }
        if isStreamViaEngine, let item = streamAVPlayer?.currentItem {
            let seconds = item.duration.seconds
            if seconds.isFinite, seconds > 0 { return seconds }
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
        let total = currentDuration() ?? queue.current?.duration ?? 0
        guard total > 0 else { return }
        continuation.yield(.progress(elapsed: min(currentElapsed(), total), duration: total))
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
                guard let self, !self.isUsingAudioEngine, !self.isStreamViaEngine else { return }
                self.emitProgress()
            }
        }
    }
}
