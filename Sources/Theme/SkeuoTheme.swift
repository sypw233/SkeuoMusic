import UIKit

/// 全局视觉 token。取值来自定稿设计稿与 iOS 5 官方规范，页面里不写散值。
/// 尺寸按现代全面屏放大：导航栏 44 点、标签栏 54 点、列表行 56 点。
enum SkeuoTheme {

    enum Color {
        // 导航栏：黑色亮面渐变
        static let navBarTop = UIColor(hex: 0x3C3C3C)
        static let navBarBottom = UIColor(hex: 0x0B0B0B)
        static let navBarHighlight = UIColor.white.withAlphaComponent(0.28)
        static let navBarShadow = UIColor.black.withAlphaComponent(0.7)

        // 导航栏上的圆角按钮
        static let navButtonTop = UIColor(hex: 0x6E6E6E)
        static let navButtonBottom = UIColor(hex: 0x2C2C2C)
        static let navButtonPressedTop = UIColor(hex: 0x2C2C2C)
        static let navButtonPressedBottom = UIColor(hex: 0x181818)

        // 标签栏
        static let tabBarTop = UIColor(hex: 0x262626)
        static let tabBarBottom = UIColor(hex: 0x070707)
        static let tabSelectedTop = UIColor(hex: 0x6C6C6C)
        static let tabSelectedBottom = UIColor(hex: 0x3A3A3A)
        static let tabIcon = UIColor.white
        static let tabIconDim = UIColor(white: 0.68, alpha: 1)

        // 搜索条
        static let searchStripTop = UIColor(hex: 0xDEDEDE)
        static let searchStripBottom = UIColor(hex: 0xC2C2C2)
        static let searchFieldBackground = UIColor(hex: 0xF4F4F4)
        static let searchFieldBorder = UIColor(hex: 0xA6A6A6)

        // 表格
        static let tableBackground = UIColor.white
        static let tableSeparator = UIColor(hex: 0xC8C8C8)
        static let selectionTop = UIColor(hex: 0x2B8CFF)
        static let selectionBottom = UIColor(hex: 0x0A56C2)

        // 正在播放
        static let nowPlayingBase = UIColor.black
        static let controlBandTop = UIColor(hex: 0x4E4E4E)
        static let controlBandBottom = UIColor(hex: 0x151515)
        static let controlBandHighlight = UIColor.white.withAlphaComponent(0.24)
        static let morePanelTop = UIColor(hex: 0x303030)
        static let morePanelBottom = UIColor(hex: 0x141414)
        static let placeholderArtworkTop = UIColor(hex: 0x2A2A2A)
        static let placeholderArtworkBottom = UIColor(hex: 0x121212)

        // 深色表格（曲目列表）
        static let darkRowTop = UIColor(hex: 0x2E2E2E)
        static let darkRowBottom = UIColor(hex: 0x252525)
        static let darkRowPlayingTop = UIColor(hex: 0x3C3C3C)
        static let darkRowPlayingBottom = UIColor(hex: 0x323232)
        static let darkSeparator = UIColor(hex: 0x101010)
        static let darkRatingBar = UIColor(hex: 0x090909)

        // 滑块
        static let sliderTrack = UIColor(hex: 0xD9D9D9)
        static let sliderTrackBorder = UIColor.black.withAlphaComponent(0.35)
        static let sliderFillTop = UIColor(hex: 0x8CC8FF)
        static let sliderFillBottom = UIColor(hex: 0x1E74D8)
        static let sliderThumbTop = UIColor(hex: 0xFFFFFF)
        static let sliderThumbBottom = UIColor(hex: 0xC8C8C8)

        // 文字
        static let textPrimary = UIColor(hex: 0x111111)
        static let textSecondary = UIColor(hex: 0x6B6B6B)
        static let textOnDark = UIColor.white
        static let textOnDarkSecondary = UIColor(white: 1, alpha: 0.62)
        static let playingBlue = UIColor(hex: 0x1E6FD9)
        static let activeBlue = UIColor(hex: 0x4AA3FF)
        static let actionBlue = UIColor(hex: 0x1B6FD6)
    }

    enum Metrics {
        static let navBarHeight: CGFloat = 44
        static let tabBarHeight: CGFloat = 54
        static let rowHeight: CGFloat = 56
        static let searchStripHeight: CGFloat = 52
        static let searchFieldHeight: CGFloat = 36
        static let buttonCornerRadius: CGFloat = 10
        static let buttonHeight: CGFloat = 32
        static let navIconSize: CGFloat = 20
        static let tabIconSize: CGFloat = 30
        static let minTouchTarget: CGFloat = 44
        static let controlBandHeight: CGFloat = 60
        static let volumeAreaHeight: CGFloat = 48
        static let morePanelHeight: CGFloat = 104
        static let ratingBarHeight: CGFloat = 60
        static let artworkThumbnailSize: CGFloat = 34
        static let sectionHeaderHeight: CGFloat = 30
        static let gridSpacing: CGFloat = 16
        static let gridLabelHeight: CGFloat = 44
    }

    enum Font {
        static func navTitle() -> UIFont { named("Helvetica-Bold", size: 20, fallback: .bold) }
        static func navStackPrimary() -> UIFont { named("Helvetica-Bold", size: 15, fallback: .bold) }
        static func navStackSecondary() -> UIFont { named("Helvetica", size: 12, fallback: .regular) }
        static func rowTitle() -> UIFont { named("Helvetica", size: 20, fallback: .regular) }
        static func rowDetail() -> UIFont { named("Helvetica", size: 17, fallback: .regular) }
        static func darkRow() -> UIFont { named("Helvetica-Bold", size: 18, fallback: .bold) }
        static func control() -> UIFont { named("Helvetica-Bold", size: 13, fallback: .bold) }
        static func tabLabel() -> UIFont { named("Helvetica", size: 13, fallback: .regular) }
        static func timeLabel() -> UIFont { named("Helvetica-Bold", size: 15, fallback: .bold) }
        static func indexLabel() -> UIFont { named("Helvetica-Bold", size: 13, fallback: .bold) }
        static func coverInitial() -> UIFont { named("Helvetica-Bold", size: 260, fallback: .bold) }
        static func gridTitle() -> UIFont { named("Helvetica-Bold", size: 15, fallback: .bold) }
        static func gridDetail() -> UIFont { named("Helvetica", size: 13, fallback: .regular) }
        static func sectionHeader() -> UIFont { named("Helvetica-Bold", size: 17, fallback: .bold) }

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
