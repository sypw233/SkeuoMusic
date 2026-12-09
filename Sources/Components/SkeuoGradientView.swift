import UIKit

/// 纵向渐变底板：导航栏、标签栏、按钮、选中态都用它。
final class SkeuoGradientView: UIView {

    private var gradientColors: [UIColor]
    private let gradientLocations: [NSNumber]?

    init(colors: [UIColor], locations: [NSNumber]? = nil) {
        self.gradientColors = colors
        self.gradientLocations = locations
        super.init(frame: .zero)
        applyColors()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override class var layerClass: AnyClass { CAGradientLayer.self }

    private var gradientLayer: CAGradientLayer { layer as! CAGradientLayer }

    func setColors(_ colors: [UIColor]) {
        gradientColors = colors
        applyColors()
    }

    private func applyColors() {
        gradientLayer.colors = gradientColors.map(\.cgColor)
        gradientLayer.locations = gradientLocations
        gradientLayer.startPoint = CGPoint(x: 0.5, y: 0)
        gradientLayer.endPoint = CGPoint(x: 0.5, y: 1)
    }
}

/// 径向高光：控制带顶部中央那块柔和的反光，设计稿里有。
final class SkeuoGlowView: UIView {

    override class var layerClass: AnyClass { CAGradientLayer.self }

    init(color: UIColor) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        let gradient = layer as! CAGradientLayer
        gradient.type = .radial
        gradient.colors = [color.cgColor, color.withAlphaComponent(0).cgColor]
        gradient.locations = [0, 1]
        gradient.startPoint = CGPoint(x: 0.5, y: 0)
        gradient.endPoint = CGPoint(x: 1, y: 1)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
