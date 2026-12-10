import AVFoundation
import AVKit
import MediaPlayer
import UIKit

/// 正在播放页（按定稿设计稿）：
/// 顶部三行标题栈导航栏；专辑封面通宽；封面下方是深灰亮面控制带（上一首 / 暂停 / 下一首 / AirPlay）
/// 与音量滑块。轻点封面切换“更多控制”面板：搓擦条、时间、曲目序号与重复 / Genius / 随机。
@MainActor
final class NowPlayingViewController: SkeuoViewController, UIGestureRecognizerDelegate {

    private let engine: PlayerEngine

    private let navBar = SkeuoNavigationBar(
        title: "",
        showsBack: true,
        barHeight: SkeuoTheme.Metrics.playerNavBarHeight
    )
    private let morePanel = SkeuoGradientView(
        colors: SkeuoTheme.Color.morePanelGradient
    )
    private let indexLabel = UILabel()
    private let elapsedLabel = UILabel()
    private let remainingLabel = UILabel()
    private let progressSlider = SkeuoSlider(trackHeight: 8, thumbSize: 17)
    private let repeatButton = SkeuoButton(icon: .repeatAll, style: .plain, iconSize: 22)
    private let pingLikeButton = SkeuoButton(icon: .pingLike, style: .plain, iconSize: 24)
    private let geniusButton = SkeuoButton(icon: .genius, style: .plain, iconSize: 30)
    private let shuffleButton = SkeuoButton(icon: .shuffle, style: .plain, iconSize: 24)

    private let artworkView = UIImageView()
    private let messageLabel = UILabel()
    private let controlBand = SkeuoGradientView(
        colors: SkeuoTheme.Color.controlBandGradient,
        locations: SkeuoTheme.Color.controlBandGradientLocations
    )
    /// 导航栏与控制带之间的封面区：封面按 iOS 5 的做法取正方形并居中。
    private let artworkArea = UIView()
    private let bandHighlight = UIView()
    private let previousButton = SkeuoButton(icon: .previous, style: .plain, iconSize: 26)
    private let playPauseButton = SkeuoButton(icon: .play, style: .plain, iconSize: 30)
    private let nextButton = SkeuoButton(icon: .next, style: .plain, iconSize: 26)
    private let airplayButton = SkeuoButton(icon: .airplay, style: .plain, iconSize: 30)
    private let routePicker = AVRoutePickerView()
    private let volumeArea = UIView()
    private let volumeMinIcon = UIImageView()
    private let volumeMaxIcon = UIImageView()
    private let volumeSlider = SkeuoSlider(trackHeight: 9, thumbSize: 23)
    private let systemVolumeView = MPVolumeView(frame: .zero)

    private var morePanelHeightConstraint: NSLayoutConstraint?
    private var showsMoreControls = false
    private var isScrubbing = false
    private var eventTask: Task<Void, Never>?
    private var artworkTask: Task<Void, Never>?
    /// 第一次上屏不淡入（否则开页会闪一下），换歌时封面交叉淡入。
    private var hasShownArtwork = false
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

