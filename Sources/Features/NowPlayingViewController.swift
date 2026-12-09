import AVFoundation
import AVKit
import MediaPlayer
import UIKit

/// 正在播放页（按定稿设计稿）：
/// 顶部三行标题栈导航栏；专辑封面通宽；封面下方是深灰亮面控制带（上一首 / 暂停 / 下一首 / AirPlay）
/// 与音量滑块。轻点封面切换“更多控制”面板：搓擦条、时间、曲目序号与重复 / Genius / 随机。
@MainActor
final class NowPlayingViewController: SkeuoViewController {

    private let engine: PlayerEngine

    private let navBar = SkeuoNavigationBar(
        title: "",
        showsBack: true,
        barHeight: SkeuoTheme.Metrics.playerNavBarHeight
    )
    private let morePanel = SkeuoGradientView(
        colors: [SkeuoTheme.Color.morePanelTop, SkeuoTheme.Color.morePanelBottom]
    )
    private let indexLabel = UILabel()
    private let elapsedLabel = UILabel()
    private let remainingLabel = UILabel()
    private let progressSlider = SkeuoSlider(trackHeight: 10, thumbSize: 22)
    private let repeatButton = SkeuoButton(icon: .repeatAll, style: .plain, iconSize: 26)
    private let geniusButton = SkeuoButton(icon: .genius, style: .plain, iconSize: 34)
    private let shuffleButton = SkeuoButton(icon: .shuffle, style: .plain, iconSize: 28)

    private let artworkView = UIImageView()
    private let messageLabel = UILabel()
    private let controlBand = SkeuoGradientView(
        colors: [SkeuoTheme.Color.controlBandTop, SkeuoTheme.Color.controlBandBottom]
    )
    private let bandHighlight = UIView()
    private let previousButton = SkeuoButton(icon: .previous, style: .plain, iconSize: 44)
    private let playPauseButton = SkeuoButton(icon: .play, style: .plain, iconSize: 44)
    private let nextButton = SkeuoButton(icon: .next, style: .plain, iconSize: 44)
    private let airplayButton = SkeuoButton(icon: .airplay, style: .plain, iconSize: 44)
    private let routePicker = AVRoutePickerView()
    private let volumeArea = UIView()
    private let volumeMinIcon = UIImageView()
    private let volumeMaxIcon = UIImageView()
    private let volumeSlider = SkeuoSlider(trackHeight: 14, thumbSize: 30)
    private let systemVolumeView = MPVolumeView(frame: .zero)

    private var morePanelHeightConstraint: NSLayoutConstraint?
    private var artworkWidthConstraint: NSLayoutConstraint?
    private var artworkHeightConstraint: NSLayoutConstraint?
    private var showsMoreControls = false
    private var isScrubbing = false
    private var eventTask: Task<Void, Never>?
    private var artworkTask: Task<Void, Never>?
    private var volumeObservation: NSKeyValueObservation?
    private weak var systemVolumeSlider: UISlider?

