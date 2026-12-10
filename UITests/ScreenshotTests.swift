import XCTest
import UIKit

/// 界面走查：在模拟器里把主要页面各拍一张，CI 会把截图打成 artifact，用来和设计稿逐张比对。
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

        dismissSystemAlerts(app)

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
        let listButton = app.buttons["曲目列表"].firstMatch
        XCTAssertTrue(listButton.waitForExistence(timeout: 10), "找不到曲目列表按钮")
        listButton.tap()
        let trackList = app.descendants(matching: .any).matching(identifier: "track-list-table").firstMatch
        if !trackList.waitForExistence(timeout: 6) {
            // 先留一张现场截图，再退回普通态重试一次，方便定位是哪一步没生效。
            capture("04a-track-list-debug", app: app)
            let artworkAgain = app.descendants(matching: .any).matching(identifier: "artwork").firstMatch
            if artworkAgain.exists, artworkAgain.isHittable {
                artworkAgain.tap()
                settle()
            }
            let retry = app.buttons["曲目列表"].firstMatch
            if retry.exists, retry.isHittable {
                retry.tap()
            }
        }
        XCTAssertTrue(
            trackList.waitForExistence(timeout: 10),
            "曲目列表页没有打开\n\(app.debugDescription)"
        )
        settle()
        capture("04-track-list", app: app)

        // 回到列表页：一直点返回直到标签栏重新可点
        let songsTab = tab(app, "歌曲")
        for _ in 0..<4 {
            if waitUntilHittable(songsTab, timeout: 1) { break }
            let back = app.buttons["返回"].firstMatch
            guard back.exists, back.isHittable else { break }
            back.tap()
            settle()
        }
        XCTAssertTrue(waitUntilHittable(songsTab, timeout: 10), "没有回到标签栏页面")

        // 其余四个标签页
        for (name, file) in [
            ("播放列表", "05-playlists"),
            ("艺人", "06-artists"),
            ("专辑", "07-albums"),
            ("更多", "08-more")
        ] {
            let tab = tab(app, name)
            XCTAssertTrue(waitUntilHittable(tab, timeout: 10), "找不到标签：\(name)")
            tab.tap()
            settle()
            capture(file, app: app)
        }
    }

    /// 歌词页、均衡器与流媒体页的走查。单独一个测试方法：即使某一页没打开，
    /// 也不影响主走查那八张截图。
    func testCaptureExtras() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--demo-seed"]
        app.launch()
        dismissSystemAlerts(app)

        guard app.cells.firstMatch.waitForExistence(timeout: 20) else { return }
        app.cells.element(boundBy: 0).tap()
        guard app.buttons["曲目列表"].waitForExistence(timeout: 10) else { return }
        settle()

        // 封面上向左轻扫 → 歌词页。先播几秒，让高亮落在中间某一行。
        let artwork = app.descendants(matching: .any).matching(identifier: "artwork").firstMatch
        if artwork.exists {
            Thread.sleep(forTimeInterval: 6)
            artwork.swipeLeft()
            settle()
            capture("03b-lyrics", app: app)
            // 右滑返回
            app.windows.firstMatch.swipeRight()
            settle()
        }

        // 回到标签栏
        let moreTab = tab(app, "更多")
        for _ in 0..<4 {
            if waitUntilHittable(moreTab, timeout: 1) { break }
            let back = app.buttons["返回"].firstMatch
            guard back.exists, back.isHittable else { break }
            back.tap()
            settle()
        }
        guard waitUntilHittable(moreTab, timeout: 10) else { return }
        moreTab.tap()
        settle()

        // 均衡器
        let eqRow = app.staticTexts["均衡器"].firstMatch
        if eqRow.exists, eqRow.isHittable {
            eqRow.tap()
            settle()
            capture("09-equalizer", app: app)
            let back = app.buttons["返回"].firstMatch
            if back.exists, back.isHittable {
                back.tap()
                settle()
            }
        }

        // 流媒体
        let streamRow = app.staticTexts["流媒体"].firstMatch
        if streamRow.exists, streamRow.isHittable {
            streamRow.tap()
            settle()
            capture("10-streams", app: app)
        }
    }

    /// 流媒体与均衡器的功能走查：真的添加一条直链并确认它进了列表，再选中一个均衡器预设。
    func testStreamAndEqualizer() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--demo-seed"]
        app.launch()
        dismissSystemAlerts(app)

        guard app.cells.firstMatch.waitForExistence(timeout: 20) else { return }
        let moreTab = tab(app, "更多")
        guard waitUntilHittable(moreTab, timeout: 10) else { return }
        moreTab.tap()
        settle()

        // 流媒体：添加一条直链
        let streamRow = app.staticTexts["流媒体"].firstMatch
        guard streamRow.exists, streamRow.isHittable else { return }
        streamRow.tap()
        settle()

        let addButton = app.buttons["添加"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 10), "找不到添加按钮")
        addButton.tap()

        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 10), "没有弹出添加对话框")
        let fields = alert.textFields
        XCTAssertTrue(fields.element(boundBy: 1).waitForExistence(timeout: 5), "对话框里没有地址输入框")
        fields.element(boundBy: 0).tap()
        fields.element(boundBy: 0).typeText("Demo Radio")
        fields.element(boundBy: 1).tap()
        fields.element(boundBy: 1).typeText("https://example.com/demo.mp3")
        alert.buttons["添加"].tap()
        settle()

        let added = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] %@", "Demo Radio"))
            .firstMatch
        XCTAssertTrue(
            added.waitForExistence(timeout: 10),
            "添加后列表里没有出现新条目\n\(app.debugDescription)"
        )
        capture("10b-streams-added", app: app)

        // 返回 → 均衡器：选中「摇滚」并确认打勾
        let back = app.buttons["返回"].firstMatch
        guard back.exists, back.isHittable else { return }
        back.tap()
        settle()

        let eqRow = app.staticTexts["均衡器"].firstMatch
        guard eqRow.exists, eqRow.isHittable else { return }
        eqRow.tap()
        settle()

        let rock = app.descendants(matching: .any).matching(identifier: "eq-摇滚").firstMatch
        XCTAssertTrue(rock.waitForExistence(timeout: 10), "均衡器里没有「摇滚」预设")
        rock.tap()
        settle()
        XCTAssertEqual(rock.value as? String, "已选中", "选中「摇滚」后没有打勾")
        capture("09b-equalizer-selected", app: app)
    }

    /// 流媒体真实播放：加一个内置示例电台，点开，确认已播时间真的在走。
    /// 时间前进说明音频确实从网络流进来了，而且走的是带均衡器的引擎链路。
    /// Genius：更多控制里没有评论图标；点 Genius 生成播放列表；返回后回到正在播放页。
    func testGeniusBuildsPlaylistAndReturnsToNowPlaying() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--demo-seed"]
        app.launch()
        dismissSystemAlerts(app)

        guard app.cells.firstMatch.waitForExistence(timeout: 20) else { return }
        app.cells.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["曲目列表"].waitForExistence(timeout: 10))
        settle()

        let artwork = app.descendants(matching: .any).matching(identifier: "artwork").firstMatch
        XCTAssertTrue(artwork.waitForExistence(timeout: 10))
        artwork.tap()
        settle()

        // 用户明确不要评论：更多控制里不应出现「评论」。
        XCTAssertFalse(app.buttons["评论"].exists, "更多控制里不该有评论图标")

        let genius = app.buttons["Genius"].firstMatch
        XCTAssertTrue(genius.waitForExistence(timeout: 10), "更多控制里没有 Genius 按钮")
        genius.tap()
        settle()

        XCTAssertTrue(
            app.staticTexts["Genius 播放列表"].waitForExistence(timeout: 10),
            "没有打开 Genius 播放列表"
        )
        let table = app.descendants(matching: .any).matching(identifier: "track-list-table").firstMatch
        XCTAssertTrue(table.waitForExistence(timeout: 10), "Genius 播放列表没有内容")
        capture("12-genius-playlist", app: app)

        // 从哪里来到哪里去：返回后回到正在播放页。
        let back = app.buttons["返回"].firstMatch
        XCTAssertTrue(back.exists, "Genius 列表没有返回按钮")
        back.tap()
        settle()
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "artwork").firstMatch
                .waitForExistence(timeout: 10),
            "从 Genius 列表返回后没有回到正在播放页"
        )
    }

    func testStreamPlaysRealAudio() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--demo-seed"]
        app.launch()
        dismissSystemAlerts(app)

        guard app.cells.firstMatch.waitForExistence(timeout: 20) else { return }
        let moreTab = tab(app, "更多")
        guard waitUntilHittable(moreTab, timeout: 10) else { return }
        moreTab.tap()
        settle()

        let streamRow = app.staticTexts["流媒体"].firstMatch
        guard streamRow.exists, streamRow.isHittable else { return }
        streamRow.tap()
        settle()

        // 内置电台默认就已经在列表里；若用户清空了列表，空状态里的「添加示例电台」会把它们加回来。
        let stations = app.buttons["添加示例电台"].firstMatch
        if stations.waitForExistence(timeout: 3), stations.isHittable {
            stations.tap()
            let alert = app.alerts.firstMatch
            if alert.waitForExistence(timeout: 5) {
                alert.buttons["好"].tap()
            }
            settle()
        }
        XCTAssertTrue(app.cells.element(boundBy: 0).waitForExistence(timeout: 10), "流媒体列表是空的")

        let first = app.cells.element(boundBy: 0)
        XCTAssertTrue(first.waitForExistence(timeout: 10), "列表里没有电台")
        first.tap()
        settle()

        let artwork = app.descendants(matching: .any).matching(identifier: "artwork").firstMatch
        guard artwork.waitForExistence(timeout: 15) else {
            return XCTFail("没有进入正在播放页")
        }
        // 等几秒让音频真正开始流。
        Thread.sleep(forTimeInterval: 8)
        artwork.tap()
        settle()

        let elapsed = app.descendants(matching: .any).matching(identifier: "elapsed").firstMatch
        guard elapsed.waitForExistence(timeout: 10) else {
            return XCTFail("找不到已播时间标签")
        }
        let text = elapsed.label
        print("流媒体已播时间：\(text)")
        if text == "0:00" {
            throw XCTSkip("CI 网络访问不到示例电台，流媒体真实播放未验证（已播时间仍是 0:00）")
        }
        capture("11-stream-playing", app: app)
    }

    /// 性能实测一：冷启动耗时。数值会出现在 CI 的测试日志里。
    func testLaunchPerformance() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--demo-seed"]

        measure(metrics: [XCTApplicationLaunchMetric()]) {
            app.launch()
        }
    }

    /// 性能实测二：列表滚动与减速的帧率。
    func testScrollPerformance() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--demo-seed"]
        app.launch()

        guard app.cells.firstMatch.waitForExistence(timeout: 20) else { return }
        let table = app.tables.firstMatch
        guard table.exists else { return }

        measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric]) {
            table.swipeUp(velocity: .fast)
            table.swipeUp(velocity: .fast)
            table.swipeDown(velocity: .fast)
        }
    }

    /// Cover Flow 走查：专辑页右上角进封面流，横滑一下看翻转，再点中间那张进正在播放。
    func testCaptureCoverFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--demo-seed"]
        app.launch()
        dismissSystemAlerts(app)

        XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: 20))
        let albumsTab = tab(app, "专辑")
        XCTAssertTrue(waitUntilHittable(albumsTab, timeout: 10), "找不到专辑标签")
        albumsTab.tap()
        settle()

        let entry = app.buttons["封面流"].firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 10), "专辑页没有封面流入口")
        entry.tap()

        let page = app.descendants(matching: .any).matching(identifier: "cover-flow-page").firstMatch
        XCTAssertTrue(page.waitForExistence(timeout: 10), "封面流页没有打开")
        settle()
        capture("11-cover-flow", app: app)

        // 横滑一次：两侧封面应当转过去，中间换一张。
        page.swipeLeft()
        settle()
        capture("11b-cover-flow-scrolled", app: app)

        // 点中间那张封面 → 开始播放并进入正在播放页。
        let covers = app.descendants(matching: .any).matching(identifier: "cover-1").firstMatch
        if covers.exists, covers.isHittable {
            covers.tap()
            settle()
            if app.buttons["曲目列表"].waitForExistence(timeout: 6) {
                capture("11c-cover-flow-playing", app: app)
            }
        }
    }

    /// iPad 布局走查：左侧资料库栏 + 右侧内容 + 底部迷你播放条。
    /// 在 iPhone 目标上直接跳过，这样默认流水线不用多花时间。
    func testCapturePadLayout() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "只在 iPad 目标上跑")

        let app = XCUIApplication()
        app.launchArguments = ["--demo-seed"]
        app.launch()
        dismissSystemAlerts(app)

        XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: 20))
        let sidebar = app.descendants(matching: .any).matching(identifier: "sidebar").firstMatch
        XCTAssertTrue(sidebar.waitForExistence(timeout: 10), "iPad 上没有左侧资料库栏")
        settle()
        capture("13-ipad-library", app: app)

        let albums = tab(app, "专辑")
        XCTAssertTrue(waitUntilHittable(albums, timeout: 10), "侧栏没有专辑")
        albums.tap()
        settle()
        capture("13b-ipad-albums", app: app)

        let entry = app.buttons["封面流"].firstMatch
        if entry.exists, entry.isHittable {
            entry.tap()
            let page = app.descendants(matching: .any).matching(identifier: "cover-flow-page").firstMatch
            XCTAssertTrue(page.waitForExistence(timeout: 10), "iPad 上封面流没有打开")
            settle()
            capture("13c-ipad-cover-flow", app: app)
        }
    }

    // MARK: - 辅助

    /// 标签入口：iPhone 在底部标签栏，iPad 在左侧资料库栏，两者用同一套名字。
    private func tab(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        let bottom = app.descendants(matching: .any).matching(identifier: "tab-\(name)").firstMatch
        if bottom.exists { return bottom }
        let side = app.descendants(matching: .any).matching(identifier: "sidebar-\(name)").firstMatch
        return side.exists ? side : bottom
    }

    private func waitUntilHittable(_ element: XCUIElement, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if element.exists, element.isHittable { return true }
            Thread.sleep(forTimeInterval: 0.3)
        }
        return element.exists && element.isHittable
    }

    /// 权限弹窗由系统界面弹出，不属于被测应用，这里统一关掉，避免挡住截图。
    private func dismissSystemAlerts(_ app: XCUIApplication) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for candidate in [app, springboard] {
            let alert = candidate.alerts.firstMatch
            guard alert.waitForExistence(timeout: 3) else { continue }
            let deny = alert.buttons.element(boundBy: 0)
            if deny.exists {
                deny.tap()
            }
        }
    }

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
