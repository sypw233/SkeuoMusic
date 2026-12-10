import Foundation

/// 只依赖 Foundation 的布局常量与几何模型。
///
/// UIKit 那边（`SkeuoTheme.Metrics`）直接引用这里的数值，Linux 上的单测也用同一份数值
/// 推算正在播放页的每一块区域——常量只有一处定义，不会出现「测试算的是 44、真机跑的是 54」。
public enum SkeuoLayoutTokens {
    /// iOS 5 真机状态栏 20 点。全面屏上由系统状态栏占据安全区，这个值只作历史参照。
    public static let statusBarHeight: CGFloat = 20
    public static let navBarHeight: CGFloat = 44
    public static let tabBarHeight: CGFloat = 49
    public static let controlBandHeight: CGFloat = 46
    public static let volumeAreaHeight: CGFloat = 44
    public static let volumeSliderTopInset: CGFloat = 12
    public static let volumeSliderSideInset: CGFloat = 30
    public static let volumeSliderHeight: CGFloat = 30
    public static let artworkMinSide: CGFloat = 120
    public static let transportSideInset: CGFloat = 26
}

/// 正在播放页各区域的矩形（点为单位，原点在屏幕左上角）。
public struct NowPlayingFrames: Equatable {
    public let navBar: CGRect
    public let navContent: CGRect
    public let artworkArea: CGRect
    public let artwork: CGRect
    public let controlBand: CGRect
    public let volumeArea: CGRect
    public let volumeSlider: CGRect
}

public enum NowPlayingLayout {
    /// 完全对齐 2011 年 iOS 5 音乐 App 的结构：
    /// 导航栏贴着安全区下沿（不留任何黑边）→ 封面区（通宽正方形，顶部对齐）→ 46 点控制带 → 音量区到底。
    public static func frames(
        size: CGSize,
        safeAreaTop: CGFloat,
        tokens: SkeuoLayoutTokens.Type = SkeuoLayoutTokens.self
    ) -> NowPlayingFrames {
        let width = size.width
        let navBarHeight = safeAreaTop + SkeuoLayoutTokens.navBarHeight
        let navBar = CGRect(x: 0, y: 0, width: width, height: navBarHeight)
        let navContent = CGRect(x: 0, y: safeAreaTop, width: width, height: SkeuoLayoutTokens.navBarHeight)

        let areaTop = navBar.maxY
        let band = SkeuoLayoutTokens.controlBandHeight
        let volume = SkeuoLayoutTokens.volumeAreaHeight

        // 官方《iPhone 使用手册（iOS 5.0）》的正在播放页：封面**铺满**导航栏与控制带之间的全部区域，
        // 按长宽比裁切（aspect fill），所以从导航栏到封面之间没有任何黑边；控制带与音量条压在屏幕底部。
        let areaHeight = max(0, size.height - areaTop - band - volume)
        let artworkArea = CGRect(x: 0, y: areaTop, width: width, height: areaHeight)
        let artwork = artworkArea

        let controlBand = CGRect(x: 0, y: artworkArea.maxY, width: width, height: band)
        let volumeArea = CGRect(x: 0, y: controlBand.maxY, width: width, height: volume)
        let sliderWidth = max(0, width - SkeuoLayoutTokens.volumeSliderSideInset * 2)
        let volumeSlider = CGRect(
            x: SkeuoLayoutTokens.volumeSliderSideInset,
            y: volumeArea.minY + SkeuoLayoutTokens.volumeSliderTopInset,
            width: sliderWidth,
            height: SkeuoLayoutTokens.volumeSliderHeight
        )

        return NowPlayingFrames(
            navBar: navBar,
            navContent: navContent,
            artworkArea: artworkArea,
            artwork: artwork,
            controlBand: controlBand,
            volumeArea: volumeArea,
            volumeSlider: volumeSlider
        )
    }
}
