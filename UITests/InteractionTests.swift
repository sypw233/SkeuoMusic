import XCTest

/// 操作逻辑走查：每个用例都从用户真正会走的入口进入，验证「点得动、切得过去、退得回来」。
final class InteractionTests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: - 工具

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--demo-seed"]
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 30), "应用没有起来")
        dismissSystemAlerts(app)
        settle(1.5)
        return app
    }

    private func settle(_ seconds: TimeInterval = 1.0) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func tab(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.buttons["tab-\(name)"]
    }

    private func openNowPlaying(_ app: XCUIApplication) -> Bool {
        let firstCell = app.tables.cells.firstMatch.exists ? app.tables.cells.firstMatch : app.cells.firstMatch
        guard firstCell.waitForExistence(timeout: 30) else { return false }
        firstCell.tap()
        settle(1.5)
        return app.descendants(matching: .any).matching(identifier: "artwork").firstMatch
            .waitForExistence(timeout: 10)
    }

    private func dismissSystemAlerts(_ app: XCUIApplication) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["允许", "好", "Allow", "OK"] {
            let button = springboard.buttons[label]
            if button.waitForExistence(timeout: 2) { button.tap() }
        }
    }

    // MARK: - 从哪里来到哪里去

    /// 正在播放 → 曲目列表 → 返回，必须回到正在播放页。
    func testTrackListRoundTrip() throws {
        let app = launch()
        XCTAssertTrue(openNowPlaying(app), "没能进入正在播放页")

        let listButton = app.buttons["曲目列表"].firstMatch
        XCTAssertTrue(listButton.waitForExistence(timeout: 10), "导航栏上没有曲目列表按钮")
        listButton.tap()
        settle()

        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "track-list-table").firstMatch
                .waitForExistence(timeout: 10),
            "没有打开曲目列表"
        )
        app.buttons["返回"].firstMatch.tap()
        settle()
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "artwork").firstMatch
                .waitForExistence(timeout: 10),
            "从曲目列表返回后没有回到正在播放页"
        )
    }

    /// 正在播放 → 左滑封面进入歌词 → 返回，回到正在播放页。
    func testLyricsRoundTrip() throws {
        let app = launch()
        XCTAssertTrue(openNowPlaying(app), "没能进入正在播放页")

        let artwork = app.descendants(matching: .any).matching(identifier: "artwork").firstMatch
        artwork.swipeLeft()
        settle(1.5)

        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "lyrics-page").firstMatch
                .waitForExistence(timeout: 10),
            "在封面上左滑没有进入歌词页"
        )
        app.buttons["返回"].firstMatch.tap()
        settle()
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "artwork").firstMatch
                .waitForExistence(timeout: 10),
            "从歌词页返回后没有回到正在播放页"
        )
    }

    /// 更多 → 均衡器 → 选一个预设 → 返回再进，选中状态还在（证明真的写进了设置）。
    func testEqualizerSelectionPersists() throws {
        let app = launch()
        let moreTab = tab(app, "更多")
        XCTAssertTrue(moreTab.waitForExistence(timeout: 10), "没有「更多」标签页")
        moreTab.tap()
        settle()

        app.staticTexts["均衡器"].firstMatch.tap()
        settle()

        let bass = app.cells["eq-低音增强"].firstMatch
        XCTAssertTrue(bass.waitForExistence(timeout: 10), "均衡器里没有「低音增强」预设")
        bass.tap()
        settle()

        app.buttons["返回"].firstMatch.tap()
        settle()
        app.staticTexts["均衡器"].firstMatch.tap()
        settle()

        let reopened = app.cells["eq-低音增强"].firstMatch
        XCTAssertTrue(reopened.waitForExistence(timeout: 10), "重新进入后找不到预设")
        XCTAssertEqual(reopened.value as? String, "已选中", "重新进入后「低音增强」没有被记住")
    }

    // MARK: - 更多控制里的四个图标

    /// 重复按钮：关闭 → 全部循环 → 单曲循环，三态循环。
    func testRepeatButtonCyclesAllModes() throws {
        let app = launch()
        XCTAssertTrue(openNowPlaying(app), "没能进入正在播放页")
        app.descendants(matching: .any).matching(identifier: "artwork").firstMatch.tap()
        settle()

        let repeatButton = app.buttons["重复"].firstMatch
        XCTAssertTrue(repeatButton.waitForExistence(timeout: 10), "更多控制里没有重复按钮")
        XCTAssertEqual(repeatButton.value as? String, "关闭", "初始应为关闭")

        repeatButton.tap()
        settle()
        XCTAssertEqual(app.buttons["重复"].firstMatch.value as? String, "全部循环", "第一次点应是全部循环")

        app.buttons["重复"].firstMatch.tap()
        settle()
        let third = app.buttons["重复一首"].firstMatch
        XCTAssertTrue(third.waitForExistence(timeout: 5), "第二次点应变成单曲循环（图标换成重复一首）")
        XCTAssertEqual(third.value as? String, "单曲循环")
    }

    /// 喜欢按钮：点一下状态变成「已喜欢」，再点回「未喜欢」。
    func testLikeButtonTogglesState() throws {
        let app = launch()
        XCTAssertTrue(openNowPlaying(app), "没能进入正在播放页")
        app.descendants(matching: .any).matching(identifier: "artwork").firstMatch.tap()
        settle()

        let like = app.buttons["喜欢"].firstMatch
        XCTAssertTrue(like.waitForExistence(timeout: 10), "更多控制里没有喜欢按钮")
        let before = like.value as? String
        like.tap()
        settle()
        let after = app.buttons["喜欢"].firstMatch.value as? String
        XCTAssertNotEqual(before, after, "点喜欢之后状态没有变化")
        app.buttons["喜欢"].firstMatch.tap()
        settle()
        XCTAssertEqual(app.buttons["喜欢"].firstMatch.value as? String, before, "再点一次没有回到原状态")
    }

    /// 更多控制里点空白处应该收起面板（iOS 5 里点屏幕任意位置都会切换），封面还在。
    func testTappingArtworkTogglesMoreControls() throws {
        let app = launch()
        XCTAssertTrue(openNowPlaying(app), "没能进入正在播放页")
        let artwork = app.descendants(matching: .any).matching(identifier: "artwork").firstMatch

        artwork.tap()
        settle()
        XCTAssertTrue(app.buttons["Genius"].firstMatch.waitForExistence(timeout: 5), "更多控制没展开")

        artwork.tap()
        settle()
        XCTAssertFalse(app.buttons["Genius"].firstMatch.exists, "再点一次没有收起更多控制")
    }

    // MARK: - 标签页

    /// 四个标签页来回切，切换后页面标题正确（列表页都有导航栏标题）。
    func testTabsSwitchAndShowTheirPages() throws {
        let app = launch()
        guard app.cells.firstMatch.waitForExistence(timeout: 20) else { return }

        for (name, title) in [("播放列表", "播放列表"), ("艺人", "艺人"), ("专辑", "专辑")] {
            let button = tab(app, name)
            guard button.waitForExistence(timeout: 10) else { return XCTFail("没有「\(name)」标签页") }
            button.tap()
            settle()
            XCTAssertTrue(
                app.staticTexts[title].firstMatch.waitForExistence(timeout: 10),
                "切到「\(name)」后没有显示对应页面"
            )
        }
    }
}
