import UIKit

/// 自绘滑块：凹槽轨道、蓝色已填充段、带高光与投影的圆形滑块。
final class SkeuoSlider: UIControl {

    var minimumValue: Float = 0
    var maximumValue: Float = 1

    var value: Float = 0 {
        didSet {
            value = min(max(value, minimumValue), maximumValue)
            setNeedsLayout()
        }
    }

    private let track = UIView()
    private let fill = SkeuoGradientView(
        colors: [SkeuoTheme.Color.selectionTop, SkeuoTheme.Color.selectionBottom]
    )
    private let thumb = UIView()

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: 28)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)

        track.backgroundColor = SkeuoTheme.Color.controlTrack
        track.layer.borderWidth = 1
        track.layer.borderColor = UIColor.black.withAlphaComponent(0.5).cgColor
        addSubview(track)

        fill.clipsToBounds = true
        addSubview(fill)

        thumb.backgroundColor = UIColor(hex: 0xF4F4F4)
        thumb.layer.borderWidth = 1
        thumb.layer.borderColor = UIColor.black.withAlphaComponent(0.4).cgColor
        thumb.layer.shadowColor = UIColor.black.cgColor
        thumb.layer.shadowOpacity = 0.4
        thumb.layer.shadowOffset = CGSize(width: 0, height: 1)
        thumb.layer.shadowRadius = 2
        addSubview(thumb)

        addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:))))

        isAccessibilityElement = true
        accessibilityTraits = .adjustable
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        let trackHeight: CGFloat = 9
        let thumbSize: CGFloat = 22
        let trackRect = CGRect(
            x: 0,
            y: bounds.midY - trackHeight / 2,
            width: bounds.width,
            height: trackHeight
        )
        track.frame = trackRect
        track.layer.cornerRadius = trackHeight / 2

        let span = maximumValue - minimumValue
        let ratio = span > 0 ? CGFloat((value - minimumValue) / span) : 0
        let fillWidth = trackRect.width * ratio

        fill.frame = CGRect(x: trackRect.minX, y: trackRect.minY, width: fillWidth, height: trackHeight)
        fill.layer.cornerRadius = trackHeight / 2

        thumb.frame = CGRect(
            x: trackRect.minX + fillWidth - thumbSize / 2,
            y: bounds.midY - thumbSize / 2,
            width: thumbSize,
            height: thumbSize
        )
        thumb.layer.cornerRadius = thumbSize / 2
    }

    override func accessibilityIncrement() {
        value += (maximumValue - minimumValue) / 10
        sendActions(for: .valueChanged)
    }

    override func accessibilityDecrement() {
        value -= (maximumValue - minimumValue) / 10
        sendActions(for: .valueChanged)
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        let location = gesture.location(in: self)
        let ratio = bounds.width > 0 ? Float(location.x / bounds.width) : 0
        value = minimumValue + (maximumValue - minimumValue) * min(max(ratio, 0), 1)
        sendActions(for: .valueChanged)

        if gesture.state == .ended || gesture.state == .cancelled {
            sendActions(for: .editingDidEnd)
        }
    }
}