    init(engine: PlayerEngine) {
        self.engine = engine
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        eventTask?.cancel()
        artworkTask?.cancel()
        volumeObservation?.invalidate()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = SkeuoTheme.Color.nowPlayingBase

        setupLayout()
        setupActions()
        bindSystemVolume()
        bindEngine()
        refreshFromEngine()

        navBar.setActionIcon(.list)
        navBar.onBack = { [weak self] in
            self?.dismiss(animated: true)
        }
        navBar.onAction = { [weak self] in
            self?.presentTrackList()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if systemVolumeSlider == nil {
            systemVolumeSlider = findSlider(in: systemVolumeView)
            systemVolumeSlider?.addTarget(self, action: #selector(handleSystemVolumeChanged), for: .valueChanged)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        let panelHeight = showsMoreControls ? SkeuoTheme.Metrics.morePanelHeight : 0
        let reserve: CGFloat = 10 + 38 + view.safeAreaInsets.bottom + 8
        let available = view.bounds.height
            - view.safeAreaInsets.top
            - SkeuoTheme.Metrics.playerNavBarHeight
            - panelHeight
            - SkeuoTheme.Metrics.controlBandHeight
            - reserve
        // 定稿设计稿里封面是通宽的：宽度铺满屏幕，高度占满导航栏与控制带之间的空间。
        artworkWidthConstraint?.constant = view.bounds.width
        artworkHeightConstraint?.constant = max(120, available)
    }

    // MARK: - 布局

    private func setupLayout() {
        navBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(navBar)

        morePanel.translatesAutoresizingMaskIntoConstraints = false
        morePanel.isHidden = true
        morePanel.clipsToBounds = true
        view.addSubview(morePanel)

        indexLabel.font = SkeuoTheme.Font.indexLabel()
        indexLabel.textColor = SkeuoTheme.Color.textOnDark
        indexLabel.textAlignment = .center
        indexLabel.translatesAutoresizingMaskIntoConstraints = false
        morePanel.addSubview(indexLabel)

        for label in [elapsedLabel, remainingLabel] {
            label.font = SkeuoTheme.Font.timeLabel()
            label.textColor = SkeuoTheme.Color.textOnDark
            label.translatesAutoresizingMaskIntoConstraints = false
            morePanel.addSubview(label)
        }
        elapsedLabel.textAlignment = .left
        remainingLabel.textAlignment = .right
        elapsedLabel.text = "0:00"
        remainingLabel.text = "-0:00"

        progressSlider.translatesAutoresizingMaskIntoConstraints = false
        morePanel.addSubview(progressSlider)

        let iconRow = UIStackView(arrangedSubviews: [repeatButton, geniusButton, shuffleButton])
        iconRow.axis = .horizontal
        iconRow.distribution = .equalCentering
        iconRow.translatesAutoresizingMaskIntoConstraints = false
        morePanel.addSubview(iconRow)

        artworkView.contentMode = .scaleAspectFill
        artworkView.clipsToBounds = true
        artworkView.isUserInteractionEnabled = true
        artworkView.isAccessibilityElement = true
        artworkView.accessibilityIdentifier = "artwork"
        artworkView.accessibilityLabel = "专辑封面"
        artworkView.accessibilityTraits = .button
        artworkView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(artworkView)

        messageLabel.font = SkeuoTheme.Font.rowDetail()
        messageLabel.textColor = SkeuoTheme.Color.textOnDarkSecondary
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.isHidden = true
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        artworkView.addSubview(messageLabel)

        controlBand.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(controlBand)

        bandHighlight.backgroundColor = SkeuoTheme.Color.controlBandHighlight
        bandHighlight.translatesAutoresizingMaskIntoConstraints = false
        controlBand.addSubview(bandHighlight)

        let bandGlow = SkeuoGlowView(color: UIColor.white.withAlphaComponent(0.3))
        bandGlow.translatesAutoresizingMaskIntoConstraints = false
        controlBand.addSubview(bandGlow)

        let transportRow = UIStackView(arrangedSubviews: [
            previousButton, playPauseButton, nextButton, airplayButton
        ])
        transportRow.axis = .horizontal
        transportRow.distribution = .equalCentering
        transportRow.translatesAutoresizingMaskIntoConstraints = false
        controlBand.addSubview(transportRow)

        // AirPlay：系统路由选择器叠在自绘按钮上，外观由我们控制，点击仍然走系统选择器。
        routePicker.translatesAutoresizingMaskIntoConstraints = false
        routePicker.alpha = 0.02
        view.addSubview(routePicker)

        volumeArea.backgroundColor = SkeuoTheme.Color.nowPlayingBase
        volumeArea.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(volumeArea)

        volumeSlider.translatesAutoresizingMaskIntoConstraints = false
        volumeArea.addSubview(volumeSlider)

        // 音量条两端的喇叭图标：iOS 5 的音量条就是小喇叭 + 滑块 + 大喇叭。
        for (icon, size) in [(volumeMinIcon, CGFloat(18)), (volumeMaxIcon, CGFloat(26))] {
            icon.image = SkeuoIcon.image(.speaker, size: size)
            icon.tintColor = SkeuoTheme.Color.textOnDarkSecondary
            icon.contentMode = .scaleAspectFit
            icon.translatesAutoresizingMaskIntoConstraints = false
            volumeArea.addSubview(icon)
        }

        let panelHeight = morePanel.heightAnchor.constraint(equalToConstant: 0)
        panelHeight.isActive = true
        morePanelHeightConstraint = panelHeight

        let artworkWidth = artworkView.widthAnchor.constraint(equalToConstant: 320)
        artworkWidth.isActive = true
        artworkWidthConstraint = artworkWidth

        let artworkHeight = artworkView.heightAnchor.constraint(equalToConstant: 320)
        artworkHeight.isActive = true
        artworkHeightConstraint = artworkHeight

        NSLayoutConstraint.activate([
            navBar.topAnchor.constraint(equalTo: view.topAnchor),
            navBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            navBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            navBar.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: SkeuoTheme.Metrics.playerNavBarHeight
            ),

            morePanel.topAnchor.constraint(equalTo: navBar.bottomAnchor),
            morePanel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            morePanel.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            indexLabel.topAnchor.constraint(equalTo: morePanel.topAnchor, constant: 12),
            indexLabel.centerXAnchor.constraint(equalTo: morePanel.centerXAnchor),

            elapsedLabel.leadingAnchor.constraint(equalTo: morePanel.leadingAnchor, constant: 14),
            elapsedLabel.topAnchor.constraint(equalTo: indexLabel.bottomAnchor, constant: 10),
            elapsedLabel.widthAnchor.constraint(equalToConstant: 56),

            remainingLabel.trailingAnchor.constraint(equalTo: morePanel.trailingAnchor, constant: -14),
            remainingLabel.topAnchor.constraint(equalTo: elapsedLabel.topAnchor),
            remainingLabel.widthAnchor.constraint(equalToConstant: 56),

            progressSlider.leadingAnchor.constraint(equalTo: elapsedLabel.trailingAnchor, constant: 8),
            progressSlider.trailingAnchor.constraint(equalTo: remainingLabel.leadingAnchor, constant: -8),
            progressSlider.centerYAnchor.constraint(equalTo: elapsedLabel.centerYAnchor),
            progressSlider.heightAnchor.constraint(equalToConstant: 30),

            iconRow.topAnchor.constraint(equalTo: elapsedLabel.bottomAnchor, constant: 4),
            iconRow.leadingAnchor.constraint(equalTo: morePanel.leadingAnchor, constant: 62),
            iconRow.trailingAnchor.constraint(equalTo: morePanel.trailingAnchor, constant: -62),
            iconRow.heightAnchor.constraint(equalToConstant: 32),

            artworkView.topAnchor.constraint(equalTo: morePanel.bottomAnchor),
            artworkView.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            messageLabel.centerXAnchor.constraint(equalTo: artworkView.centerXAnchor),
            messageLabel.centerYAnchor.constraint(equalTo: artworkView.centerYAnchor),
            messageLabel.leadingAnchor.constraint(equalTo: artworkView.leadingAnchor, constant: 24),
            messageLabel.trailingAnchor.constraint(equalTo: artworkView.trailingAnchor, constant: -24),

            controlBand.topAnchor.constraint(equalTo: artworkView.bottomAnchor),
            controlBand.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            controlBand.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            controlBand.heightAnchor.constraint(equalToConstant: SkeuoTheme.Metrics.controlBandHeight),

            bandHighlight.topAnchor.constraint(equalTo: controlBand.topAnchor),
            bandHighlight.leadingAnchor.constraint(equalTo: controlBand.leadingAnchor),
            bandHighlight.trailingAnchor.constraint(equalTo: controlBand.trailingAnchor),
            bandHighlight.heightAnchor.constraint(equalToConstant: 1),

            bandGlow.topAnchor.constraint(equalTo: controlBand.topAnchor),
            bandGlow.centerXAnchor.constraint(equalTo: controlBand.centerXAnchor),
            bandGlow.widthAnchor.constraint(equalTo: controlBand.widthAnchor, multiplier: 0.5),
            bandGlow.heightAnchor.constraint(equalTo: controlBand.heightAnchor, multiplier: 0.5),

            transportRow.centerYAnchor.constraint(equalTo: controlBand.centerYAnchor),
            transportRow.leadingAnchor.constraint(equalTo: controlBand.leadingAnchor, constant: 26),
            transportRow.trailingAnchor.constraint(equalTo: controlBand.trailingAnchor, constant: -26),

            routePicker.topAnchor.constraint(equalTo: airplayButton.topAnchor),
            routePicker.bottomAnchor.constraint(equalTo: airplayButton.bottomAnchor),
            routePicker.leadingAnchor.constraint(equalTo: airplayButton.leadingAnchor),
            routePicker.trailingAnchor.constraint(equalTo: airplayButton.trailingAnchor),

            volumeArea.topAnchor.constraint(equalTo: controlBand.bottomAnchor),
            volumeArea.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            volumeArea.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            volumeArea.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            volumeSlider.topAnchor.constraint(equalTo: volumeArea.topAnchor, constant: 10),
            volumeMinIcon.leadingAnchor.constraint(equalTo: volumeArea.leadingAnchor, constant: 26),
            volumeMinIcon.centerYAnchor.constraint(equalTo: volumeSlider.centerYAnchor),
            volumeMinIcon.widthAnchor.constraint(equalToConstant: 18),
            volumeMinIcon.heightAnchor.constraint(equalToConstant: 18),

            volumeMaxIcon.trailingAnchor.constraint(equalTo: volumeArea.trailingAnchor, constant: -26),
            volumeMaxIcon.centerYAnchor.constraint(equalTo: volumeSlider.centerYAnchor),
            volumeMaxIcon.widthAnchor.constraint(equalToConstant: 26),
            volumeMaxIcon.heightAnchor.constraint(equalToConstant: 26),

            volumeSlider.leadingAnchor.constraint(equalTo: volumeMinIcon.trailingAnchor, constant: 10),
            volumeSlider.trailingAnchor.constraint(equalTo: volumeMaxIcon.leadingAnchor, constant: -10),
            volumeSlider.heightAnchor.constraint(equalToConstant: 38)
        ])
    }

    // MARK: - 交互

    private func setupActions() {
        artworkView.addGestureRecognizer(
            UITapGestureRecognizer(target: self, action: #selector(handleArtworkTap))
        )

        // iOS 5：在专辑封面上向左轻扫进入歌词页。
        let lyricsSwipe = UISwipeGestureRecognizer(target: self, action: #selector(handleLyricsSwipe))
        lyricsSwipe.direction = .left
        artworkView.addGestureRecognizer(lyricsSwipe)

        previousButton.addTarget(self, action: #selector(handlePrevious), for: .touchUpInside)
        playPauseButton.addTarget(self, action: #selector(handlePlayPause), for: .touchUpInside)
        nextButton.addTarget(self, action: #selector(handleNext), for: .touchUpInside)

        repeatButton.addTarget(self, action: #selector(handleRepeat), for: .touchUpInside)
        geniusButton.addTarget(self, action: #selector(handleGenius), for: .touchUpInside)
        shuffleButton.addTarget(self, action: #selector(handleShuffle), for: .touchUpInside)

        progressSlider.addTarget(self, action: #selector(handleScrubBegan), for: .touchDown)
        progressSlider.addTarget(self, action: #selector(handleScrubChanged), for: .valueChanged)
        progressSlider.addTarget(self, action: #selector(handleScrubEnded), for: .editingDidEnd)

        volumeSlider.addTarget(self, action: #selector(handleVolumeChanged), for: .valueChanged)
    }

    private func bindEngine() {
        eventTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for await event in self.engine.events {
                self.handle(event)
            }
        }
    }

    private func handle(_ event: PlaybackEvent) {
        switch event {
        case .trackChanged(let track):
            refreshTrack(track)
        case .stateChanged(let state):
            playPauseButton.setIcon(state == .playing ? .pause : .play)
        case .progress(let elapsed, let duration):
            guard !isScrubbing else { return }
            progressSlider.minimumValue = 0
            progressSlider.maximumValue = Float(duration)
            progressSlider.value = Float(elapsed)
            elapsedLabel.text = Self.format(elapsed)
            remainingLabel.text = "-\(Self.format(max(duration - elapsed, 0)))"
        case .failed(let message):
            messageLabel.text = message
            messageLabel.isHidden = false
        }
    }

    private func refreshFromEngine() {
        refreshTrack(engine.currentTrack)
        playPauseButton.setIcon(engine.state == .playing ? .pause : .play)
        refreshModeButtons()
    }

    private func refreshTrack(_ track: Track?) {
        navBar.setTitleStack(artist: track?.artist, title: track?.title, album: track?.album)

        if let index = engine.currentIndex {
            indexLabel.text = "\(index + 1) of \(engine.queueTracks.count)"
        } else {
            indexLabel.text = nil
        }

        progressSlider.value = 0
        elapsedLabel.text = "0:00"
        remainingLabel.text = "-0:00"
        messageLabel.isHidden = true
        loadArtwork(for: track)
    }

    private func loadArtwork(for track: Track?) {
        artworkTask?.cancel()
        let placeholder = ArtworkProvider.shared.placeholder(size: CGSize(width: 400, height: 400))
        artworkView.image = placeholder

        guard let track else { return }
        artworkTask = Task { @MainActor [weak self] in
            let image = await ArtworkProvider.shared.artwork(for: track)
            guard !Task.isCancelled else { return }
            self?.artworkView.image = image ?? placeholder
        }
    }

    private func refreshModeButtons() {
        switch engine.repeatMode {
        case .off:
            repeatButton.setIcon(.repeatAll)
            repeatButton.isActive = false
        case .all:
            repeatButton.setIcon(.repeatAll)
            repeatButton.isActive = true
        case .one:
            repeatButton.setIcon(.repeatOne)
            repeatButton.isActive = true
        }
        shuffleButton.isActive = engine.shuffleEnabled
    }

    // MARK: - 音量

    private func bindSystemVolume() {
        systemVolumeView.showsRouteButton = false
        systemVolumeView.alpha = 0.02
        systemVolumeView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(systemVolumeView)

        NSLayoutConstraint.activate([
            systemVolumeView.topAnchor.constraint(equalTo: view.topAnchor),
            systemVolumeView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            systemVolumeView.widthAnchor.constraint(equalToConstant: 1),
            systemVolumeView.heightAnchor.constraint(equalToConstant: 1)
        ])

        systemVolumeSlider = findSlider(in: systemVolumeView)
        systemVolumeSlider?.addTarget(self, action: #selector(handleSystemVolumeChanged), for: .valueChanged)
        volumeSlider.value = systemVolumeSlider?.value ?? AVAudioSession.sharedInstance().outputVolume
        // 演示模式播放的是静音音频，模拟器系统音量又常为 0，滑块会整条灰掉；
        // 这里给一个可见的默认位置，方便走查截图核对蓝色已填充段。
        if AppEnvironment.shared.isDemoMode, volumeSlider.value <= 0 {
            volumeSlider.value = 0.55
        }

        volumeObservation = AVAudioSession.sharedInstance().observe(\.outputVolume, options: [.new]) {
            [weak self] _, change in
            guard let value = change.newValue else { return }
            Task { @MainActor [weak self] in
                self?.volumeSlider.value = value
            }
        }
    }

    private func findSlider(in view: UIView) -> UISlider? {
        if let slider = view as? UISlider { return slider }
        for subview in view.subviews {
            if let slider = findSlider(in: subview) { return slider }
        }
        return nil
    }

    // MARK: - 动作

    @objc private func handleArtworkTap() {
        showsMoreControls.toggle()
        morePanel.isHidden = !showsMoreControls
        morePanelHeightConstraint?.constant = showsMoreControls
            ? SkeuoTheme.Metrics.morePanelHeight
            : 0
        view.setNeedsLayout()
        UIView.animate(withDuration: 0.25) { [weak self] in
            self?.view.layoutIfNeeded()
        }
    }

    @objc private func handlePrevious() {
        Task { @MainActor in await engine.previous() }
    }

    @objc private func handleNext() {
        Task { @MainActor in await engine.next() }
    }

    @objc private func handlePlayPause() {
        if engine.state == .playing {
            engine.pause()
        } else {
            engine.play()
        }
    }

    @objc private func handleRepeat() {
        let next: PlaybackQueue.RepeatMode
        switch engine.repeatMode {
        case .off: next = .all
        case .all: next = .one
        case .one: next = .off
        }
        engine.setRepeatMode(next)
        refreshModeButtons()
    }

    @objc private func handleShuffle() {
        engine.setShuffle(!engine.shuffleEnabled)
        refreshModeButtons()
    }

    /// Genius：按当前歌曲所属专辑生成一个随机播放列表；没有专辑信息时用整个队列。
    @objc private func handleGenius() {
        guard let current = engine.currentTrack else { return }
        let albumTracks = engine.queueTracks.filter { $0.album == current.album }
        let tracks = albumTracks.count > 1 ? albumTracks : engine.queueTracks
        guard !tracks.isEmpty else { return }
        let startIndex = tracks.firstIndex(of: current) ?? 0

        Task { @MainActor in
            await engine.setQueue(tracks, startAt: startIndex)
            engine.setShuffle(true)
            engine.play()
            refreshModeButtons()
        }
    }

    @objc private func handleScrubBegan() {
        isScrubbing = true
    }

    @objc private func handleScrubChanged() {
        elapsedLabel.text = Self.format(TimeInterval(progressSlider.value))
    }

    @objc private func handleScrubEnded() {
        isScrubbing = false
        engine.seek(to: TimeInterval(progressSlider.value))
    }

    @objc private func handleVolumeChanged() {
        systemVolumeSlider?.value = volumeSlider.value
        systemVolumeSlider?.sendActions(for: .valueChanged)
    }

    @objc private func handleSystemVolumeChanged() {
        guard let value = systemVolumeSlider?.value else { return }
        volumeSlider.value = value
    }

    @objc private func handleLyricsSwipe() {
        let controller = LyricsViewController(engine: engine)
        controller.modalPresentationStyle = .fullScreen
        present(controller, animated: true)
    }

    private func presentTrackList() {
        let controller = TrackListViewController(engine: engine)
        controller.modalPresentationStyle = .fullScreen
        // 自己已经被呈现时，从当前最上层呈现，避免 presentingViewController 为空导致点不动。
        let presenter = presentedViewController ?? self
        presenter.present(controller, animated: true)
    }

    private static func format(_ time: TimeInterval) -> String {
        guard time.isFinite, time >= 0 else { return "0:00" }
        let total = Int(time)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
