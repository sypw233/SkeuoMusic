import UIKit

/// iOS 5 风格的假状态栏：20 点高、黑底白字。
/// 左侧是信号点与运营商，中间是时钟，右侧是电池——和 2011 年真机一致。
/// 它紧贴在导航栏上方（灵动岛之下），所以中间的时钟在全面屏上也能完整看到。
@MainActor
final class SkeuoStatusBar: UIView {

    private let signalRow = UIStackView()
    private let carrierLabel = UILabel()
    private let timeLabel = UILabel()
    private let battery = SkeuoBatteryView()
    private var timer: Timer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        timer?.invalidate()
    }

    private func setup() {
        let font = UIFont(name: "Helvetica-Bold", size: 12) ?? .boldSystemFont(ofSize: 12)

        // 信号：5 个小圆点，前 4 个实心。
        signalRow.axis = .horizontal
        signalRow.spacing = 2
        signalRow.alignment = .center
        signalRow.translatesAutoresizingMaskIntoConstraints = false
        for index in 0..<5 {
            let dot = UIView()
            dot.translatesAutoresizingMaskIntoConstraints = false
            dot.backgroundColor = index < 4 ? UIColor.white : UIColor.white.withAlphaComponent(0.35)
            dot.layer.cornerRadius = 2
            NSLayoutConstraint.activate([
                dot.widthAnchor.constraint(equalToConstant: 4),
                dot.heightAnchor.constraint(equalToConstant: 4)
            ])
            signalRow.addArrangedSubview(dot)
        }

        carrierLabel.font = font
        carrierLabel.textColor = .white
        carrierLabel.text = "iPod"
        carrierLabel.translatesAutoresizingMaskIntoConstraints = false

        timeLabel.font = font
        timeLabel.textColor = .white
        timeLabel.textAlignment = .center
        timeLabel.translatesAutoresizingMaskIntoConstraints = false

        battery.translatesAutoresizingMaskIntoConstraints = false

        addSubview(signalRow)
        addSubview(carrierLabel)
        addSubview(timeLabel)
        addSubview(battery)

        NSLayoutConstraint.activate([
            signalRow.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            signalRow.centerYAnchor.constraint(equalTo: centerYAnchor),

            carrierLabel.leadingAnchor.constraint(equalTo: signalRow.trailingAnchor, constant: 5),
            carrierLabel.centerYAnchor.constraint(equalTo: centerYAnchor),

            timeLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            timeLabel.centerYAnchor.constraint(equalTo: centerYAnchor),

            battery.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            battery.centerYAnchor.constraint(equalTo: centerYAnchor),
            battery.widthAnchor.constraint(equalToConstant: 26),
            battery.heightAnchor.constraint(equalToConstant: 12)
        ])

        updateTime()
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.updateTime() }
        }
    }

    private func updateTime() {
        let formatter = DateFormatter()
        formatter.dateFormat = "H:mm"
        timeLabel.text = formatter.string(from: Date())
    }
}

/// 状态栏右侧的电池：圆角描边 + 右侧小凸点 + 内部电量填充。
private final class SkeuoBatteryView: UIView {

    var level: CGFloat = 0.72 {
        didSet { setNeedsDisplay() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        let body = CGRect(x: 0.5, y: 0.5, width: rect.width - 4, height: rect.height - 1)
        let path = UIBezierPath(roundedRect: body, cornerRadius: 2.5)
        UIColor.white.withAlphaComponent(0.75).setStroke()
        path.lineWidth = 1
        path.stroke()

        let nub = CGRect(x: rect.width - 3, y: rect.midY - 2, width: 2, height: 4)
        UIColor.white.withAlphaComponent(0.75).setFill()
        UIBezierPath(roundedRect: nub, cornerRadius: 1).fill()

        let inset = body.insetBy(dx: 2, dy: 2)
        let fill = CGRect(
            x: inset.minX,
            y: inset.minY,
            width: max(0, inset.width * level),
            height: inset.height
        )
        UIColor.white.setFill()
        UIBezierPath(roundedRect: fill, cornerRadius: 1).fill()
    }
}
