import XCTest

/// 界面走查：在模拟器里把主要页面各拍一张，CI 会把截图带回仓库，用来和设计稿逐张比对。
/// 启动时带 `--demo-seed`，应用会注入演示曲目，页面才有内容可拍。
final class ScreenshotTests: XCTestCase {

    private var outputDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("shots", isDirectory: true)
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
    }

    func testCaptureScreens() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--demo-seed"]
        app.launch()

        // 歌曲列表（默认页）
        XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: 20))
        settle()
        capture("01-songs", app: app)

        // 正在播放：点第一首
        app.cells.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["曲目列表"].waitForExistence(timeout: 10))
        settle()
        capture("02-now-playing", app: app)

        // 更多控制：轻点封面
        let artwork = app.descendants(matching: .any).matching(identifier: "artwork").firstMatch
        XCTAssertTrue(artwork.waitForExistence(timeout: 10))
        artwork.tap()
        settle()
        capture("03-more-controls", app: app)

        // 曲目列表
        app.buttons["曲目列表"].tap()
        settle()
        capture("04-track-list", app: app)

        // 回到列表页
        app.buttons["返回"].firstMatch.tap()
        settle()
        app.buttons["返回"].firstMatch.tap()
        settle()

        // 其余四个标签页
        app.buttons["播放列表"].tap()
        settle()
        capture("05-playlists", app: app)

        app.buttons["艺人"].tap()
        settle()
        capture("06-artists", app: app)

        app.buttons["专辑"].tap()
        settle()
        capture("07-albums", app: app)

        app.buttons["更多"].tap()
        settle()
        capture("08-more", app: app)
    }

    // MARK: - 辅助

    private func settle() {
        // 页面切换与封面加载都有动画，留一点时间让画面稳定。
        Thread.sleep(forTimeInterval: 1.2)
    }

    private func capture(_ name: String, app: XCUIApplication) {
        let screenshot = XCUIScreen.main.screenshot()
        let url = outputDirectory.appendingPathComponent("\(name).png")
        try? screenshot.pngRepresentation.write(to: url)

        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
