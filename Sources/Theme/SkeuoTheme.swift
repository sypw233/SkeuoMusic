import UIKit

/// 全局视觉 token。取值以 2011 年 iOS 5 真机与官方 HIG 为准，页面里不写散值：
/// 导航栏 44 点、标签栏 49 点、列表行 44 点、导航栏按钮高 30 点、标签图标 30 点 / 标签字 10 点。
/// 全面屏机型上状态栏已隐藏，导航栏背景整条铺到屏幕顶端以吃掉灵动岛安全区。
enum SkeuoTheme {

    enum Color {
        // 导航栏：深灰到黑的亮面渐变（设计稿实测上 #2E2D2F → 下 #1B1A1C）
        static let navBarTop = UIColor(hex: 0x2E2D2F)
        static let navBarBottom = UIColor(hex: 0x1B1A1C)
        static let navBarHighlight = UIColor.white.withAlphaComponent(0.28)
        static let navBarShadow = UIColor.black.withAlphaComponent(0.7)

        // iOS 5 导航栏的亮面渐变：按官方手册截图实测，上半灰 → 一道高光分界 → 下半近黑。
        static let navBarGradient: [UIColor] = [
            UIColor(hex: 0x565656), UIColor(hex: 0x262626), UIColor(hex: 0x0C0C0C), UIColor(hex: 0x000000)
        ]
        static let navBarGradientLocations: [NSNumber] = [0, 0.42, 0.48, 1]

        // 控制带同样是一半亮一半暗的亮面渐变（实测 #555555 → #3C3C3C → #2D2D2D → #161616）。
        static let controlBandGradient: [UIColor] = [
            UIColor(hex: 0x555555), UIColor(hex: 0x3C3C3C), UIColor(hex: 0x2D2D2D), UIColor(hex: 0x161616)
        ]
        static let controlBandGradientLocations: [NSNumber] = [0, 0.45, 0.52, 1]

        // 「其他音频控制」面板是盖在封面上的半透明深色蒙层，封面在后面隐约可见。
        static let morePanelGradient: [UIColor] = [
            UIColor(hex: 0x1B2A3A, alpha: 0.92), UIColor(hex: 0x0A1016, alpha: 0.95)
        ]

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

        // 表格（设计稿实测行底色 #F2F1F1、分隔线 #DCDCDC）
        static let tableBackground = UIColor(hex: 0xF2F1F1)
        static let tableSeparator = UIColor(hex: 0xDCDCDC)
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
        static let lyricsDim = UIColor(white: 1, alpha: 0.42)
        // 设计稿实测正在播放行的蓝色标题 #00389E
        static let playingBlue = UIColor(hex: 0x00389E)
        static let activeBlue = UIColor(hex: 0x4AA3FF)
        static let actionBlue = UIColor(hex: 0x1B6FD6)
    }

    enum Metrics {
        // 数值全部来自 SkeuoLayoutTokens（纯 Foundation），Linux 单测与真机共用同一份常量。
        /// 列表类页面导航栏高度（v4 列表设计稿实测 39 点）。
        /// 假状态栏高度（iOS 5 真机 20 点），紧贴在导航栏上方。
        static let statusBarHeight = SkeuoLayoutTokens.statusBarHeight
        static let navBarHeight = SkeuoLayoutTokens.navBarHeight
        /// 播放页与曲目列表页导航栏高度（v4 更多控制设计稿实测 54 点）。
        static let playerNavBarHeight = SkeuoLayoutTokens.navBarHeight
        static let tabBarHeight = SkeuoLayoutTokens.tabBarHeight
        static let rowHeight: CGFloat = 44
        /// 深色曲目列表行高（v3 曲目列表设计稿实测约 53 点）。
        static let darkRowHeight: CGFloat = 44
        static let searchStripHeight: CGFloat = 44
        static let searchFieldHeight: CGFloat = 28
        static let buttonCornerRadius: CGFloat = 6
        static let buttonHeight: CGFloat = 30
        static let navIconSize: CGFloat = 20
        static let tabIconSize: CGFloat = 30
        static let minTouchTarget: CGFloat = 44
        static let controlBandHeight = SkeuoLayoutTokens.controlBandHeight
        static let volumeAreaHeight = SkeuoLayoutTokens.volumeAreaHeight
        static let morePanelHeight: CGFloat = 104
        static let ratingBarHeight: CGFloat = 44
        static let artworkThumbnailSize: CGFloat = 32
        /// 主页底部常驻的播放状态条高度。
        static let miniPlayerHeight: CGFloat = 44
        static let sectionHeaderHeight: CGFloat = 22
        static let gridSpacing: CGFloat = 16
        static let gridLabelHeight: CGFloat = 32
        /// 列表行内边距（设计稿实测：标题左 27 点、时长右 16.5 点、喇叭图标左 6 点）。
        static let rowTitleInset: CGFloat = 28
        static let rowDurationInset: CGFloat = 18
        static let rowIconInset: CGFloat = 8
        /// 搜索框左右内边距（设计稿实测 13 点）。
        static let searchFieldInset: CGFloat = 14
    }

    enum Font {
        static func navTitle() -> UIFont { named("Helvetica-Bold", size: 20, fallback: .bold) }
        static func navStackPrimary() -> UIFont { named("Helvetica-Bold", size: 14, fallback: .bold) }
        static func navStackSecondary() -> UIFont { named("Helvetica", size: 11, fallback: .regular) }
        static func rowTitle() -> UIFont { named("Helvetica", size: 17, fallback: .regular) }
        static func rowDetail() -> UIFont { named("Helvetica", size: 13, fallback: .regular) }
        static func darkRow() -> UIFont { named("Helvetica", size: 17, fallback: .regular) }
        /// 深色曲目列表用：官方截图里是偏粗的白字。
        static func darkRowBold() -> UIFont { named("Helvetica-Bold", size: 17, fallback: .bold) }
        static func control() -> UIFont { named("Helvetica-Bold", size: 13, fallback: .bold) }
        static func tabLabel() -> UIFont { named("Helvetica", size: 10, fallback: .regular) }
        static func timeLabel() -> UIFont { named("Helvetica-Bold", size: 13, fallback: .bold) }
        static func indexLabel() -> UIFont { named("Helvetica-Bold", size: 13, fallback: .bold) }
        static func coverInitial() -> UIFont { named("Helvetica-Bold", size: 260, fallback: .bold) }
        static func gridTitle() -> UIFont { named("Helvetica-Bold", size: 13, fallback: .bold) }
        static func gridDetail() -> UIFont { named("Helvetica", size: 11, fallback: .regular) }
        static func sectionHeader() -> UIFont { named("Helvetica-Bold", size: 13, fallback: .bold) }
        static func lyricsLine() -> UIFont { named("Helvetica", size: 17, fallback: .regular) }
        static func lyricsCurrent() -> UIFont { named("Helvetica-Bold", size: 20, fallback: .bold) }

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
