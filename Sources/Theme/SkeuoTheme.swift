import UIKit

/// 全局视觉 token。所有颜色、尺寸、字体都从这里取，页面里不写散值。
/// 初值按 iOS 5 观感设定，后续对照参考截图与设计稿校准。
enum SkeuoTheme {

    enum Color {
        static let navBarTop = UIColor(hex: 0x6E6E6E)
        static let navBarBottom = UIColor(hex: 0x1C1C1C)
        static let tabBarTop = UIColor(hex: 0x8A8A8A)
        static let tabBarBottom = UIColor(hex: 0x3A3A3A)
        static let selectionTop = UIColor(hex: 0x2B8CFF)
        static let selectionBottom = UIColor(hex: 0x0A56C2)
        static let tableBackground = UIColor.white
        static let tableSeparator = UIColor(hex: 0xC8C8C8)
        static let nowPlayingBase = UIColor(hex: 0x2A2A2A)
        static let controlTrack = UIColor(hex: 0x3A3A3A)
        static let textPrimary = UIColor(hex: 0x111111)
        static let textSecondary = UIColor(hex: 0x666666)
        static let textOnDark = UIColor.white
    }

    enum Metrics {
        static let navBarHeight: CGFloat = 44
        static let tabBarHeight: CGFloat = 49
        static let rowHeight: CGFloat = 44
        static let buttonCornerRadius: CGFloat = 9
        static let artworkCornerRadius: CGFloat = 5
        static let alertCornerRadius: CGFloat = 12
    }

    enum Font {
        static func navTitle() -> UIFont { named("HelveticaNeue-Bold", size: 17, fallback: .bold) }
        static func rowTitle() -> UIFont { named("HelveticaNeue", size: 16, fallback: .regular) }
        static func rowDetail() -> UIFont { named("HelveticaNeue", size: 13, fallback: .regular) }
        static func control() -> UIFont { named("HelveticaNeue-Bold", size: 14, fallback: .bold) }

        private static func named(_ name: String, size: CGFloat, fallback: UIFont.Weight) -> UIFont {
            UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: fallback)
        }
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
