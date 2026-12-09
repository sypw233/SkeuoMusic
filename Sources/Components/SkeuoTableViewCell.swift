import UIKit

/// 列表单元格：白底、蓝色渐变选中态，选中时文字转白。
final class SkeuoTableViewCell: UITableViewCell {

    static let reuseID = "SkeuoTableViewCell"

    let titleLabel = UILabel()
    let detailLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)

        backgroundColor = SkeuoTheme.Color.tableBackground
        contentView.backgroundColor = .clear
        selectedBackgroundView = SkeuoGradientView(
            colors: [SkeuoTheme.Color.selectionTop, SkeuoTheme.Color.selectionBottom]
        )

        titleLabel.font = SkeuoTheme.Font.rowTitle()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(titleLabel)

        detailLabel.font = SkeuoTheme.Font.rowDetail()
        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(detailLabel)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            detailLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            detailLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor)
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

    func configure(title: String, detail: String?) {
        titleLabel.text = title
        detailLabel.text = detail
        detailLabel.isHidden = (detail == nil)
        accessibilityLabel = [title, detail].compactMap { $0 }.joined(separator: "，")
    }

    private func applyColors(selected: Bool) {
        titleLabel.textColor = selected ? .white : SkeuoTheme.Color.textPrimary
        detailLabel.textColor = selected
            ? UIColor.white.withAlphaComponent(0.85)
            : SkeuoTheme.Color.textSecondary
    }
}
