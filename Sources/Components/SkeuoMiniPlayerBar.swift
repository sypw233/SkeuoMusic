import UIKit

/// 主页底部常驻的播放状态条：封面 + 歌名/艺人 + 播放/暂停 + 下一首。
/// 没有正在播放的曲目时整条隐藏（高度为 0），有点击整条打开正在播放页。
final class SkeuoMiniPlayerBar: UIView {

    var onOpen: (() -> Void)?
    var onPlayPause: (() -> Void)?
    var onNext: (() -> Void)?

    private let background = SkeuoGradientView(
        colors: [SkeuoTheme.Color.navBarTop, SkeuoTheme.Color.navBarBottom]
    )
    private let topLine = UIView()
    private let artworkView = UIImageView()
    private let titleLabel = UILabel()
    private let artistLabel = UILabel()
    private let playPauseButton = SkeuoButton(icon: .play, style: .plain, iconSize: 26)
    private let nextButton = SkeuoButton(icon: .next, style: .plain, iconSize: 26)
    private let tapArea = UIControl()

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        clipsToBounds = true
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        background.translatesAutoresizingMaskIntoConstraints = false
        addSubview(background)

        topLine.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        topLine.translatesAutoresizingMaskIntoConstraints = false
        addSubview(topLine)

        artworkView.contentMode = .scaleAspectFill
        artworkView.clipsToBounds = true
        artworkView.layer.borderWidth = 1
        artworkView.layer.borderColor = UIColor.black.withAlphaComponent(0.6).cgColor
        artworkView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(artworkView)

        titleLabel.font = SkeuoTheme.Font.rowTitle()
        titleLabel.textColor = SkeuoTheme.Color.textOnDark
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        artistLabel.font = SkeuoTheme.Font.rowDetail()
        artistLabel.textColor = SkeuoTheme.Color.textOnDarkSecondary
        artistLabel.lineBreakMode = .byTruncatingTail
        artistLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(artistLabel)

        playPauseButton.addTarget(self, action: #selector(handlePlayPause), for: .touchUpInside)
        nextButton.addTarget(self, action: #selector(handleNext), for: .touchUpInside)
        for button in [playPauseButton, nextButton] {
            button.translatesAutoresizingMaskIntoConstraints = false
            addSubview(button)
        }

        // 整条可点（按钮之外的区域），点开正在播放页。
        tapArea.translatesAutoresizingMaskIntoConstraints = false
        tapArea.addTarget(self, action: #selector(handleOpen), for: .touchUpInside)
        addSubview(tapArea)
        tapArea.isAccessibilityElement = true
        tapArea.accessibilityTraits = .button
        tapArea.accessibilityIdentifier = "mini-player"
        tapArea.accessibilityLabel = "正在播放"

        let art = SkeuoTheme.Metrics.artworkThumbnailSize

        NSLayoutConstraint.activate([
            background.topAnchor.constraint(equalTo: topAnchor),
            background.leadingAnchor.constraint(equalTo: leadingAnchor),
            background.trailingAnchor.constraint(equalTo: trailingAnchor),
            background.bottomAnchor.constraint(equalTo: bottomAnchor),

            topLine.topAnchor.constraint(equalTo: topAnchor),
            topLine.leadingAnchor.constraint(equalTo: leadingAnchor),
            topLine.trailingAnchor.constraint(equalTo: trailingAnchor),
            topLine.heightAnchor.constraint(equalToConstant: 1),

            artworkView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            artworkView.centerYAnchor.constraint(equalTo: centerYAnchor),
            artworkView.widthAnchor.constraint(equalToConstant: art),
            artworkView.heightAnchor.constraint(equalToConstant: art),

            titleLabel.leadingAnchor.constraint(equalTo: artworkView.trailingAnchor, constant: 10),
            titleLabel.topAnchor.constraint(equalTo: artworkView.topAnchor, constant: 1),
            titleLabel.trailingAnchor.constraint(equalTo: playPauseButton.leadingAnchor, constant: -8),

            artistLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            artistLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            artistLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),

            nextButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            nextButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            playPauseButton.trailingAnchor.constraint(equalTo: nextButton.leadingAnchor, constant: -4),
            playPauseButton.centerYAnchor.constraint(equalTo: centerYAnchor),

            tapArea.topAnchor.constraint(equalTo: topAnchor),
            tapArea.leadingAnchor.constraint(equalTo: leadingAnchor),
            tapArea.trailingAnchor.constraint(equalTo: playPauseButton.leadingAnchor),
            tapArea.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    func configure(track: Track?, isPlaying: Bool) {
        guard let track else {
            titleLabel.text = nil
            artistLabel.text = nil
            artworkView.image = nil
            return
        }
        titleLabel.text = track.title
        artistLabel.text = track.artist ?? track.album ?? ""
        playPauseButton.setIcon(isPlaying ? .pause : .play)
        accessibilityLabel = "正在播放：\(track.title)"
    }

    func setArtwork(_ image: UIImage?) {
        artworkView.image = image
    }

    @objc private func handleOpen() { onOpen?() }
    @objc private func handlePlayPause() { onPlayPause?() }
    @objc private func handleNext() { onNext?() }
}
