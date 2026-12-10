import XCTest
@testable import SkeuoMusic

/// 正在播放页的几何对照：数值取自《iPhone 使用手册（iOS 5.0）》正在播放页截图量测，
/// 也就是 44 点导航栏 / 通宽封面 / 46 点控制带 / 44 点音量区，四块首尾相接。
final class NowPlayingLayoutTests: XCTestCase {

    private func frames(width: CGFloat = 402, height: CGFloat = 874, safeTop: CGFloat = 59) -> NowPlayingFrames {
        NowPlayingLayout.frames(size: CGSize(width: width, height: height), safeAreaTop: safeTop)
    }

    func testArtworkFillsAreaRightBelowNavigationBar() {
        let f = frames()
        XCTAssertEqual(f.navBar.maxY, 59 + SkeuoLayoutTokens.navBarHeight, accuracy: 0.001)
        XCTAssertEqual(f.artworkArea.minY, f.navBar.maxY, accuracy: 0.001, "封面区必须紧贴导航栏")
        XCTAssertEqual(f.artwork.minY, f.navBar.maxY, accuracy: 0.001, "封面顶上不许留黑边")
        XCTAssertEqual(f.artwork, f.artworkArea, "封面铺满整个封面区（按长宽比裁切），不是留边的正方形")
    }

    func testArtworkIsFullWidth() {
        let f = frames()
        XCTAssertEqual(f.artwork.minX, 0, accuracy: 0.001)
        XCTAssertEqual(f.artwork.width, 402, accuracy: 0.001, "封面通宽，和官方截图一致")
        XCTAssertEqual(f.artwork.height, 681, accuracy: 0.001, "封面高度吃掉导航栏与控制带之间的全部空间")
    }

    func testSectionsStackAndFillTheScreen() {
        let f = frames()
        XCTAssertEqual(f.controlBand.minY, f.artworkArea.maxY, accuracy: 0.001, "控制带紧贴封面底部")
        XCTAssertEqual(f.controlBand.height, 46, accuracy: 0.001)
        XCTAssertEqual(f.volumeArea.minY, f.controlBand.maxY, accuracy: 0.001)
        XCTAssertEqual(f.volumeArea.height, 44, accuracy: 0.001)
        XCTAssertEqual(f.volumeArea.maxY, 874, accuracy: 0.001, "音量区压到屏幕底部，不留缝")
    }

    func testShortScreenKeepsSameStructure() {
        // 3.5 英寸原尺寸：320×480、状态栏 20 点。
        let f = frames(width: 320, height: 480, safeTop: 20)
        XCTAssertEqual(f.navBar.maxY, 64, accuracy: 0.001)
        XCTAssertEqual(f.artwork.minY, 64, accuracy: 0.001)
        XCTAssertEqual(f.artwork.height, 480 - 64 - 46 - 44, accuracy: 0.001)
        XCTAssertEqual(f.controlBand.maxY, 436, accuracy: 0.001)
        XCTAssertEqual(f.volumeArea.maxY, 480, accuracy: 0.001)
    }

    func testVolumeSliderInsets() {
        let f = frames()
        XCTAssertEqual(f.volumeSlider.minX, 30, accuracy: 0.001)
        XCTAssertEqual(f.volumeSlider.width, 342, accuracy: 0.001)
        XCTAssertEqual(f.volumeSlider.minY, f.volumeArea.minY + 12, accuracy: 0.001)
    }

    /// 任何屏幕尺寸下，四块区域都必须首尾相接、总高度等于屏高——这是「没有黑边」的形式化断言。
    func testNoGapsOnAnyScreenSize() {
        let sizes: [(CGFloat, CGFloat, CGFloat)] = [(320, 480, 20), (375, 667, 20), (390, 844, 47), (402, 874, 59), (440, 956, 62)]
        for (w, h, top) in sizes {
            let f = frames(width: w, height: h, safeTop: top)
            XCTAssertEqual(f.navBar.maxY, f.artworkArea.minY, accuracy: 0.001, "\(w)x\(h) 导航栏与封面之间有空隙")
            XCTAssertEqual(f.artworkArea.maxY, f.controlBand.minY, accuracy: 0.001, "\(w)x\(h) 封面与控制带之间有空隙")
            XCTAssertEqual(f.controlBand.maxY, f.volumeArea.minY, accuracy: 0.001, "\(w)x\(h) 控制带与音量区之间有空隙")
            XCTAssertEqual(f.volumeArea.maxY, h, accuracy: 0.001, "\(w)x\(h) 底部没铺满")
        }
    }
}
