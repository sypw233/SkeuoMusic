import UIKit

/// 自绘滑块：浅灰白凹槽轨道、带高光的蓝色已填充段、白色圆形滑块。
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
        colors: [SkeuoTheme.Color.sliderFillTop, SkeuoTheme.Color.sliderFillBottom]
    )
    private let thumb = SkeuoGradientView(
        colors: [SkeuoTheme.Color.sliderThumbTop, SkeuoTheme.Color.sliderThumbBottom]
    )

    private let trackHeight: CGFloat
    private let thumbSize: CGFloat

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: thumbSize + 8)
    }

    /// 搓擦条用细轨道，音量条用粗轨道（与定稿设计稿一致）。
    init(trackHeight: CGFloat = 4, thumbSize: CGFloat = 20) {
        self.trackHeight = trackHeight
        self.thumbSize = thumbSize
        super.init(frame: .zero)

        track.backgroundColor = SkeuoTheme.Color.sliderTrack
        track.layer.borderWidth = 1
        track.layer.borderColor = SkeuoTheme.Color.sliderTrackBorder.cgColor
        addSubview(track)

        fill.clipsToBounds = true
        addSubview(fill)

        thumb.layer.borderWidth = 1
        thumb.layer.borderColor = UIColor.black.withAlphaComponent(0.35).cgColor
        thumb.layer.shadowColor = UIColor.black.cgColor
        thumb.layer.shadowOpacity = 0.35
        thumb.layer.shadowOffset = CGSize(width: 0, height: 1)
        thumb.layer.shadowRadius = 2
        addSubview(thumb)

        isAccessibilityElement = true
        accessibilityTraits = .adjustable
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// 内部装饰视图（背景、高光线、图标）默认会参与命中测试，触摸会被它们吃掉，
    /// 控件本身永远收不到 tracking，所以这里统一由控件自己接管命中。
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        self.point(inside: point, with: event) ? self : nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()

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

    // MARK: - 触摸跟踪（点一下直接跳到该位置，拖动连续更新）

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        sendActions(for: .touchDown)
        updateValue(for: touch.location(in: self))
        return true
    }

    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        updateValue(for: touch.location(in: self))
        return true
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        super.endTracking(touch, with: event)
        sendActions(for: .editingDidEnd)
    }

    override func cancelTracking(with event: UIEvent?) {
        super.cancelTracking(with: event)
        sendActions(for: .editingDidEnd)
    }

    private func updateValue(for location: CGPoint) {
        let ratio = bounds.width > 0 ? Float(location.x / bounds.width) : 0
        value = minimumValue + (maximumValue - minimumValue) * min(max(ratio, 0), 1)
        sendActions(for: .valueChanged)
    }
}
