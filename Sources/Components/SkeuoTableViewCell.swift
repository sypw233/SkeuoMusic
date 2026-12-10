import UIKit

/// 列表单元格：白底、左侧歌曲名、右侧灰色时长；当前播放行文字为蓝色并带小喇叭。
/// 选中时是蓝色渐变底加白字。带箭头的行（艺人 / 专辑 / 更多）会在右侧画一个灰色箭头。
final class SkeuoTableViewCell: UITableViewCell {

    static let reuseID = "SkeuoTableViewCell"

    let titleLabel = UILabel()
    let detailLabel = UILabel()

    private let indicatorView = UIImageView()
    private let chevronView = UIImageView()
    private var detailTrailingDefault: NSLayoutConstraint?
    private var detailTrailingWithChevron: NSLayoutConstraint?
    private var isPlaying = false
    private var isAction = false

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

        chevronView.image = SkeuoIcon.image(.chevron, size: 12)
        chevronView.tintColor = SkeuoTheme.Color.textSecondary
        chevronView.contentMode = .scaleAspectFit
        chevronView.isHidden = true
        chevronView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(chevronView)

        titleLabel.font = SkeuoTheme.Font.rowTitle()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(titleLabel)

        detailLabel.font = SkeuoTheme.Font.rowDetail()
        detailLabel.textAlignment = .right
        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(detailLabel)

        let trailingDefault = detailLabel.trailingAnchor.constraint(
            equalTo: contentView.trailingAnchor,
            constant: -SkeuoTheme.Metrics.rowDurationInset
        )
        let trailingWithChevron = detailLabel.trailingAnchor.constraint(
            equalTo: chevronView.leadingAnchor,
            constant: -8
        )
        detailTrailingDefault = trailingDefault
        detailTrailingWithChevron = trailingWithChevron

        NSLayoutConstraint.activate([
            indicatorView.leadingAnchor.constraint(
                equalTo: contentView.leadingAnchor,
                constant: SkeuoTheme.Metrics.rowIconInset
            ),
            indicatorView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            indicatorView.widthAnchor.constraint(equalToConstant: 16),
            indicatorView.heightAnchor.constraint(equalToConstant: 13),

            titleLabel.leadingAnchor.constraint(
                equalTo: contentView.leadingAnchor,
                constant: SkeuoTheme.Metrics.rowTitleInset
            ),
            titleLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: detailLabel.leadingAnchor, constant: -8),

            detailLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            chevronView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            chevronView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            chevronView.widthAnchor.constraint(equalToConstant: 12),
            chevronView.heightAnchor.constraint(equalToConstant: 16),

            trailingDefault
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

    /// 手指按下去就要立刻变蓝（iOS 5 的列表是「按下即高亮」），松开后恢复。
    override func setHighlighted(_ highlighted: Bool, animated: Bool) {
        super.setHighlighted(highlighted, animated: animated)
        applyColors(selected: highlighted || isSelected)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        isPlaying = false
        isAction = false
        indicatorView.isHidden = true
        chevronView.isHidden = true
        detailTrailingWithChevron?.isActive = false
        detailTrailingDefault?.isActive = true
        applyColors(selected: false)
    }

    func configure(
        title: String,
        detail: String? = nil,
        isPlaying: Bool = false,
        showsChevron: Bool = false,
        isAction: Bool = false
    ) {
        titleLabel.text = title
        detailLabel.text = detail
        self.isPlaying = isPlaying
        self.isAction = isAction
        indicatorView.isHidden = !isPlaying
        chevronView.isHidden = !showsChevron
        if showsChevron {
            detailTrailingDefault?.isActive = false
            detailTrailingWithChevron?.isActive = true
        } else {
            detailTrailingWithChevron?.isActive = false
            detailTrailingDefault?.isActive = true
        }
        applyColors(selected: isSelected)
        accessibilityLabel = [title, detail].compactMap { $0 }.joined(separator: "，")
        accessibilityTraits = .button
    }

    private func applyColors(selected: Bool) {
        if selected {
            titleLabel.textColor = .white
            detailLabel.textColor = UIColor.white.withAlphaComponent(0.85)
            indicatorView.tintColor = .white
            chevronView.tintColor = .white
        } else {
            if isPlaying {
                titleLabel.textColor = SkeuoTheme.Color.playingBlue
            } else if isAction {
                titleLabel.textColor = SkeuoTheme.Color.actionBlue
            } else {
                titleLabel.textColor = SkeuoTheme.Color.textPrimary
            }
            detailLabel.textColor = SkeuoTheme.Color.textSecondary
            indicatorView.tintColor = SkeuoTheme.Color.playingBlue
            chevronView.tintColor = SkeuoTheme.Color.textSecondary
        }
    }
}