        // 封面铺满封面区（约束已写好），不需要在这里改尺寸。
        // 四块区域的比例由 `NowPlayingLayout` 统一描述，Linux 单测逐条验证它和官方截图一致。
    }

    // MARK: - 布局

    private func setupLayout() {
        navBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(navBar)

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
        elapsedLabel.accessibilityIdentifier = "elapsed"
        remainingLabel.accessibilityIdentifier = "remaining"
        elapsedLabel.text = "0:00"
        remainingLabel.text = "-0:00"

        progressSlider.translatesAutoresizingMaskIntoConstraints = false
        morePanel.addSubview(progressSlider)

        // 更多控制：重复 / 喜欢 / Genius / 随机。
        let iconRow = UIStackView(arrangedSubviews: [
            repeatButton, pingLikeButton, geniusButton, shuffleButton
        ])
        iconRow.axis = .horizontal
        iconRow.distribution = .equalCentering
        iconRow.translatesAutoresizingMaskIntoConstraints = false
        morePanel.addSubview(iconRow)

        artworkArea.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(artworkArea)

        artworkView.contentMode = .scaleAspectFill
        artworkView.clipsToBounds = true
        artworkView.isUserInteractionEnabled = true
        artworkView.isAccessibilityElement = true
        artworkView.accessibilityIdentifier = "artwork"
        artworkView.accessibilityLabel = "专辑封面"
        artworkView.accessibilityTraits = .button
        artworkView.translatesAutoresizingMaskIntoConstraints = false
        artworkArea.addSubview(artworkView)

        messageLabel.font = SkeuoTheme.Font.rowDetail()
        messageLabel.textColor = SkeuoTheme.Color.textOnDarkSecondary
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.isHidden = true
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        artworkView.addSubview(messageLabel)

        // 「其他音频控制」面板盖在封面之上，封面在蒙层后面隐约可见。
        morePanel.translatesAutoresizingMaskIntoConstraints = false
        morePanel.isHidden = true
        morePanel.clipsToBounds = true
        view.addSubview(morePanel)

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

        playPauseButton.accessibilityIdentifier = "play-pause"
        applyPlayPauseIcon(for: engine.state)

        // AirPlay：系统路由选择器叠在自绘按钮上，外观由我们控制，点击仍然走系统选择器。
        routePicker.translatesAutoresizingMaskIntoConstraints = false
        routePicker.alpha = 0.02
        view.addSubview(routePicker)

        volumeArea.backgroundColor = SkeuoTheme.Color.nowPlayingBase
        volumeArea.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(volumeArea)

        volumeSlider.translatesAutoresizingMaskIntoConstraints = false
        volumeArea.addSubview(volumeSlider)

        let panelHeight = morePanel.heightAnchor.constraint(equalToConstant: 0)
        panelHeight.isActive = true
        morePanelHeightConstraint = panelHeight

        NSLayoutConstraint.activate([
            navBar.topAnchor.constraint(equalTo: view.topAnchor),
            navBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            navBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            navBar.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: SkeuoTheme.Metrics.playerNavBarHeight
            ),

            // 面板盖在封面上沿，和 iOS 5「其他音频控制」一致。
            morePanel.topAnchor.constraint(equalTo: artworkView.topAnchor),
            morePanel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            morePanel.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            indexLabel.topAnchor.constraint(equalTo: morePanel.topAnchor, constant: 10),
            indexLabel.centerXAnchor.constraint(equalTo: morePanel.centerXAnchor),

            elapsedLabel.leadingAnchor.constraint(equalTo: morePanel.leadingAnchor, constant: 14),
            elapsedLabel.topAnchor.constraint(equalTo: indexLabel.bottomAnchor, constant: 8),
            elapsedLabel.widthAnchor.constraint(equalToConstant: 56),

            remainingLabel.trailingAnchor.constraint(equalTo: morePanel.trailingAnchor, constant: -14),
            remainingLabel.topAnchor.constraint(equalTo: elapsedLabel.topAnchor),
            remainingLabel.widthAnchor.constraint(equalToConstant: 56),

            progressSlider.leadingAnchor.constraint(equalTo: elapsedLabel.trailingAnchor, constant: 8),
            progressSlider.trailingAnchor.constraint(equalTo: remainingLabel.leadingAnchor, constant: -8),
            progressSlider.centerYAnchor.constraint(equalTo: elapsedLabel.centerYAnchor),
            progressSlider.heightAnchor.constraint(equalToConstant: 30),

            iconRow.topAnchor.constraint(equalTo: elapsedLabel.bottomAnchor, constant: 6),
            iconRow.leadingAnchor.constraint(equalTo: morePanel.leadingAnchor, constant: 34),
            iconRow.trailingAnchor.constraint(equalTo: morePanel.trailingAnchor, constant: -34),
            iconRow.heightAnchor.constraint(equalToConstant: 32),

            artworkArea.topAnchor.constraint(equalTo: navBar.bottomAnchor),
            artworkArea.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            artworkArea.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            artworkArea.bottomAnchor.constraint(equalTo: controlBand.topAnchor),

            // 封面铺满整个封面区（官方手册里封面是按长宽比裁切填满的，不是留边的正方形）
            artworkView.topAnchor.constraint(equalTo: artworkArea.topAnchor),
            artworkView.leadingAnchor.constraint(equalTo: artworkArea.leadingAnchor),
            artworkView.trailingAnchor.constraint(equalTo: artworkArea.trailingAnchor),
            artworkView.bottomAnchor.constraint(equalTo: artworkArea.bottomAnchor),

            messageLabel.centerXAnchor.constraint(equalTo: artworkView.centerXAnchor),
            messageLabel.centerYAnchor.constraint(equalTo: artworkView.centerYAnchor),
            messageLabel.leadingAnchor.constraint(equalTo: artworkView.leadingAnchor, constant: 24),
            messageLabel.trailingAnchor.constraint(equalTo: artworkView.trailingAnchor, constant: -24),

            controlBand.topAnchor.constraint(equalTo: artworkArea.bottomAnchor),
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
            // 屏幕比 2011 年高，多出来的高度全给底部音量区（纯黑），四块区域首尾相接不留黑边。
            volumeArea.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            volumeArea.heightAnchor.constraint(equalToConstant: SkeuoTheme.Metrics.volumeAreaHeight),

            volumeSlider.topAnchor.constraint(equalTo: volumeArea.topAnchor, constant: 12),
            volumeSlider.leadingAnchor.constraint(equalTo: volumeArea.leadingAnchor, constant: 30),
            volumeSlider.trailingAnchor.constraint(equalTo: volumeArea.trailingAnchor, constant: -30),
            volumeSlider.heightAnchor.constraint(equalToConstant: 30)
        ])
    }

    // MARK: - 手势

    /// 面板上的点击若落在按钮/滑块上，交给控件自己处理，否则会「点 Genius 没反应」。
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var view = touch.view
        while let current = view, current !== morePanel {
            if current is UIControl { return false }
            view = current.superview
        }
        return true
    }

    // MARK: - 交互

    private func setupActions() {
        artworkView.addGestureRecognizer(
            UITapGestureRecognizer(target: self, action: #selector(handleArtworkTap))
        )
        

        // 面板盖住封面上半部分后，点面板空白处也能收回（iOS 5 里点屏幕任意位置都会切换）。
        // 注意 cancelsTouchesInView = false：否则面板上的搓擦条、四个图标按钮的点击会被
        // 这层手势吃掉，点 Genius 什么都不会发生（UI 测试抓到的就是这个）。
        let panelTap = UITapGestureRecognizer(target: self, action: #selector(handleArtworkTap))
        panelTap.cancelsTouchesInView = false
        panelTap.delegate = self
        morePanel.addGestureRecognizer(panelTap)
        

        // iOS 5：在专辑封面上向左轻扫进入歌词页。
        let lyricsSwipe = UISwipeGestureRecognizer(target: self, action: #selector(handleLyricsSwipe))
        lyricsSwipe.direction = .left
        artworkView.addGestureRecognizer(lyricsSwipe)

        previousButton.addTarget(self, action: #selector(handlePrevious), for: .touchUpInside)
        playPauseButton.addTarget(self, action: #selector(handlePlayPause), for: .touchUpInside)
        nextButton.addTarget(self, action: #selector(handleNext), for: .touchUpInside)

        repeatButton.addTarget(self, action: #selector(handleRepeat), for: .touchUpInside)
        pingLikeButton.addTarget(self, action: #selector(handleLike), for: .touchUpInside)
        if let current = engine.currentTrack {
            let liked = LikeStore.shared.isLiked(current.id)
            pingLikeButton.isActive = liked
            pingLikeButton.accessibilityValue = liked ? "已喜欢" : "未喜欢"
        }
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
            applyPlayPauseIcon(for: state)
        case .progress(let elapsed, let duration):
            guard !isScrubbing else { return }
            // 直播电台没有时长：收起搓擦条和剩余时间，只留已播时间。
            let isLive = duration <= 0
            progressSlider.isHidden = isLive
            remainingLabel.isHidden = isLive
            elapsedLabel.text = Self.format(elapsed)
            guard !isLive else { return }
            progressSlider.minimumValue = 0
            progressSlider.maximumValue = Float(duration)
            progressSlider.value = Float(elapsed)
            remainingLabel.text = "-\(Self.format(max(duration - elapsed, 0)))"
        case .failed(let message):
            messageLabel.text = message
            messageLabel.isHidden = false
            // 播不了的地址不该留着一个假的进度：时间归零、搓擦条回起点。
            elapsedLabel.text = "0:00"
            remainingLabel.text = "-0:00"
            progressSlider.value = 0
        }
    }

    /// 播放键的图标和无障碍标签一起换：界面走查靠标签断言「真的在播」，而不是只看时间数字。
    private func applyPlayPauseIcon(for state: PlaybackState) {
        let playing = state == .playing
        playPauseButton.setIcon(playing ? .pause : .play)
        playPauseButton.accessibilityLabel = playing ? "暂停" : "播放"
        playPauseButton.accessibilityValue = playing ? "正在播放" : "已暂停"
    }

    private func refreshFromEngine() {
        refreshTrack(engine.currentTrack)
        applyPlayPauseIcon(for: engine.state)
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
        progressSlider.isHidden = false
        remainingLabel.isHidden = false
        elapsedLabel.text = "0:00"
        remainingLabel.text = "-0:00"
        messageLabel.isHidden = true
        loadArtwork(for: track)
    }

    private func loadArtwork(for track: Track?) {
        artworkTask?.cancel()
        let placeholder = ArtworkProvider.shared.placeholder(size: CGSize(width: 400, height: 400))
        setArtwork(placeholder, animated: hasShownArtwork)

        guard let track else { return }
        artworkTask = Task { @MainActor [weak self] in
            let image = await ArtworkProvider.shared.artwork(for: track)
            guard !Task.isCancelled else { return }
            self?.setArtwork(image ?? placeholder, animated: true)
        }
    }

    /// 换封面时交叉淡入，避免切歌时画面硬跳。
    private func setArtwork(_ image: UIImage, animated: Bool) {
        guard animated else {
            artworkView.image = image
            hasShownArtwork = true
            return
        }
        UIView.transition(
            with: artworkView,
            duration: 0.28,
            options: [.transitionCrossDissolve, .beginFromCurrentState]
        ) {
            self.artworkView.image = image
        }
        hasShownArtwork = true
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
        // 状态也写成无障碍值，界面走查才能断言「点了真的切了模式」。
        switch engine.repeatMode {
        case .off: repeatButton.accessibilityValue = "关闭"
        case .all: repeatButton.accessibilityValue = "全部循环"
        case .one: repeatButton.accessibilityValue = "单曲循环"
        }
        shuffleButton.isActive = engine.shuffleEnabled
        shuffleButton.accessibilityValue = engine.shuffleEnabled ? "随机开" : "随机关"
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
        if let current = engine.currentTrack {
            let liked = LikeStore.shared.isLiked(current.id)
            pingLikeButton.isActive = liked
            pingLikeButton.accessibilityValue = liked ? "已喜欢" : "未喜欢"
        }

        let showing = showsMoreControls
        if showing { morePanel.isHidden = false }
        morePanelHeightConstraint?.constant = showing ? SkeuoTheme.Metrics.morePanelHeight : 0
        view.setNeedsLayout()

        // iOS 5 里这块是「帘子落下来」：高度和透明度一起动，250ms 缓出。
        UIView.animate(
            withDuration: 0.25,
            delay: 0,
            options: [.curveEaseOut, .beginFromCurrentState]
        ) { [weak self] in
            guard let self else { return }
            self.morePanel.alpha = showing ? 1 : 0
            self.view.layoutIfNeeded()
        } completion: { [weak self] _ in
            guard let self else { return }
            self.morePanel.isHidden = !self.showsMoreControls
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

    /// Genius：从整个曲库里挑一批和当前这首合得来的歌，生成播放列表并开始播放，
    /// 然后打开这份列表（返回时回到正在播放页）。
    @objc private func handleGenius() {
        guard let current = engine.currentTrack else { return }
        let library = AppEnvironment.shared.library.tracks
        let mix = GeniusPlaylist.make(seed: current, library: library)
        guard mix.count > 1 else {
            presentMessage(title: "Genius 播放列表", message: "曲库里没有其它可以搭配的曲目。")
            return
        }

        Task { @MainActor in
            await engine.setQueue(mix, startAt: 0)
            engine.play()
            refreshModeButtons()
            presentTrackList(title: "Genius 播放列表")
        }
    }

    /// 喜欢：切换当前曲目的喜欢标记，按钮变蓝表示已喜欢。
    @objc private func handleLike() {
        guard let current = engine.currentTrack else { return }
        let liked = LikeStore.shared.toggle(current.id)
        pingLikeButton.isActive = liked
        pingLikeButton.accessibilityValue = liked ? "已喜欢" : "未喜欢"
    }

    private func presentMessage(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default))
        present(alert, animated: true)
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
        pushOrPresent(LyricsViewController(engine: engine))
    }

    private func presentTrackList(title: String? = nil) {
        // 曲目列表是从正在播放页横向推进来的，返回时横向滑回——和 2011 年一致。
        pushOrPresent(TrackListViewController(engine: engine, title: title))
    }

    private static func format(_ time: TimeInterval) -> String {
        guard time.isFinite, time >= 0 else { return "0:00" }
        let total = Int(time)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
