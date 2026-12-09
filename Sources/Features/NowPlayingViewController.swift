import AVKit
import MediaPlayer
import UIKit

/// 正在播放页：骨架版。封面、控件质感与排版在设计稿确定后重做，
/// 音量与 AirPlay 暂时使用系统控件，后续替换为自绘外观加隐藏系统控件的方案。
@MainActor
final class NowPlayingViewController: UIViewController {

    private let engine: PlayerEngine
    private let navBar = SkeuoNavigationBar(title: "正在播放", actionTitle: "完成")
    private let artworkView = UIView()
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let elapsedLabel = UILabel()
    private let remainingLabel = UILabel()
    private let progressSlider = SkeuoSlider()
    private let previousButton = SkeuoButton(title: "上一首", style: .glass)
    private let playPauseButton = SkeuoButton(title: "播放", style: .glass)
    private let nextButton = SkeuoButton(title: "下一首", style: .glass)
    private let volumeView = MPVolumeView()
    private let routePicker = AVRoutePickerView()

    private var eventTask: Task<Void, Never>?
    private var isScrubbing = false

    init(engine: PlayerEngine) {
        self.engine = engine
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = SkeuoTheme.Color.nowPlayingBase

        setupLayout()
        setupActions()
        bindEngine()

        navBar.onAction = { [weak self] in
            self?.dismiss(animated: true)
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        eventTask?.cancel()
    }

    private func setupLayout() {
        navBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(navBar)

        artworkView.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        artworkView.layer.cornerRadius = SkeuoTheme.Metrics.artworkCornerRadius
        artworkView.layer.borderWidth = 1
        artworkView.layer.borderColor = UIColor.black.withAlphaComponent(0.6).cgColor
        artworkView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = SkeuoTheme.Font.navTitle()
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center

        detailLabel.font = SkeuoTheme.Font.rowDetail()
        detailLabel.textColor = UIColor.white.withAlphaComponent(0.7)
        detailLabel.textAlignment = .center
        detailLabel.numberOfLines = 2

        for label in [elapsedLabel, remainingLabel] {
            label.font = SkeuoTheme.Font.rowDetail()
            label.textColor = UIColor.white.withAlphaComponent(0.8)
        }
        elapsedLabel.text = "0:00"
        remainingLabel.text = "-0:00"

        volumeView.showsRouteButton = false
        volumeView.translatesAutoresizingMaskIntoConstraints = false
        routePicker.translatesAutoresizingMaskIntoConstraints = false

        let timeRow = UIStackView(arrangedSubviews: [elapsedLabel, progressSlider, remainingLabel])
        timeRow.axis = .horizontal
        timeRow.spacing = 8
        timeRow.alignment = .center

        let controlRow = UIStackView(arrangedSubviews: [previousButton, playPauseButton, nextButton])
        controlRow.axis = .horizontal
        controlRow.distribution = .fillEqually
        controlRow.spacing = 12

        let volumeRow = UIStackView(arrangedSubviews: [volumeView, routePicker])
        volumeRow.axis = .horizontal
        volumeRow.spacing = 12
        volumeRow.alignment = .center

        let stack = UIStackView(arrangedSubviews: [
            artworkView,
            titleLabel,
            detailLabel,
            timeRow,
            controlRow,
            volumeRow
        ])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            navBar.topAnchor.constraint(equalTo: view.topAnchor),
            navBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            navBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            navBar.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: SkeuoTheme.Metrics.navBarHeight
            ),
            stack.topAnchor.constraint(equalTo: navBar.bottomAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            artworkView.heightAnchor.constraint(equalTo: artworkView.widthAnchor),
            volumeView.heightAnchor.constraint(equalToConstant: 28),
            routePicker.widthAnchor.constraint(equalToConstant: 40),
            routePicker.heightAnchor.constraint(equalToConstant: 40)
        ])
    }

    private func setupActions() {
        previousButton.addTarget(self, action: #selector(handlePrevious), for: .touchUpInside)
        playPauseButton.addTarget(self, action: #selector(handlePlayPause), for: .touchUpInside)
        nextButton.addTarget(self, action: #selector(handleNext), for: .touchUpInside)

        progressSlider.addTarget(self, action: #selector(handleScrubBegan), for: .touchDown)
        progressSlider.addTarget(self, action: #selector(handleScrubChanged), for: .valueChanged)
        progressSlider.addTarget(self, action: #selector(handleScrubEnded), for: .editingDidEnd)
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
            titleLabel.text = track?.title
            let detail = [track?.artist, track?.album].compactMap { $0 }.joined(separator: " — ")
            detailLabel.text = detail
            progressSlider.value = 0
        case .stateChanged(let state):
            playPauseButton.setTitle(state == .playing ? "暂停" : "播放", for: .normal)
        case .progress(let elapsed, let duration):
            guard !isScrubbing else { return }
            progressSlider.minimumValue = 0
            progressSlider.maximumValue = Float(duration)
            progressSlider.value = Float(elapsed)
            elapsedLabel.text = Self.format(elapsed)
            remainingLabel.text = "-\(Self.format(max(duration - elapsed, 0)))"
        case .failed(let message):
            detailLabel.text = message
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

    private static func format(_ time: TimeInterval) -> String {
        guard time.isFinite, time >= 0 else { return "0:00" }
        let total = Int(time)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
