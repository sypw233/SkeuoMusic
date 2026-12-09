import UIKit

/// 列表单元格：白底、左侧歌曲名、右侧灰色时长；当前播放行文字为蓝色并带小喇叭。
/// 选中时是蓝色渐变底加白字。
final class SkeuoTableViewCell: UITableViewCell {

    static let reuseID = "SkeuoTableViewCell"

    let titleLabel = UILabel()
    let detailLabel = UILabel()

    private let indicatorView = UIImageView()
    private var isPlaying = false

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)

        backgroundColor = SkeuoTheme.Color.tableBackground
        contentView.backgroundColor = .clear
        selectedBackgroundView = SkeuoGradientView(
            colors: [SkeuoTheme.Color.selectionTop, SkeuoTheme.Color.selectionBottom]
        )

        indicatorView.image = SkeuoIcon.image(.speaker, size: 16)
        indicatorView.tintColor = SkeuoTheme.Color.playingBlue
        indicatorView.contentMode = .scaleAspectFit
        indicatorView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(indicatorView)

        titleLabel.font = SkeuoTheme.Font.rowTitle()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(titleLabel)

        detailLabel.font = SkeuoTheme.Font.rowDetail()
        detailLabel.textAlignment = .right
        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(detailLabel)

        NSLayoutConstraint.activate([
            indicatorView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 7),
            indicatorView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            indicatorView.widthAnchor.constraint(equalToConstant: 16),
            indicatorView.heightAnchor.constraint(equalToConstant: 16),

            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 26),
            titleLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: detailLabel.leadingAnchor, constant: -8),

            detailLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -26),
            detailLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])

        applyColors(selected: false)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)
        applyColors(selected: selected)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        isPlaying = false
        indicatorView.isHidden = true
        applyColors(selected: false)
    }

    func configure(title: String, detail: String?, isPlaying: Bool = false) {
        titleLabel.text = title
        detailLabel.text = detail
        self.isPlaying = isPlaying
        indicatorView.isHidden = !isPlaying
        applyColors(selected: isSelected)
        accessibilityLabel = [title, detail].compactMap { $0 }.joined(separator: "，")
    }

    private func applyColors(selected: Bool) {
        if selected {
            titleLabel.textColor = .white
            detailLabel.textColor = UIColor.white.withAlphaComponent(0.85)
            indicatorView.tintColor = .white
        } else {
            titleLabel.textColor = isPlaying ? SkeuoTheme.Color.playingBlue : SkeuoTheme.Color.textPrimary
            detailLabel.textColor = SkeuoTheme.Color.textSecondary
            indicatorView.tintColor = SkeuoTheme.Color.playingBlue
        }
    }
}
